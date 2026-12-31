import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_genui/bloc_signals_genui.dart' show A2uiMessage;
import 'package:bloc_signals_genui/src/a2ui_action_response.dart';
import 'package:bloc_signals_genui/src/a2ui_form_validator.dart';
import 'package:bloc_signals_genui/src/a2ui_message_parser.dart';
import 'package:bloc_signals_genui/src/a2ui_surface_engine.dart';
import 'package:bloc_signals_genui/src/a2ui_surface_event.dart';
import 'package:bloc_signals_genui/src/a2ui_surface_state.dart';
import 'package:bloc_signals_genui/src/standard_catalog.dart';
import 'package:meta/meta.dart';

/// A pure-Dart reactive state container that bridges Google's A2UI declarative
/// protocol with [BlocSignal] architecture.
///
/// Features:
/// - Ingests streaming A2UI JSON chunks outside the UI layer with `restartable()`
///   concurrency protection.
/// - Emits synchronous, sealed [A2uiSurfaceState]s for glitch-free UI rendering.
/// - Provides 0ms synchronous form updates directly against `a2ui_core`'s [DataModel].
/// - Validates form inputs before submitting and packaging structured [A2uiActionResponse]
///   tool call results for agent context turns.
class A2uiSurfaceBloc extends BlocSignal<A2uiSurfaceEvent, A2uiSurfaceState> {
  /// Creates an [A2uiSurfaceBloc].
  ///
  /// If [catalogs] is omitted, defaults to registering [StandardCatalog],
  /// [BasicCatalog.v0_9], and [BasicCatalog.v1_0].
  /// [maxSurfaces] defaults to [defaultMaxSurfaces] (`20`) and enforces bounded
  /// Least-Recently-Used (LRU) eviction of inactive surfaces when the number of
  /// tracked surfaces exceeds [maxSurfaces] (must be greater than `0` when
  /// non-null). Pass `maxSurfaces: null` to explicitly opt out of eviction.
  /// [maxResponseHistory] (defaults to `100`, must be greater than or equal to
  /// `0`) bounds the number of submitted [A2uiActionResponse] items buffered in
  /// memory for replay to late [actionResponses] subscribers.
  ///
  /// If [outboundListener] is provided, it receives every outbound
  /// [RendererToAgentMessage] produced by the RPC layer (such as
  /// [CallAgentFunctionMessage] and [RendererFunctionResponseMessage]) in
  /// addition to broadcasting on [outboundMessages].
  /// [defaultRpcTimeout] (defaults to `const Duration(seconds: 30)`) sets the
  /// default timeout for outbound [callAgentFunction] requests.
  /// [validationConfig] configures optional graph-level checks enforced by the
  /// underlying [MessageProcessor] and defaults to [ValidationConfig.relaxed].
  /// Pass `validationConfig: null` to disable graph-level validation.
  /// When [reportErrorsOnly] is `true`, [MessageProcessor.processMessages] emits
  /// mapped [ErrorMessage]s instead of throwing [A2uiError]s.
  /// When [unifiedOutbound] is `true`, outbound actions are also forwarded to
  /// [outboundMessages] as [ActionMessage] envelopes.
  /// [maxAgentCallCacheEntries] (defaults to `256`) bounds settled agent
  /// function call responses retained per surface.
  /// [maxChunkLength] (defaults to `1048576` characters, must be greater than
  /// `0`) bounds the maximum character length of a single incoming stream chunk.
  /// [maxMessagesPerBatch] (defaults to `256`, must be greater than `0`) bounds
  /// the maximum number of messages processed in a single batch or JSON array
  /// chunk.
  /// [maxComponentsPerSurface] (defaults to `2000`, must be greater than `0`)
  /// bounds the maximum number of components retained on a single surface.
  /// [patternValidator] optionally overrides the built-in ReDoS safety check
  /// for component validation `pattern` and `validationRegexp` strings.
  ///
  /// When [SubmitAction] or a `NodeAction`-bound UI button (bridged via
  /// [recordFunctionCallTelemetry]) targets a local `functionCall`, `call`, or
  /// `@call` action, this bloc emits an operational telemetry event named
  /// `'function_call_evaluated'` via [emitTelemetry] with `event` set to the
  /// [SubmitAction] (or `null` for `NodeAction` bridges) and `metadata`
  /// containing `surface_id`, `source_component_id`, optional `call` (from
  /// `call` or `@call`), `latency_ms`, `status` (`'ok'` or `'error'`), and
  /// `error_type` (on failure). Sensitive `args` payloads and raw error messages
  /// are omitted.
  ///
  /// ```dart
  /// final bloc = A2uiSurfaceBloc(
  ///   maxSurfaces: 10,
  ///   maxResponseHistory: 50,
  /// );
  /// ```
  A2uiSurfaceBloc({
    List<Catalog<ComponentApi, FunctionImplementation>>? catalogs,
    this.maxSurfaces = defaultMaxSurfaces,
    this.maxResponseHistory = 100,
    OutboundMessageListener? outboundListener,
    this.defaultRpcTimeout = const Duration(seconds: 30),
    this.validationConfig = ValidationConfig.relaxed,
    this.reportErrorsOnly = false,
    this.unifiedOutbound = false,
    this.maxAgentCallCacheEntries = 256,
    this.maxChunkLength = 1048576,
    this.maxMessagesPerBatch = 256,
    this.maxComponentsPerSurface = 2000,
    this.patternValidator,
  })  : assert(
          maxSurfaces == null || maxSurfaces > 0,
          'maxSurfaces must be null or greater than 0.',
        ),
        assert(
          maxResponseHistory >= 0,
          'maxResponseHistory must be greater than or equal to 0.',
        ),
        assert(
          maxChunkLength > 0,
          'maxChunkLength must be greater than 0.',
        ),
        assert(
          maxMessagesPerBatch > 0,
          'maxMessagesPerBatch must be greater than 0.',
        ),
        assert(
          maxComponentsPerSurface > 0,
          'maxComponentsPerSurface must be greater than 0.',
        ),
        _userOutboundListener = outboundListener,
        catalogs = catalogs ??
            [
              StandardCatalog(),
              BasicCatalog.v0_9(),
              BasicCatalog.v1_0(),
            ],
        super(initialState: const SurfaceInitial()) {
    _processor = MessageProcessor<ComponentApi>(
      catalogs: this.catalogs,
      outboundListener: _handleOutboundRpcMessage,
      defaultTimeout: defaultRpcTimeout,
      validationConfig: validationConfig,
      reportErrorsOnly: reportErrorsOnly,
      unifiedOutbound: unifiedOutbound,
      maxAgentCallCacheEntries: maxAgentCallCacheEntries,
    );
    _formValidator = A2uiFormValidator(patternValidator: patternValidator);
    _messageParser = A2uiMessageParser(
      maxChunkLength: maxChunkLength,
      maxMessagesPerBatch: maxMessagesPerBatch,
      maxComponentsPerSurface: maxComponentsPerSurface,
    );
    _engine = A2uiSurfaceEngine(
      processor: _processor,
      formValidator: _formValidator,
      maxSurfaces: maxSurfaces,
      maxResponseHistory: maxResponseHistory,
      onError: onError,
    );

    on<IngestStream>(
      _onIngestStream,
      transformer: restartable(),
    );
    on<ProcessMessage>(_onProcessMessage);
    on<ProcessJsonMessage>(_onProcessJsonMessage);
    on<ProcessMessages>(_onProcessMessages);
    on<StreamCompleted>(_onStreamCompleted);
    on<UpdateFormField>(_onUpdateFormField);
    on<SubmitAction>(_onSubmitAction);
    on<CancelSubmission>(_onCancelSubmission);
    on<CompleteAction>(_onCompleteAction);
    on<SelectSurface>(_onSelectSurface);
    on<CloseSurface>(_onCloseSurface);
    on<ResetSurface>(_onResetSurface);
  }

