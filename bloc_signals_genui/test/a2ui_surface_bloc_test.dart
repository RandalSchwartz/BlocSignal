import 'dart:async';
import 'dart:convert';

import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_genui/bloc_signals_genui.dart';
import 'package:bloc_signals_test/bloc_signals_test.dart';
import 'package:json_schema_builder/json_schema_builder.dart'
    hide ValidationResult;
import 'package:test/test.dart';

class _TrackingMultiSurfaceBloc extends A2uiSurfaceBloc {
  _TrackingMultiSurfaceBloc({this.onErrorCallback});

  final void Function(Object error)? onErrorCallback;

  @override
  void onError(Object error, StackTrace stackTrace) {
    onErrorCallback?.call(error);
    super.onError(error, stackTrace);
  }
}

void main() {
  const minimalCatalogId =
      'https://a2ui.org/specification/v0_9/catalogs/minimal/minimal_catalog.json';

  group('A2uiSurfaceBloc', () {
    test('initial state is SurfaceInitial', () {
      final bloc = A2uiSurfaceBloc();
      expect(bloc.stateValue, isA<SurfaceInitial>());
      expect(bloc.value, isA<SurfaceInitial>());
      expect(bloc.state.value, isA<SurfaceInitial>());
    });

    test('exposes catalogs and processor', () {
      final catalog = MinimalCatalog();
      final bloc = A2uiSurfaceBloc(catalogs: [catalog]);
      expect(bloc.catalogs, contains(catalog));
      expect(bloc.processor, isNotNull);
    });

    blocSignalTest<A2uiSurfaceBloc, A2uiSurfaceState>(
      'processes CreateSurfaceMessage and transitions to SurfaceStreaming until components arrive',
      build: A2uiSurfaceBloc.new,
      act: (bloc) => bloc
        ..add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_1',
              catalogId: minimalCatalogId,
            ),
          ),
        )
        ..add(
          ProcessMessage(
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_1',
              components: const [
                {
                  'id': 'txt_1',
                  'component': 'Text',
                  'text': 'Hello Surface',
                },
              ],
            ),
          ),
        ),
      expect: () => [
        isA<SurfaceStreaming>()
            .having((s) => s.surfaceId, 'surfaceId', 'surf_1'),
        isA<SurfaceReady>().having((s) => s.surfaceId, 'surfaceId', 'surf_1'),
      ],
    );

    test(
        '(Issue #301: F19) bare createSurface produces identical '
        'SurfaceStreaming state across ProcessMessage and IngestStream',
        () async {
      final blocMsg = A2uiSurfaceBloc();
      final blocStream = A2uiSurfaceBloc();
      addTearDown(blocMsg.close);
      addTearDown(blocStream.close);

      final msgStates = <A2uiSurfaceState>[];
      final streamStates = <A2uiSurfaceState>[];

      blocMsg.state.subscribe(msgStates.add);
      blocStream.state.subscribe(streamStates.add);

      final streamCompleter = Completer<void>();
      final unsubscribe = blocStream.state.subscribe((s) {
        if (s is SurfaceStreaming &&
            s.surfaceId == 'surf_parity' &&
            !streamCompleter.isCompleted) {
          streamCompleter.complete();
        }
      });
      addTearDown(unsubscribe);

      blocMsg.add(
        ProcessMessage(
          CreateSurfaceMessage(
            version: 'v0.9',
            surfaceId: 'surf_parity',
            catalogId: minimalCatalogId,
          ),
        ),
      );

      blocStream.add(
        IngestStream(
          Stream.value({
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'surf_parity',
              'catalogId': minimalCatalogId,
            },
          }),
        ),
      );

      await streamCompleter.future.timeout(const Duration(seconds: 2));

      expect(blocMsg.value, isA<SurfaceStreaming>());
      expect(blocStream.value, isA<SurfaceStreaming>());
      expect(
        (blocMsg.value as SurfaceStreaming).surfaceId,
        equals('surf_parity'),
      );
      expect(
        (blocStream.value as SurfaceStreaming).surfaceId,
        equals('surf_parity'),
      );
    });

    blocSignalTest<A2uiSurfaceBloc, A2uiSurfaceState>(
      'processes raw JSON message and updates components',
      build: A2uiSurfaceBloc.new,
      act: (bloc) {
        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'surf_json',
              'catalogId': minimalCatalogId,
            },
          }),
        );
        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'updateComponents': {
              'surfaceId': 'surf_json',
              'components': [
                {
                  'id': 'txt_title',
                  'component': 'Text',
                  'text': 'Hello Generative UI',
                },
              ],
            },
          }),
        );
      },
      expect: () => [
        isA<SurfaceStreaming>()
            .having((s) => s.surfaceId, 'surfaceId', 'surf_json'),
        isA<SurfaceReady>()
            .having((s) => s.surfaceId, 'surfaceId', 'surf_json'),
      ],
      verify: (bloc) {
        final state = bloc.value as SurfaceReady;
        expect(state.surface.componentsModel.get('txt_title'), isNotNull);
        expect(
          state.surface.componentsModel.get('txt_title')!.properties['text'],
          equals('Hello Generative UI'),
        );
      },
    );

    blocSignalTest<A2uiSurfaceBloc, A2uiSurfaceState>(
      'processes batch messages via ProcessMessages',
      build: A2uiSurfaceBloc.new,
      act: (bloc) => bloc.add(
        ProcessMessages([
          CreateSurfaceMessage(
            version: 'v0.9',
            surfaceId: 'surf_batch',
            catalogId: minimalCatalogId,
          ),
          UpdateComponentsMessage(
            version: 'v0.9',
            surfaceId: 'surf_batch',
            components: [
              {
                'id': 'col_root',
                'component': 'Column',
                'children': <dynamic>[],
              },
            ],
          ),
        ]),
      ),
      expect: () => [
        isA<SurfaceReady>()
            .having((s) => s.surfaceId, 'surfaceId', 'surf_batch'),
      ],
    );

    blocSignalTest<A2uiSurfaceBloc, A2uiSurfaceState>(
      'emits SurfaceError on malformed JSON or unknown catalog',
      build: A2uiSurfaceBloc.new,
      act: (bloc) => bloc.add(
        const ProcessJsonMessage({
          'version': 'v0.9',
          'createSurface': {
            'surfaceId': 'surf_err',
            'catalogId': 'https://unknown.catalog.invalid',
          },
        }),
      ),
      expect: () => [
        isA<SurfaceError>(),
      ],
    );

    blocSignalTest<A2uiSurfaceBloc, A2uiSurfaceState>(
      'emits SurfaceError when ProcessMessage encounters schema error',
      build: A2uiSurfaceBloc.new,
      act: (bloc) => bloc.add(
        ProcessMessage(
          CreateSurfaceMessage(
            version: 'v0.9',
            surfaceId: 'surf_bad_cat',
            catalogId: 'https://bad.catalog.url',
          ),
        ),
      ),
      expect: () => [
        isA<SurfaceError>(),
      ],
    );

    blocSignalTest<A2uiSurfaceBloc, A2uiSurfaceState>(
      'emits SurfaceError when ProcessMessages encounters error',
      build: A2uiSurfaceBloc.new,
      act: (bloc) => bloc.add(
        ProcessMessages([
          CreateSurfaceMessage(
            version: 'v0.9',
            surfaceId: 'surf_batch_err',
            catalogId: 'https://bad.catalog.url',
          ),
        ]),
      ),
      expect: () => [
        isA<SurfaceError>(),
      ],
    );

    blocSignalTest<A2uiSurfaceBloc, A2uiSurfaceState>(
      'UpdateFormField synchronously mutates data model without async gaps',
      build: A2uiSurfaceBloc.new,
      act: (bloc) {
        bloc.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_form',
              catalogId: minimalCatalogId,
            ),
          ),
        );
        bloc.add(
          ProcessMessage(
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_form',
              components: const [
                {
                  'id': 'tf_dest',
                  'component': 'TextField',
                  'label': 'Destination',
                  'value': {'path': '/booking/destination'},
                },
              ],
            ),
          ),
        );
        bloc.add(
          const UpdateFormField(
            path: '/booking/destination',
            value: 'Tokyo',
            surfaceId: 'surf_form',
          ),
        );
      },
      verify: (bloc) {
        final ready = bloc.value as SurfaceReady;
        expect(ready.formValues['booking'], equals({'destination': 'Tokyo'}));
      },
    );

    test('UpdateFormField with null or non-existent surface is safely ignored',
        () {
      final bloc = A2uiSurfaceBloc();
      bloc.add(const UpdateFormField(path: '/key', value: 'val'));
      expect(bloc.value, isA<SurfaceInitial>());

      bloc.add(
        const UpdateFormField(
          path: '/key',
          value: 'val',
          surfaceId: 'missing',
        ),
      );
      expect(bloc.value, isA<SurfaceInitial>());
    });

    test(
        'SubmitAction emits SurfaceSubmitting and publishes A2uiActionResponse',
        () async {
      final bloc = A2uiSurfaceBloc();
      final responses = <A2uiActionResponse>[];
      final sub = bloc.actionResponses.listen(responses.add);

      bloc.add(
        ProcessMessage(
          CreateSurfaceMessage(
            version: 'v0.9',
            surfaceId: 'surf_sub',
            catalogId: minimalCatalogId,
          ),
        ),
      );
      bloc.add(
        const UpdateFormField(
          path: '/flightId',
          value: 'NH106',
          surfaceId: 'surf_sub',
        ),
      );
      bloc.add(
        const SubmitAction(
          actionName: 'bookFlight',
          sourceComponentId: 'btn_book',
          surfaceId: 'surf_sub',
          context: {'step': 1},
        ),
      );

      await Future<void>.delayed(Duration.zero);

      expect(bloc.value, isA<SurfaceSubmitting>());
      final submitting = bloc.value as SurfaceSubmitting;
      expect(submitting.actionName, equals('bookFlight'));
      expect(submitting.surfaceId, equals('surf_sub'));
      expect(submitting.sourceComponentId, equals('btn_book'));

      expect(responses.length, equals(1));
      final response = responses.first;
      expect(response.actionName, equals('bookFlight'));
      expect(response.formData['flightId'], equals('NH106'));
      expect(response.context['step'], equals(1));

      final toolResult = response.toToolResult();
      expect(toolResult['actionName'], equals('bookFlight'));
      expect(toolResult['formData'], equals({'flightId': 'NH106'}));

      await sub.cancel();
      await bloc.close();
    });

    test('SubmitAction on non-existent surface emits SurfaceError', () {
      final bloc = A2uiSurfaceBloc();
      bloc.add(
        const SubmitAction(
          actionName: 'testAction',
          sourceComponentId: 'btn_test',
          surfaceId: 'does_not_exist',
        ),
      );
      expect(bloc.value, isA<SurfaceError>());
    });

    test('SubmitAction with no active surface emits SurfaceError', () {
      final bloc = A2uiSurfaceBloc();
      bloc.add(
        const SubmitAction(
          actionName: 'testAction',
          sourceComponentId: 'btn_test',
        ),
      );
      expect(bloc.value, isA<SurfaceError>());
    });

    blocSignalTest<A2uiSurfaceBloc, A2uiSurfaceState>(
      'ResetSurface removes surface and transitions to SurfaceInitial',
      build: A2uiSurfaceBloc.new,
      act: (bloc) {
        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_reset',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_reset',
              components: const [
                {
                  'id': 'txt_reset',
                  'component': 'Text',
                  'text': 'To be reset',
                },
              ],
            ),
          ]),
        );
        bloc.add(const ResetSurface(surfaceId: 'surf_reset'));
        bloc.add(const ResetSurface());
      },
      expect: () => [
        isA<SurfaceReady>(),
        isA<SurfaceInitial>(),
      ],
    );

    test('IngestStream streams typed, map, and list chunks', () async {
      final bloc = A2uiSurfaceBloc();
      final streamController = StreamController<dynamic>();

      bloc.add(IngestStream(streamController.stream));
      expect(bloc.value, isA<SurfaceStreaming>());

      // Typed message chunk
      streamController.add(
        CreateSurfaceMessage(
          version: 'v0.9',
          surfaceId: 'surf_stream',
          catalogId: minimalCatalogId,
        ),
      );

      // JSON list string chunk
      streamController.add(
        '[{"version": "v0.9", "updateComponents": {"surfaceId": "surf_stream", "components": [{"id": "txt1", "component": "Text", "text": "Streamed text"}]}}]',
      );

      // Whitespace chunk (should be ignored safely)
      streamController.add('   \n');

      // Invalid chunk type (should be ignored safely)
      streamController.add(42);

      await streamController.close();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(bloc.value, isA<SurfaceReady>());
      final ready = bloc.value as SurfaceReady;
      expect(ready.surfaceId, equals('surf_stream'));
      expect(
        ready.surface.componentsModel.get('txt1')!.properties['text'],
        equals('Streamed text'),
      );

      await bloc.close();
    });

    test('IngestStream emits SurfaceError when parse or validation fails',
        () async {
      final bloc = A2uiSurfaceBloc();
      final streamController = StreamController<dynamic>();

      bloc.add(IngestStream(streamController.stream));

      streamController.add('not valid json {');
      await streamController.close();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(bloc.value, isA<SurfaceError>());
      await bloc.close();
    });

    test(
        'restartable() aborts previous in-flight stream when new stream arrives',
        () async {
      final bloc = A2uiSurfaceBloc();
      final firstStream = StreamController<dynamic>();
      final secondStream = StreamController<dynamic>();

      bloc.add(IngestStream(firstStream.stream));
      expect(bloc.value, isA<SurfaceStreaming>());

      // Dispatch a second stream to preempt the first
      bloc.add(IngestStream(secondStream.stream));

      secondStream.add({
        'version': 'v0.9',
        'createSurface': {
          'surfaceId': 'surf_second',
          'catalogId': minimalCatalogId,
        },
      });
      secondStream.add({
        'version': 'v0.9',
        'updateComponents': {
          'surfaceId': 'surf_second',
          'components': [
            {'id': 'txt2', 'component': 'Text', 'text': 'Second stream text'},
          ],
        },
      });

      await secondStream.close();
      await firstStream.close();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(bloc.value, isA<SurfaceReady>());
      expect((bloc.value as SurfaceReady).surfaceId, equals('surf_second'));

      await bloc.close();
    });

    test('StreamCompleted explicitly finalizes stream', () {
      final bloc = A2uiSurfaceBloc();
      bloc.add(
        ProcessMessages([
          CreateSurfaceMessage(
            version: 'v0.9',
            surfaceId: 'surf_complete',
            catalogId: minimalCatalogId,
          ),
          UpdateComponentsMessage(
            version: 'v0.9',
            surfaceId: 'surf_complete',
            components: const [
              {'id': 'txt_comp', 'component': 'Text', 'text': 'Complete'},
            ],
          ),
        ]),
      );
      bloc.add(const StreamCompleted(surfaceId: 'surf_complete'));
      expect(bloc.value, isA<SurfaceReady>());

      bloc.add(const StreamCompleted());
      expect(bloc.value, isA<SurfaceReady>());
    });

    test('recovers first surface if activeSurfaceId is not set directly', () {
      final bloc = A2uiSurfaceBloc();
      bloc.processor.processMessages([
        CreateSurfaceMessage(
          version: 'v0.9',
          surfaceId: 'surf_auto',
          catalogId: minimalCatalogId,
        ),
        UpdateComponentsMessage(
          version: 'v0.9',
          surfaceId: 'surf_auto',
          components: const [
            {'id': 'txt_auto', 'component': 'Text', 'text': 'Auto'},
          ],
        ),
      ]);
      bloc.add(const StreamCompleted());
      expect(bloc.value, isA<SurfaceReady>());
      expect((bloc.value as SurfaceReady).surfaceId, equals('surf_auto'));
    });

    test('state model equality and toString coverage', () {
      const initial = SurfaceInitial();
      expect(initial == const SurfaceInitial(), isTrue);
      expect(initial == Object(), isFalse);
      expect(initial.hashCode, equals(const SurfaceInitial().hashCode));
      expect(initial.toString(), equals('SurfaceInitial()'));

      const streaming1 =
          SurfaceStreaming(surfaceId: 's1', messageCount: 2, progress: 0.5);
      const streaming2 =
          SurfaceStreaming(surfaceId: 's1', messageCount: 2, progress: 0.5);
      const streamingDiff = SurfaceStreaming(surfaceId: 's2', messageCount: 1);
      expect(streaming1 == streaming2, isTrue);
      expect(streaming1 == streamingDiff, isFalse);
      expect(streaming1 == Object(), isFalse);
      expect(streaming1.hashCode, equals(streaming2.hashCode));
      expect(streaming1.toString(), contains('s1'));

      const submitting1 = SurfaceSubmitting(
        surfaceId: 's1',
        actionName: 'act1',
        sourceComponentId: 'btn1',
      );
      const submitting2 = SurfaceSubmitting(
        surfaceId: 's1',
        actionName: 'act1',
        sourceComponentId: 'btn1',
      );
      const submittingDiff = SurfaceSubmitting(
        surfaceId: 's2',
        actionName: 'act2',
        sourceComponentId: 'btn2',
      );
      expect(submitting1 == submitting2, isTrue);
      expect(submitting1 == submittingDiff, isFalse);
      expect(submitting1 == Object(), isFalse);
      expect(submitting1.hashCode, equals(submitting2.hashCode));
      expect(submitting1.toString(), contains('act1'));

      const err1 = SurfaceError(error: 'err', surfaceId: 's1');
      const err2 = SurfaceError(error: 'err', surfaceId: 's1');
      const errDiff = SurfaceError(error: 'err2', surfaceId: 's2');
      expect(err1 == err2, isTrue);
      expect(err1 == errDiff, isFalse);
      expect(err1 == Object(), isFalse);
      expect(err1.hashCode, equals(err2.hashCode));
      expect(err1.toString(), contains('err'));

      final now = DateTime.now();
      final resp1 = A2uiActionResponse(
        actionName: 'a',
        surfaceId: 's',
        sourceComponentId: 'c',
        timestamp: now,
      );
      final resp2 = A2uiActionResponse(
        actionName: 'a',
        surfaceId: 's',
        sourceComponentId: 'c',
        timestamp: now,
      );
      final respDiff = A2uiActionResponse(
        actionName: 'b',
        surfaceId: 's',
        sourceComponentId: 'c',
        timestamp: now,
      );
      expect(resp1 == resp2, isTrue);
      expect(resp1 == respDiff, isFalse);
      expect(resp1 == Object(), isFalse);
      expect(resp1.hashCode, equals(resp2.hashCode));
      expect(resp1.toString(), contains('a'));
    });

    test('A2uiActionResponse.getFormValue retrieves flat and nested values',
        () {
      final now = DateTime.now();
      final resp = A2uiActionResponse(
        actionName: 'submit',
        surfaceId: 'surf',
        sourceComponentId: 'btn',
        timestamp: now,
        formData: const {
          'directKey': 'hello',
          '/flat/slash': 42,
          'nested': {
            'inner': 'world',
            'deep': {
              'count': 100,
            },
          },
        },
      );

      // Direct key
      expect(resp.getFormValue<String>('directKey'), equals('hello'));
      expect(resp.getFormValue<int>('directKey'), isNull);

      // Flat slash key
      expect(resp.getFormValue<int>('/flat/slash'), equals(42));

      // Nested via slash
      expect(resp.getFormValue<String>('/nested/inner'), equals('world'));
      expect(resp.getFormValue<String>('nested/inner'), equals('world'));
      expect(resp.getFormValue<int>('/nested/deep/count'), equals(100));

      // Nested via dot
      expect(resp.getFormValue<String>('nested.inner'), equals('world'));
      expect(resp.getFormValue<int>('nested.deep.count'), equals(100));

      // Non-existent
      expect(resp.getFormValue<String>('/nested/missing'), isNull);
      expect(resp.getFormValue<String>('/unknown'), isNull);
      expect(resp.getFormValue<String>(''), isNull);
    });

    group('Submission Recovery & Lifecycle (Issue #284)', () {
      test('CancelSubmission restores SurfaceReady and preserves form values',
          () {
        final bloc = A2uiSurfaceBloc();
        bloc.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_recover',
              catalogId: minimalCatalogId,
            ),
          ),
        );
        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'updateComponents': {
              'surfaceId': 'surf_recover',
              'components': [
                {
                  'id': 'txt_name',
                  'component': 'Text',
                  'text': 'Name',
                },
              ],
            },
          }),
        );
        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_recover',
            path: '/username',
            value: 'Alice',
          ),
        );
        expect(bloc.stateValue, isA<SurfaceReady>());
        expect(
          (bloc.stateValue as SurfaceReady).formValues['username'],
          equals('Alice'),
        );

        // Submit action transitions to SurfaceSubmitting
        bloc.add(
          const SubmitAction(
            actionName: 'saveProfile',
            sourceComponentId: 'btn_save',
            surfaceId: 'surf_recover',
          ),
        );
        expect(bloc.stateValue, isA<SurfaceSubmitting>());

        // Cancel submission with error
        bloc.add(
          const CancelSubmission(
            surfaceId: 'surf_recover',
            error: 'Network timeout contacting profile service',
          ),
        );

        expect(bloc.stateValue, isA<SurfaceReady>());
        final recovered = bloc.stateValue as SurfaceReady;
        expect(recovered.surfaceId, equals('surf_recover'));
        expect(recovered.isValid, isFalse);
        expect(
          recovered.validationErrors,
          contains('Network timeout contacting profile service'),
        );
        expect(recovered.formValues['username'], equals('Alice'));
      });

      test('CancelSubmission without error restores SurfaceReady as valid', () {
        final bloc = A2uiSurfaceBloc();
        bloc.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_cancel_no_err',
              catalogId: minimalCatalogId,
            ),
          ),
        );
        bloc.add(
          const SubmitAction(
            actionName: 'doSomething',
            sourceComponentId: 'btn1',
            surfaceId: 'surf_cancel_no_err',
          ),
        );
        expect(bloc.stateValue, isA<SurfaceSubmitting>());

        bloc.add(const CancelSubmission());
        expect(bloc.stateValue, isA<SurfaceReady>());
        expect(bloc.stateValue, isA<SurfaceReady>());
        final ready = bloc.stateValue as SurfaceReady;
        expect(ready.surfaceId, equals('surf_cancel_no_err'));
        expect(ready.isValid, isTrue);
        expect(ready.validationErrors, isEmpty);
      });

      test('CompleteAction restores SurfaceReady on success or failure', () {
        final bloc = A2uiSurfaceBloc();
        bloc.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_complete',
              catalogId: minimalCatalogId,
            ),
          ),
        );

        // Successful completion without streaming new UI
        bloc.add(
          const SubmitAction(
            actionName: 'syncData',
            sourceComponentId: 'btn_sync',
            surfaceId: 'surf_complete',
          ),
        );
        expect(bloc.stateValue, isA<SurfaceSubmitting>());

        bloc.add(const CompleteAction());
        expect(bloc.stateValue, isA<SurfaceReady>());
        final successReady = bloc.stateValue as SurfaceReady;
        expect(successReady.isValid, isTrue);
        expect(successReady.validationErrors, isEmpty);

        // Failed completion with error
        bloc.add(
          const SubmitAction(
            actionName: 'syncData',
            sourceComponentId: 'btn_sync',
            surfaceId: 'surf_complete',
          ),
        );
        expect(bloc.stateValue, isA<SurfaceSubmitting>());

        bloc.add(
          const CompleteAction(
            surfaceId: 'surf_complete',
            error: 'Backend transaction rejected',
          ),
        );
        expect(bloc.stateValue, isA<SurfaceReady>());
        final failedReady = bloc.stateValue as SurfaceReady;
        expect(failedReady.isValid, isFalse);
        expect(
          failedReady.validationErrors,
          contains('Backend transaction rejected'),
        );
      });

      test('CancelSubmission and CompleteAction value equality and toString',
          () {
        const cancel1 = CancelSubmission(surfaceId: 's1', error: 'err1');
        const cancel2 = CancelSubmission(surfaceId: 's1', error: 'err1');
        const cancelDiff = CancelSubmission(surfaceId: 's2', error: 'err2');
        const cancelDiffSurface =
            CancelSubmission(surfaceId: 's2', error: 'err1');

        expect(cancel1 == cancel2, isTrue);
        expect(cancel1 == cancelDiff, isFalse);
        expect(cancel1 == cancelDiffSurface, isFalse);
        expect(cancel1 == Object(), isFalse);
        expect(cancel1.hashCode, equals(cancel2.hashCode));
        expect(cancel1.toString(), contains('CancelSubmission'));

        const complete1 = CompleteAction(surfaceId: 's1', error: 'err1');
        const complete2 = CompleteAction(surfaceId: 's1', error: 'err1');
        const completeDiff = CompleteAction(surfaceId: 's2', error: 'err2');
        const completeDiffSurface =
            CompleteAction(surfaceId: 's2', error: 'err1');

        expect(complete1 == complete2, isTrue);
        expect(complete1 == completeDiff, isFalse);
        expect(complete1 == completeDiffSurface, isFalse);
        expect(complete1 == Object(), isFalse);
        expect(complete1.hashCode, equals(complete2.hashCode));
        expect(complete1.toString(), contains('CompleteAction'));
      });
    });

    group('Multi-surface navigation & discovery (Issue #283)', () {
      test('SelectSurface switches active surface and emits SurfaceReady', () {
        final bloc = A2uiSurfaceBloc();
        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_1',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_1',
              components: const [
                {'id': 'txt_1', 'component': 'Text', 'text': 'Surface 1'},
              ],
            ),
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_2',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_2',
              components: const [
                {'id': 'txt_2', 'component': 'Text', 'text': 'Surface 2'},
              ],
            ),
          ]),
        );

        // After batch, surf_2 is latest
        expect(bloc.stateValue, isA<SurfaceReady>());
        expect((bloc.stateValue as SurfaceReady).surfaceId, equals('surf_2'));
        expect(
          (bloc.stateValue as SurfaceReady).availableSurfaceIds,
          containsAll(['surf_1', 'surf_2']),
        );
        expect(bloc.availableSurfaceIds, containsAll(['surf_1', 'surf_2']));

        // Select surf_1
        bloc.add(const SelectSurface(surfaceId: 'surf_1'));
        expect(bloc.stateValue, isA<SurfaceReady>());
        final ready1 = bloc.stateValue as SurfaceReady;
        expect(ready1.surfaceId, equals('surf_1'));
        expect(ready1.availableSurfaceIds, containsAll(['surf_1', 'surf_2']));
        expect(bloc.activeSurfaceId.value, equals('surf_1'));
        expect(bloc.activeSurfaceIdValue, equals('surf_1'));
      });

      test(
          'SelectSurface emits SurfaceError and notifies onError for unknown surface',
          () {
        final errors = <Object>[];
        final bloc = _TrackingMultiSurfaceBloc(onErrorCallback: errors.add);

        bloc.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_known',
              catalogId: minimalCatalogId,
            ),
          ),
        );

        bloc.add(const SelectSurface(surfaceId: 'surf_unknown'));
        expect(bloc.stateValue, isA<SurfaceError>());
        final errorState = bloc.stateValue as SurfaceError;
        expect(errorState.surfaceId, equals('surf_unknown'));
        expect(errors, isNotEmpty);
        expect(errors.first, isA<ArgumentError>());
      });

      test('availableSurfaceIds is unmodifiable and prevents mutation', () {
        final bloc = A2uiSurfaceBloc();
        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_immut',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_immut',
              components: const [
                {'id': 'txt_immut', 'component': 'Text', 'text': 'Immutable'},
              ],
            ),
          ]),
        );

        expect(bloc.stateValue, isA<SurfaceReady>());
        final ready = bloc.stateValue as SurfaceReady;
        expect(
          () => ready.availableSurfaceIds.add('surf_illegal'),
          throwsUnsupportedError,
        );
        expect(
          () => bloc.availableSurfaceIds.add('surf_illegal'),
          throwsUnsupportedError,
        );
      });

      test('getSurfaceReady returns snapshot for existing surface or null', () {
        final bloc = A2uiSurfaceBloc();
        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_a',
              catalogId: minimalCatalogId,
            ),
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_b',
              catalogId: minimalCatalogId,
            ),
          ]),
        );

        final readyA = bloc.getSurfaceReady('surf_a');
        expect(readyA, isNotNull);
        expect(readyA!.surfaceId, equals('surf_a'));
        expect(readyA.availableSurfaceIds, containsAll(['surf_a', 'surf_b']));

        final readyUnknown = bloc.getSurfaceReady('surf_missing');
        expect(readyUnknown, isNull);
      });

      test('SelectSurface value equality, hashCode, and toString', () {
        const s1 = SelectSurface(surfaceId: 'surf_1');
        const s2 = SelectSurface(surfaceId: 'surf_1');
        const s3 = SelectSurface(surfaceId: 'surf_2');

        expect(s1 == s2, isTrue);
        expect(s1 == s3, isFalse);
        expect(s1 == Object(), isFalse);
        expect(s1.hashCode, equals(s2.hashCode));
        expect(s1.toString(), contains('SelectSurface(surfaceId: surf_1)'));
      });
    });

    group(
        '(Issue #292) Reactive activeSurfaceId, Per-Surface Versions, '
        'CloseSurface, DeleteSurfaceMessage, and Bounded LRU Eviction', () {
      test(
          '(Issue #292) activeSurfaceId is a ReadonlySignal<String?> and '
          'activeSurfaceIdValue updates synchronously in 0ms', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        final observedActiveIds = <String?>[];
        final unsub = bloc.activeSurfaceId.subscribe(observedActiveIds.add);
        addTearDown(unsub);

        expect(bloc.activeSurfaceId.value, isNull);
        expect(bloc.activeSurfaceIdValue, isNull);
        expect(observedActiveIds, equals([null]));

        // CreateSurfaceMessage updates activeSurfaceId synchronously
        bloc.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_a',
              catalogId: minimalCatalogId,
            ),
          ),
        );
        expect(bloc.activeSurfaceId.value, equals('surf_a'));
        expect(bloc.activeSurfaceIdValue, equals('surf_a'));
        expect(observedActiveIds.last, equals('surf_a'));

        // Create second surface
        bloc.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_b',
              catalogId: minimalCatalogId,
            ),
          ),
        );
        expect(bloc.activeSurfaceId.value, equals('surf_b'));
        expect(bloc.activeSurfaceIdValue, equals('surf_b'));

        // SelectSurface updates activeSurfaceId synchronously
        bloc.add(const SelectSurface(surfaceId: 'surf_a'));
        expect(bloc.activeSurfaceId.value, equals('surf_a'));
        expect(bloc.activeSurfaceIdValue, equals('surf_a'));

        // Direct emit() transitions sync activeSurfaceId
        bloc.emit(
          const SurfaceStreaming(surfaceId: 'surf_direct', messageCount: 1),
        );
        expect(bloc.activeSurfaceId.value, equals('surf_direct'));
        expect(bloc.activeSurfaceIdValue, equals('surf_direct'));

        // Direct emit(SurfaceInitial()) resets activeSurfaceId to null
        bloc.emit(const SurfaceInitial());
        expect(bloc.activeSurfaceId.value, isNull);
        expect(bloc.activeSurfaceIdValue, isNull);
      });

      test(
          '(Issue #292) SelectSurface switching A -> B -> A does NOT increment '
          'version on either surface', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'A',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'A',
              components: const [
                {'id': 'txt_a', 'component': 'Text', 'text': 'Surface A'},
              ],
            ),
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'B',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'B',
              components: const [
                {'id': 'txt_b', 'component': 'Text', 'text': 'Surface B'},
              ],
            ),
          ]),
        );

        final initialVersionA = bloc.getSurfaceReady('A')!.version;
        final initialVersionB = bloc.getSurfaceReady('B')!.version;
        expect(bloc.activeSurfaceIdValue, equals('B'));

        // Switch B -> A
        bloc.add(const SelectSurface(surfaceId: 'A'));
        expect(bloc.activeSurfaceIdValue, equals('A'));
        expect((bloc.value as SurfaceReady).surfaceId, equals('A'));
        expect((bloc.value as SurfaceReady).version, equals(initialVersionA));
        expect(bloc.getSurfaceReady('A')!.version, equals(initialVersionA));
        expect(bloc.getSurfaceReady('B')!.version, equals(initialVersionB));

        // Switch A -> B
        bloc.add(const SelectSurface(surfaceId: 'B'));
        expect(bloc.activeSurfaceIdValue, equals('B'));
        expect((bloc.value as SurfaceReady).surfaceId, equals('B'));
        expect((bloc.value as SurfaceReady).version, equals(initialVersionB));
        expect(bloc.getSurfaceReady('A')!.version, equals(initialVersionA));
        expect(bloc.getSurfaceReady('B')!.version, equals(initialVersionB));

        // Switch B -> A again
        bloc.add(const SelectSurface(surfaceId: 'A'));
        expect(bloc.activeSurfaceIdValue, equals('A'));
        expect((bloc.value as SurfaceReady).surfaceId, equals('A'));
        expect((bloc.value as SurfaceReady).version, equals(initialVersionA));
      });

      test(
          '(Issue #292) per-surface version tracking isolates mutations to the '
          'targeted surface without incrementing sibling surface versions', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'A',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'A',
              components: const [
                {'id': 'txt_a', 'component': 'Text', 'text': 'Surface A'},
              ],
            ),
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'B',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'B',
              components: const [
                {
                  'id': 'tf_b',
                  'component': 'TextField',
                  'label': 'Name',
                  'required': true,
                  'value': {'path': '/name'},
                },
              ],
            ),
          ]),
        );

        final versionA = bloc.getSurfaceReady('A')!.version;
        var versionB = bloc.getSurfaceReady('B')!.version;

        // 1. UpdateComponentsMessage on B
        bloc.add(
          ProcessMessage(
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'B',
              components: const [
                {
                  'id': 'tf_b',
                  'component': 'TextField',
                  'label': 'Name Updated',
                  'required': true,
                  'value': {'path': '/name'},
                },
              ],
            ),
          ),
        );
        expect(bloc.getSurfaceReady('B')!.version, greaterThan(versionB));
        expect(bloc.getSurfaceReady('A')!.version, equals(versionA));
        versionB = bloc.getSurfaceReady('B')!.version;

        // 2. UpdateDataModelMessage on B
        bloc.add(
          ProcessMessage(
            UpdateDataModelMessage(
              version: 'v0.9',
              surfaceId: 'B',
              path: '/extra',
              value: 'data',
            ),
          ),
        );
        expect(bloc.getSurfaceReady('B')!.version, greaterThan(versionB));
        expect(bloc.getSurfaceReady('A')!.version, equals(versionA));
        versionB = bloc.getSurfaceReady('B')!.version;

        // 3. SubmitAction validation failure on B (since /name is empty)
        bloc.add(
          const SubmitAction(
            actionName: 'submitB',
            sourceComponentId: 'tf_b',
            surfaceId: 'B',
          ),
        );
        expect(bloc.getSurfaceReady('B')!.version, greaterThan(versionB));
        expect(bloc.getSurfaceReady('A')!.version, equals(versionA));
        versionB = bloc.getSurfaceReady('B')!.version;

        // 4. UpdateFormField on B
        bloc.add(
          const UpdateFormField(
            surfaceId: 'B',
            path: '/name',
            value: 'Alice',
          ),
        );
        expect(bloc.getSurfaceReady('B')!.version, greaterThan(versionB));
        expect(bloc.getSurfaceReady('A')!.version, equals(versionA));
        versionB = bloc.getSurfaceReady('B')!.version;

        // 5. SubmitAction valid + CancelSubmission on B
        bloc.add(
          const SubmitAction(
            actionName: 'submitB',
            sourceComponentId: 'tf_b',
            surfaceId: 'B',
          ),
        );
        bloc.add(
          const CancelSubmission(
            surfaceId: 'B',
            error: 'Cancelled',
          ),
        );
        expect(bloc.getSurfaceReady('B')!.version, greaterThan(versionB));
        expect(bloc.getSurfaceReady('A')!.version, equals(versionA));
        versionB = bloc.getSurfaceReady('B')!.version;

        // 6. CompleteAction on B
        bloc.add(
          const CompleteAction(
            surfaceId: 'B',
          ),
        );
        expect(bloc.getSurfaceReady('B')!.version, greaterThan(versionB));
        expect(bloc.getSurfaceReady('A')!.version, equals(versionA));
      });

      test('(Issue #292) CloseSurface value equality, hashCode, and toString',
          () {
        const c1 = CloseSurface(surfaceId: 'surf_1');
        const c2 = CloseSurface(surfaceId: 'surf_1');
        const c3 = CloseSurface(surfaceId: 'surf_2');

        expect(c1 == c2, isTrue);
        expect(c1 == c3, isFalse);
        expect(c1 == Object(), isFalse);
        expect(c1.hashCode, equals(c2.hashCode));
        expect(c1.toString(), equals('CloseSurface(surfaceId: surf_1)'));
      });

      test(
          '(Issue #292) CloseSurface evicts surface, prunes history/version, '
          'and promotes most-recently-accessed survivor without bumping its version',
          () async {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'A',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'A',
              components: const [
                {'id': 'txt_a', 'component': 'Text', 'text': 'Surface A'},
              ],
            ),
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'B',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'B',
              components: const [
                {'id': 'txt_b', 'component': 'Text', 'text': 'Surface B'},
              ],
            ),
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'C',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'C',
              components: const [
                {'id': 'txt_c', 'component': 'Text', 'text': 'Surface C'},
              ],
            ),
          ]),
        );

        // Submit actions on B and C
        bloc
          ..add(
            const SubmitAction(
              actionName: 'act_b',
              sourceComponentId: 'txt_b',
              surfaceId: 'B',
            ),
          )
          ..add(const CompleteAction(surfaceId: 'B'))
          ..add(
            const SubmitAction(
              actionName: 'act_c',
              sourceComponentId: 'txt_c',
              surfaceId: 'C',
            ),
          )
          ..add(const CompleteAction(surfaceId: 'C'));

        // Select A, then Select C so LRU order is [B, A, C] (most recent = C, second = A)
        bloc
          ..add(const SelectSurface(surfaceId: 'A'))
          ..add(const SelectSurface(surfaceId: 'C'));

        final versionA = bloc.getSurfaceReady('A')!.version;
        final versionB = bloc.getSurfaceReady('B')!.version;

        // Close inactive surface B while C is active
        final versionC = (bloc.value as SurfaceReady).version;
        bloc.add(const CloseSurface(surfaceId: 'B'));

        expect(bloc.availableSurfaceIds, equals(['A', 'C']));
        expect(bloc.activeSurfaceIdValue, equals('C'));
        final readyAfterCloseB = bloc.value as SurfaceReady;
        expect(readyAfterCloseB.surfaceId, equals('C'));
        expect(readyAfterCloseB.availableSurfaceIds, equals(['A', 'C']));
        // Closing inactive B must NOT bump active C's version!
        expect(readyAfterCloseB.version, equals(versionC));
        expect(bloc.getSurfaceReady('A')!.version, equals(versionA));
        expect(bloc.getSurfaceReady('B'), isNull);

        // Close active surface C -> should promote most-recently-accessed survivor A
        bloc.add(const CloseSurface(surfaceId: 'C'));
        expect(bloc.availableSurfaceIds, equals(['A']));
        expect(bloc.activeSurfaceIdValue, equals('A'));
        final readyAfterCloseC = bloc.value as SurfaceReady;
        expect(readyAfterCloseC.surfaceId, equals('A'));
        expect(readyAfterCloseC.version, equals(versionA));

        // Verify B and C action responses were pruned
        final responses = <A2uiActionResponse>[];
        final sub = bloc.actionResponses.listen(responses.add);
        await Future<void>.microtask(() {});
        await sub.cancel();
        expect(responses, isEmpty);

        // Close last remaining surface A -> transitions to SurfaceInitial and activeSurfaceId == null
        bloc.add(const CloseSurface(surfaceId: 'A'));
        expect(bloc.availableSurfaceIds, isEmpty);
        expect(bloc.activeSurfaceIdValue, isNull);
        expect(bloc.value, isA<SurfaceInitial>());
        // Suppress unused variable warning check
        expect(versionB, isPositive);
      });

      test(
          '(Issue #292) CloseSurface cancels active stream when closing active '
          'surface and handles non-existent or phantom surfaces gracefully',
          () async {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        var streamCancelled = false;
        final controller = StreamController<dynamic>(
          onCancel: () {
            streamCancelled = true;
          },
        );

        bloc.add(IngestStream(controller.stream));
        await Future<void>.microtask(() {});

        controller.add(
          CreateSurfaceMessage(
            version: 'v0.9',
            surfaceId: 'stream_surf',
            catalogId: minimalCatalogId,
          ),
        );
        await Future<void>.microtask(() {});
        expect(bloc.activeSurfaceIdValue, equals('stream_surf'));

        // Closing active surface cancels the in-flight stream
        bloc.add(const CloseSurface(surfaceId: 'stream_surf'));
        await Future<void>.microtask(() {});

        expect(streamCancelled, isTrue);
        expect(bloc.activeSurfaceIdValue, isNull);
        expect(bloc.value, isA<SurfaceInitial>());

        // Closing a non-existent surface when SurfaceInitial is a safe no-op
        bloc.add(const CloseSurface(surfaceId: 'non_existent'));
        expect(bloc.value, isA<SurfaceInitial>());

        // Phantom active surface healing on CloseSurface
        bloc.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'phantom',
              catalogId: minimalCatalogId,
            ),
          ),
        );
        bloc.processor.model.deleteSurface('phantom');
        expect(bloc.activeSurfaceIdValue, equals('phantom'));
        bloc.add(const CloseSurface(surfaceId: 'phantom'));
        expect(bloc.activeSurfaceIdValue, isNull);
        expect(bloc.value, isA<SurfaceInitial>());

        await controller.close();
      });

      test(
          '(Issue #292) Wire-level DeleteSurfaceMessage prunes history, '
          'versions, LRU order, and heals activeSurfaceId', () async {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'A',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'A',
              components: const [
                {'id': 'txt_a', 'component': 'Text', 'text': 'Surface A'},
              ],
            ),
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'B',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'B',
              components: const [
                {'id': 'txt_b', 'component': 'Text', 'text': 'Surface B'},
              ],
            ),
          ]),
        );

        bloc
          ..add(
            const SubmitAction(
              actionName: 'act_b',
              sourceComponentId: 'txt_b',
              surfaceId: 'B',
            ),
          )
          ..add(const CompleteAction(surfaceId: 'B'));

        expect(bloc.activeSurfaceIdValue, equals('B'));

        // Dispatch DeleteSurfaceMessage for active surface B via ProcessMessage
        bloc.add(
          ProcessMessage(
            DeleteSurfaceMessage(version: 'v0.9', surfaceId: 'B'),
          ),
        );

        expect(bloc.availableSurfaceIds, equals(['A']));
        expect(bloc.activeSurfaceIdValue, equals('A'));
        expect((bloc.value as SurfaceReady).surfaceId, equals('A'));

        // Verify B's history was pruned
        final responses = <A2uiActionResponse>[];
        final sub = bloc.actionResponses.listen(responses.add);
        await Future<void>.microtask(() {});
        await sub.cancel();
        expect(responses, isEmpty);

        // Also test DeleteSurfaceMessage via ProcessJsonMessage for A
        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'deleteSurface': {
              'surfaceId': 'A',
            },
          }),
        );
        expect(bloc.availableSurfaceIds, isEmpty);
        expect(bloc.activeSurfaceIdValue, isNull);
        expect(bloc.value, isA<SurfaceInitial>());
      });

      test(
          '(Issue #292) A2uiSurfaceBloc(maxSurfaces: k) enforces bounded LRU '
          'surface eviction and spares recently accessed surfaces', () {
        expect(
          () => A2uiSurfaceBloc(maxSurfaces: 0),
          throwsA(isA<AssertionError>()),
        );
        expect(
          () => A2uiSurfaceBloc(maxSurfaces: -1),
          throwsA(isA<AssertionError>()),
        );

        final bloc = A2uiSurfaceBloc(maxSurfaces: 2);
        addTearDown(bloc.close);

        // Create A and B (capacity 2 reached: [A, B])
        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'A',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'A',
              components: const [
                {'id': 'txt_a', 'component': 'Text', 'text': 'Surface A'},
              ],
            ),
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'B',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'B',
              components: const [
                {'id': 'txt_b', 'component': 'Text', 'text': 'Surface B'},
              ],
            ),
          ]),
        );
        expect(bloc.availableSurfaceIds, containsAll(['A', 'B']));

        // Touch A via SelectSurface so LRU order becomes [B, A] (B is oldest)
        bloc.add(const SelectSurface(surfaceId: 'A'));

        // Create C -> should evict oldest non-active surface B!
        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'C',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'C',
              components: const [
                {'id': 'txt_c', 'component': 'Text', 'text': 'Surface C'},
              ],
            ),
          ]),
        );

        expect(bloc.availableSurfaceIds, containsAll(['A', 'C']));
        expect(bloc.availableSurfaceIds, isNot(contains('B')));
        expect(bloc.getSurfaceReady('B'), isNull);
        expect(bloc.activeSurfaceIdValue, equals('C'));

        // Touch A via UpdateFormField so LRU order becomes [C, A]
        bloc.add(
          const UpdateFormField(
            surfaceId: 'A',
            path: '/touched',
            value: true,
          ),
        );

        // Create D -> C becomes inactive when D is created, and since A was
        // touched more recently than C, C is evicted!
        bloc.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'D',
              catalogId: minimalCatalogId,
            ),
          ),
        );
        expect(bloc.availableSurfaceIds, containsAll(['A', 'D']));
        expect(bloc.availableSurfaceIds, isNot(contains('C')));

        // Also test maxSurfaces: 1
        final blocSingle = A2uiSurfaceBloc(maxSurfaces: 1);
        addTearDown(blocSingle.close);
        blocSingle
          ..add(
            ProcessMessage(
              CreateSurfaceMessage(
                version: 'v0.9',
                surfaceId: 'S1',
                catalogId: minimalCatalogId,
              ),
            ),
          )
          ..add(
            ProcessMessage(
              CreateSurfaceMessage(
                version: 'v0.9',
                surfaceId: 'S2',
                catalogId: minimalCatalogId,
              ),
            ),
          );
        expect(blocSingle.availableSurfaceIds, equals(['S2']));
        expect(blocSingle.activeSurfaceIdValue, equals('S2'));

        // Also test maxSurfaces eviction fallback when surface was created
        // directly on processor.groupModel outside _surfaceAccessOrder
        final blocFallback = A2uiSurfaceBloc(maxSurfaces: 1);
        addTearDown(blocFallback.close);
        blocFallback.processor.processMessages([
          CreateSurfaceMessage(
            version: 'v0.9',
            surfaceId: 'S_untracked',
            catalogId: minimalCatalogId,
          ),
        ]);
        blocFallback.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'S_tracked',
              catalogId: minimalCatalogId,
            ),
          ),
        );
        expect(blocFallback.availableSurfaceIds, equals(['S_tracked']));
      });

      test(
          '(Issue #292) covers A2uiActionResponse equality/getFormValue, '
          'SurfaceState deep equality, and processor normalization branches',
          () async {
        final ts = DateTime.utc(2026);
        final r1 = A2uiActionResponse(
          actionName: 'act',
          surfaceId: 's1',
          sourceComponentId: 'c1',
          formData: const {
            'name': 'Alice',
            'nested': {'k': 1},
          },
          context: const {'ctx': 'v1'},
          timestamp: ts,
        );
        final r2 = A2uiActionResponse(
          actionName: 'act',
          surfaceId: 's1',
          sourceComponentId: 'c1',
          formData: const {
            'name': 'Alice',
            'nested': {'k': 1},
          },
          context: const {'ctx': 'v1'},
          timestamp: ts,
        );
        final rDiffLen = A2uiActionResponse(
          actionName: 'act',
          surfaceId: 's1',
          sourceComponentId: 'c1',
          formData: const {'name': 'Alice'},
          timestamp: ts,
        );
        final rDiffKey = A2uiActionResponse(
          actionName: 'act',
          surfaceId: 's1',
          sourceComponentId: 'c1',
          formData: const {
            'name': 'Alice',
            'other': {'k': 1},
          },
          timestamp: ts,
        );
        final rDiffNested = A2uiActionResponse(
          actionName: 'act',
          surfaceId: 's1',
          sourceComponentId: 'c1',
          formData: const {
            'name': 'Alice',
            'nested': {'k': 2},
          },
          timestamp: ts,
        );
        final rDiffVal = A2uiActionResponse(
          actionName: 'act',
          surfaceId: 's1',
          sourceComponentId: 'c1',
          formData: const {
            'name': 'Bob',
            'nested': {'k': 1},
          },
          timestamp: ts,
        );

        expect(r1, equals(r2));
        expect(r1, isNot(equals(rDiffLen)));
        expect(r1, isNot(equals(rDiffKey)));
        expect(r1, isNot(equals(rDiffNested)));
        expect(r1, isNot(equals(rDiffVal)));
        expect(r1.getFormValue<String>('/name'), equals('Alice'));
        expect(r1.getFormValue<int>('/name'), isNull);

        // SurfaceError equality and SurfaceSubmitting nested map/list equality
        const err1 = SurfaceError(error: 'boom', surfaceId: 's1');
        const err2 = SurfaceError(error: 'boom', surfaceId: 's1');
        const err3 = SurfaceError(error: 'boom', surfaceId: 's2');
        expect(err1, equals(err2));
        expect(err1, isNot(equals(err3)));

        const sub1 = SurfaceSubmitting(
          surfaceId: 's1',
          actionName: 'go',
          sourceComponentId: 'c1',
          payload: {
            'map': {'a': 1},
            'list': [1, 2],
          },
        );
        const sub2 = SurfaceSubmitting(
          surfaceId: 's1',
          actionName: 'go',
          sourceComponentId: 'c1',
          payload: {
            'map': {'a': 1},
            'list': [1, 2],
          },
        );
        const subDiffMap = SurfaceSubmitting(
          surfaceId: 's1',
          actionName: 'go',
          sourceComponentId: 'c1',
          payload: {
            'map': {'a': 2},
            'list': [1, 2],
          },
        );
        const subDiffList = SurfaceSubmitting(
          surfaceId: 's1',
          actionName: 'go',
          sourceComponentId: 'c1',
          payload: {
            'map': {'a': 1},
            'list': [1, 3],
          },
        );
        expect(sub1, equals(sub2));
        expect(sub1, isNot(equals(subDiffMap)));
        expect(sub1, isNot(equals(subDiffList)));

        // Normalization & validation branches on A2uiSurfaceBloc
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        // Untyped Map in components list & un-wrapped action map
        bloc
          ..add(
            const ProcessJsonMessage({
              'version': 'v0.9',
              'createSurface': {
                'surfaceId': 's_norm',
                'catalogId': minimalCatalogId,
              },
            }),
          )
          ..add(
            const ProcessJsonMessage({
              'version': 'v0.9',
              'updateComponents': {
                'surfaceId': 's_norm',
                'components': <Object>[
                  <dynamic, dynamic>{
                    'id': 'btn_unwrapped',
                    'component': 'Button',
                    'action': <String, dynamic>{'name': 'do_it'},
                  },
                ],
              },
            }),
          );

        // Add component with 'name' property and literal key in dataModel
        final surface = bloc.processor.model.getSurface('s_norm')!;
        surface.componentsModel.addComponent(
          ComponentModel('tf_named', 'TextField', const {
            'name': 'namedField',
            'required': true,
          }),
        );
        surface.dataModel.set(
          '/',
          <dynamic, dynamic>{
            'namedField': 'has_value',
          },
        );
        final snap = bloc.getSurfaceReady('s_norm')!;
        expect(snap.isValid, isTrue);

        // DeleteSurfaceMessage when all surfaces are removed while a stream is active
        final streamCtrl = StreamController<dynamic>();
        addTearDown(streamCtrl.close);
        bloc.add(IngestStream(streamCtrl.stream));
        await Future<void>.delayed(Duration.zero);

        // Emit snapshot when no surfaces exist but stream subscription is active
        streamCtrl
            .add(DeleteSurfaceMessage(version: 'v0.9', surfaceId: 's_norm'));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.value, isA<SurfaceStreaming>());
      });
    });

    group('(Issue #321: R7) Bounded Validation Regex Cache', () {
      setUp(A2uiSurfaceBloc.clearRegexCache);
      tearDown(A2uiSurfaceBloc.clearRegexCache);

      test(
          '(Issue #321: R7) caches compiled RegExp instances, caches malformed '
          'patterns as null without throwing, and evicts beyond 100 entries',
          () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        expect(A2uiSurfaceBloc.debugRegexCacheSize, equals(0));

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex',
              components: const [
                {
                  'id': 'tf_valid',
                  'component': 'TextField',
                  'label': 'Code',
                  'value': {'path': '/code'},
                  'pattern': r'^[A-Z]{3}-\d{2}$',
                },
                {
                  'id': 'tf_malformed',
                  'component': 'TextField',
                  'label': 'Broken',
                  'value': {'path': '/broken'},
                  'validationRegexp': '[unclosed',
                },
              ],
            ),
          ]),
        );

        // Update both fields to non-empty strings so regex validation runs
        bloc
          ..add(
            const UpdateFormField(
              surfaceId: 'surf_regex',
              path: '/code',
              value: 'bad',
            ),
          )
          ..add(
            const UpdateFormField(
              surfaceId: 'surf_regex',
              path: '/broken',
              value: 'anything',
            ),
          );

        expect(A2uiSurfaceBloc.debugRegexCacheSize, equals(2));
        var ready = bloc.value as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          equals([
            'Field "Code" does not match the required pattern.',
            'Field "Broken" has an invalid or unsafe pattern.',
          ]),
        );

        // Subsequent validation reuses cached entries (size remains 2) and validates accurately
        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_regex',
            path: '/code',
            value: 'ABC-42',
          ),
        );
        expect(A2uiSurfaceBloc.debugRegexCacheSize, equals(2));
        ready = bloc.value as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          equals(['Field "Broken" has an invalid or unsafe pattern.']),
        );

        // Populate 105 distinct patterns and verify capacity is bounded at 100
        final manyComponents = <Map<String, dynamic>>[
          for (var i = 0; i < 105; i++)
            {
              'id': 'tf_$i',
              'component': 'TextField',
              'label': 'Field $i',
              'value': {'path': '/f_$i'},
              'pattern': '^val_$i\$',
            },
        ];
        final surface = bloc.processor.model.getSurface('surf_regex')!;
        for (var i = 0; i < 105; i++) {
          surface.dataModel.set('/f_$i', 'val_$i');
        }
        bloc.add(
          ProcessJsonMessage({
            'version': 'v0.9',
            'updateComponents': {
              'surfaceId': 'surf_regex',
              'components': manyComponents,
            },
          }),
        );

        expect(A2uiSurfaceBloc.debugRegexCacheSize, equals(100));
      });
    });

    group('(Issue #332: R18) maxResponseHistory', () {
      test('(Issue #332: R18) default maxResponseHistory is 100', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        expect(bloc.maxResponseHistory, equals(100));
      });

      test(
          '(Issue #332: R18) maxResponseHistory: 2 bounds _responseHistory '
          'to 2 most recent responses in FIFO order while live listeners '
          'receive all 3', () async {
        final bloc = A2uiSurfaceBloc(maxResponseHistory: 2);
        addTearDown(bloc.close);

        expect(bloc.maxResponseHistory, equals(2));

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_hist',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_hist',
              components: const [
                {'id': 'btn_1', 'component': 'Text', 'text': 'Submit'},
              ],
            ),
          ]),
        );

        final liveResponses = <A2uiActionResponse>[];
        final liveSub = bloc.actionResponses.listen(liveResponses.add);
        addTearDown(liveSub.cancel);
        await Future<void>.microtask(() {});

        for (final name in ['act_1', 'act_2', 'act_3']) {
          bloc
            ..add(
              SubmitAction(
                actionName: name,
                sourceComponentId: 'btn_1',
                surfaceId: 'surf_hist',
              ),
            )
            ..add(const CompleteAction(surfaceId: 'surf_hist'));
          await Future<void>.microtask(() {});
          await Future<void>.microtask(() {});
        }

        expect(
          liveResponses.map((r) => r.actionName).toList(),
          equals(['act_1', 'act_2', 'act_3']),
        );

        final replayedResponses = <A2uiActionResponse>[];
        final lateSub = bloc.actionResponses.listen(replayedResponses.add);
        addTearDown(lateSub.cancel);
        await Future<void>.microtask(() {});
        await Future<void>.microtask(() {});

        expect(
          replayedResponses.map((r) => r.actionName).toList(),
          equals(['act_2', 'act_3']),
        );
      });

      test(
          '(Issue #332: R18) maxResponseHistory: 0 disables replay buffering '
          'for late subscribers while delivering live broadcast events',
          () async {
        final bloc = A2uiSurfaceBloc(maxResponseHistory: 0);
        addTearDown(bloc.close);

        expect(bloc.maxResponseHistory, equals(0));

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_zero',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_zero',
              components: const [
                {'id': 'btn_1', 'component': 'Text', 'text': 'Submit'},
              ],
            ),
          ]),
        );

        final liveResponses = <A2uiActionResponse>[];
        final liveSub = bloc.actionResponses.listen(liveResponses.add);
        addTearDown(liveSub.cancel);
        await Future<void>.microtask(() {});

        bloc
          ..add(
            const SubmitAction(
              actionName: 'live_act',
              sourceComponentId: 'btn_1',
              surfaceId: 'surf_zero',
            ),
          )
          ..add(const CompleteAction(surfaceId: 'surf_zero'));
        await Future<void>.microtask(() {});
        await Future<void>.microtask(() {});

        expect(
          liveResponses.map((r) => r.actionName).toList(),
          equals(['live_act']),
        );

        final replayedResponses = <A2uiActionResponse>[];
        final lateSub = bloc.actionResponses.listen(replayedResponses.add);
        addTearDown(lateSub.cancel);
        await Future<void>.microtask(() {});

        expect(replayedResponses, isEmpty);
      });

      test('(Issue #332: R18) maxResponseHistory: -1 throws AssertionError',
          () {
        expect(
          () => A2uiSurfaceBloc(maxResponseHistory: -1),
          throwsA(isA<AssertionError>()),
        );
      });
    });

    group('(Issue #340) _safeCancel Exception Isolation vs Error Fail-Fast',
        () {
      test(
          '(Issue #340) _safeCancel isolates Exception thrown by '
          'StreamSubscription.cancel() to onError while propagating StateError',
          () async {
        final capturedErrors = <Object>[];
        final bloc1 = _TrackingMultiSurfaceBloc(
          onErrorCallback: capturedErrors.add,
        );

        final exceptionCancelStream = _CustomCancelStream<dynamic>(
          onCancel: () => throw Exception('cancel socket exception'),
        );
        bloc1.add(IngestStream(exceptionCancelStream));
        await Future<void>.microtask(() {});

        await bloc1.close();
        expect(
          capturedErrors.any(
            (e) => e.toString().contains('cancel socket exception'),
          ),
          isTrue,
        );

        final bloc2 = _TrackingMultiSurfaceBloc();
        final fatalCancelStream = _CustomCancelStream<dynamic>(
          onCancel: () => throw StateError('fatal cancel state error'),
        );
        bloc2.add(IngestStream(fatalCancelStream));
        await Future<void>.microtask(() {});

        await expectLater(bloc2.close(), throwsStateError);
      });
    });

    group('(Issue #368) a2ui_core 0.3.0 Upgrade & Dual-Version Support', () {
      test(
          '(Issue #368) re-exports BasicCatalog, ResolvedBinding, '
          'WritableBinding, ValidationResult, RpcHandler, NodeResolver, '
          'ComponentNode, CommonSchemas, CommonSchemasV1, '
          'AgentToRendererMessage, RendererToAgentMessage, '
          'A2uiRendererAction, A2uiRendererError, and backward-compatible '
          'typedefs A2uiMessage, A2uiClientAction, A2uiClientError, and '
          'MinimalCatalog', () {
        expect(BasicCatalog.v0_9, isNotNull);
        expect(BasicCatalog.v1_0, isNotNull);
        expect(CommonSchemas.dynamicString, isNotNull);
        expect(CommonSchemasV1.dynamicString, isNotNull);
        expect(
          const ResolvedBinding<String>('val').value,
          equals('val'),
        );
        expect(
          WritableBinding<String>('w', (_) {}, '/w').path,
          equals('/w'),
        );
        expect(ValidationResult, isNotNull);
        expect(RpcHandler, isNotNull);
        expect(NodeResolver, isNotNull);
        expect(ComponentNode, isNotNull);
        expect(RendererToAgentMessage, isNotNull);
        expect(AgentToRendererMessage, equals(A2uiMessage));
        expect(A2uiRendererAction, equals(A2uiClientAction));
        expect(A2uiRendererError, equals(A2uiClientError));
        expect(MinimalCatalog, equals(StandardCatalog));

        final action = A2uiClientAction(
          name: 'submit',
          surfaceId: 's1',
          sourceComponentId: 'btn1',
          timestamp: DateTime.utc(2026, 10, 19),
          context: const <String, Object?>{},
        );
        expect(action, isA<A2uiRendererAction>());

        final err = A2uiClientError(
          code: 'ERR',
          surfaceId: 's1',
          message: 'failed',
        );
        expect(err, isA<A2uiRendererError>());
      });

      test(
          '(Issue #368) StandardCatalog provides open ComponentApi classes '
          '(StandardTextApi, StandardRowApi, StandardColumnApi, '
          'StandardButtonApi, StandardTextFieldApi, CardComponentApi, '
          'DividerComponentApi) and CapitalizeFunction alongside BasicCatalog '
          'functions', () {
        final catalog = StandardCatalog();
        expect(catalog.id, contains('minimal_catalog.json'));
        expect(catalog.components['Text'], isA<StandardTextApi>());
        expect(catalog.components['Row'], isA<StandardRowApi>());
        expect(catalog.components['Column'], isA<StandardColumnApi>());
        expect(catalog.components['Button'], isA<StandardButtonApi>());
        expect(catalog.components['TextField'], isA<StandardTextFieldApi>());
        expect(catalog.components['Card'], isA<CardComponentApi>());
        expect(catalog.components['Divider'], isA<DividerComponentApi>());

        final cap = catalog.functions['capitalize'];
        expect(cap, isA<CapitalizeFunction>());
        expect(cap!.returnType, equals(A2uiReturnType.string));
        expect(cap.argumentSchema, isNotNull);

        final dummySurface = SurfaceModel<ComponentApi>(
          'surf_cap',
          defaultCatalog: catalog,
        );
        final ctx = DataContext(
          dummySurface.dataModel,
          (name, args, context, [signal]) => null,
          '/',
        );
        expect(
          cap.execute(<String, Object?>{'value': 'hello'}, ctx),
          equals('Hello'),
        );
        expect(
          cap.execute(<String, Object?>{'value': ''}, ctx),
          equals(''),
        );
        expect(
          cap.execute(<String, Object?>{}, ctx),
          equals(''),
        );
      });

      test(
          '(Issue #368) processes v0.9 CreateSurfaceMessage with BasicCatalog '
          'and v1.0 CreateSurfaceMessage with inline components and dataModel',
          () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        // 1. v0.9 BasicCatalog surface
        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_v09',
              catalogId:
                  'https://a2ui.org/specification/v0_9/catalogs/basic/catalog.json',
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_v09',
              components: const [
                {
                  'id': 'root',
                  'component': 'Text',
                  'text': 'Hello v0.9',
                },
              ],
            ),
          ]),
        );

        expect(bloc.stateValue, isA<SurfaceReady>());
        expect(bloc.activeSurfaceIdValue, equals('surf_v09'));

        // 2. v1.0 CreateSurfaceMessage with inline components (using shorthand
        // children/action) and inline dataModel via ProcessJsonMessage
        bloc.add(
          const ProcessJsonMessage({
            'version': 'v1.0',
            'createSurface': {
              'surfaceId': 'surf_v10_json',
              'catalogId':
                  'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
              'components': [
                {
                  'id': 'root',
                  'component': 'Column',
                  'children': [
                    {'id': 'txt_1'},
                  ],
                },
                {
                  'id': 'txt_1',
                  'component': 'Text',
                  'text': {'@path': '/greeting'},
                },
              ],
              'dataModel': {
                'greeting': 'Hello v1.0 inline JSON',
              },
            },
          }),
        );

        expect(bloc.stateValue, isA<SurfaceReady>());
        final readyV10Json = bloc.stateValue as SurfaceReady;
        expect(readyV10Json.surfaceId, equals('surf_v10_json'));
        expect(
          readyV10Json.surface.componentsModel.get('root'),
          isNotNull,
        );
        expect(
          readyV10Json.formValues['greeting'],
          equals('Hello v1.0 inline JSON'),
        );

        // 3. v1.0 CreateSurfaceMessage typed instance with inline components
        // and shorthand child/action normalization via ProcessMessage
        bloc.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v1.0',
              surfaceId: 'surf_v10_typed',
              catalogId:
                  'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
              components: const [
                {
                  'id': 'root',
                  'component': 'Button',
                  'child': {'id': 'btn_txt'},
                  'action': 'submitV10',
                },
                {
                  'id': 'btn_txt',
                  'component': 'Text',
                  'text': 'Click v1.0',
                },
              ],
              dataModel: const {
                'user': 'Randal',
              },
            ),
          ),
        );

        expect(bloc.stateValue, isA<SurfaceReady>());
        final readyV10Typed = bloc.stateValue as SurfaceReady;
        expect(readyV10Typed.surfaceId, equals('surf_v10_typed'));
        expect(readyV10Typed.formValues['user'], equals('Randal'));
      });

      test(
          '(Issue #368) _validateForm extracts v1.0 @path bindings for '
          'required, minLength, maxLength, and pattern validation', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'surf_v10_form',
              'catalogId': minimalCatalogId,
            },
          }),
        );
        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'updateComponents': {
              'surfaceId': 'surf_v10_form',
              'components': [
                {
                  'id': 'tf_code',
                  'component': 'TextField',
                  'label': 'Access Code',
                  'required': true,
                  'minLength': 3,
                  'maxLength': 5,
                  'pattern': r'^[A-Z]+$',
                  'value': {'@path': '/accessCode'},
                },
              ],
            },
          }),
        );

        var ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors.single,
          contains('"Access Code" is required'),
        );

        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_v10_form',
            path: '/accessCode',
            value: 'AB',
          ),
        );
        ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);

        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_v10_form',
            path: '/accessCode',
            value: 'ABCDE',
          ),
        );
        ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isTrue);
        expect(ready.validationErrors, isEmpty);
      });

      test(
          '(Issue #368) A2uiSurfaceBloc.close() disposes MessageProcessor '
          'and SurfaceGroupModel', () async {
        final bloc = A2uiSurfaceBloc();
        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'surf_dispose',
              'catalogId': minimalCatalogId,
            },
          }),
        );
        expect(
          bloc.processor.model.getSurface('surf_dispose'),
          isNotNull,
        );

        await bloc.close();
        expect(bloc.isClosed, isTrue);
      });
    });

    group('(Issue #434) a2ui_core 0.7.0 Upgrade & A2UI 1.0 Conformance', () {
      test(
          '(Issue #434) parses both strict 1.0 and legacy v1.0 createSurface '
          'wire versions', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        expect(A2uiProtocolVersion.v1_0.jsonValue, equals('1.0'));

        bloc.add(
          const ProcessJsonMessage({
            'version': '1.0',
            'createSurface': {
              'surfaceId': 'surf_strict_1_0',
              'catalogId':
                  'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
              'components': [
                {
                  'id': 'root',
                  'component': 'Text',
                  'text': 'Strict 1.0',
                },
              ],
            },
          }),
        );

        expect(bloc.stateValue, isA<SurfaceReady>());
        expect(
          bloc.processor.model.getSurface('surf_strict_1_0')!.protocolVersion,
          equals('1.0'),
        );

        bloc.add(
          const ProcessJsonMessage({
            'version': 'v1.0',
            'createSurface': {
              'surfaceId': 'surf_legacy_v1_0',
              'catalogId':
                  'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
              'components': [
                {
                  'id': 'root',
                  'component': 'Text',
                  'text': 'Legacy v1.0',
                },
              ],
            },
          }),
        );

        expect(bloc.stateValue, isA<SurfaceReady>());
        expect(
          bloc.processor.model.getSurface('surf_legacy_v1_0')!.protocolVersion,
          equals('1.0'),
        );

        bloc.add(
          ProcessMessage(
            UpdateDataModelMessage(
              version: 'v1.0',
              surfaceId: 'surf_legacy_v1_0',
              path: '/greeting',
              value: 'updated',
            ),
          ),
        );
        expect(
          (bloc.stateValue as SurfaceReady).formValues['greeting'],
          equals('updated'),
        );

        bloc.add(
          ProcessMessage(
            DeleteSurfaceMessage(
              version: 'v1.0',
              surfaceId: 'surf_legacy_v1_0',
            ),
          ),
        );
        expect(
          bloc.processor.model.getSurface('surf_legacy_v1_0'),
          isNull,
        );
      });

      test(
          '(Issue #434) ComponentModel.metadata is populated on 1.0 surfaces '
          'and null on v0.9 surfaces', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          const ProcessJsonMessage({
            'version': '1.0',
            'createSurface': {
              'surfaceId': 'surf_meta_1_0',
              'catalogId':
                  'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
              'components': [
                {
                  'id': 'root',
                  'component': 'Text',
                  'text': 'With Metadata',
                  'metadata': {
                    'extensions': {'customTag': 'alpha'},
                  },
                },
              ],
            },
          }),
        );

        final compV10 = bloc.processor.model
            .getSurface('surf_meta_1_0')!
            .componentsModel
            .get('root')!;
        expect(
          compV10.metadata,
          equals({
            'extensions': {'customTag': 'alpha'},
          }),
        );

        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'surf_meta_0_9',
              'catalogId': minimalCatalogId,
            },
          }),
        );
        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'updateComponents': {
              'surfaceId': 'surf_meta_0_9',
              'components': [
                {
                  'id': 'root',
                  'component': 'Text',
                  'text': 'No Envelope Metadata',
                  'metadata': {'note': 'ordinary prop in v0.9'},
                },
              ],
            },
          }),
        );

        final compV09 = bloc.processor.model
            .getSurface('surf_meta_0_9')!
            .componentsModel
            .get('root')!;
        expect(compV09.metadata, isNull);
      });

      test(
          '(Issue #434) SubmitAction resolves dynamic path/@path/@call '
          'context, enforces sync frame-0 validation, and runs local '
          'functionCall without SurfaceSubmitting', () async {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          const ProcessJsonMessage({
            'version': '1.0',
            'createSurface': {
              'surfaceId': 'surf_action_1_0',
              'catalogId':
                  'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
              'components': [
                {
                  'id': 'root',
                  'component': 'Column',
                  'children': ['tf_user', 'btn_submit', 'btn_fn'],
                },
                {
                  'id': 'tf_user',
                  'component': 'TextField',
                  'label': 'User',
                  'required': true,
                  'value': {'@path': '/user'},
                },
                {
                  'id': 'btn_submit',
                  'component': 'Button',
                  'child': 'txt_submit',
                  'action': {
                    'event': {'name': 'saveUser'},
                  },
                },
                {
                  'id': 'txt_submit',
                  'component': 'Text',
                  'text': 'Save',
                },
                {
                  'id': 'btn_fn',
                  'component': 'Button',
                  'child': 'txt_fn',
                  'action': {
                    'functionCall': {
                      '@call': 'formatString',
                      'args': {'value': r'Hello ${/user}'},
                    },
                  },
                },
                {
                  'id': 'txt_fn',
                  'component': 'Text',
                  'text': 'Run Fn',
                },
              ],
            },
          }),
        );

        // Synchronous frame-0 validation rejection when required field missing
        bloc.add(
          const SubmitAction(
            actionName: 'saveUser',
            sourceComponentId: 'btn_submit',
            surfaceId: 'surf_action_1_0',
            context: {
              'user': {'@path': '/user'},
            },
          ),
        );
        expect(bloc.stateValue, isA<SurfaceReady>());
        expect((bloc.stateValue as SurfaceReady).isValid, isFalse);

        // Populate required field
        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_action_1_0',
            path: '/user',
            value: 'ada',
          ),
        );

        // Local functionCall executes without transitioning to SurfaceSubmitting
        bloc.add(
          const SubmitAction(
            actionName: 'runLocal',
            sourceComponentId: 'btn_fn',
            surfaceId: 'surf_action_1_0',
          ),
        );
        expect(bloc.stateValue, isA<SurfaceReady>());

        // Dynamic @path in SubmitAction.context resolves synchronously in frame 0
        final responses = <A2uiActionResponse>[];
        final sub = bloc.actionResponses.listen(responses.add);
        addTearDown(sub.cancel);

        bloc.add(
          const SubmitAction(
            actionName: 'saveUser',
            sourceComponentId: 'btn_submit',
            surfaceId: 'surf_action_1_0',
            context: {
              'user': {'@path': '/user'},
            },
          ),
        );

        expect(bloc.stateValue, isA<SurfaceSubmitting>());
        await Future<void>.microtask(() {});
        await Future<void>.microtask(() {});
        expect(responses, hasLength(1));
        expect(responses.single.context['user'], equals('ada'));

        // Dynamic @call in SubmitAction.context resolves asynchronously
        bloc.add(
          const CompleteAction(surfaceId: 'surf_action_1_0'),
        );
        bloc.add(
          const SubmitAction(
            actionName: 'saveUserWithCall',
            sourceComponentId: 'btn_submit',
            surfaceId: 'surf_action_1_0',
            context: {
              'user': {'@path': '/user'},
              'greeting': {
                '@call': 'formatString',
                'args': {'value': r'Hi ${/user}'},
              },
            },
          ),
        );

        await Future<void>.microtask(() {});
        await Future<void>.microtask(() {});
        await Future<void>.microtask(() {});
        expect(bloc.stateValue, isA<SurfaceSubmitting>());
        expect(responses, hasLength(2));
        expect(responses.last.context['user'], equals('ada'));
        expect(responses.last.context['greeting'], equals('Hi ada'));
      });

      test(
          '(Issue #434) forwards validationConfig, reportErrorsOnly, '
          'unifiedOutbound, and maxAgentCallCacheEntries to MessageProcessor',
          () async {
        const config = ValidationConfig.strict;
        final bloc = A2uiSurfaceBloc(
          validationConfig: config,
          reportErrorsOnly: true,
          unifiedOutbound: true,
          maxAgentCallCacheEntries: 64,
        );
        addTearDown(bloc.close);

        expect(bloc.processor.validationConfig, same(config));
        expect(bloc.processor.reportErrorsOnly, isTrue);
        expect(bloc.processor.unifiedOutbound, isTrue);
        expect(bloc.processor.maxAgentCallCacheEntries, equals(64));

        // unifiedOutbound forwards surface model actions to outboundMessages
        bloc.add(
          const ProcessJsonMessage({
            'version': '1.0',
            'createSurface': {
              'surfaceId': 'surf_unified',
              'catalogId':
                  'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
              'components': [
                {
                  'id': 'root',
                  'component': 'Text',
                  'text': 'Unified',
                },
              ],
            },
          }),
        );
        await bloc.processor.model.getSurface('surf_unified')!.dispatchAction(
          const {
            'event': {'name': 'ping'},
          },
          'root',
        );
        expect(
          bloc.outboundMessageHistory.whereType<ActionMessage>(),
          hasLength(1),
        );
      });

      test('(Issue #434) re-exports a2ui_core 0.7.0 public symbols', () {
        expect(coerceDynamicBoolean('true'), isTrue);
        expect(coerceDynamicBoolean('false'), isFalse);
        expect(coerceDynamicBoolean(1), isTrue);
        expect(coerceDynamicBoolean(0), isFalse);

        const options = ActionDispatchOptions();
        expect(options.metadata, isNull);

        const detail = A2uiErrorDetail(
          path: '/test',
          code: 'invalid',
          message: 'bad',
        );
        expect(detail.code, equals('invalid'));

        expect(ValidationConfig.strict.allowMissingRoot, isFalse);
        expect(MessageErrorMapper.map, isNotNull);
      });
    });

    group('(Issue #413) Untrusted JSON Type Mismatch Defenses', () {
      test(
          'ProcessJsonMessage with non-string version emits SurfaceError and '
          'forwards to onError without uncaught error', () {
        final errors = <Object>[];
        final bloc = _TrackingMultiSurfaceBloc(onErrorCallback: errors.add);
        addTearDown(bloc.close);

        bloc.add(const ProcessJsonMessage({'version': 123}));

        expect(bloc.stateValue, isA<SurfaceError>());
        expect(errors, hasLength(1));
      });

      test(
          'ProcessJsonMessage with non-map createSurface emits SurfaceError '
          'without uncaught error', () {
        final errors = <Object>[];
        final bloc = _TrackingMultiSurfaceBloc(onErrorCallback: errors.add);
        addTearDown(bloc.close);

        bloc.add(
          const ProcessJsonMessage({
            'version': '1.0',
            'createSurface': 'not-a-map',
          }),
        );

        expect(bloc.stateValue, isA<SurfaceError>());
        expect(errors, hasLength(1));
      });

      test(
          'ProcessJsonMessage with non-map component in updateComponents emits '
          'SurfaceError without uncaught error', () {
        final errors = <Object>[];
        final bloc = _TrackingMultiSurfaceBloc(onErrorCallback: errors.add);
        addTearDown(bloc.close);

        bloc.add(
          const ProcessJsonMessage({
            'version': '1.0',
            'updateComponents': {
              'surfaceId': 's1',
              'components': [123],
            },
          }),
        );

        expect(bloc.stateValue, isA<SurfaceError>());
        expect(errors, hasLength(1));
      });

      test(
          'IngestStream with malformed JSON array or non-string version emits '
          'SurfaceError without crashing stream or zone', () async {
        final errors = <Object>[];
        final bloc = _TrackingMultiSurfaceBloc(onErrorCallback: errors.add);
        addTearDown(bloc.close);

        final arrayController = StreamController<Object>();
        bloc.add(IngestStream(arrayController.stream));
        arrayController.add('[1, 2, 3]');
        await arrayController.close();
        await Future<void>.microtask(() {});

        expect(bloc.stateValue, isA<SurfaceError>());
        expect(errors, hasLength(1));

        final mapController = StreamController<Object>();
        bloc.add(IngestStream(mapController.stream));
        mapController.add({'version': 123});
        await mapController.close();
        await Future<void>.microtask(() {});

        expect(bloc.stateValue, isA<SurfaceError>());
        expect(errors, hasLength(2));
      });

      test(
          '_validateForm handles string-typed minLength and maxLength cleanly '
          'without throwing TypeError', () {
        final errors = <Object>[];
        final bloc = _TrackingMultiSurfaceBloc(onErrorCallback: errors.add);
        addTearDown(bloc.close);

        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'surf_str_bounds',
              'catalogId': minimalCatalogId,
            },
          }),
        );
        // Inject component properties directly to simulate a permissive
        // custom catalog where string-typed numeric bounds reach _validateForm.
        bloc.processor.model
            .getSurface('surf_str_bounds')!
            .componentsModel
            .addComponent(
              ComponentModel(
                'tf_name',
                'TextField',
                const {
                  'label': 'Name',
                  'minLength': '3',
                  'maxLength': '10',
                  'value': {'@path': '/name'},
                },
              ),
            );

        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_str_bounds',
            path: '/name',
            value: 'Al',
          ),
        );
        var ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(ready.validationErrors.single, contains('at least 3'));

        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_str_bounds',
            path: '/name',
            value: '12345678901',
          ),
        );
        ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(ready.validationErrors.single, contains('at most 10'));

        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_str_bounds',
            path: '/name',
            value: 'Alice',
          ),
        );
        ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isTrue);
        expect(ready.validationErrors, isEmpty);
        expect(errors, isEmpty);
      });
    });

    group('(Issue #414) ReDoS validation defense and bounds', () {
      setUp(A2uiSurfaceBloc.clearRegexCache);
      tearDown(A2uiSurfaceBloc.clearRegexCache);

      test(
          '(Issue #414) rejects oversized pattern (> 256 chars) safely without '
          'compiling or caching', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        final oversizedPattern = '^${'a' * 260}\$';
        expect(
          oversizedPattern.length,
          greaterThan(A2uiSurfaceBloc.maxValidationPatternLength),
        );

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_oversized_pat',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_oversized_pat',
              components: [
                {
                  'id': 'tf_long_pat',
                  'component': 'TextField',
                  'label': 'LongPattern',
                  'value': {'path': '/long_pat'},
                  'pattern': oversizedPattern,
                },
              ],
            ),
          ]),
        );

        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_oversized_pat',
            path: '/long_pat',
            value: 'mismatch',
          ),
        );

        final ready = bloc.value as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          equals(['Field "LongPattern" has an invalid or unsafe pattern.']),
        );
        expect(A2uiSurfaceBloc.debugRegexCacheSize, equals(0));
      });

      test(
          '(Issue #414) fails oversized fieldValue (> 2048 chars) with length '
          'error without invoking RegExp.hasMatch', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_oversized_val',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_oversized_val',
              components: const [
                {
                  'id': 'tf_bio',
                  'component': 'TextField',
                  'label': 'Bio',
                  'value': {'path': '/bio'},
                  'pattern': r'^[a-z]+$',
                },
              ],
            ),
          ]),
        );

        final oversizedValue =
            'a' * (A2uiSurfaceBloc.maxValidationInputLength + 1);
        bloc.add(
          UpdateFormField(
            surfaceId: 'surf_oversized_val',
            path: '/bio',
            value: oversizedValue,
          ),
        );

        final ready = bloc.value as SurfaceReady;
        expect(ready.isValid, isFalse);
        const expectedError = 'Field "Bio" must be at most '
            '${A2uiSurfaceBloc.maxValidationInputLength} characters.';
        expect(ready.validationErrors, equals([expectedError]));
      });

      test(
          '(Issue #414) rejects known ReDoS patterns immediately without '
          'hanging and caches them as null', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        const redosPatterns = <String>[
          r'(a+)+$',
          r'(a|aa)+$',
          r'([a-zA-Z]+)*$',
          r'(\d+)+$',
        ];
        final adversarialInput = '${'a' * 30}!';

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_redos',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_redos',
              components: [
                for (var i = 0; i < redosPatterns.length; i++)
                  {
                    'id': 'tf_redos_$i',
                    'component': 'TextField',
                    'label': 'ReDoS $i',
                    'value': {'path': '/r_$i'},
                    'pattern': redosPatterns[i],
                  },
              ],
            ),
          ]),
        );

        final stopwatch = Stopwatch()..start();
        for (var i = 0; i < redosPatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_redos',
              path: '/r_$i',
              value: adversarialInput,
            ),
          );
        }
        stopwatch.stop();

        expect(stopwatch.elapsedMilliseconds, lessThan(200));
        expect(
          A2uiSurfaceBloc.debugRegexCacheSize,
          equals(redosPatterns.length),
        );

        final ready = bloc.value as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(ready.validationErrors, hasLength(redosPatterns.length));
        expect(
          ready.validationErrors.every(
            (e) => e.endsWith('has an invalid or unsafe pattern.'),
          ),
          isTrue,
        );
      });

      test(
          '(Issue #414) does not falsely reject escaped quantifiers or valid '
          'patterns', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_safe_patterns',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_safe_patterns',
              components: const [
                {
                  'id': 'tf_escaped',
                  'component': 'TextField',
                  'label': 'Escaped',
                  'value': {'path': '/escaped'},
                  'pattern': r'^\(\+\)\+$',
                },
                {
                  'id': 'tf_escaped_plus',
                  'component': 'TextField',
                  'label': 'EscapedPlus',
                  'value': {'path': '/escaped_plus'},
                  'pattern': r'^a\+b$',
                },
                {
                  'id': 'tf_email',
                  'component': 'TextField',
                  'label': 'Email',
                  'value': {'path': '/email'},
                  'pattern': r'^[\w.+-]+@[\w-]+\.[\w.-]+$',
                },
                {
                  'id': 'tf_alnum',
                  'component': 'TextField',
                  'label': 'Alnum',
                  'value': {'path': '/alnum'},
                  'pattern': r'^[a-zA-Z0-9]+$',
                },
              ],
            ),
          ]),
        );

        bloc
          ..add(
            const UpdateFormField(
              surfaceId: 'surf_safe_patterns',
              path: '/escaped',
              value: 'wrong',
            ),
          )
          ..add(
            const UpdateFormField(
              surfaceId: 'surf_safe_patterns',
              path: '/escaped_plus',
              value: 'wrong',
            ),
          )
          ..add(
            const UpdateFormField(
              surfaceId: 'surf_safe_patterns',
              path: '/email',
              value: 'not-an-email',
            ),
          )
          ..add(
            const UpdateFormField(
              surfaceId: 'surf_safe_patterns',
              path: '/alnum',
              value: 'invalid!',
            ),
          );

        var ready = bloc.value as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(ready.validationErrors, hasLength(4));

        bloc
          ..add(
            const UpdateFormField(
              surfaceId: 'surf_safe_patterns',
              path: '/escaped',
              value: '(+)+',
            ),
          )
          ..add(
            const UpdateFormField(
              surfaceId: 'surf_safe_patterns',
              path: '/escaped_plus',
              value: 'a+b',
            ),
          )
          ..add(
            const UpdateFormField(
              surfaceId: 'surf_safe_patterns',
              path: '/email',
              value: 'user@example.com',
            ),
          )
          ..add(
            const UpdateFormField(
              surfaceId: 'surf_safe_patterns',
              path: '/alnum',
              value: 'abc123',
            ),
          );

        ready = bloc.value as SurfaceReady;
        expect(ready.isValid, isTrue);
        expect(ready.validationErrors, isEmpty);
      });

      test(
          '(Issue #414) optional patternValidator overrides pattern safety '
          'policy without poisoning shared cache', () {
        final strictBloc = A2uiSurfaceBloc(
          patternValidator: (pattern) => !pattern.contains('forbidden'),
        );
        addTearDown(strictBloc.close);

        strictBloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_custom_val',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_custom_val',
              components: const [
                {
                  'id': 'tf_custom',
                  'component': 'TextField',
                  'label': 'Custom',
                  'value': {'path': '/custom'},
                  'pattern': r'^forbidden$',
                },
              ],
            ),
          ]),
        );

        strictBloc.add(
          const UpdateFormField(
            surfaceId: 'surf_custom_val',
            path: '/custom',
            value: 'other',
          ),
        );

        final ready = strictBloc.value as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          equals(['Field "Custom" has an invalid or unsafe pattern.']),
        );
        expect(A2uiSurfaceBloc.debugRegexCacheSize, equals(0));

        // Default bloc still enforces r'^forbidden$'
        final defaultBloc = A2uiSurfaceBloc();
        addTearDown(defaultBloc.close);
        defaultBloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_default_val',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_default_val',
              components: const [
                {
                  'id': 'tf_default',
                  'component': 'TextField',
                  'label': 'Default',
                  'value': {'path': '/default'},
                  'pattern': r'^forbidden$',
                },
              ],
            ),
          ]),
        );
        defaultBloc.add(
          const UpdateFormField(
            surfaceId: 'surf_default_val',
            path: '/default',
            value: 'other',
          ),
        );
        final defaultReady = defaultBloc.value as SurfaceReady;
        expect(defaultReady.isValid, isFalse);
        expect(A2uiSurfaceBloc.debugRegexCacheSize, equals(1));
      });

      test(
          '(Issue #414) evicts older cache entries when total pattern '
          'character budget (16384) is exceeded', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        // 80 patterns of length 250 = 20,000 chars > 16,384, even though 80 < 100
        const patternCount = 80;
        final components = <Map<String, dynamic>>[
          for (var i = 0; i < patternCount; i++)
            {
              'id': 'tf_budget_$i',
              'component': 'TextField',
              'label': 'Budget $i',
              'value': {'path': '/b_$i'},
              'pattern': '^${i.toString().padLeft(3, '0')}_${'x' * 244}\$',
            },
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_budget',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_budget',
              components: components,
            ),
          ]),
        );

        final surface = bloc.processor.model.getSurface('surf_budget')!;
        for (var i = 0; i < patternCount; i++) {
          surface.dataModel.set('/b_$i', 'test');
        }
        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_budget',
            path: '/b_0',
            value: 'trigger',
          ),
        );

        // Each pattern is 250 chars; 16384 ~/ 250 = 65 max entries
        expect(A2uiSurfaceBloc.debugRegexCacheSize, lessThanOrEqualTo(65));
        expect(A2uiSurfaceBloc.debugRegexCacheSize, greaterThan(0));
      });
    });

    group('(Issue #415) A2uiSurfaceBloc default maxSurfaces', () {
      test(
          '(Issue #415) defaults maxSurfaces to defaultMaxSurfaces (20) and '
          'evicts LRU surface on 21st surface', () {
        expect(A2uiSurfaceBloc.defaultMaxSurfaces, equals(20));

        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);
        expect(bloc.maxSurfaces, equals(A2uiSurfaceBloc.defaultMaxSurfaces));

        for (var i = 0; i <= A2uiSurfaceBloc.defaultMaxSurfaces; i++) {
          bloc.add(
            ProcessMessage(
              CreateSurfaceMessage(
                version: 'v0.9',
                surfaceId: 'S$i',
                catalogId: minimalCatalogId,
              ),
            ),
          );
        }

        expect(
          bloc.availableSurfaceIds.length,
          equals(A2uiSurfaceBloc.defaultMaxSurfaces),
        );
        expect(bloc.availableSurfaceIds, isNot(contains('S0')));
        expect(bloc.availableSurfaceIds, contains('S1'));
        expect(
          bloc.availableSurfaceIds,
          contains('S${A2uiSurfaceBloc.defaultMaxSurfaces}'),
        );
      });

      test(
          '(Issue #415) A2uiSurfaceBloc(maxSurfaces: null) opts out of '
          'eviction and retains more than 20 surfaces', () {
        final bloc = A2uiSurfaceBloc(maxSurfaces: null);
        addTearDown(bloc.close);
        expect(bloc.maxSurfaces, isNull);

        for (var i = 0; i < 25; i++) {
          bloc.add(
            ProcessMessage(
              CreateSurfaceMessage(
                version: 'v0.9',
                surfaceId: 'S$i',
                catalogId: minimalCatalogId,
              ),
            ),
          );
        }

        expect(bloc.availableSurfaceIds.length, equals(25));
        expect(bloc.availableSurfaceIds, contains('S0'));
        expect(bloc.availableSurfaceIds, contains('S24'));
      });
    });

    group(
        '(Issue #424) component property flattening and non-finite int guards',
        () {
      test(
          '(Issue #424) nested properties cannot clobber top-level reserved '
          'component keys in _normalizeComponentMap', () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'surf_flatten',
              'catalogId': minimalCatalogId,
            },
          }),
        );
        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'updateComponents': {
              'surfaceId': 'surf_flatten',
              'components': [
                {
                  'id': 'col_root',
                  'component': 'Column',
                  'children': ['txt_safe', 'btn_safe'],
                  'properties': {
                    'id': 'evil_col',
                    'component': 'Row',
                    'type': 'EvilType',
                    'children': ['evil_child'],
                  },
                },
                {
                  'id': 'txt_safe',
                  'component': 'Text',
                  'properties': {
                    'id': 'evil_txt',
                    'component': 'Button',
                    'text': 'Preserved text',
                  },
                },
                {
                  'id': 'btn_safe',
                  'component': 'Button',
                  'child': 'btn_label',
                  'action': {'name': 'real_action'},
                  'properties': {
                    'id': 'evil_btn',
                    'component': 'Text',
                    'child': 'evil_btn_label',
                    'action': {'name': 'evil_action'},
                  },
                },
                {
                  'id': 'btn_label',
                  'component': 'Text',
                  'text': 'Click me',
                },
              ],
            },
          }),
        );

        expect(bloc.stateValue, isA<SurfaceReady>());
        final ready = bloc.stateValue as SurfaceReady;
        final col = ready.surface.componentsModel.get('col_root');
        final txt = ready.surface.componentsModel.get('txt_safe');
        final btn = ready.surface.componentsModel.get('btn_safe');

        expect(col, isNotNull);
        expect(col!.type, equals('Column'));
        expect(col.properties['children'], equals(['txt_safe', 'btn_safe']));

        expect(txt, isNotNull);
        expect(txt!.type, equals('Text'));
        expect(txt.properties['text'], equals('Preserved text'));

        expect(btn, isNotNull);
        expect(btn!.type, equals('Button'));
        expect(btn.properties['child'], equals('btn_label'));
        expect(
          btn.properties['action'],
          equals({
            'event': {'name': 'real_action'},
          }),
        );
      });

      test(
          '(Issue #424) _coerceInt ignores non-finite num values without '
          'throwing UnsupportedError', () {
        final errors = <Object>[];
        final bloc = _TrackingMultiSurfaceBloc(onErrorCallback: errors.add);
        addTearDown(bloc.close);

        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'surf_nan_bounds',
              'catalogId': minimalCatalogId,
            },
          }),
        );
        bloc.processor.model
            .getSurface('surf_nan_bounds')!
            .componentsModel
            .addComponent(
              ComponentModel(
                'tf_nan',
                'TextField',
                const {
                  'label': 'Name',
                  'minLength': double.nan,
                  'maxLength': double.infinity,
                  'value': {'@path': '/name'},
                },
              ),
            );
        bloc.processor.model
            .getSurface('surf_nan_bounds')!
            .componentsModel
            .addComponent(
              ComponentModel(
                'tf_neg_inf',
                'TextField',
                const {
                  'label': 'Bio',
                  'minLength': double.negativeInfinity,
                  'value': {'@path': '/bio'},
                },
              ),
            );

        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_nan_bounds',
            path: '/name',
            value: 'Alice',
          ),
        );

        expect(bloc.stateValue, isA<SurfaceReady>());
        final ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isTrue);
        expect(ready.validationErrors, isEmpty);
        expect(errors, isEmpty);
      });
    });

    group(
        '(Issue #472) ReDoS gaps, ingestion budgets, and default '
        'validationConfig', () {
      test(
          '(Issue #472) rejects adjacent quantifiers, backreferences, and '
          'quantified lookaheads while allowing valid email regex', () {
        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        final unsafePatterns = <String>[
          r'\w+\w+\w+\w+\w+\w+$',
          r'([a-z]+[a-z]+[a-z]+[a-z]+[a-z]+)$',
          r'^(a+)\1+$',
          r'(?<name>a)\k<name>',
          '(?=.*a)b',
          '(?=a+)b',
        ];
        final adversarialInput = '${'a' * 30}!';

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_redos_472',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_redos_472',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_unsafe_$i',
                    'component': 'TextField',
                    'label': 'Unsafe $i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
                {
                  'id': 'tf_email',
                  'component': 'TextField',
                  'label': 'Email',
                  'value': {'path': '/email'},
                  'pattern':
                      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
                },
              ],
            ),
          ]),
        );

        final stopwatch = Stopwatch()..start();
        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_redos_472',
              path: '/u_$i',
              value: adversarialInput,
            ),
          );
        }
        stopwatch.stop();
        expect(stopwatch.elapsedMilliseconds, lessThan(200));

        // Valid email regex should reject invalid input and accept valid email.
        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_redos_472',
            path: '/email',
            value: 'not-an-email',
          ),
        );
        var ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          contains('Field "Email" does not match the required pattern.'),
        );
        expect(
          ready.validationErrors
              .where((e) => e.endsWith('has an invalid or unsafe pattern.')),
          hasLength(6),
        );

        bloc.add(
          const UpdateFormField(
            surfaceId: 'surf_redos_472',
            path: '/email',
            value: 'user@example.com',
          ),
        );
        ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors.where((e) => e.contains('Field "Email"')),
          isEmpty,
        );
      });

      test(
          '(Issue #472) oversized chunk exceeding maxChunkLength transitions '
          'to SurfaceError', () async {
        final bloc = A2uiSurfaceBloc(maxChunkLength: 64);
        addTearDown(bloc.close);

        final oversizedChunk = '{"createSurface":{"surfaceId":"${'s' * 80}"}}';
        bloc.add(IngestStream(Stream<dynamic>.value(oversizedChunk)));
        await pumpEventQueue();

        expect(bloc.stateValue, isA<SurfaceError>());
      });

      test(
          '(Issue #472) batch exceeding maxMessagesPerBatch transitions to '
          'SurfaceError', () {
        final bloc = A2uiSurfaceBloc(maxMessagesPerBatch: 2);
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 's1',
              catalogId: minimalCatalogId,
            ),
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 's2',
              catalogId: minimalCatalogId,
            ),
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 's3',
              catalogId: minimalCatalogId,
            ),
          ]),
        );

        expect(bloc.stateValue, isA<SurfaceError>());
      });

      test(
          '(Issue #472) surface exceeding maxComponentsPerSurface transitions '
          'to SurfaceError', () {
        final bloc = A2uiSurfaceBloc(maxComponentsPerSurface: 2);
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 's_comp_limit',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 's_comp_limit',
              components: const [
                {'id': 'c1', 'component': 'Text', 'text': '1'},
                {'id': 'c2', 'component': 'Text', 'text': '2'},
                {'id': 'c3', 'component': 'Text', 'text': '3'},
              ],
            ),
          ]),
        );

        expect(bloc.stateValue, isA<SurfaceError>());
      });

      test('(Issue #472) defaults validationConfig to ValidationConfig.relaxed',
          () {
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        expect(bloc.validationConfig, equals(ValidationConfig.relaxed));

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 's_default_val',
              catalogId: minimalCatalogId,
            ),
            UpdateDataModelMessage(
              version: 'v0.9',
              surfaceId: 's_default_val',
              path: 'relative_without_leading_slash',
              value: 'bad',
            ),
          ]),
        );

        expect(bloc.stateValue, isA<SurfaceError>());
      });

      test(
          '(Issue #472) CreateSurfaceMessage.components budget, surface '
          'recreation reset, cumulative updates, and JSON batch limits',
          () async {
        // 1. CreateSurfaceMessage.components exceeding maxComponentsPerSurface
        final v1CatalogId = BasicCatalog.v1_0().id;
        final bloc1 = A2uiSurfaceBloc(maxComponentsPerSurface: 2);
        addTearDown(bloc1.close);
        bloc1.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v1.0',
              surfaceId: 's_create_over',
              catalogId: v1CatalogId,
              components: const [
                {'id': 'c1', 'component': 'Text', 'text': '1'},
                {'id': 'c2', 'component': 'Text', 'text': '2'},
                {'id': 'c3', 'component': 'Text', 'text': '3'},
              ],
            ),
          ),
        );
        expect(bloc1.stateValue, isA<SurfaceError>());

        // 2. Surface recreation resets component count; cumulative update
        // exceeding maxComponentsPerSurface transitions to SurfaceError.
        final bloc2 = A2uiSurfaceBloc(maxComponentsPerSurface: 2);
        addTearDown(bloc2.close);
        bloc2.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v1.0',
              surfaceId: 's_recreate',
              catalogId: v1CatalogId,
              components: const [
                {'id': 'root', 'component': 'Text', 'text': '1'},
                {'id': 'c2', 'component': 'Text', 'text': '2'},
              ],
            ),
          ]),
        );
        expect(bloc2.stateValue, isA<SurfaceReady>());

        // Recreate with 1 component -> should succeed (count reset to 1)
        bloc2.add(
          ProcessMessage(
            CreateSurfaceMessage(
              version: 'v1.0',
              surfaceId: 's_recreate',
              catalogId: v1CatalogId,
              components: const [
                {'id': 'root', 'component': 'Text', 'text': 'fresh'},
              ],
            ),
          ),
        );
        expect(bloc2.stateValue, isA<SurfaceReady>());

        // Cumulative update adding 2 more (total 3 > 2) -> SurfaceError
        bloc2.add(
          ProcessMessage(
            UpdateComponentsMessage(
              version: 'v1.0',
              surfaceId: 's_recreate',
              components: const [
                {'id': 'c_extra1', 'component': 'Text', 'text': 'e1'},
                {'id': 'c_extra2', 'component': 'Text', 'text': 'e2'},
              ],
            ),
          ),
        );
        expect(bloc2.stateValue, isA<SurfaceError>());

        // 3. IngestStream JSON array chunk exceeding maxMessagesPerBatch
        final bloc3 = A2uiSurfaceBloc(maxMessagesPerBatch: 2);
        addTearDown(bloc3.close);
        final jsonArrayChunk = jsonEncode([
          {
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'a1',
              'catalogId': minimalCatalogId,
            },
          },
          {
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'a2',
              'catalogId': minimalCatalogId,
            },
          },
          {
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'a3',
              'catalogId': minimalCatalogId,
            },
          },
        ]);
        bloc3.add(IngestStream(Stream<dynamic>.value(jsonArrayChunk)));
        await pumpEventQueue();
        expect(bloc3.stateValue, isA<SurfaceError>());

        // 4. ProcessJsonMessage exceeding maxComponentsPerSurface
        final bloc4 = A2uiSurfaceBloc(maxComponentsPerSurface: 1);
        addTearDown(bloc4.close);
        bloc4.add(
          ProcessJsonMessage({
            'version': 'v1.0',
            'createSurface': {
              'surfaceId': 's_json_over',
              'catalogId': v1CatalogId,
              'components': const [
                {'id': 'c1', 'component': 'Text', 'text': '1'},
                {'id': 'c2', 'component': 'Text', 'text': '2'},
              ],
            },
          }),
        );
        expect(bloc4.stateValue, isA<SurfaceError>());
      });

      test(
          '(Issue #472) rejects lookbehinds, quantified lookarounds, '
          'unquantified/nullable group bypasses, overlapping multi-char '
          r'escapes, and \B adjacency while accepting disjoint & grouped '
          'safe patterns', () {
        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        final unsafePatterns = <String>[
          '(?<=a+)b',
          '(?<!a+)b',
          '(?=a)+b',
          '(?!a)*b',
          r'(a+)\1$',
          r'([a-z]+)([a-z]+)$',
          r'(?:a+)(?:a+)$',
          r'a+(b?)a+$',
          r'a+(b*)a+$',
          r'a+()a+$',
          r'\w+([a-z]+)$',
          r'([a-z]+)\w+$',
          r'\x61+\x61+$',
          r'\u0061+\u0061+$',
          r'a+\Ba+$',
          r'(?<name>a)\k<name>',
        ];

        const safePatterns = <String>[
          '(?:ab)+',
          '(?<word>[a-z])+',
          '((?:a))+',
          r'^\s*\d+\s*$',
          r'^[A-Z]+[a-z]+$',
          r'^[a-z]+\d+$',
          r'^\s*\S+\s*$',
          r'^[a-z]+|[0-9]+$',
          r'^(ab){2}$',
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_b2',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_b2',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_u_$i',
                    'component': 'TextField',
                    'label': 'U$i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
                for (var i = 0; i < safePatterns.length; i++)
                  {
                    'id': 'tf_s_$i',
                    'component': 'TextField',
                    'label': 'S$i',
                    'value': {'path': '/s_$i'},
                    'pattern': safePatterns[i],
                  },
              ],
            ),
          ]),
        );

        // Unsafe patterns must be rejected (cached as null -> isValid == true
        // even for non-matching input 'a' or 'zzz!').
        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_b2',
              path: '/u_$i',
              value: i == unsafePatterns.length - 1 ? 'a' : 'zzz!',
            ),
          );
        }
        var ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length),
        );
        expect(
          ready.validationErrors.every(
            (e) => e.endsWith('has an invalid or unsafe pattern.'),
          ),
          isTrue,
        );

        // Safe patterns must compile and reject non-matching input.
        for (var i = 0; i < safePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_b2',
              path: '/s_$i',
              value: i == 6 ? '   ' : '!!!',
            ),
          );
        }
        ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length + safePatterns.length),
        );
      });

      test(
          '(Issue #472) Round 2: rejects adjacent quantified groups, '
          r'whitespace escapes with \s+, mixed-range punctuation/space '
          'overlaps, and variable-length {m,n} quantifiers while accepting '
          r'disjoint \t/\n and separated {m,n}', () {
        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        final unsafePatterns = <String>[
          // BLOCKER-1: adjacent quantified groups
          r'([a-z])+([a-z])+$',
          r'(\w)+(\w)+$',
          r'((?:a))+((?:a))+$',
          r'(?<w>[a-z])+(?<x>[a-z])+$',
          r'a+([a-z])+$',
          r'([a-z])+a+$',
          // BLOCKER-2: whitespace escapes overlapping \s+
          r'\s+\t+$',
          r'\s+\n+$',
          // BLOCKER-3: mixed-range punctuation/space overlaps
          r'[0-:]+[:-?]+$',
          r'[A-z]+[\[]+$',
          r'[a-~]+[{-~]+$',
          r'\s+[\t-\r]+$',
          // BLOCKER-4: variable-length {m,n} quantifiers
          r'a+a{1,999}a+a{1,999}a+a{1,999}a+$',
          r'a{0,999}a{0,999}a{0,999}$',
        ];

        const safePatterns = <String>[
          // BLOCKER-2: disjoint \t / \n
          r'^\t+[a-z]+$',
          r'^\n+[a-z]+$',
          // BLOCKER-4: exact or separated {m,n}
          r'^(ab){2}$',
          r'^\d{1,2}/\d{1,2}/\d{2,4}$',
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r2',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r2',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_u_$i',
                    'component': 'TextField',
                    'label': 'U$i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
                for (var i = 0; i < safePatterns.length; i++)
                  {
                    'id': 'tf_s_$i',
                    'component': 'TextField',
                    'label': 'S$i',
                    'value': {'path': '/s_$i'},
                    'pattern': safePatterns[i],
                  },
              ],
            ),
          ]),
        );

        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r2',
              path: '/u_$i',
              value: 'zzz!',
            ),
          );
        }
        var ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length),
        );
        expect(
          ready.validationErrors.every(
            (e) => e.endsWith('has an invalid or unsafe pattern.'),
          ),
          isTrue,
        );

        for (var i = 0; i < safePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r2',
              path: '/s_$i',
              value: '!!!',
            ),
          );
        }
        ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length + safePatterns.length),
        );
      });

      test(
          '(Issue #472) DeleteSurfaceMessage in a batch resets pending '
          'component budget for subsequent surface creation', () {
        final bloc = A2uiSurfaceBloc(maxComponentsPerSurface: 2);
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 's_del',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 's_del',
              components: const [
                {'id': 'c1', 'component': 'Text', 'text': '1'},
                {'id': 'c2', 'component': 'Text', 'text': '2'},
              ],
            ),
            DeleteSurfaceMessage(
              version: 'v0.9',
              surfaceId: 's_del',
            ),
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 's_del',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 's_del',
              components: const [
                {'id': 'c3', 'component': 'Text', 'text': '3'},
              ],
            ),
          ]),
        );

        expect(bloc.stateValue, isA<SurfaceReady>());
      });

      test(
          r'(Issue #472) Round 3: rejects escaped char-class range [A-\\], '
          'overlapping separators, and ?-quantified chains while accepting '
          'email, date, and protocol patterns and covering all parser branches',
          () {
        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        final unsafePatterns = <String>[
          // BLOCKER-1: escaped range endpoint in char class
          r'[A-\\](a+)+$',
          // BLOCKER-2 Part A: overlapping non-empty separators
          r'.*a.*a.*a.*a.*a.*a.*a.*a.*a.*$',
          r'\w+_\w+_\w+_\w+_\w+_\w+_\w+_\w+_\w+$',
          r'a+a{1}a+a{1}a+a{1}a+a{1}a+a{1}a+a{1}a+a+$',
          r'a+(a)a+(a)a+(a)a+(a)a+(a)a+(a)a+(a)a+$',
          r'\w+(?:_\w+)(?:_\w+)(?:_\w+)(?:_\w+)(?:_\w+)(?:_\w+)(?:_\w+)(?:_\w+)$',
          // BLOCKER-2 Part B: ?-quantified chains
          'a+${'a?' * 20}\$',
          '${'a?' * 20}a+\$',
          '${'a?' * 20}a{30}\$',
        ];

        const safePatterns = <String>[
          r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
          r'^\d{1,2}/\d{1,2}/\d{2,4}$',
          r'^https?://[a-z]+$',
          r'^\+?\d+$',
          r'^\d+(\.\d+)?$',
          // BLOCKER-3 branch coverage: lazy quantifiers, negated/inverted
          // classes, escapes (\0, \D, \W, \u{...}, \p{...}, \P{...})
          r'^[a-z]+?$',
          r'^[^0-9]{1,3}?$',
          r'^\D+\d+$',
          r'^\W+\w+$',
          r'^\u{61}$',
          r'^\p{L}+$',
          r'^\P{N}+$',
          r'^\0$',
          r'^(?:abc)$',
          r'^a??$',
          r'^a*?$',
        ];

        // Also exercise invalid/edge-case parser branches that must return
        // null (rejected or FormatException):
        // [z-a], truncated (?', trailing \, unmatched ), stray *
        const edgeCasePatterns = <String>[
          r'[z-a]+$',
          '(?',
          'abc)',
          '*abc',
          r'[\',
          r'abc\',
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r3',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r3',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_u_$i',
                    'component': 'TextField',
                    'label': 'U$i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
                for (var i = 0; i < safePatterns.length; i++)
                  {
                    'id': 'tf_s_$i',
                    'component': 'TextField',
                    'label': 'S$i',
                    'value': {'path': '/s_$i'},
                    'pattern': safePatterns[i],
                  },
                for (var i = 0; i < edgeCasePatterns.length; i++)
                  {
                    'id': 'tf_e_$i',
                    'component': 'TextField',
                    'label': 'E$i',
                    'value': {'path': '/e_$i'},
                    'pattern': edgeCasePatterns[i],
                  },
              ],
            ),
          ]),
        );

        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r3',
              path: '/u_$i',
              value: 'zzz!',
            ),
          );
        }
        for (var i = 0; i < edgeCasePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r3',
              path: '/e_$i',
              value: 'zzz!',
            ),
          );
        }
        var ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length + edgeCasePatterns.length),
        );
        expect(
          ready.validationErrors.every(
            (e) => e.endsWith('has an invalid or unsafe pattern.'),
          ),
          isTrue,
        );

        for (var i = 0; i < safePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r3',
              path: '/s_$i',
              value: '!@#!',
            ),
          );
        }
        ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(
            unsafePatterns.length +
                edgeCasePatterns.length +
                safePatterns.length,
          ),
        );
      });

      test(
          '(Issue #472) Round 4: rejects escaped char-class ranges, nested '
          'ambiguous alternations, bounded >1 nested/nullable groups, and '
          'nullable-prefixed groups, and covers all branches & assertions', () {
        // NBO-1: Constructor assertions
        expect(
          () => A2uiSurfaceBloc(maxChunkLength: 0),
          throwsA(isA<AssertionError>()),
        );
        expect(
          () => A2uiSurfaceBloc(maxMessagesPerBatch: 0),
          throwsA(isA<AssertionError>()),
        );
        expect(
          () => A2uiSurfaceBloc(maxComponentsPerSurface: 0),
          throwsA(isA<AssertionError>()),
        );

        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        final unsafePatterns = <String>[
          // BLOCKER-1: escaped range endpoints
          r'^[\x20-\x7e]+[a-z]+[\x20-\x7e]+[a-z]+[\x20-\x7e]+[a-z]+[\x20-\x7e]+[a-z]+[\x20-\x7e]+$',
          r'^[\x41-\x7a]+_+_+_+_+_+_+_+_+$',
          // BLOCKER-2: nested ambiguous alternations
          r'^((a|a))+$',
          r'^(?:(a|ab))+$',
          // BLOCKER-3: bounded >1 & nullable group bypasses
          '^${'(?:a|)' * 25}a{25}\$',
          '^a+${'(?:a+|)' * 8}\$',
          r'^(a?){25}a{25}$',
          r'^a+(a?){25}$',
          r'^(a+){15}$',
          // BLOCKER-4: nullable-prefixed groups
          r'^a+(?:0?(a+))(?:0?(a+))(?:0?(a+))(?:0?(a+))(?:0?(a+))$',
          r'^a+(?:0?a)a+(?:0?a)a+(?:0?a)a+(?:0?a)a+(?:0?a)$',
          // BLOCKER-5: additional nested/overlap cases
          r'^((a+))+$',
          r'^a+(a+){1}$',
        ];

        const safePatterns = <String>[
          // BLOCKER-5 branch coverage
          r'^a?(a?)$',
          r'^\v+$',
          r'^\f+$',
          r'^[\t- ]+$',
          r'^[\x20-\x2f]+[\x30-\x39]+$',
          r'^(?=a)a$',
          r'^[a-\d]+$',
          r'^(?1)$',
          r'^(a){1}$',
          r'^a+(b){1}$',
          r'^(?:a|b)$',
          r'^(?:a|)(?:b)$',
          r'^((a+))?$',
          r'^(a+){1}$',
          r'^\.+(\.){1}$',
          r'^(?:a+|)$',
          r'^(?:(ab)+)$',
          r'^[a-z.!]+$',
        ];

        const edgeCasePatterns = <String>[
          r'^[a-\1]+$',
          '(+)',
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r4',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r4',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_u_$i',
                    'component': 'TextField',
                    'label': 'U$i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
                for (var i = 0; i < safePatterns.length; i++)
                  {
                    'id': 'tf_s_$i',
                    'component': 'TextField',
                    'label': 'S$i',
                    'value': {'path': '/s_$i'},
                    'pattern': safePatterns[i],
                  },
                for (var i = 0; i < edgeCasePatterns.length; i++)
                  {
                    'id': 'tf_e_$i',
                    'component': 'TextField',
                    'label': 'E$i',
                    'value': {'path': '/e_$i'},
                    'pattern': edgeCasePatterns[i],
                  },
              ],
            ),
          ]),
        );

        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r4',
              path: '/u_$i',
              value: 'zzz!',
            ),
          );
        }
        for (var i = 0; i < edgeCasePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r4',
              path: '/e_$i',
              value: 'zzz!',
            ),
          );
        }
        var ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length + edgeCasePatterns.length),
        );
        expect(
          ready.validationErrors.every(
            (e) => e.endsWith('has an invalid or unsafe pattern.'),
          ),
          isTrue,
        );

        for (var i = 0; i < safePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r4',
              path: '/s_$i',
              value: '???',
            ),
          );
        }
        ready = bloc.stateValue as SurfaceReady;
        // All safePatterns (including invalid JS RegExp (?1)) fail closed.
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(
            unsafePatterns.length +
                edgeCasePatterns.length +
                safePatterns.length,
          ),
        );
      });

      test(
          r'(Issue #472) Round 5: quantifier overflow saturation, [a-\d] '
          r'literal hyphen tracking, and [a\b] backspace in char class', () {
        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        const unsafePatterns = <String>[
          // BLOCKER-1: quantifier int overflow
          r'^(a+){99999999999999999999}$',
          r'^(a+){0,99999999999999999999}$',
          r'^(a+){1,99999999999999999999}$',
          r'^(a|aa){1,99999999999999999999}$',
          r'^a{1,99999999999999999999}a{1,99999999999999999999}a{1,99999999999999999999}a{1,99999999999999999999}a{1,99999999999999999999}$',
          // BLOCKER-2: [a-\d] literal '-' tracking
          r'^[a-\d]+-+[a-\d]+-+[a-\d]+-+[a-\d]+-+[a-\d]+-+[a-\d]+-+$',
        ];

        const safePatterns = <String>[
          // NBO-2: [a\b] backspace inside char class
          r'^[a\b]+$',
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r5',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r5',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_u_$i',
                    'component': 'TextField',
                    'label': 'U$i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
                for (var i = 0; i < safePatterns.length; i++)
                  {
                    'id': 'tf_s_$i',
                    'component': 'TextField',
                    'label': 'S$i',
                    'value': {'path': '/s_$i'},
                    'pattern': safePatterns[i],
                  },
              ],
            ),
          ]),
        );

        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r5',
              path: '/u_$i',
              value: 'zzz!',
            ),
          );
        }
        var ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length),
        );
        expect(
          ready.validationErrors.every(
            (e) => e.endsWith('has an invalid or unsafe pattern.'),
          ),
          isTrue,
        );

        for (var i = 0; i < safePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r5',
              path: '/s_$i',
              value: '???',
            ),
          );
        }
        ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length + safePatterns.length),
        );
      });

      test(
          r'(Issue #472) Round 6: interleaved nullable chains, \cX control '
          r'escapes, legacy octal \012, [\x01-\b] range, and '
          '{99999999999999999999,} overflow', () {
        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        const unsafePatterns = <String>[
          // BLOCKER-1: interleaved nullable elements
          r"^a?!?a?@?a?#?a?%?a?&?a?=?a?,?a?;?a?:?a?/?a?-?a?~?a?`?a?<?a?>?a?'?a?¡?a?¢?a?£?a?¤?a?¥?a?¦?a?§?a+$",
          // BLOCKER-2: \cJ control escape, \012 legacy octal, [\cI-\cM] range
          r'^\s+\cJ+\s+\cJ+\s+\cJ+\s+\cJ+\s+\cJ+\s+\cJ+\s+\cJ+\s+\cJ+\s+$',
          r'^\s+\012+\s+\012+\s+\012+\s+\012+\s+\012+\s+\012+\s+\012+\s+$',
          r'^[\cI-\cM]+\s+[\cI-\cM]+\s+[\cI-\cM]+\s+[\cI-\cM]+\s+$',
          // BLOCKER-3: [\x01-\b] range
          r'^[\x01-\b]+\x05+[\x01-\b]+\x05+[\x01-\b]+\x05+[\x01-\b]+\x05+[\x01-\b]+\x05+$',
          // NBO-2: {99999999999999999999,}
          r'^(a+){99999999999999999999,}$',
        ];

        const safePatterns = <String>[
          r'^\+?1?-?\(?\d{3}$',
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r6',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r6',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_u_$i',
                    'component': 'TextField',
                    'label': 'U$i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
                for (var i = 0; i < safePatterns.length; i++)
                  {
                    'id': 'tf_s_$i',
                    'component': 'TextField',
                    'label': 'S$i',
                    'value': {'path': '/s_$i'},
                    'pattern': safePatterns[i],
                  },
              ],
            ),
          ]),
        );

        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r6',
              path: '/u_$i',
              value: 'zzz!',
            ),
          );
        }
        var ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length),
        );
        expect(
          ready.validationErrors.every(
            (e) => e.endsWith('has an invalid or unsafe pattern.'),
          ),
          isTrue,
        );

        for (var i = 0; i < safePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r6',
              path: '/s_$i',
              value: '???',
            ),
          );
        }
        ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length + safePatterns.length),
        );
      });

      test(
          r'(Issue #472) Round 7: rejects non-unicode \u/\p/\P quantifiers, '
          'multi-literal absorbed separators, full ECMAScript '
          r'\s, and ClassEscape \c[0-9_]', () {
        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        const unsafePatterns = <String>[
          // BLOCKER-1: non-unicode \u{...}, \p{...}, \P{...}
          r'^(\u{1,3})+$',
          r'^(\p{1,3})+$',
          r'^(\P{1,3})+$',
          r'^\u{1,3}\u{1,3}\u{1,3}\u{1,3}\u{1,3}$',
          r'^[\u{61}]+6+[\u{61}]+6+[\u{61}]+6+[\u{61}]+6+$',
          r'^[\u{61}]+\{+[\u{61}]+\{+[\u{61}]+\{+[\u{61}]+\{+$',
          // BLOCKER-2: multi-literal absorbed separators
          r'^.+a0.+a0.+a0.+a0.+a0.+a0.+a0.+a0.+a0.+a0.+a0.+a0.+a0.+a0.+a0.+$',
          r'^\w+a0\w+a0\w+a0\w+a0\w+a0\w+a0\w+a0\w+a0\w+a0\w+a0\w+a0\w+a0\w+$',
          r'^.+:-.+:-.+:-.+:-.+:-.+:-.+:-.+:-.+:-.+:-.+:-.+:-.+:-.+:-.+:-.+$',
          // BLOCKER-3: full ECMAScript \s & ClassEscape \c[0-9_]
          r'^\s+\u3000+\s+\u3000+\s+\u3000+\s+\u3000+$',
          r'^[\u2000-\u2005]+\s+[\u2000-\u2005]+\s+[\u2000-\u2005]+\s+[\u2000-\u2005]+$',
          r'^[\c0]+\x10+[\c0]+\x10+[\c0]+\x10+[\c0]+\x10+$',
          r'^[\c_]+\x1f+[\c_]+\x1f+[\c_]+\x1f+[\c_]+\x1f+$',
        ];

        const safePatterns = <String>[
          r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
          r'^\u0061+$',
          r'^a+a(a\w+){1}$',
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r7',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r7',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_u_$i',
                    'component': 'TextField',
                    'label': 'U$i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
                for (var i = 0; i < safePatterns.length; i++)
                  {
                    'id': 'tf_s_$i',
                    'component': 'TextField',
                    'label': 'S$i',
                    'value': {'path': '/s_$i'},
                    'pattern': safePatterns[i],
                  },
              ],
            ),
          ]),
        );

        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r7',
              path: '/u_$i',
              value: 'zzz!',
            ),
          );
        }
        var ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length),
        );
        expect(
          ready.validationErrors.every(
            (e) => e.endsWith('has an invalid or unsafe pattern.'),
          ),
          isTrue,
        );

        for (var i = 0; i < safePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r7',
              path: '/s_$i',
              value: '???',
            ),
          );
        }
        ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length + safePatterns.length),
        );
      });

      test(
          r'(Issue #472) Round 8: strict hex \xHH/\uHHHH, \B in char class, '
          'trailingMask in nullable/bounded groups, and multi-branch nullable '
          'overlap propagation', () {
        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        const multiBranch30 =
            r"^(?:0|!+)?(?:0|@+)?(?:0|#+)?(?:0|%+)?(?:0|&+)?(?:0|=+)?(?:0|,+)?(?:0|;+)?(?:0|:+)?(?:0|/+)?(?:0|-+)?(?:0|~+)?(?:0|`+)?(?:0|<+)?(?:0|>+)?(?:0|\'+)?(?:0|"
            r'"+)?(?:0|¡+)?(?:0|¢+)?(?:0|£+)?(?:0|¤+)?(?:0|¥+)?(?:0|¦+)?(?:0|§+)?(?:0|¨+)?(?:0|©+)?(?:0|ª+)?(?:0|«+)?(?:0|¬+)?(?:0|®+)?Z$';
        final unsafePatterns = <String>[
          // BLOCKER-1: non-hex \x+a and \u+123
          r'^[\x+a]+x+[\x+a]+x+[\x+a]+x+[\x+a]+x+[\x+a]+x+[\x+a]+x+$',
          r'^[\u+123]+u+[\u+123]+u+[\u+123]+u+[\u+123]+u+[\u+123]+u+[\u+123]+u+$',
          // BLOCKER-2: \B in char class
          r'^[a\B]+B+[a\B]+B+[a\B]+B+[a\B]+B+[a\B]+B+[a\B]+B+$',
          // BLOCKER-3: Case 2 & Case 3 trailingMask overlap chain
          r'^a+a(?:aa+)?a(?:aa+)?a(?:aa+)?a(?:aa+)?a(?:aa+)?a(?:aa+)?a(?:aa+)?a(?:aa+)?a(?:aa+)?a(?:aa+)?a(?:aa+)?a(?:aa+)?$',
          r'^.+a(?:a.+)?a(?:a.+)?a(?:a.+)?a(?:a.+)?a(?:a.+)?a(?:a.+)?a(?:a.+)?a(?:a.+)?a(?:a.+)?a(?:a.+)?a(?:a.+)?a(?:a.+)?$',
          r'^a+(?:aa+){1}(?:aa+){1}(?:aa+){1}(?:aa+){1}(?:aa+){1}(?:aa+){1}(?:aa+){1}(?:aa+){1}(?:aa+){1}(?:aa+){1}(?:aa+){1}(?:aa+){1}(?:aa+){1}$',
          // BLOCKER-4: multi-branch bounded/unbounded alternatives & nullable
          multiBranch30,
          '^${'(?:0a*)?' * 30}Z\$',
          '^${'(?:0a*|)' * 25}Z\$',
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r8',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r8',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_u_$i',
                    'component': 'TextField',
                    'label': 'U$i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
              ],
            ),
          ]),
        );

        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r8',
              path: '/u_$i',
              value: 'zzz!',
            ),
          );
        }
        expect(bloc.stateValue, isA<SurfaceReady>());
        final ready = bloc.stateValue as SurfaceReady;
        expect(ready.isValid, isFalse);
        expect(
          ready.validationErrors,
          hasLength(unsafePatterns.length),
        );
        expect(
          ready.validationErrors.every(
            (e) => e.endsWith('has an invalid or unsafe pattern.'),
          ),
          isTrue,
        );
      });

      test(
          '(Issue #472) Round 9: cumulative ambiguous alternation, nullable '
          'ambiguity, unbounded overlap chain across branches/groups, and '
          r'invalid \c fallback', () {
        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        final unsafePatterns = <String>[
          // BLOCKER-1: repeated ambiguous alternation groups
          '^${'(a|a)' * 50}Z\$',
          '^${'(?:a|aa)' * 30}Z\$',
          '^${'(a|a){1}' * 30}Z\$',
          // BLOCKER-2: repeated nullable ambiguity pairs separated by literals
          '^${'a?a?0' * 35}Z\$',
          '^${'a?0?a?1' * 20}Z\$',
          '^${'(?:a?a?0|b)' * 5}Z\$',
          // BLOCKER-3: repeated trailing unbounded overlap events
          '^${r'\w+a\w+:' * 20}Z\$',
          '^${r'(?::\w+a\w+)' * 18}Z\$',
          // BLOCKER-4: invalid \c inside char class must emit '\' + 'c'
          r'^[\c]+\\+[\c]+\\+[\c]+\\+[\c]+\\+[\c]+\\+[\c]+\\+[\c]+\\+[\c]+\\+[\c]+\\+$',
        ];
        final safePatterns = <String>[
          r'^(?:a|ab)$',
          r'^(?:a|b)$',
          r'^a?(a?)$',
          r'^\+?1?-?\(?\d{3}$',
          r'^a+a(a\w+){1}$',
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r9',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r9',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_u_$i',
                    'component': 'TextField',
                    'label': 'U$i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
                for (var i = 0; i < safePatterns.length; i++)
                  {
                    'id': 'tf_s_$i',
                    'component': 'TextField',
                    'label': 'S$i',
                    'value': {'path': '/s_$i'},
                    'pattern': safePatterns[i],
                  },
              ],
            ),
          ]),
        );

        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r9',
              path: '/u_$i',
              value: 'zzz!',
            ),
          );
        }
        for (var i = 0; i < safePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r9',
              path: '/s_$i',
              value: 'zzz!',
            ),
          );
        }
        expect(bloc.stateValue, isA<SurfaceReady>());
        final ready = bloc.stateValue as SurfaceReady;
        for (var i = 0; i < unsafePatterns.length; i++) {
          expect(
            ready.validationErrors.any(
              (e) =>
                  e.contains('"U$i"') &&
                  e.endsWith('has an invalid or unsafe pattern.'),
            ),
            isTrue,
            reason: 'Unsafe pattern U$i should be rejected: '
                '${unsafePatterns[i]}',
          );
        }
        for (var i = 0; i < safePatterns.length; i++) {
          expect(
            ready.validationErrors.any((e) => e.contains('"S$i"')),
            isTrue,
            reason: 'Safe pattern S$i should be accepted: '
                '${safePatterns[i]}',
          );
        }
      });

      test(
          '(Issue #472) Round 10: nullable-then-mandatory overlap, '
          'unbounded-then-nullable cumulative ambiguity, and group trailing '
          'nullable propagation', () {
        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        final unsafePatterns = <String>[
          // BLOCKER-1: nullable-then-mandatory overlap
          '^${'a?a' * 40}Z\$',
          '^${'a??a' * 40}Z\$',
          '^${'a?a{2}' * 30}Z\$',
          '^${'0a?a+' * 40}Z\$',
          // BLOCKER-2: unbounded-then-nullable cumulative ambiguity
          '^${'0a+a?' * 40}Z\$',
          '^${'0a+(?:a?)' * 25}Z\$',
          // BLOCKER-3: group trailing nullable propagation (kept <= 256 chars)
          '^${'(?:0a?)a?' * 10}Z\$',
          '^${'(?:0a?)a' * 10}Z\$',
          '^${'(?:0a?)a+' * 10}Z\$',
          '^${'(?:0a?){1}a' * 5}Z\$',
        ];
        final safePatterns = <String>[
          r'^\+?1?-?\(?\d{3}$',
          r'^a?(a?)$',
          r'^\d+(\.\d+)?$',
          r'^a+a(a\w+){1}$',
          r'^a+a?$',
          r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
          r'^\d{4}-\d{2}-\d{2}$',
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r10',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r10',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_u_$i',
                    'component': 'TextField',
                    'label': 'U$i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
                for (var i = 0; i < safePatterns.length; i++)
                  {
                    'id': 'tf_s_$i',
                    'component': 'TextField',
                    'label': 'S$i',
                    'value': {'path': '/s_$i'},
                    'pattern': safePatterns[i],
                  },
              ],
            ),
          ]),
        );

        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r10',
              path: '/u_$i',
              value: 'zzz!',
            ),
          );
        }
        for (var i = 0; i < safePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r10',
              path: '/s_$i',
              value: 'zzz!',
            ),
          );
        }
        expect(bloc.stateValue, isA<SurfaceReady>());
        final ready = bloc.stateValue as SurfaceReady;
        for (var i = 0; i < unsafePatterns.length; i++) {
          expect(
            ready.validationErrors.any(
              (e) =>
                  e.contains('"U$i"') &&
                  e.endsWith('has an invalid or unsafe pattern.'),
            ),
            isTrue,
            reason: 'Unsafe pattern U$i should be rejected: '
                '${unsafePatterns[i]}',
          );
        }
        for (var i = 0; i < safePatterns.length; i++) {
          expect(
            ready.validationErrors.any((e) => e.contains('"S$i"')),
            isTrue,
            reason: 'Safe pattern S$i should be accepted: '
                '${safePatterns[i]}',
          );
        }
      });

      test(
          '(Issue #472) Round 11: nullable-before-nullable-unbounded, '
          'nullable-group trailingNullable propagation, and semantic branch '
          'first-matchable overlap', () {
        A2uiSurfaceBloc.clearRegexCache();
        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        final unsafePatterns = <String>[
          // BLOCKER-1: nullable followed by nullable-unbounded (a?a*, etc.)
          '^${'a?a*0' * 30}Z\$',
          '^${'0?(?:0|a)*!' * 23}Z\$',
          '^${'a?a*0?0*!?!*' * 10}Z\$',
          // BLOCKER-2: nullable group propagating inner trailingNullableMask
          '^${r'(?:!@?)?@+(?:#$?)?$+' * 10}Z\$',
          '^${r'(?:!@?|)@+(?:#$?|)$+' * 10}Z\$',
          '^${r'(?:!@?)?@?(?:#$?)?$?' * 10}Z\$',
          '^${'(?:!@?@?)?' * 4}Z\$',
          '^${'(?:!@?@?|)' * 4}Z\$',
          // BLOCKER-3: semantic first-matchable overlap across branches
          '^${'(0?a|a)' * 36}Z\$',
          '^${'(?:0*a|a)' * 25}Z\$',
          '^${'(?:0?a|1?a)' * 22}Z\$',
        ];
        final safePatterns = <String>[
          r'^\s*\d+\s*$',
          r'^\+?0*[a-z]+$',
          r'^a?\d*$',
          r'^(a|b)+$',
          r'^(?:true|false)$',
          r'^(?:\d|[a-z])$',
        ];

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r11',
              catalogId: minimalCatalogId,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_regex_472_r11',
              components: [
                for (var i = 0; i < unsafePatterns.length; i++)
                  {
                    'id': 'tf_u_$i',
                    'component': 'TextField',
                    'label': 'U$i',
                    'value': {'path': '/u_$i'},
                    'pattern': unsafePatterns[i],
                  },
                for (var i = 0; i < safePatterns.length; i++)
                  {
                    'id': 'tf_s_$i',
                    'component': 'TextField',
                    'label': 'S$i',
                    'value': {'path': '/s_$i'},
                    'pattern': safePatterns[i],
                  },
              ],
            ),
          ]),
        );

        for (var i = 0; i < unsafePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r11',
              path: '/u_$i',
              value: 'zzz!',
            ),
          );
        }
        for (var i = 0; i < safePatterns.length; i++) {
          bloc.add(
            UpdateFormField(
              surfaceId: 'surf_regex_472_r11',
              path: '/s_$i',
              value: 'zzz!',
            ),
          );
        }
        expect(bloc.stateValue, isA<SurfaceReady>());
        final ready = bloc.stateValue as SurfaceReady;
        for (var i = 0; i < unsafePatterns.length; i++) {
          expect(
            ready.validationErrors.any(
              (e) =>
                  e.contains('"U$i"') &&
                  e.endsWith('has an invalid or unsafe pattern.'),
            ),
            isTrue,
            reason: 'Unsafe pattern U$i should be rejected: '
                '${unsafePatterns[i]}',
          );
        }
        for (var i = 0; i < safePatterns.length; i++) {
          expect(
            ready.validationErrors.any((e) => e.contains('"S$i"')),
            isTrue,
            reason: 'Safe pattern S$i should be accepted: '
                '${safePatterns[i]}',
          );
        }
      });
    });

    group('(Issue #445) local functionCall operational telemetry', () {
      test(
          'emits function_call_evaluated telemetry once on v0.9 call success '
          'without transitioning to SurfaceSubmitting and omits args',
          () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _TelemetryRecordingObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'createSurface': {
              'surfaceId': 'surf_fc_ok',
              'catalogId':
                  'https://a2ui.org/specification/v0_9/catalogs/basic/catalog.json',
            },
          }),
        );
        bloc.add(
          const ProcessJsonMessage({
            'version': 'v0.9',
            'updateComponents': {
              'surfaceId': 'surf_fc_ok',
              'components': [
                {
                  'id': 'root',
                  'component': 'Column',
                  'children': ['btn_fn'],
                },
                {
                  'id': 'btn_fn',
                  'component': 'Button',
                  'child': 'txt_fn',
                  'action': {
                    'functionCall': {
                      'call': 'formatString',
                      'args': {'value': 'secret-arg-payload'},
                    },
                  },
                },
                {
                  'id': 'txt_fn',
                  'component': 'Text',
                  'text': 'Run',
                },
              ],
            },
          }),
        );

        bloc.add(
          const SubmitAction(
            actionName: 'runLocal',
            sourceComponentId: 'btn_fn',
            surfaceId: 'surf_fc_ok',
          ),
        );

        await pumpEventQueue();

        expect(bloc.stateValue, isA<SurfaceReady>());
        expect(bloc.stateValue, isNot(isA<SurfaceSubmitting>()));
        expect(observer.errors, isEmpty);

        final events = observer.telemetry
            .where((e) => e.name == 'function_call_evaluated')
            .toList();
        expect(events, hasLength(1));

        final record = events.single;
        expect(record.event, isA<SubmitAction>());
        final meta = record.metadata!;
        expect(meta['surface_id'], equals('surf_fc_ok'));
        expect(meta['source_component_id'], equals('btn_fn'));
        expect(meta['call'], equals('formatString'));
        expect(meta['status'], equals('ok'));
        expect(meta['latency_ms'], isA<int>());
        expect(meta['latency_ms'] as int, greaterThanOrEqualTo(0));
        expect(meta.containsKey('error_type'), isFalse);
        expect(meta.containsKey('args'), isFalse);
        expect(meta.toString(), isNot(contains('secret-arg-payload')));
      });

      test(
          'emits function_call_evaluated telemetry with call resolved from '
          'v1.0 @call key', () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _TelemetryRecordingObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.add(
          const ProcessJsonMessage({
            'version': '1.0',
            'createSurface': {
              'surfaceId': 'surf_fc_v1',
              'catalogId':
                  'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
              'components': [
                {
                  'id': 'root',
                  'component': 'Column',
                  'children': ['btn_fn_v1'],
                },
                {
                  'id': 'btn_fn_v1',
                  'component': 'Button',
                  'child': 'txt_fn_v1',
                  'action': {
                    'functionCall': {
                      '@call': 'formatString',
                      'args': {'value': 'secret-v1-arg'},
                    },
                  },
                },
                {
                  'id': 'txt_fn_v1',
                  'component': 'Text',
                  'text': 'Run v1',
                },
              ],
            },
          }),
        );

        bloc.add(
          const SubmitAction(
            actionName: 'runLocalV1',
            sourceComponentId: 'btn_fn_v1',
            surfaceId: 'surf_fc_v1',
          ),
        );

        await pumpEventQueue();

        expect(bloc.stateValue, isA<SurfaceReady>());
        expect(observer.errors, isEmpty);

        final events = observer.telemetry
            .where((e) => e.name == 'function_call_evaluated')
            .toList();
        expect(events, hasLength(1));

        final meta = events.single.metadata!;
        expect(meta['surface_id'], equals('surf_fc_v1'));
        expect(meta['source_component_id'], equals('btn_fn_v1'));
        expect(meta['call'], equals('formatString'));
        expect(meta['status'], equals('ok'));
        expect(meta.containsKey('args'), isFalse);
        expect(meta.toString(), isNot(contains('secret-v1-arg')));
      });

      test(
          'emits function_call_evaluated telemetry with status error and '
          'error_type on StateError failure and propagates to observer and zone',
          () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _TelemetryRecordingObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final customCatalog = StandardCatalog().copyWith(
          functions: [
            _DeferredFunction(
              name: 'throwingFn',
              handler: () => Future<Object?>.error(
                StateError('simulated functionCall failure'),
              ),
            ),
            ...BasicCatalog.v0_9().functions.values,
          ],
        );

        final bloc = A2uiSurfaceBloc(catalogs: [customCatalog]);
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_fc_err',
              catalogId: customCatalog.id,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_fc_err',
              components: const [
                {
                  'id': 'root',
                  'component': 'Column',
                  'children': ['btn_fail'],
                },
                {
                  'id': 'btn_fail',
                  'component': 'Button',
                  'child': 'txt_fail',
                  'action': {
                    'functionCall': {
                      'call': 'throwingFn',
                      'args': {'secret': 'do-not-leak'},
                    },
                  },
                },
                {
                  'id': 'txt_fail',
                  'component': 'Text',
                  'text': 'Fail',
                },
              ],
            ),
          ]),
        );

        final uncaught = <Object>[];
        await runZonedGuarded(
          () async {
            bloc.add(
              const SubmitAction(
                actionName: 'runFail',
                sourceComponentId: 'btn_fail',
                surfaceId: 'surf_fc_err',
              ),
            );
            await pumpEventQueue();
          },
          (error, _) => uncaught.add(error),
        );

        final events = observer.telemetry
            .where((e) => e.name == 'function_call_evaluated')
            .toList();
        expect(events, hasLength(1));

        final record = events.single;
        expect(record.event, isA<SubmitAction>());
        final meta = record.metadata!;
        expect(meta['surface_id'], equals('surf_fc_err'));
        expect(meta['source_component_id'], equals('btn_fail'));
        expect(meta['call'], equals('throwingFn'));
        expect(meta['status'], equals('error'));
        expect(meta['error_type'], equals('StateError'));
        expect(meta['latency_ms'], isA<int>());
        expect(meta['latency_ms'] as int, greaterThanOrEqualTo(0));
        expect(meta.containsKey('args'), isFalse);
        expect(meta.toString(), isNot(contains('do-not-leak')));
        expect(
          meta.toString(),
          isNot(contains('simulated functionCall failure')),
        );

        expect(observer.errors, contains(isA<StateError>()));
        expect(uncaught, contains(isA<StateError>()));
      });

      test(
          'emits function_call_evaluated telemetry with status error on '
          'recoverable Exception failure without leaking to zone', () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _TelemetryRecordingObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final customCatalog = StandardCatalog().copyWith(
          functions: [
            _DeferredFunction(
              name: 'exceptionFn',
              handler: () => Future<Object?>.error(
                const FormatException('recoverable-secret-details'),
              ),
            ),
            ...BasicCatalog.v0_9().functions.values,
          ],
        );

        final bloc = A2uiSurfaceBloc(catalogs: [customCatalog]);
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_fc_exc',
              catalogId: customCatalog.id,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_fc_exc',
              components: const [
                {
                  'id': 'root',
                  'component': 'Column',
                  'children': ['btn_exc'],
                },
                {
                  'id': 'btn_exc',
                  'component': 'Button',
                  'child': 'txt_exc',
                  'action': {
                    'functionCall': {'call': 'exceptionFn'},
                  },
                },
                {
                  'id': 'txt_exc',
                  'component': 'Text',
                  'text': 'Exc',
                },
              ],
            ),
          ]),
        );

        final uncaught = <Object>[];
        await runZonedGuarded(
          () async {
            bloc.add(
              const SubmitAction(
                actionName: 'runExc',
                sourceComponentId: 'btn_exc',
                surfaceId: 'surf_fc_exc',
              ),
            );
            await pumpEventQueue();
          },
          (error, _) => uncaught.add(error),
        );

        final events = observer.telemetry
            .where((e) => e.name == 'function_call_evaluated')
            .toList();
        expect(events, hasLength(1));

        final meta = events.single.metadata!;
        expect(meta['status'], equals('error'));
        expect(meta['error_type'], equals('FormatException'));
        expect(meta.toString(), isNot(contains('recoverable-secret-details')));
        expect(observer.errors, contains(isA<FormatException>()));
        expect(uncaught, isEmpty);
      });

      test(
          'handles synchronous execute throw caught by a2ui_core DataContext '
          'and emits ok telemetry once', () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _TelemetryRecordingObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final customCatalog = StandardCatalog().copyWith(
          functions: [
            _DeferredFunction(
              name: 'syncThrowFn',
              handler: () => throw StateError('sync throw'),
            ),
            ...BasicCatalog.v0_9().functions.values,
          ],
        );

        final bloc = A2uiSurfaceBloc(catalogs: [customCatalog]);
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_fc_sync',
              catalogId: customCatalog.id,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_fc_sync',
              components: const [
                {
                  'id': 'root',
                  'component': 'Column',
                  'children': ['btn_sync'],
                },
                {
                  'id': 'btn_sync',
                  'component': 'Button',
                  'child': 'txt_sync',
                  'action': {
                    'functionCall': {'call': 'syncThrowFn'},
                  },
                },
                {
                  'id': 'txt_sync',
                  'component': 'Text',
                  'text': 'Sync',
                },
              ],
            ),
          ]),
        );

        bloc.add(
          const SubmitAction(
            actionName: 'runSync',
            sourceComponentId: 'btn_sync',
            surfaceId: 'surf_fc_sync',
          ),
        );
        await pumpEventQueue();

        final events = observer.telemetry
            .where((e) => e.name == 'function_call_evaluated')
            .toList();
        expect(events, hasLength(1));
        expect(events.single.metadata!['status'], equals('ok'));
      });

      test(
          '#ObserverIsolatedError isolates onTelemetry Exception on both '
          'success and failure paths without masking original outcome',
          () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _TelemetryRecordingObserver(
          onTelemetryException: const FormatException('observer-boom'),
        );
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final customCatalog = StandardCatalog().copyWith(
          functions: [
            _DeferredFunction(
              name: 'failingFn',
              handler: () => Future<Object?>.error(
                StateError('original-fn-error'),
              ),
            ),
            ...BasicCatalog.v0_9().functions.values,
          ],
        );

        final bloc = A2uiSurfaceBloc(catalogs: [customCatalog]);
        addTearDown(bloc.close);

        bloc.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_obs_iso',
              catalogId: customCatalog.id,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_obs_iso',
              components: const [
                {
                  'id': 'root',
                  'component': 'Column',
                  'children': ['btn_ok', 'btn_fail'],
                },
                {
                  'id': 'btn_ok',
                  'component': 'Button',
                  'child': 'txt_ok',
                  'action': {
                    'functionCall': {
                      'call': 'formatString',
                      'args': {'value': 'hi'},
                    },
                  },
                },
                {
                  'id': 'txt_ok',
                  'component': 'Text',
                  'text': 'Ok',
                },
                {
                  'id': 'btn_fail',
                  'component': 'Button',
                  'child': 'txt_fail',
                  'action': {
                    'functionCall': {'call': 'failingFn'},
                  },
                },
                {
                  'id': 'txt_fail',
                  'component': 'Text',
                  'text': 'Fail',
                },
              ],
            ),
          ]),
        );

        // 1. Success path with throwing onTelemetry observer
        bloc.add(
          const SubmitAction(
            actionName: 'runOk',
            sourceComponentId: 'btn_ok',
            surfaceId: 'surf_obs_iso',
          ),
        );
        await pumpEventQueue();

        expect(
          observer.telemetry.where((e) => e.name == 'function_call_evaluated'),
          hasLength(1),
        );
        expect(observer.errors, hasLength(1));
        expect(observer.errors.single, isA<FormatException>());

        // 2. Failure path with throwing onTelemetry observer
        final uncaught = <Object>[];
        await runZonedGuarded(
          () async {
            bloc.add(
              const SubmitAction(
                actionName: 'runFail',
                sourceComponentId: 'btn_fail',
                surfaceId: 'surf_obs_iso',
              ),
            );
            await pumpEventQueue();
          },
          (error, _) => uncaught.add(error),
        );

        final events = observer.telemetry
            .where((e) => e.name == 'function_call_evaluated')
            .toList();
        expect(events, hasLength(2));
        expect(events.last.metadata!['status'], equals('error'));
        expect(events.last.metadata!['error_type'], equals('StateError'));
        expect(observer.errors, contains(isA<FormatException>()));
        expect(observer.errors, contains(isA<StateError>()));
        expect(uncaught, contains(isA<StateError>()));
      });

      test(
          'suppresses function_call_evaluated telemetry when bloc is closed '
          'before async functionCall resolves or rejects', () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _TelemetryRecordingObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final resolveCompleter = Completer<Object?>();
        final rejectCompleter = Completer<Object?>();

        final customCatalog = StandardCatalog().copyWith(
          functions: [
            _DeferredFunction(
              name: 'resolveLateFn',
              handler: () => resolveCompleter.future,
            ),
            _DeferredFunction(
              name: 'rejectLateFn',
              handler: () => rejectCompleter.future,
            ),
            ...BasicCatalog.v0_9().functions.values,
          ],
        );

        final bloc1 = A2uiSurfaceBloc(catalogs: [customCatalog]);
        bloc1.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_close_ok',
              catalogId: customCatalog.id,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_close_ok',
              components: const [
                {
                  'id': 'root',
                  'component': 'Column',
                  'children': ['btn_late'],
                },
                {
                  'id': 'btn_late',
                  'component': 'Button',
                  'child': 'txt_late',
                  'action': {
                    'functionCall': {'call': 'resolveLateFn'},
                  },
                },
                {
                  'id': 'txt_late',
                  'component': 'Text',
                  'text': 'Late',
                },
              ],
            ),
          ]),
        );

        bloc1.add(
          const SubmitAction(
            actionName: 'runLate',
            sourceComponentId: 'btn_late',
            surfaceId: 'surf_close_ok',
          ),
        );
        await bloc1.close();
        resolveCompleter.complete('done');
        await pumpEventQueue();

        final bloc2 = A2uiSurfaceBloc(catalogs: [customCatalog]);
        bloc2.add(
          ProcessMessages([
            CreateSurfaceMessage(
              version: 'v0.9',
              surfaceId: 'surf_close_err',
              catalogId: customCatalog.id,
            ),
            UpdateComponentsMessage(
              version: 'v0.9',
              surfaceId: 'surf_close_err',
              components: const [
                {
                  'id': 'root',
                  'component': 'Column',
                  'children': ['btn_late_err'],
                },
                {
                  'id': 'btn_late_err',
                  'component': 'Button',
                  'child': 'txt_late_err',
                  'action': {
                    'functionCall': {'call': 'rejectLateFn'},
                  },
                },
                {
                  'id': 'txt_late_err',
                  'component': 'Text',
                  'text': 'LateErr',
                },
              ],
            ),
          ]),
        );

        bloc2.add(
          const SubmitAction(
            actionName: 'runLateErr',
            sourceComponentId: 'btn_late_err',
            surfaceId: 'surf_close_err',
          ),
        );
        await bloc2.close();
        rejectCompleter.completeError(const FormatException('late-fail'));
        await pumpEventQueue();

        expect(
          observer.telemetry.where((e) => e.name == 'function_call_evaluated'),
          isEmpty,
        );
      });

      test(
          '(Issue #514) recordFunctionCallTelemetry emits ok, error, @call, '
          'and skips when bloc is closed', () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _TelemetryRecordingObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc
          ..recordFunctionCallTelemetry(
            surfaceId: 'surf_bridge',
            sourceComponentId: 'btn_ok',
            callName: 'openUrl',
            latencyMs: 12,
            status: 'ok',
          )
          ..recordFunctionCallTelemetry(
            surfaceId: 'surf_bridge',
            sourceComponentId: 'btn_err',
            callName: '',
            latencyMs: 5,
            status: 'error',
            errorType: 'FormatException',
          );

        final events = observer.telemetry
            .where((e) => e.name == 'function_call_evaluated')
            .toList();
        expect(events, hasLength(2));
        expect(
          events[0].metadata,
          equals(<String, dynamic>{
            'surface_id': 'surf_bridge',
            'source_component_id': 'btn_ok',
            'call': 'openUrl',
            'latency_ms': 12,
            'status': 'ok',
          }),
        );
        expect(
          events[1].metadata,
          equals(<String, dynamic>{
            'surface_id': 'surf_bridge',
            'source_component_id': 'btn_err',
            'latency_ms': 5,
            'status': 'error',
            'error_type': 'FormatException',
          }),
        );
        expect(events[1].metadata!.containsKey('call'), isFalse);

        await bloc.close();
        bloc.recordFunctionCallTelemetry(
          surfaceId: 'surf_bridge',
          sourceComponentId: 'btn_closed',
          callName: 'shouldSkip',
          latencyMs: 0,
          status: 'ok',
        );
        expect(
          observer.telemetry.where((e) => e.name == 'function_call_evaluated'),
          hasLength(2),
        );
      });

      test(
          '(Issue #514) recordFunctionCallTelemetry isolates onTelemetry '
          'Exception to onError without throwing', () {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _TelemetryRecordingObserver(
          onTelemetryException: const FormatException('observer-boom'),
        );
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        bloc.recordFunctionCallTelemetry(
          surfaceId: 'surf_iso',
          sourceComponentId: 'btn_iso',
          callName: 'openUrl',
          latencyMs: 3,
          status: 'ok',
          errorType: '',
        );

        expect(
          observer.telemetry.where((e) => e.name == 'function_call_evaluated'),
          hasLength(1),
        );
        expect(
          observer.telemetry.single.metadata?.containsKey('error_type'),
          isFalse,
        );
        expect(observer.errors, hasLength(1));
        expect(observer.errors.single, isA<FormatException>());
      });
    });

    group('(Issue #559) Fail-closed regex validation and stream error cleanup',
        () {
      test(
          '(Issue #559: F1) SubmitAction fails closed when pattern is '
          'rejected (ReDoS, invalid syntax, oversized, or validator-rejected)',
          () async {
        Future<void> expectPatternFailsClosed(
          String pattern, {
          bool Function(String pattern)? patternValidator,
        }) async {
          final testBloc = A2uiSurfaceBloc(
            patternValidator: patternValidator,
          );
          addTearDown(testBloc.close);

          testBloc
            ..add(
              const ProcessJsonMessage({
                'version': 'v0.9',
                'createSurface': {
                  'surfaceId': 's_fail_closed',
                  'catalogId': minimalCatalogId,
                },
              }),
            )
            ..add(
              ProcessJsonMessage({
                'version': 'v0.9',
                'updateComponents': {
                  'surfaceId': 's_fail_closed',
                  'components': [
                    {
                      'id': 'tf_pattern',
                      'component': 'TextField',
                      'label': 'Code',
                      'value': const {'path': '/code'},
                      'pattern': pattern,
                    },
                  ],
                },
              }),
            )
            ..add(
              const UpdateFormField(
                surfaceId: 's_fail_closed',
                path: '/code',
                value: 'abc123',
              ),
            )
            ..add(
              const SubmitAction(
                surfaceId: 's_fail_closed',
                actionName: 'submit',
                sourceComponentId: 'btn_submit',
              ),
            );

          await Future<void>.microtask(() {});
          final ready = testBloc.value;
          expect(ready, isA<SurfaceReady>());
          final surfaceReady = ready as SurfaceReady;
          expect(surfaceReady.isValid, isFalse);
          expect(surfaceReady.validationErrors, isNotEmpty);
        }

        // ReDoS nested quantifier
        await expectPatternFailsClosed(r'(a+)+$');
        // Invalid regex syntax
        await expectPatternFailsClosed('[');
        // Oversized pattern (> maxValidationPatternLength = 256)
        await expectPatternFailsClosed('a' * 257);
        // Rejected by custom patternValidator
        await expectPatternFailsClosed(
          r'^[a-z]+$',
          patternValidator: (_) => false,
        );
      });

      test(
          '(Issue #559: F2) buffered stream chunks emitted after onData error '
          'do not overwrite SurfaceError with SurfaceReady', () async {
        final previousObserver = BlocSignalObserver.observer;
        final eventCompleted = Completer<void>();
        BlocSignalObserver.observer = _EventCompletedObserver(
          onCompleted: (event) {
            if (event is IngestStream && !eventCompleted.isCompleted) {
              eventCompleted.complete();
            }
          },
        );
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);
        final cancelCompleter = Completer<void>();
        final stream = _BufferedAfterErrorStream(
          catalogId: minimalCatalogId,
          emitOnErrorInstead: false,
          cancelCompleter: cancelCompleter,
        );
        bloc.add(IngestStream(stream));

        await Future.wait<void>([
          cancelCompleter.future,
          eventCompleted.future,
        ]);
        await pumpEventQueue();
        expect(bloc.value, isA<SurfaceError>());
      });

      test(
          '(Issue #559: F2) buffered stream chunks emitted after onError '
          'do not overwrite SurfaceError with SurfaceReady', () async {
        final previousObserver = BlocSignalObserver.observer;
        final eventCompleted = Completer<void>();
        BlocSignalObserver.observer = _EventCompletedObserver(
          onCompleted: (event) {
            if (event is IngestStream && !eventCompleted.isCompleted) {
              eventCompleted.complete();
            }
          },
        );
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);
        final cancelCompleter = Completer<void>();
        final stream = _BufferedAfterErrorStream(
          catalogId: minimalCatalogId,
          emitOnErrorInstead: true,
          cancelCompleter: cancelCompleter,
        );
        bloc.add(IngestStream(stream));

        await Future.wait<void>([
          cancelCompleter.future,
          eventCompleted.future,
        ]);
        await pumpEventQueue();
        expect(bloc.value, isA<SurfaceError>());
      });

      test(
          '(Issue #559: F2) synchronous SurfaceError state listener cannot '
          'overwrite SurfaceError with subsequent chunk or double-cancel',
          () async {
        final previousObserver = BlocSignalObserver.observer;
        final eventCompleted = Completer<void>();
        BlocSignalObserver.observer = _EventCompletedObserver(
          onCompleted: (event) {
            if (event is IngestStream && !eventCompleted.isCompleted) {
              eventCompleted.complete();
            }
          },
        );
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        var cancelCount = 0;
        final controller = StreamController<dynamic>(
          sync: true,
          onCancel: () {
            cancelCount++;
          },
        );
        addTearDown(controller.close);

        var listenerTriggered = false;
        final sub = bloc.state.subscribe((state) {
          if (state is SurfaceError && !listenerTriggered) {
            listenerTriggered = true;
            // Synchronously push a valid chunk while emit(SurfaceError) is
            // unwinding. Because _activeStreamSubscription was already cleared
            // before onError/emit, this chunk must not overwrite SurfaceError.
            controller.add(<String, Object?>{
              'version': 'v0.9',
              'updateComponents': <String, Object?>{
                'surfaceId': 's_sync_err',
                'components': <Object?>[
                  <String, Object?>{
                    'id': 't1',
                    'component': 'Text',
                    'text': 'Overwritten',
                  },
                ],
              },
            });
          }
        });
        addTearDown(sub);

        bloc.add(IngestStream(controller.stream));
        await pumpEventQueue();

        controller
          ..add(<String, Object?>{
            'version': 'v0.9',
            'createSurface': <String, Object?>{
              'surfaceId': 's_sync_err',
              'catalogId': minimalCatalogId,
            },
          })
          ..add('{not valid json');

        await eventCompleted.future;
        await pumpEventQueue();

        expect(listenerTriggered, isTrue);
        expect(bloc.value, isA<SurfaceError>());
        expect(cancelCount, equals(1));
      });

      test(
          '(Issue #559: F2) IngestStream completes without hanging when '
          'StreamSubscription.cancel throws StateError on onError', () async {
        final previousObserver = BlocSignalObserver.observer;
        final eventCompleted = Completer<void>();
        BlocSignalObserver.observer = _EventCompletedObserver(
          onCompleted: (event) {
            if (event is IngestStream && !eventCompleted.isCompleted) {
              eventCompleted.complete();
            }
          },
        );
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final bloc = A2uiSurfaceBloc();
        addTearDown(bloc.close);

        final zoneErrors = <Object>[];
        await runZonedGuarded(
          () async {
            final stream = _ThrowOnCancelErrorStream();
            bloc.add(IngestStream(stream));

            await eventCompleted.future;
            await pumpEventQueue();
          },
          (error, stackTrace) {
            zoneErrors.add(error);
          },
        );

        expect(zoneErrors, contains(isA<StateError>()));
        expect(bloc.value, isA<SurfaceError>());
      });
    });
  });
}

