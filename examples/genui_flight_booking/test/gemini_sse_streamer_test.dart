import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:genui_flight_booking/src/services/gemini_sse_streamer.dart';
import 'package:http/http.dart' as http;

class _LateErrorStream extends Stream<List<int>> {
  _LateErrorStream({
    required this.error,
    required this.onCancel,
  });

  final Object error;
  final Future<void> Function() onCancel;
  StreamController<List<int>>? _controller;

  Future<void> close() async {
    final controller = _controller;
    if (controller != null && !controller.isClosed) {
      await controller.close();
    }
  }

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final controller = StreamController<List<int>>(
      sync: true,
      onCancel: onCancel,
    );
    _controller = controller;
    final sub = controller.stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
    // Calling addError after controller.stream.listen(...) returns ensures
    // _canFire is true so the error is delivered synchronously through the real
    // StreamSubscription before the caller invokes sub.cancel().
    controller.addError(error);
    return sub;
  }
}

class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient(this._handler);

  factory _FakeHttpClient.fromResponse(http.StreamedResponse response) =>
      _FakeHttpClient((_) async => response);

  factory _FakeHttpClient.bytes({
    required int statusCode,
    required List<int> bodyBytes,
  }) =>
      _FakeHttpClient.fromResponse(
        http.StreamedResponse(
          Stream<List<int>>.value(bodyBytes),
          statusCode,
        ),
      );

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
      _handler;
  http.BaseRequest? capturedRequest;
  String? capturedBody;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    capturedRequest = request;
    if (request is http.Request) {
      capturedBody = request.body;
    }
    return _handler(request);
  }

  @override
  void close() {
    closed = true;
    super.close();
  }
}