  /// Default maximum number of surfaces retained in memory before evicting the
  /// least-recently-used inactive surface.
  ///
  /// ```dart
  /// final bloc = A2uiSurfaceBloc();
  /// assert(bloc.maxSurfaces == A2uiSurfaceBloc.defaultMaxSurfaces);
  /// ```
  static const int defaultMaxSurfaces = 20;

  /// Maximum permitted character length for a component `pattern` or
  /// `validationRegexp` string before it is rejected as potentially unsafe.
  ///
  /// ```dart
  /// const limit = A2uiSurfaceBloc.maxValidationPatternLength; // 256
  /// ```
  static const int maxValidationPatternLength =
      A2uiFormValidator.maxValidationPatternLength;

  /// Maximum permitted character length for a string form field value evaluated
  /// against a regular expression validation pattern.
  ///
  /// ```dart
  /// const limit = A2uiSurfaceBloc.maxValidationInputLength; // 2048
  /// ```
  static const int maxValidationInputLength =
      A2uiFormValidator.maxValidationInputLength;

  /// Returns the current number of entries in the validation regular expression
  /// cache.
  @visibleForTesting
  static int get debugRegexCacheSize => A2uiFormValidator.debugRegexCacheSize;

  /// Clears all cached validation regular expressions.
  @visibleForTesting
  static void clearRegexCache() => A2uiFormValidator.clearRegexCache();