class _CustomCancelStream<T> extends Stream<T> {
  _CustomCancelStream({required this.onCancel});

  final FutureOr<void> Function() onCancel;

  @override
  StreamSubscription<T> listen(
    void Function(T event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return _CustomCancelSubscription<T>(onCancel);
  }
}

class _CustomCancelSubscription<T> implements StreamSubscription<T> {
  _CustomCancelSubscription(this._onCancel);

  final FutureOr<void> Function() _onCancel;

  @override
  Future<void> cancel() async => await _onCancel();

  @override
  Future<E> asFuture<E>([E? futureValue]) => Completer<E>().future;

  @override
  bool get isPaused => false;

  @override
  void onData(void Function(T data)? handleData) {}

  @override
  void onDone(void Function()? handleDone) {}

  @override
  void onError(Function? handleError) {}

  @override
  void pause([Future<void>? resumeSignal]) {}

  @override
  void resume() {}
}

class _BufferedAfterErrorStream extends Stream<dynamic> {
  _BufferedAfterErrorStream({
    required this.catalogId,
    required this.emitOnErrorInstead,
    Completer<void>? cancelCompleter,
  }) : cancelCompleter = cancelCompleter ?? Completer<void>();

  final String catalogId;
  final bool emitOnErrorInstead;
  final Completer<void> cancelCompleter;