void main() {
  group('(Issue #430) GeminiSseStreamer', () {
    test(
        'sends API key in x-goog-api-key header, omits key from URI, and '
        'separates system_instruction from contents', () async {
      const ssePayload = 'data: {"candidates":[{"index":0}]}\n\n';
      final client = _FakeHttpClient.bytes(
        statusCode: 200,
        bodyBytes: utf8.encode(ssePayload),
      );

      final chunks = await GeminiSseStreamer.streamFromGemini(
        apiKey: 'secret-test-key',
        prompt: 'Find flights to Tokyo',
        client: client,
      ).toList();

      expect(chunks, hasLength(1));
      expect(chunks.first['candidates'], isA<List<dynamic>>());

      final request = client.capturedRequest!;
      final uri = request.url;
      expect(uri.queryParameters.containsKey('key'), isFalse);
      expect(uri.queryParameters['alt'], equals('sse'));

      final lowerHeaders = request.headers.map(
        (key, value) => MapEntry(key.toLowerCase(), value),
      );
      expect(lowerHeaders['x-goog-api-key'], equals('secret-test-key'));
      expect(lowerHeaders['content-type'], contains('application/json'));

      final decodedBody =
          jsonDecode(client.capturedBody!) as Map<String, dynamic>;
      expect(decodedBody.containsKey('system_instruction'), isTrue);
      final contents = decodedBody['contents'] as List<dynamic>;
      final firstContent = contents.first as Map<String, dynamic>;
      final parts = firstContent['parts'] as List<dynamic>;
      final firstPart = parts.first as Map<String, dynamic>;
      expect(firstPart['text'], equals('Find flights to Tokyo'));

      // Externally provided client must not be closed by streamFromGemini.
      expect(client.closed, isFalse);
    });

    test('throws ClientException on non-200 HTTP response', () async {
      final client = _FakeHttpClient.bytes(
        statusCode: 403,
        bodyBytes: utf8.encode('{"error":"API key invalid"}'),
      );

      await expectLater(
        GeminiSseStreamer.streamFromGemini(
          apiKey: 'bad-key',
          prompt: 'Find flights',
          client: client,
        ).toList(),
        throwsA(isA<http.ClientException>()),
      );
    });
  });

  group('(Issue #473) GeminiSseStreamer bounds & timeouts', () {
    test(
        'throws FormatException when SSE line exceeds maxLineBytes without '
        'newline', () async {
      final oversizedLine = 'data: ${'a' * (256 * 1024 + 128)}';
      final client = _FakeHttpClient.bytes(
        statusCode: 200,
        bodyBytes: utf8.encode(oversizedLine),
      );

      await expectLater(
        GeminiSseStreamer.streamFromGemini(
          apiKey: 'test-key',
          prompt: 'Find flights',
          client: client,
        ).toList(),
        throwsA(isA<FormatException>()),
      );
    });

    test('caps non-200 error body read to 1024 bytes', () async {
      final largeErrorBody = 'E' * 4096;
      final client = _FakeHttpClient.bytes(
        statusCode: 500,
        bodyBytes: utf8.encode(largeErrorBody),
      );

      await expectLater(
        GeminiSseStreamer.streamFromGemini(
          apiKey: 'test-key',
          prompt: 'Find flights',
          client: client,
        ).toList(),
        throwsA(
          isA<http.ClientException>().having(
            (e) => e.message.length,
            'message.length',
            lessThanOrEqualTo(1150),
          ),
        ),
      );
    });

    test('throws TimeoutException when chunk stream stalls past chunkTimeout',
        () async {
      final controller = StreamController<List<int>>();
      addTearDown(controller.close);
      final client = _FakeHttpClient.fromResponse(
        http.StreamedResponse(controller.stream, 200),
      );

      await expectLater(
        GeminiSseStreamer.streamFromGemini(
          apiKey: 'test-key',
          prompt: 'Find flights',
          client: client,
          chunkTimeout: const Duration(milliseconds: 50),
        ).toList(),
        throwsA(isA<TimeoutException>()),
      );
      expect(controller.hasListener, isFalse);
    });

    test('throws FormatException on newline-terminated oversized line',
        () async {
      final oversizedLine = 'data: ${'a' * (256 * 1024 + 10)}\n';
      final client = _FakeHttpClient.bytes(
        statusCode: 200,
        bodyBytes: utf8.encode(oversizedLine),
      );

      await expectLater(
        GeminiSseStreamer.streamFromGemini(
          apiKey: 'test-key',
          prompt: 'Find flights',
          client: client,
        ).toList(),
        throwsA(isA<FormatException>()),
      );
    });

    test('reassembles multi-chunk SSE lines, strips CR, and flushes EOF line',
        () async {
      final controller = StreamController<List<int>>();
      addTearDown(controller.close);
      final client = _FakeHttpClient.fromResponse(
        http.StreamedResponse(controller.stream, 200),
      );

      final future = GeminiSseStreamer.streamFromGemini(
        apiKey: 'test-key',
        prompt: 'Find flights',
        client: client,
      ).toList();

      controller.add(utf8.encode('data: {"candidates":'));
      await Future<void>.delayed(Duration.zero);
      controller.add(utf8.encode('[{"index":0}]}\r\n'));
      await Future<void>.delayed(Duration.zero);
      // Trailing line at EOF without newline
      controller.add(utf8.encode('data: {"candidates":[{"index":1}]}'));
      await controller.close();

      final chunks = await future;
      expect(chunks, hasLength(2));
      expect(
        (chunks[0]['candidates'] as List<dynamic>).first['index'],
        equals(0),
      );
      expect(
        (chunks[1]['candidates'] as List<dynamic>).first['index'],
        equals(1),
      );
    });

    test(
        'caps multi-chunk error body, strips control chars, and adds '
        'truncated suffix', () async {
      final controller = StreamController<List<int>>();
      addTearDown(controller.close);
      final client = _FakeHttpClient.fromResponse(
        http.StreamedResponse(controller.stream, 400),
      );

      final future = GeminiSseStreamer.streamFromGemini(
        apiKey: 'test-key',
        prompt: 'Find flights',
        client: client,
      ).toList();

      // Chunk 1: 600 bytes with control chars; Chunk 2: 600 bytes (exceeds 1024)
      controller.add(utf8.encode('err\x00\x1B\n${'A' * 594}'));
      await Future<void>.delayed(Duration.zero);
      controller.add(utf8.encode('B' * 600));
      await controller.close();

      await expectLater(
        future,
        throwsA(
          isA<http.ClientException>()
              .having(
                (e) => e.message,
                'message',
                contains('... (truncated)'),
              )
              .having(
                (e) => e.message,
                'control chars stripped',
                isNot(
                    anyOf(contains('\x00'), contains('\x1B'), contains('\n'))),
              ),
        ),
      );
    });

    test('throws TimeoutException when send stalls past requestTimeout',
        () async {
      final client = _FakeHttpClient(
        (_) => Completer<http.StreamedResponse>().future,
      );

      await expectLater(
        GeminiSseStreamer.streamFromGemini(
          apiKey: 'test-key',
          prompt: 'Find flights',
          client: client,
          requestTimeout: const Duration(milliseconds: 50),
        ).toList(),
        throwsA(isA<TimeoutException>()),
      );
    });

    test(
        'aborts AbortableRequest and cancels late StreamedResponse when send '
        'stalls past requestTimeout', () async {
      final lateSendCompleter = Completer<http.StreamedResponse>();
      var lateStreamCancelled = false;
      final lateBodyController = StreamController<List<int>>(
        onCancel: () {
          lateStreamCancelled = true;
        },
      );
      addTearDown(lateBodyController.close);

      final client = _FakeHttpClient((_) => lateSendCompleter.future);

      await expectLater(
        GeminiSseStreamer.streamFromGemini(
          apiKey: 'test-key',
          prompt: 'Find flights',
          client: client,
          requestTimeout: const Duration(milliseconds: 50),
        ).toList(),
        throwsA(isA<TimeoutException>()),
      );

      final request = client.capturedRequest;
      expect(request, isA<http.AbortableRequest>());
      final abortTrigger = (request as http.AbortableRequest).abortTrigger;
      expect(abortTrigger, isNotNull);
      await abortTrigger;

      // Simulate a custom client ignoring abortTrigger and resolving late.
      lateSendCompleter.complete(
        http.StreamedResponse(lateBodyController.stream, 200),
      );
      await Future<void>.delayed(Duration.zero);

      expect(lateStreamCancelled, isTrue);
      expect(lateBodyController.hasListener, isFalse);
    });

    test(
        '(Issue #617) suppresses stream errors and cancel rejections on late '
        'StreamedResponse cleanup after requestTimeout', () async {
      final uncaughtErrors = <Object>[];
      final cancelled = Completer<void>();
      final lateBodyStream = _LateErrorStream(
        error: http.ClientException('late stream error'),
        onCancel: () {
          if (!cancelled.isCompleted) {
            cancelled.complete();
          }
          return Future<void>.error(StateError('cancel boom'));
        },
      );
      addTearDown(lateBodyStream.close);

      await runZonedGuarded(() async {
        final lateSendCompleter = Completer<http.StreamedResponse>();
        final client = _FakeHttpClient((_) => lateSendCompleter.future);

        await expectLater(
          GeminiSseStreamer.streamFromGemini(
            apiKey: 'test-key',
            prompt: 'Find flights',
            client: client,
            requestTimeout: const Duration(milliseconds: 50),
          ).toList(),
          throwsA(isA<TimeoutException>()),
        );

        final request = client.capturedRequest;
        expect(request, isA<http.AbortableRequest>());
        final abortTrigger = (request as http.AbortableRequest).abortTrigger;
        expect(abortTrigger, isNotNull);
        await abortTrigger!.timeout(const Duration(seconds: 2));

        // Simulate a custom client ignoring abortTrigger and resolving late.
        lateSendCompleter.complete(
          http.StreamedResponse(lateBodyStream, 200),
        );
        await cancelled.future.timeout(const Duration(seconds: 2));
        await pumpEventQueue();
      }, (error, stackTrace) {
        uncaughtErrors.add(error);
      });

      expect(cancelled.isCompleted, isTrue);
      expect(uncaughtErrors, isEmpty);
    });

    test('(Issue #617) propagates pre-timeout ClientException from send',
        () async {
      final client = _FakeHttpClient(
        (_) => Future<http.StreamedResponse>.error(
          http.ClientException('connection failed'),
        ),
      );

      await expectLater(
        GeminiSseStreamer.streamFromGemini(
          apiKey: 'test-key',
          prompt: 'Find flights',
          client: client,
          requestTimeout: const Duration(seconds: 2),
        ).toList(),
        throwsA(isA<http.ClientException>()),
      );
    });

    test(
        '(Issue #617) suppresses post-timeout RequestAbortedException without '
        'uncaught zone errors', () async {
      final uncaughtErrors = <Object>[];

      await runZonedGuarded(() async {
        final lateSendCompleter = Completer<http.StreamedResponse>();
        final client = _FakeHttpClient((request) {
          final abortable = request as http.AbortableRequest;
          unawaited(
            abortable.abortTrigger!.then((_) {
              if (!lateSendCompleter.isCompleted) {
                lateSendCompleter.completeError(
                  http.RequestAbortedException(request.url),
                );
              }
            }),
          );
          return lateSendCompleter.future;
        });

        await expectLater(
          GeminiSseStreamer.streamFromGemini(
            apiKey: 'test-key',
            prompt: 'Find flights',
            client: client,
            requestTimeout: const Duration(milliseconds: 50),
          ).toList(),
          throwsA(isA<TimeoutException>()),
        );

        await pumpEventQueue();
      }, (error, stackTrace) {
        uncaughtErrors.add(error);
      });

      expect(uncaughtErrors, isEmpty);
    });

    test(
        'throws TimeoutException and cancels subscription when error body '
        'stalls past requestTimeout', () async {
      final controller = StreamController<List<int>>();
      addTearDown(controller.close);
      final client = _FakeHttpClient.fromResponse(
        http.StreamedResponse(controller.stream, 500),
      );

      final future = GeminiSseStreamer.streamFromGemini(
        apiKey: 'test-key',
        prompt: 'Find flights',
        client: client,
        requestTimeout: const Duration(milliseconds: 50),
      ).toList();

      await expectLater(future, throwsA(isA<TimeoutException>()));
      expect(controller.hasListener, isFalse);
    });

    test('creates and closes internal http.Client when client is null',
        () async {
      const ssePayload = 'data: {"candidates":[{"index":0}]}\n\n';
      final internalClient = _FakeHttpClient.bytes(
        statusCode: 200,
        bodyBytes: utf8.encode(ssePayload),
      );

      final chunks = await http.runWithClient(
        () => GeminiSseStreamer.streamFromGemini(
          apiKey: 'test-key',
          prompt: 'Find flights',
        ).toList(),
        () => internalClient,
      );

      expect(chunks, hasLength(1));
      expect(internalClient.closed, isTrue);
    });
  });
}