  /// The active component catalogs registered with this surface bloc.
  final List<Catalog<ComponentApi, FunctionImplementation>> catalogs;

  /// Optional maximum number of surfaces to retain in memory before evicting
  /// the least-recently-used inactive surface.
  ///
  /// Defaults to [defaultMaxSurfaces] (`20`). When explicitly set to `null`,
  /// surface count is unbounded.
  final int? maxSurfaces;

  /// Maximum number of submitted [A2uiActionResponse] instances retained in
  /// memory for replay to late subscribers on [actionResponses].
  ///
  /// Defaults to `100`. When set to `0`, historical replay buffering is
  /// disabled while live broadcast delivery remains active.
  ///
  /// ```dart
  /// final bloc = A2uiSurfaceBloc(maxResponseHistory: 25);
  /// print(bloc.maxResponseHistory); // 25
  /// ```
  final int maxResponseHistory;

  /// Default timeout for outbound [callAgentFunction] requests when
  /// [CallOptions.timeout] is omitted.
  ///
  /// Defaults to `const Duration(seconds: 30)`.
  ///
  /// ```dart
  /// final bloc = A2uiSurfaceBloc(
  ///   defaultRpcTimeout: const Duration(seconds: 15),
  /// );
  /// print(bloc.defaultRpcTimeout.inSeconds); // 15
  /// ```
  final Duration defaultRpcTimeout;

  /// Optional graph-level validation rules applied by the underlying
  /// [MessageProcessor].
  ///
  /// Defaults to [ValidationConfig.relaxed]. Pass `null` to opt out.
  final ValidationConfig? validationConfig;

  /// Whether [MessageProcessor.processMessages] emits mapped [ErrorMessage]s
  /// instead of rethrowing [A2uiError]s.
  final bool reportErrorsOnly;

  /// Whether surface actions are also forwarded to [outboundMessages] as
  /// [ActionMessage] envelopes.
  final bool unifiedOutbound;

  /// Maximum number of settled agent function call responses cached per surface.
  final int maxAgentCallCacheEntries;

  /// Maximum character length permitted for a single raw string chunk in
  /// [IngestStream].
  ///
  /// Defaults to `1048576` (1 MiB of UTF-16 code units).
  final int maxChunkLength;

  /// Maximum number of messages permitted in a single [ProcessMessages] batch
  /// or decoded JSON array chunk.
  ///
  /// Defaults to `256`.
  final int maxMessagesPerBatch;

  /// Maximum number of components permitted on a single surface.
  ///
  /// Defaults to `2000`.
  final int maxComponentsPerSurface;

  /// Optional callback that overrides the built-in ReDoS safety heuristic for
  /// form validation `pattern` and `validationRegexp` strings.
  ///
  /// When provided, patterns exceeding [maxValidationPatternLength] are still
  /// rejected before invoking this callback, and compiled patterns bypass the
  /// shared static cache so custom policies do not affect other instances.
  ///
  /// ```dart
  /// final bloc = A2uiSurfaceBloc(
  ///   patternValidator: (pattern) => !pattern.contains('forbidden'),
  /// );
  /// ```
  final bool Function(String pattern)? patternValidator;

  final OutboundMessageListener? _userOutboundListener;

  late final MessageProcessor<ComponentApi> _processor;
  late final A2uiFormValidator _formValidator;
  late final A2uiMessageParser _messageParser;
  late final A2uiSurfaceEngine _engine;

  /// Internal reactive signal tracking the primary active surface ID.
  final Signal<String?> _activeSurfaceIdSignal = signal<String?>(null);

  /// Reactive read-only signal exposing the currently active surface identifier.
  ///
  /// Updates synchronously in 0ms whenever a surface is created, selected via
  /// [SelectSurface], closed via [CloseSurface], deleted via
  /// [DeleteSurfaceMessage], or reset via [ResetSurface].
  ///
  /// ```dart
  /// final activeId = surfaceBloc.activeSurfaceId.value;
  /// ```
  ReadonlySignal<String?> get activeSurfaceId => _activeSurfaceIdSignal;

  /// Convenience getter returning the current raw value of [activeSurfaceId].
  ///
  /// ```dart
  /// final currentId = surfaceBloc.activeSurfaceIdValue;
  /// ```
  String? get activeSurfaceIdValue => _activeSurfaceIdSignal.value;

  String? get _activeSurfaceId => _activeSurfaceIdSignal.value;

  set _activeSurfaceId(String? value) {
    _activeSurfaceIdSignal.value = value;
  }