  @override
  StreamSubscription<dynamic> listen(
    void Function(dynamic event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final sub =
        _CustomCancelSubscription<dynamic>(() => cancelCompleter.future);

    scheduleMicrotask(() {
      onData?.call(<String, Object?>{
        'version': 'v0.9',
        'createSurface': <String, Object?>{
          'surfaceId': 's_err_race',
          'catalogId': catalogId,
        },
      });
      if (emitOnErrorInstead) {
        (onError as void Function(Object, StackTrace)?)?.call(
          const FormatException('stream failure'),
          StackTrace.current,
        );
      } else {
        // Malformed chunk triggers onData catch -> SurfaceError
        onData?.call('{not valid json');
      }
      // Buffered chunk arrives before async cancel() completes
      onData?.call(<String, Object?>{
        'version': 'v0.9',
        'updateComponents': <String, Object?>{
          'surfaceId': 's_err_race',
          'components': <Object?>[
            <String, Object?>{
              'id': 't1',
              'component': 'Text',
              'text': 'Recovered',
            },
          ],
        },
      });
      if (!cancelCompleter.isCompleted) {
        cancelCompleter.complete();
      }
    });

    return sub;
  }
}

class _ThrowOnCancelErrorStream extends Stream<dynamic> {
  @override
  StreamSubscription<dynamic> listen(
    void Function(dynamic event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final sub = _CustomCancelSubscription<dynamic>(
      () => throw StateError('cancel failed'),
    );
    scheduleMicrotask(() {
      (onError as void Function(Object, StackTrace)?)?.call(
        const FormatException('stream failure'),
        StackTrace.current,
      );
    });
    return sub;
  }
}

class _EventCompletedObserver extends BlocSignalObserver {
  _EventCompletedObserver({required this.onCompleted});

