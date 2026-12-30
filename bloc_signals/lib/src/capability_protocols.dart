part of 'bloc_signals_base.dart';

/// A capability protocol for containers that can reset auxiliary state (such
/// as undo/redo history stacks or caches) when baseline state is reset.
///
/// Mixins that maintain auxiliary state should override [onReset], clear their
/// internal state, and call `super.onReset()`.
///
/// ```dart
/// mixin ResetLoggerMixin on ResettableContainer {
///   @override
///   @mustCallSuper
///   void onReset() {
///     // Clear auxiliary caches or log reset here.
///     super.onReset();
///   }
/// }
/// ```
abstract mixin class ResettableContainer {
  /// Invoked when container state is reset to its baseline (for example
  /// during persistence clearing).
  ///
  /// The default implementation is a no-op so subclasses and mixins can
  /// safely call `super.onReset()`.
  @protected
  @mustCallSuper
  void onReset() {}
}

/// A capability protocol for containers that support temporarily suppressing
/// auxiliary history recording (such as undo/redo stacks).
///
/// ```dart
/// mixin SilentHydrationMixin on HistorySuppressionHost {
///   void restoreWithoutHistory(void Function() restore) {
///     runWithoutHistory(restore);
///   }
/// }
/// ```
abstract interface class HistorySuppressionHost {
  /// Whether auxiliary history recording (such as undo/redo stacks) is
  /// currently suppressed on this container instance.
  @protected
  bool get isHistorySuppressed;

  /// Executes [action] with auxiliary history recording suppressed on this
  /// container instance.
  ///
  /// Calls may be nested safely; suppression remains active until the
  /// outermost [runWithoutHistory] invocation returns.
  @protected
  void runWithoutHistory(void Function() action);
}

/// A capability protocol for containers that own reactive effects and
/// disposable resources cleaned up automatically when the container closes.
///
/// ```dart
/// mixin PollingMixin on ManagedResourceScope {
///   void startPolling(Timer timer) {
///     manageTimer(timer);
///   }
/// }
/// ```
abstract interface class ManagedResourceScope {
  /// Creates a reactive [effect] that is automatically cleaned up when the
  /// state container is closed.
  @protected
  void Function() createEffect(
    void Function() callback, {
    EffectOptions? options,
    void Function()? onDispose,
  });

  /// Registers a [resource] with a cleanup callback [onDispose] to be invoked
  /// automatically in reverse (LIFO) registration order when the container
  /// closes, and returns [resource] for inline initialization.
  @protected
  R manageResource<R>(
    R resource,
    FutureOr<void> Function(R resource) onDispose,
  );

  /// Registers a [StreamSubscription] to be automatically cancelled when the
  /// container closes, and returns [subscription] for inline initialization.
  @protected
  StreamSubscription<S> manageStreamSubscription<S>(
    StreamSubscription<S> subscription,
  );

  /// Registers a [Timer] to be automatically cancelled when the container
  /// closes, and returns [timer] for inline initialization.
  @protected
  Timer manageTimer(Timer timer);
}

/// A capability protocol for containers that emit operational telemetry
/// diagnostics to observers.
///
/// External callers outside container mixins should use
/// `emitContainerTelemetry` instead of calling [emitTelemetry] directly.
///
/// ```dart
/// mixin MetricsMixin on TelemetryEmitter {
///   void recordMetric(String name) {
///     emitTelemetry(name, metadata: const {'source': 'custom'});
///   }
/// }
/// ```
abstract interface class TelemetryEmitter {
  /// Emits an operational telemetry diagnostic event to this container and
  /// the global [BlocSignalObserver].
  @protected
  void emitTelemetry(
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  });

  /// Hook invoked when telemetry is emitted. Subclasses can override to
  /// enrich or filter telemetry before passing to the global observer.
  @protected
  @mustCallSuper
  void onTelemetry(
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  });
}

/// A capability protocol for event-driven containers that attribute state
/// transitions to ambient [Zone]-scoped dispatch metadata.
///
/// ```dart
/// mixin EventContextMixin<S> on EventTransitionHost<S> {
///   Object get activeEventKey => zoneEventKey;
/// }
/// ```
abstract interface class EventTransitionHost<StateType> {
  /// Dispatches transitions produced during event handling to event-driven
  /// container hooks.
  @protected
  void handleTransition(Object event, StateType oldState, StateType newState);

  /// Internal zone key used to track the causing event of a transition.
  @protected
  Object get zoneEventKey;

  /// Internal zone key used to track the host bloc instance.
  @protected
  Object get zoneBlocKey;

  /// Internal zone key tracking the [ZoneDispatchContext] liveness state of
  /// an `add()` dispatch invocation on this container instance.
  @protected
  Object get zoneDispatchContextKey;
}

/// An internal capability protocol for containers that allow concurrency
/// transformers to register synchronous close callbacks.
///
/// [registerCloseCallback] is `@internal` and intended strictly for
/// package-internal callers within `package:bloc_signals`. External consumers
/// should manage cleanup via `ManagedResourceScope` (`manageResource`,
/// `manageTimer`, `manageStreamSubscription`) or by overriding `close()`.
abstract interface class CloseCallbackRegistry {
  /// Registers a [callback] to be invoked when this container is closed.
  ///
  /// If the container is already closed, [callback] is invoked immediately.
  @internal
  void registerCloseCallback(void Function() callback);
}

/// Canonical [Zone] key tokens shared across reactive container dispatch,
/// concurrency transformers, and observability adapters.
///
/// ```dart
/// final activeBloc = Zone.current[BlocSignalZoneKeys.ambientZoneBlocKey];
/// final token = Zone.current[BlocSignalZoneKeys.ambientZoneDispatchTokenKey];
/// ```
abstract final class BlocSignalZoneKeys {
  /// Canonical zone key used to track the ambient host [BlocSignalBase]
  /// instance.
  static final Object ambientZoneBlocKey = Object();

  /// Canonical zone key used to correlate an individual `add()` dispatch
  /// invocation across `onEvent`, handler execution, `onError`, `onTelemetry`,
  /// and `onEventCompleted`.
  static final Object ambientZoneDispatchTokenKey = Object();
}