  @override
  void onChange(Change<A2uiSurfaceState> change) {
    final nextState = change.nextState;
    if (nextState is SurfaceInitial) {
      _activeSurfaceId = null;
    } else if (nextState.surfaceId != null) {
      _activeSurfaceId = nextState.surfaceId;
    }
    super.onChange(change);
  }

  /// Returns an unmodifiable list of all surface identifiers currently discovered
  /// and registered in the underlying message processor.
  List<String> get availableSurfaceIds => _engine.availableSurfaceIds;

  /// Returns a [SurfaceReady] snapshot for [surfaceId] if it exists in the
  /// message processor, or `null` if the surface has not been created.
  SurfaceReady? getSurfaceReady(String surfaceId) =>
      _engine.getSurfaceReady(surfaceId);

  /// Stream of validated [A2uiActionResponse] objects ready for upstream tool calls.
  ///
  /// Buffers past responses so that subscribers attaching after an action is dispatched
  /// still receive previously emitted action responses without races.
  Stream<A2uiActionResponse> get actionResponses => _engine.actionResponses;

  /// The underlying [MessageProcessor] maintaining the A2UI surface graph.
  MessageProcessor<ComponentApi> get processor => _processor;

  /// The bidirectional [RpcHandler] coordinating function calls between the
  /// renderer and the agent.
  ///
  /// ```dart
  /// final bloc = A2uiSurfaceBloc();
  /// print(bloc.rpc.pendingCallCount); // 0
  /// ```
  RpcHandler get rpc => _processor.rpc;

  FutureOr<void> _handleOutboundRpcMessage(RendererToAgentMessage message) {
    _engine.recordOutboundMessage(message);
    return _userOutboundListener?.call(message);
  }

  /// Unmodifiable snapshot of buffered outbound [RendererToAgentMessage] items
  /// (bounded by [maxResponseHistory]).
  ///
  /// ```dart
  /// final bloc = A2uiSurfaceBloc();
  /// print(bloc.outboundMessageHistory.isEmpty); // true
  /// ```
  List<RendererToAgentMessage> get outboundMessageHistory =>
      _engine.unmodifiableOutboundMessageHistory;

  /// Stream of outbound [RendererToAgentMessage] envelopes (such as
  /// [CallAgentFunctionMessage] and [RendererFunctionResponseMessage]) emitted
  /// by the RPC layer.
  ///
  /// Replays buffered [outboundMessageHistory] to new subscribers before
  /// forwarding live broadcast messages so synchronous RPC replies are never
  /// missed.
  ///
  /// ```dart
  /// final bloc = A2uiSurfaceBloc();
  /// final sub = bloc.outboundMessages.listen((msg) {
  ///   print(msg.toJson());
  /// });
  /// await sub.cancel();
  /// ```
  Stream<RendererToAgentMessage> get outboundMessages =>
      _engine.outboundMessages;

  /// Sends [call] to the agent on behalf of [surfaceId] and completes when the
  /// matching [AgentFunctionResponseMessage] arrives via [ProcessMessage],
  /// [ProcessJsonMessage], [ProcessMessages], or [IngestStream].
  ///
  /// ```dart
  /// final bloc = A2uiSurfaceBloc();
  /// final future = bloc.callAgentFunction(
  ///   'surf-1',
  ///   FunctionCall(call: 'fetchWeather', args: const {'city': 'Portland'}),
  /// );
  /// ```
  Future<Object?> callAgentFunction(
    String surfaceId,
    FunctionCall call, {
    CallOptions? options,
  }) =>
      _processor.callAgentFunction(surfaceId, call, options: options);

