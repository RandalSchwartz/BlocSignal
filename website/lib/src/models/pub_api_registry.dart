import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Supported canonical API symbols linked to official pub.dev dartdoc documentation.
enum DocSymbol(
  final String symbolName,
  final String package,
  final String htmlFile,
) {
  // Core (bloc_signals)
  cubitSignal('CubitSignal', 'bloc_signals', 'CubitSignal-class.html'),
  blocSignal('BlocSignal', 'bloc_signals', 'BlocSignal-class.html'),
  cubitSignalMixin(
    'CubitSignalMixin',
    'bloc_signals',
    'CubitSignalMixin-mixin.html',
  ),
  blocSignalMixin(
    'BlocSignalMixin',
    'bloc_signals',
    'BlocSignalMixin-mixin.html',
  ),
  blocSignalBase('BlocSignalBase', 'bloc_signals', 'BlocSignalBase-class.html'),
  blocSignalObserver(
    'BlocSignalObserver',
    'bloc_signals',
    'BlocSignalObserver-class.html',
  ),
  compositeBlocSignalObserver(
    'CompositeBlocSignalObserver',
    'bloc_signals',
    'CompositeBlocSignalObserver-class.html',
  ),
  multiBlocSignalObserver(
    'MultiBlocSignalObserver',
    'bloc_signals',
    'MultiBlocSignalObserver.html',
  ),
  cancellationToken(
    'CancellationToken',
    'bloc_signals',
    'CancellationToken-class.html',
  ),
  manageResource(
    'manageResource',
    'bloc_signals',
    'BlocSignalBase/manageResource.html',
  ),
  manageStreamSubscription(
    'manageStreamSubscription',
    'bloc_signals',
    'BlocSignalBase/manageStreamSubscription.html',
  ),
  manageTimer('manageTimer', 'bloc_signals', 'BlocSignalBase/manageTimer.html'),
  signalBlocSignal(
    'SignalBlocSignal',
    'bloc_signals',
    'SignalBlocSignal-class.html',
  ),
  transition('Transition', 'bloc_signals', 'Transition-class.html'),
  change('Change', 'bloc_signals', 'Change-class.html'),
  blocSignalOn('on', 'bloc_signals', 'BlocSignal/on.html'),
  blocSignalEmit('emit', 'bloc_signals', 'BlocSignalBase/emit.html'),
  blocSignalEmitError(
    'emitError',
    'bloc_signals',
    'BlocSignalBase/emitError.html',
  ),
  blocSignalEmitTelemetry(
    'emitTelemetry',
    'bloc_signals',
    'BlocSignalBase/emitTelemetry.html',
  ),
  blocSignalOnTelemetry(
    'onTelemetry',
    'bloc_signals',
    'BlocSignalObserver/onTelemetry.html',
  ),
  blocTelemetryKeys(
    'BlocTelemetryKeys',
    'bloc_signals',
    'BlocTelemetryKeys-class.html',
  ),
  blocSignalAdd('add', 'bloc_signals', 'BlocSignal/add.html'),
  blocSignalClose('close', 'bloc_signals', 'BlocSignalBase/close.html'),
  blocSignalOnReset('onReset', 'bloc_signals', 'BlocSignalBase/onReset.html'),
  blocSignalIsHistorySuppressed(
    'isHistorySuppressed',
    'bloc_signals',
    'BlocSignalBase/isHistorySuppressed.html',
  ),
  blocSignalRunWithoutHistory(
    'runWithoutHistory',
    'bloc_signals',
    'BlocSignalBase/runWithoutHistory.html',
  ),
  describeState(
    'describeState',
    'bloc_signals',
    'CubitSignalMixin/describeState.html',
  ),
  ambientZoneDispatchTokenKey(
    'ambientZoneDispatchTokenKey',
    'bloc_signals',
    'BlocSignalZoneKeys/ambientZoneDispatchTokenKey.html',
  ),
  blocSignalState('state', 'bloc_signals', 'BlocSignalBase/state.html'),
  blocSignalValue('value', 'bloc_signals', 'BlocSignalBase/value.html'),
  blocSignalStateValue(
    'stateValue',
    'bloc_signals',
    'BlocSignalBase/stateValue.html',
  ),
  droppable('droppable', 'bloc_signals', 'droppable.html'),
  restartable('restartable', 'bloc_signals', 'restartable.html'),
  sequential('sequential', 'bloc_signals', 'sequential.html'),
  concurrent('concurrent', 'bloc_signals', 'concurrent.html'),
  debounce('debounce', 'bloc_signals', 'debounce.html'),
  throttle('throttle', 'bloc_signals', 'throttle.html'),
  mutex('Mutex', 'bloc_signals', 'Mutex-class.html'),
  mutexProtectSync('protectSync', 'bloc_signals', 'Mutex/protectSync.html'),
  blocEventTransformer(
    'BlocEventTransformer',
    'bloc_signals',
    'BlocEventTransformer.html',
  ),
  eventTransformerExtension(
    'EventTransformerExtension',
    'bloc_signals',
    'EventTransformerExtension.html',
  ),

  // Flutter (bloc_signals_flutter)
  blocSignalProvider(
    'BlocSignalProvider',
    'bloc_signals_flutter',
    'BlocSignalProvider-class.html',
  ),
  multiBlocSignalProvider(
    'MultiBlocSignalProvider',
    'bloc_signals_flutter',
    'MultiBlocSignalProvider-class.html',
  ),
  blocSignalBuilder(
    'BlocSignalBuilder',
    'bloc_signals_flutter',
    'BlocSignalBuilder-class.html',
  ),
  blocSignalListener(
    'BlocSignalListener',
    'bloc_signals_flutter',
    'BlocSignalListener-class.html',
  ),
  multiBlocSignalListener(
    'MultiBlocSignalListener',
    'bloc_signals_flutter',
    'MultiBlocSignalListener-class.html',
  ),
  blocSignalConsumer(
    'BlocSignalConsumer',
    'bloc_signals_flutter',
    'BlocSignalConsumer-class.html',
  ),
  blocSignalSelector(
    'BlocSignalSelector',
    'bloc_signals_flutter',
    'BlocSignalSelector-class.html',
  ),
  blocSignalProviderExtension(
    'BlocSignalProviderExtension',
    'bloc_signals_flutter',
    'BlocSignalProviderExtension.html',
  ),
  contextRead(
    'read',
    'bloc_signals_flutter',
    'BlocSignalProviderExtension/read.html',
  ),
  contextWatch(
    'watch',
    'bloc_signals_flutter',
    'BlocSignalProviderExtension/watch.html',
  ),
  contextSelect(
    'select',
    'bloc_signals_flutter',
    'BlocSignalProviderExtension/select.html',
  ),
  contextValue(
    'value',
    'bloc_signals_flutter',
    'BlocSignalProviderExtension/value.html',
  ),
  contextState(
    'state',
    'bloc_signals_flutter',
    'BlocSignalProviderExtension/state.html',
  ),
  contextMaybeRead(
    'maybeRead',
    'bloc_signals_flutter',
    'BlocSignalProviderExtension/maybeRead.html',
  ),
  contextMaybeWatch(
    'maybeWatch',
    'bloc_signals_flutter',
    'BlocSignalProviderExtension/maybeWatch.html',
  ),
  blocSignalProviderNotFoundError(
    'BlocSignalProviderNotFoundError',
    'bloc_signals_flutter',
    'BlocSignalProviderNotFoundError-class.html',
  ),

  // Testing (bloc_signals_test)
  blocSignalTest('blocSignalTest', 'bloc_signals_test', 'blocSignalTest.html'),
  elapse('elapse', 'bloc_signals_test', 'elapse.html'),
  flushMicrotasks(
    'flushMicrotasks',
    'bloc_signals_test',
    'flushMicrotasks.html',
  ),

  // Hydrate (bloc_signals_hydrate)
  hydratedMixin(
    'HydratedMixin',
    'bloc_signals_hydrate',
    'HydratedMixin-mixin.html',
  ),
  hydratedCubitSignal(
    'HydratedCubitSignal',
    'bloc_signals_hydrate',
    'HydratedCubitSignal-class.html',
  ),
  hydratedBlocSignal(
    'HydratedBlocSignal',
    'bloc_signals_hydrate',
    'HydratedBlocSignal-class.html',
  ),
  hydratedStorage(
    'HydratedStorage',
    'bloc_signals_hydrate',
    'HydratedStorage-class.html',
  ),
  sharedPreferencesHydratedStorage(
    'SharedPreferencesHydratedStorage',
    'bloc_signals_hydrate',
    'SharedPreferencesHydratedStorage-class.html',
  ),
  secureHydratedStorage(
    'SecureHydratedStorage',
    'bloc_signals_hydrate',
    'SecureHydratedStorage-class.html',
  ),
  kDefaultHydratedStoragePrefix(
    'kDefaultHydratedStoragePrefix',
    'bloc_signals_hydrate',
    'kDefaultHydratedStoragePrefix-constant.html',
  ),
  memoryHydratedStorage(
    'MemoryHydratedStorage',
    'bloc_signals_hydrate',
    'MemoryHydratedStorage-class.html',
  ),
  hydratedCipher(
    'HydratedCipher',
    'bloc_signals_hydrate',
    'HydratedCipher-class.html',
  ),

  // Replay (bloc_signals_replay)
  replayMixin('ReplayMixin', 'bloc_signals_replay', 'ReplayMixin-mixin.html'),
  replayCubit('ReplayCubit', 'bloc_signals_replay', 'ReplayCubit-class.html'),
  replayBloc('ReplayBloc', 'bloc_signals_replay', 'ReplayBloc-class.html'),
  replayCubitMixin(
    'ReplayCubitMixin',
    'bloc_signals_replay',
    'ReplayCubitMixin.html',
  ),
  replayBlocMixin(
    'ReplayBlocMixin',
    'bloc_signals_replay',
    'ReplayBlocMixin-mixin.html',
  ),
  onReplay('onReplay', 'bloc_signals_replay', 'ReplayBlocMixin/onReplay.html'),
  canUndoSignal(
    'canUndoSignal',
    'bloc_signals_replay',
    'ReplayMixin/canUndoSignal.html',
  ),
  canRedoSignal(
    'canRedoSignal',
    'bloc_signals_replay',
    'ReplayMixin/canRedoSignal.html',
  ),
  shouldCoalesce(
    'shouldCoalesce',
    'bloc_signals_replay',
    'ReplayMixin/shouldCoalesce.html',
  ),
  refreshReplayability(
    'refreshReplayability',
    'bloc_signals_replay',
    'ReplayMixin/refreshReplayability.html',
  ),

  // Riverpod (bloc_signals_riverpod)
  riverpodBlocSignal(
    'RiverpodBlocSignal',
    'bloc_signals_riverpod',
    'RiverpodBlocSignal-class.html',
  ),
  riverpodNotifierBlocSignal(
    'RiverpodNotifierBlocSignal',
    'bloc_signals_riverpod',
    'RiverpodNotifierBlocSignal-class.html',
  ),
  blocSignalNotifier(
    'BlocSignalNotifier',
    'bloc_signals_riverpod',
    'BlocSignalNotifier-class.html',
  ),
  providerListenableBlocSignalX(
    'ProviderListenableBlocSignalX',
    'bloc_signals_riverpod',
    'ProviderListenableBlocSignalX.html',
  ),
  blocSignalRiverpodX(
    'BlocSignalRiverpodX',
    'bloc_signals_riverpod',
    'BlocSignalRiverpodX.html',
  ),

  // OpenTelemetry (bloc_signals_otel)
  otelBlocSignalObserver(
    'OtelBlocSignalObserver',
    'bloc_signals_otel',
    'OtelBlocSignalObserver-class.html',
  ),
  traced('traced', 'bloc_signals_otel', 'traced.html'),
  tracedBloc('tracedBloc', 'bloc_signals_otel', 'tracedBloc.html'),

  // DevTools (exported by bloc_signals, re-exported by bloc_signals_devtools)
  devToolsBlocSignalObserver(
    'DevToolsBlocSignalObserver',
    'bloc_signals',
    'DevToolsBlocSignalObserver-class.html',
  ),
  devToolsService(
    'DevToolsService',
    'bloc_signals',
    'DevToolsService-class.html',
  ),

  // Classic BLoC (bloc_signals_bloc)
  classicBlocSignal(
    'ClassicBlocSignal',
    'bloc_signals_bloc',
    'ClassicBlocSignal-class.html',
  ),
  classicCubitSignal(
    'ClassicCubitSignal',
    'bloc_signals_bloc',
    'ClassicCubitSignal-class.html',
  ),
  blocSignalToClassicBloc(
    'BlocSignalToClassicBloc',
    'bloc_signals_bloc',
    'BlocSignalToClassicBloc-class.html',
  ),
  blocSignalToClassicCubit(
    'BlocSignalToClassicCubit',
    'bloc_signals_bloc',
    'BlocSignalToClassicCubit-class.html',
  ),
  classicBlocToBlocSignalX(
    'ClassicBlocToBlocSignalX',
    'bloc_signals_bloc',
    'ClassicBlocToBlocSignalX.html',
  ),
  classicCubitToBlocSignalX(
    'ClassicCubitToBlocSignalX',
    'bloc_signals_bloc',
    'ClassicCubitToBlocSignalX.html',
  ),
  blocSignalToClassicBlocX(
    'BlocSignalToClassicBlocX',
    'bloc_signals_bloc',
    'BlocSignalToClassicBlocX.html',
  ),
  cubitSignalToClassicCubitX(
    'CubitSignalToClassicCubitX',
    'bloc_signals_bloc',
    'CubitSignalToClassicCubitX.html',
  ),

  // Jaspr (bloc_signals_jaspr)
  blocSignalJasprProvider(
    'BlocSignalProvider',
    'bloc_signals_jaspr',
    'BlocSignalProvider-class.html',
  ),
  blocSignalJasprBuilder(
    'BlocSignalBuilder',
    'bloc_signals_jaspr',
    'BlocSignalBuilder-class.html',
  ),
  blocSignalJasprConsumer(
    'BlocSignalConsumer',
    'bloc_signals_jaspr',
    'BlocSignalConsumer-class.html',
  ),
  contextJasprRead(
    'read',
    'bloc_signals_jaspr',
    'BlocSignalProviderExtension/read.html',
  ),
  contextJasprWatch(
    'watch',
    'bloc_signals_jaspr',
    'BlocSignalProviderExtension/watch.html',
  ),
  contextJasprSelect(
    'select',
    'bloc_signals_jaspr',
    'BlocSignalProviderExtension/select.html',
  ),
  contextJasprValue(
    'value',
    'bloc_signals_jaspr',
    'BlocSignalProviderExtension/value.html',
  ),
  contextJasprState(
    'state',
    'bloc_signals_jaspr',
    'BlocSignalProviderExtension/state.html',
  ),
  contextJasprMaybeRead(
    'maybeRead',
    'bloc_signals_jaspr',
    'BlocSignalProviderExtension/maybeRead.html',
  ),
  contextJasprMaybeWatch(
    'maybeWatch',
    'bloc_signals_jaspr',
    'BlocSignalProviderExtension/maybeWatch.html',
  ),

  // Lint (bloc_signals_lint)
  blocSignalsLintPlugin(
    'BlocSignalsPlugin',
    'bloc_signals_lint',
    'BlocSignalsPlugin-class.html',
  ),

  // Generative UI (bloc_signals_genui & bloc_signals_genui_flutter)
  a2uiSurfaceBloc(
    'A2uiSurfaceBloc',
    'bloc_signals_genui',
    'A2uiSurfaceBloc-class.html',
  ),
  a2uiSurfaceState(
    'A2uiSurfaceState',
    'bloc_signals_genui',
    'A2uiSurfaceState-class.html',
  ),
  a2uiSurfaceEvent(
    'A2uiSurfaceEvent',
    'bloc_signals_genui',
    'A2uiSurfaceEvent-class.html',
  ),
  a2uiActionResponse(
    'A2uiActionResponse',
    'bloc_signals_genui',
    'A2uiActionResponse-class.html',
  ),
  standardCatalog(
    'StandardCatalog',
    'bloc_signals_genui',
    'StandardCatalog-class.html',
  ),
  a2uiSurfaceView(
    'A2uiSurfaceView',
    'bloc_signals_genui_flutter',
    'A2uiSurfaceView-class.html',
  ),
  a2uiFlutterCatalog(
    'A2uiFlutterCatalog',
    'bloc_signals_genui_flutter',
    'A2uiFlutterCatalog-class.html',
  ),
  a2uiComponentContext(
    'A2uiComponentContext',
    'bloc_signals_genui_flutter',
    'A2uiComponentContext-class.html',
  ),
  genUiControllerAdapter(
    'GenUiControllerAdapter',
    'bloc_signals_genui_flutter',
    'GenUiControllerAdapter-class.html',
  ),
  a2uiImageUrlPolicy(
    'A2uiImageUrlPolicy',
    'bloc_signals_genui',
    'A2uiImageUrlPolicy-class.html',
  ),
  a2uiJasprCatalog(
    'A2uiJasprCatalog',
    'bloc_signals_genui_jaspr',
    'A2uiJasprCatalog-class.html',
  ),
  a2uiJasprSurfaceView(
    'A2uiSurfaceView (Jaspr)',
    'bloc_signals_genui_jaspr',
    'A2uiSurfaceView-class.html',
  ),
  a2uiJasprComponentContext(
    'A2uiComponentContext (Jaspr)',
    'bloc_signals_genui_jaspr',
    'A2uiComponentContext-class.html',
  );

  /// Canonical URL on pub.dev documentation.
  String get url =>
      'https://pub.dev/documentation/$package/latest/$package/$htmlFile';

  /// Renders a clickable inline code link to pub.dev dartdoc.
  Component link({String? label}) {
    return a(
      href: url,
      target: Target.blank,
      classes: 'docs-api-link',
      attributes: {
        'title': 'View $symbolName on pub.dev dartdoc ↗',
        'rel': 'noopener noreferrer',
      },
      [
        code([Component.text(label ?? symbolName)]),
        const span(classes: 'docs-api-link-ext', [Component.text('↗')]),
      ],
    );
  }
}

/// Helper function to create an inline API doc link for any registered symbol name.
Component apiLink(DocSymbol symbol, {String? label}) =>
    symbol.link(label: label);