  final void Function(Object? event) onCompleted;

  @override
  void onEventCompleted(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEventCompleted(bloc, event);
    onCompleted(event);
  }
}

class _TelemetryRecord {
  const _TelemetryRecord({
    required this.name,
    this.event,
    this.metadata,
  });

  final String name;
  final Object? event;
  final Map<String, dynamic>? metadata;
}

class _TelemetryRecordingObserver extends BlocSignalObserver {
  _TelemetryRecordingObserver({this.onTelemetryException});

  final Exception? onTelemetryException;
  final List<_TelemetryRecord> telemetry = <_TelemetryRecord>[];
  final List<Object> errors = <Object>[];

  @override
  void onTelemetry(
    BlocSignalBase<dynamic> bloc,
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {
    super.onTelemetry(bloc, name, event: event, metadata: metadata);
    telemetry
        .add(_TelemetryRecord(name: name, event: event, metadata: metadata));
    if (onTelemetryException != null) {
      throw onTelemetryException!;
    }
  }

  @override
  void onError(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(bloc, error, stackTrace);
    errors.add(error);
  }
}

class _DeferredFunction extends FunctionImplementation {
  _DeferredFunction({
    required super.name,
    required this.handler,
  }) : super(
          returnType: A2uiReturnType.string,
          argumentSchema: Schema.object(
            properties: {},
            additionalProperties: true,
          ),
        );

  final FutureOr<Object?> Function() handler;

  @override
  Object? execute(
    Map<String, Object?> args,
    DataContext context, [
    CancellationSignal? cancellationSignal,
  ]) {
    return handler();
  }
}