  Future<void> _onIngestStream(
    IngestStream event,
    void Function(A2uiSurfaceState) emit,
  ) async {
    if (isClosed || _engine.isClosing) return;

    var messageCount = 0;
    emit(
      SurfaceStreaming(
        surfaceId: _activeSurfaceId,
        messageCount: messageCount,
      ),
    );

    final oldSub = _engine.activeStreamSubscription;
    _engine.activeStreamSubscription = null;
    final oldCompleter = _engine.activeStreamCompleter;
    _engine.activeStreamCompleter = null;
    if (oldCompleter != null && !oldCompleter.isCompleted) {
      oldCompleter.complete();
    }

    final completer = Completer<void>();
    _engine.activeStreamCompleter = completer;

    late final StreamSubscription<dynamic> subscription;
    try {
      subscription = event.stream.listen(
        (chunk) {
          if (isClosed ||
              _engine.isClosing ||
              !identical(_engine.activeStreamSubscription, subscription)) {
            unawaited(_engine.safeCancel(subscription));
            if (!completer.isCompleted) completer.complete();
            return;
          }

          try {
            final messages = _messageParser.parseChunkToMessages(chunk);
            if (messages.isNotEmpty) {
              _messageParser.enforceIngestionBudgets(
                messages,
                getSurface: _processor.model.getSurface,
              );
              _activeSurfaceId = _engine.preProcessMessages(
                messages,
                activeSurfaceId: _activeSurfaceId,
              );
              _processor.processMessages(messages);
              _engine.enforceMaxSurfacesBound(_activeSurfaceId);
              messageCount += messages.length;
              _engine.messageCount += messages.length;

              _emitSurfaceSnapshot(emit, messageCount: messageCount);
            }
            // Intentional `on Object catch` (SCAR-ERR-02): report stream chunk
            // failures to `onError`, emit `SurfaceError`, clean up active stream
            // completer/pointer, and rethrow only fatal VM errors.
          } on Object catch (error, stackTrace) {
            final isActive =
                identical(_engine.activeStreamSubscription, subscription);
            if (isActive) {
              _engine.activeStreamSubscription = null;
            }
            onError(error, stackTrace);
            if (!isClosed && !_engine.isClosing && isActive) {
              emit(
                SurfaceError(
                  error: error,
                  stackTrace: stackTrace,
                  surfaceId: _activeSurfaceId,
                ),
              );
            }
            unawaited(_engine.safeCancel(subscription));
            if (!completer.isCompleted) completer.complete();
            if (A2uiSurfaceEngine.isFatalVmError(error)) rethrow;
          }
        },
        onError: (Object error, StackTrace stackTrace) async {
          final isActive =
              identical(_engine.activeStreamSubscription, subscription);
          if (isActive) {
            _engine.activeStreamSubscription = null;
          }
          onError(error, stackTrace);
          if (!isClosed && !_engine.isClosing && isActive) {
            emit(
              SurfaceError(
                error: error,
                stackTrace: stackTrace,
                surfaceId: _activeSurfaceId,
              ),
            );
          }
          try {
            await _engine.safeCancel(subscription);
          } finally {
            if (!completer.isCompleted) completer.complete();
          }
          if (A2uiSurfaceEngine.isFatalVmError(error) || error is StateError) {
            Error.throwWithStackTrace(error, stackTrace);
          }
        },
        onDone: () {
          if (identical(_engine.activeStreamSubscription, subscription)) {
            _engine.activeStreamSubscription = null;
            if (!isClosed && !_engine.isClosing) {
              _emitSurfaceSnapshot(emit, messageCount: messageCount);
            }
          }
          if (!completer.isCompleted) completer.complete();
        },
        cancelOnError: true,
      );
      _engine.activeStreamSubscription = subscription;
      // Intentional `on Object catch` (SCAR-ERR-02): complete stream completer
      // and report subscription setup failure to `onError` before rethrowing.
    } on Object catch (e, st) {
      if (!completer.isCompleted) completer.complete();
      _engine.activeStreamCompleter = null;
      onError(e, st);
      rethrow;
    } finally {
      await _engine.safeCancel(oldSub);
    }

    if (isClosed ||
        _engine.isClosing ||
        !identical(_engine.activeStreamSubscription, subscription)) {
      return;
    }

    await completer.future;
  }

  FutureOr<void> _onProcessMessage(
    ProcessMessage event,
    void Function(A2uiSurfaceState) emit,
  ) {
    try {
      final message = _messageParser.normalizeMessage(event.message);
      _applyProcessedMessages([message], emit);
      // Intentional `on Object catch` (SCAR-ERR-02): report to `onError` and
      // rethrow only fatal VM errors via `isFatalVmError(error)` before
      // emitting `SurfaceError` for recoverable exceptions and type mismatches.
    } on Object catch (error, stackTrace) {
      onError(error, stackTrace);
      if (A2uiSurfaceEngine.isFatalVmError(error)) rethrow;
      emit(
        SurfaceError(
          error: error,
          stackTrace: stackTrace,
          surfaceId: _activeSurfaceId,
        ),
      );
    }
  }

  FutureOr<void> _onProcessJsonMessage(
    ProcessJsonMessage event,
    void Function(A2uiSurfaceState) emit,
  ) {
    try {
      final message =
          A2uiMessage.fromJson(_messageParser.normalizeJson(event.json));
      _applyProcessedMessages([message], emit);
      // Intentional `on Object catch` (SCAR-ERR-02): report to `onError` and
      // rethrow only fatal VM errors via `isFatalVmError(error)` before
      // emitting `SurfaceError` for recoverable exceptions and type mismatches.
    } on Object catch (error, stackTrace) {
      onError(error, stackTrace);
      if (A2uiSurfaceEngine.isFatalVmError(error)) rethrow;
      emit(
        SurfaceError(
          error: error,
          stackTrace: stackTrace,
          surfaceId: _activeSurfaceId,
        ),
      );
    }
  }

  FutureOr<void> _onProcessMessages(
    ProcessMessages event,
    void Function(A2uiSurfaceState) emit,
  ) {
    try {
      if (event.messages.length > maxMessagesPerBatch) {
        throw FormatException(
          'Message batch length ${event.messages.length} exceeds '
          'maxMessagesPerBatch ($maxMessagesPerBatch).',
        );
      }
      final normalizedMessages =
          event.messages.map(_messageParser.normalizeMessage).toList();
      _applyProcessedMessages(normalizedMessages, emit);
      // Intentional `on Object catch` (SCAR-ERR-02): report to `onError` and
      // rethrow only fatal VM errors via `isFatalVmError(error)` before
      // emitting `SurfaceError` for recoverable exceptions and type mismatches.
    } on Object catch (error, stackTrace) {
      onError(error, stackTrace);
      if (A2uiSurfaceEngine.isFatalVmError(error)) rethrow;
      emit(
        SurfaceError(
          error: error,
          stackTrace: stackTrace,
          surfaceId: _activeSurfaceId,
        ),
      );
    }
  }

  void _applyProcessedMessages(
    List<A2uiMessage> messages,
    void Function(A2uiSurfaceState) emit,
  ) {
    _messageParser.enforceIngestionBudgets(
      messages,
      getSurface: _processor.model.getSurface,
    );
    _activeSurfaceId = _engine.preProcessMessages(
      messages,
      activeSurfaceId: _activeSurfaceId,
    );
    _processor.processMessages(messages);
    _engine.enforceMaxSurfacesBound(_activeSurfaceId);
    _engine.messageCount += messages.length;
    _emitSurfaceSnapshot(emit);
  }

  void _onStreamCompleted(
    StreamCompleted event,
    void Function(A2uiSurfaceState) emit,
  ) {
    if (event.surfaceId != null) {
      _activeSurfaceId = event.surfaceId;
      _engine.touchSurface(event.surfaceId!);
    }
    final targetId = _activeSurfaceId;
    if (targetId != null) {
      _engine.bumpSurfaceVersion(targetId);
    }
    _emitSurfaceSnapshot(emit);
  }

  void _onUpdateFormField(
    UpdateFormField event,
    void Function(A2uiSurfaceState) emit,
  ) {
    final surfaceId = event.surfaceId ?? _activeSurfaceId;
    if (surfaceId == null) return;

    final surface = _processor.model.getSurface(surfaceId);
    if (surface == null) return;

    // Synchronous data model mutation with batching
    batch(() {
      surface.dataModel.set(event.path, event.value);
    });
    _engine.touchSurface(surfaceId);
    _engine.bumpSurfaceVersion(surfaceId);

    _emitSurfaceSnapshot(emit);
  }

  FutureOr<void> _onSubmitAction(
    SubmitAction event,
    void Function(A2uiSurfaceState) emit,
  ) {
    final surfaceId = event.surfaceId ?? _activeSurfaceId;
    if (surfaceId == null) {
      emit(
        SurfaceError(
          error: StateError('Cannot submit action: no surface is active.'),
        ),
      );
      return null;
    }

    final surface = _processor.model.getSurface(surfaceId);
    if (surface == null) {
      emit(
        SurfaceError(
          error: StateError(
            'Cannot submit action: surface "$surfaceId" not found.',
          ),
          surfaceId: surfaceId,
        ),
      );
      return null;
    }

    _engine.touchSurface(surfaceId);

    final sourceComponent =
        surface.componentsModel.get(event.sourceComponentId);
    final dataContext = ComponentContext(
      surface,
      sourceComponent ??
          ComponentModel(event.sourceComponentId, 'Button', const {}),
    ).dataContext;

    if (sourceComponent != null) {
      final rawAction = sourceComponent.properties['action'];
      if (rawAction is Map) {
        final Object? fc = rawAction['functionCall'] is Map
            ? rawAction['functionCall']
            : rawAction;
        if (fc is Map && dataContext.isFunctionCall(fc)) {
          return _evaluateFunctionCall(dataContext, fc, event, surfaceId);
        }
      }
    }

    // Capture form values and enforce validation contract synchronously.
    final formValues = _formValidator.extractFormData(surface);
    final validationErrors = _formValidator.validateForm(surface, formValues);
    if (validationErrors.isNotEmpty) {
      final version = _engine.bumpSurfaceVersion(surfaceId);
      emit(
        SurfaceReady(
          surfaceId: surfaceId,
          surface: surface,
          availableSurfaceIds: availableSurfaceIds,
          formValues: formValues,
          isValid: false,
          validationErrors: validationErrors,
          version: version,
        ),
      );
      return null;
    }

    void dispatchResolvedContext(Map<String, dynamic> resolvedContext) {
      if (isClosed || _engine.isClosing) return;
      final response = A2uiActionResponse(
        actionName: event.actionName,
        surfaceId: surfaceId,
        sourceComponentId: event.sourceComponentId,
        timestamp: DateTime.now(),
        formData: formValues,
        context: resolvedContext,
      );

      emit(
        SurfaceSubmitting(
          surfaceId: surfaceId,
          actionName: event.actionName,
          sourceComponentId: event.sourceComponentId,
          payload: response.toToolResult(),
        ),
      );

      _engine.recordActionResponse(response);
    }

    if (event.context.isEmpty) {
      dispatchResolvedContext(event.context);
      return null;
    }

    final resolvedOrFuture =
        dataContext.withUserActivation().resolveActionAsync({
      'event': {
        'name': event.actionName,
        'context': event.context,
      },
    });

    if (resolvedOrFuture is Future<Map<String, dynamic>?>) {
      return resolvedOrFuture.then((resolved) {
        if (!identical(_processor.model.getSurface(surfaceId), surface)) {
          return;
        }
        final ctx = _extractResolvedEventContext(resolved) ?? event.context;
        dispatchResolvedContext(ctx);
      });
    }

    final ctx = _extractResolvedEventContext(resolvedOrFuture) ?? event.context;
    dispatchResolvedContext(ctx);
    return null;
  }

  Map<String, dynamic>? _extractResolvedEventContext(
    Map<String, dynamic>? resolved,
  ) {
    if (resolved == null) return null;
    final eventMap = resolved['event'];
    if (eventMap is Map) {
      final ctx = eventMap['context'];
      if (ctx is Map) return Map<String, dynamic>.from(ctx);
    }
    return null;
  }

  /// Records operational telemetry (`'function_call_evaluated'`) for a local
  /// `functionCall` action evaluated outside [SubmitAction] (for example,
  /// via a [NodeAction] closure in Flutter or Jaspr).
  ///
  /// Drops the telemetry event silently when this bloc is closing or closed.
  ///
  /// ```dart
  /// bloc.recordFunctionCallTelemetry(
  ///   surfaceId: 'surface_1',
  ///   sourceComponentId: 'btn_1',
  ///   callName: 'openUrl',
  ///   latencyMs: 4,
  ///   status: 'ok',
  /// );
  /// ```
  void recordFunctionCallTelemetry({
    required String surfaceId,
    required String sourceComponentId,
    required int latencyMs,
    required String status,
    String? callName,
    String? errorType,
  }) {
    _emitFunctionCallTelemetry(
      surfaceId: surfaceId,
      sourceComponentId: sourceComponentId,
      callName: callName,
      latencyMs: latencyMs,
      status: status,
      errorType: errorType,
    );
  }

  void _emitFunctionCallTelemetry({
    required String surfaceId,
    required String sourceComponentId,
    required int latencyMs,
    required String status,
    Object? callName,
    Object? event,
    String? errorType,
  }) {
    if (isClosed || _engine.isClosing) return;
    emitTelemetry(
      'function_call_evaluated',
      event: event,
      metadata: <String, dynamic>{
        'surface_id': surfaceId,
        'source_component_id': sourceComponentId,
        if (callName is String && callName.isNotEmpty) 'call': callName,
        'latency_ms': latencyMs,
        'status': status,
        if (errorType != null && errorType.isNotEmpty) 'error_type': errorType,
      },
    );
  }

  Future<void> _evaluateFunctionCall(
    DataContext dataContext,
    Map<dynamic, dynamic> fc,
    SubmitAction event,
    String surfaceId,
  ) async {
    final stopwatch = Stopwatch()..start();
    final Object? callName = fc['call'] ?? fc['@call'];

    void emitOutcome({required String status, String? errorType}) {
      stopwatch.stop();
      _emitFunctionCallTelemetry(
        surfaceId: surfaceId,
        sourceComponentId: event.sourceComponentId,
        callName: callName,
        latencyMs: stopwatch.elapsedMilliseconds,
        status: status,
        event: event,
        errorType: errorType,
      );
    }

    try {
      await dataContext
          .withUserActivation()
          .evaluateFunctionCall(Map<String, dynamic>.from(fc));
    } on Object catch (error) {
      // SCAR-ERR-02: Justified exception: record failure telemetry before rethrowing.
      emitOutcome(
        status: 'error',
        errorType: error.runtimeType.toString(),
      );
      rethrow;
    }

    emitOutcome(status: 'ok');
  }

  void _onCancelSubmission(
    CancelSubmission event,
    void Function(A2uiSurfaceState) emit,
  ) {
    _emitRecoveredSubmissionState(
      surfaceId: event.surfaceId,
      error: event.error,
      emit: emit,
    );
  }

  void _onCompleteAction(
    CompleteAction event,
    void Function(A2uiSurfaceState) emit,
  ) {
    _emitRecoveredSubmissionState(
      surfaceId: event.surfaceId,
      error: event.error,
      emit: emit,
    );
  }

  void _emitRecoveredSubmissionState({
    required String? surfaceId,
    required String? error,
    required void Function(A2uiSurfaceState) emit,
  }) {
    final targetSurfaceId = surfaceId ?? activeSurfaceIdValue;
    if (targetSurfaceId == null) return;

    final surface = _processor.model.getSurface(targetSurfaceId);
    if (surface == null) return;

    _engine.touchSurface(targetSurfaceId);
    final formValues = _formValidator.extractFormData(surface);
    final formErrors = _formValidator.validateForm(surface, formValues);
    final validationErrors = List<String>.from(formErrors);
    if (error != null && error.trim().isNotEmpty) {
      final trimmed = error.trim();
      if (!validationErrors.contains(trimmed)) {
        validationErrors.add(trimmed);
      }
    }

    final version = _engine.bumpSurfaceVersion(targetSurfaceId);
    emit(
      SurfaceReady(
        surfaceId: targetSurfaceId,
        surface: surface,
        availableSurfaceIds: availableSurfaceIds,
        formValues: formValues,
        isValid: validationErrors.isEmpty,
        validationErrors: validationErrors,
        version: version,
      ),
    );
  }

  void _onSelectSurface(
    SelectSurface event,
    void Function(A2uiSurfaceState) emit,
  ) {
    final surface = _processor.model.getSurface(event.surfaceId);
    if (surface == null) {
      final error =
          ArgumentError('Surface "${event.surfaceId}" does not exist.');
      onError(error, StackTrace.current);
      emit(
        SurfaceError(
          error: error,
          surfaceId: event.surfaceId,
        ),
      );
      return;
    }

    _activeSurfaceId = event.surfaceId;
    _engine.touchSurface(event.surfaceId);
    _emitSurfaceSnapshot(emit);
  }

  void _onCloseSurface(
    CloseSurface event,
    void Function(A2uiSurfaceState) emit,
  ) {
    _evictAndEmitSurface(targetId: event.surfaceId, emit: emit);
  }

  void _onResetSurface(
    ResetSurface event,
    void Function(A2uiSurfaceState) emit,
  ) {
    final surfaceId = event.surfaceId;
    if (surfaceId == null) {
      _engine.cancelActiveStream();
      for (final surface in _processor.model.allSurfaces.toList()) {
        _processor.rpc.cancelSurfaceCalls(surface.id);
        _processor.model.deleteSurface(surface.id);
      }
      _engine.responseHistory.clear();
      _engine.outboundMessageHistory.clear();
      _engine.surfaceVersions.clear();
      _engine.surfaceAccessOrder.clear();
      _activeSurfaceId = null;
      _engine.messageCount = 0;
      emit(const SurfaceInitial());
      return;
    }

    _evictAndEmitSurface(targetId: surfaceId, emit: emit);
  }

  void _evictAndEmitSurface({
    required String targetId,
    required void Function(A2uiSurfaceState) emit,
  }) {
    if (targetId == _activeSurfaceId) {
      _engine.cancelActiveStream();
    }

    _engine.pruneSurfaceMetadata(targetId);

    final surface = _processor.model.getSurface(targetId);
    if (surface == null) {
      if (_activeSurfaceId == targetId) {
        _activeSurfaceId = null;
        _emitSurfaceSnapshot(emit);
      }
      return;
    }

    _processor.rpc.cancelSurfaceCalls(targetId);
    _processor.model.deleteSurface(targetId);
    if (_activeSurfaceId == targetId) {
      _activeSurfaceId = null;
    }
    _emitSurfaceSnapshot(emit);
  }

  void _emitSurfaceSnapshot(
    void Function(A2uiSurfaceState) emit, {
    int? messageCount,
  }) {
    emit(
      _engine.buildSurfaceSnapshot(
        activeSurfaceId: _activeSurfaceId,
        setActiveSurfaceId: (value) {
          _activeSurfaceId = value;
        },
        messageCount: messageCount,
      ),
    );
  }

  @override
  Future<void> close() async {
    _engine.beginClosing();
    await _engine.cancelActiveStreamAsync();
    _processor.rpc.dispose();
    await _engine.closeControllers();
    _processor.dispose();
    await super.close();
  }
}
