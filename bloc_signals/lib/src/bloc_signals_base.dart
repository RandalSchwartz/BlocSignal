import 'dart:async';

import 'package:bloc_signals/src/change.dart';
import 'package:bloc_signals/src/concurrency/cancellation_zone_key.dart'
    as cancellation_zone_key;
import 'package:meta/meta.dart';
import 'package:signals_core/signals_core.dart';

export 'change.dart';
export 'transition.dart';

part 'capability_protocols.dart';

/// An observer interface to watch all [BlocSignalBase] instances' lifecycles,
/// transitions, and events.
///
/// Implement this class and assign it to [BlocSignalObserver.observer] to
/// intercept and log events, transitions, and errors globally.
abstract class BlocSignalObserver {
  /// Creates a [BlocSignalObserver].
  const BlocSignalObserver();

  /// The global observer instance used to monitor all [BlocSignalBase]
  /// activity.
  static BlocSignalObserver? observer;

  /// Adds an [observer] to the global observation pipeline.
  ///
  /// If no observer is currently set, [observer] becomes the active global
  /// observer. If an observer is already set, it is upgraded into a
  /// [CompositeBlocSignalObserver] containing both observers without
  /// disconnecting existing diagnostic sinks.
  static void addObserver(BlocSignalObserver observer) {
    final current = BlocSignalObserver.observer;
    if (current == null) {
      BlocSignalObserver.observer = observer;
    } else if (identical(current, observer)) {
      return;
    } else if (current is CompositeBlocSignalObserver) {
      current.add(observer);
    } else {
      BlocSignalObserver.observer =
          CompositeBlocSignalObserver([current, observer]);
    }
  }

  /// Removes an [observer] from the global observation pipeline.
  ///
  /// Returns `true` if the observer was found and removed.
  static bool removeObserver(BlocSignalObserver observer) {
    final current = BlocSignalObserver.observer;
    if (current == null) return false;
    if (identical(current, observer)) {
      BlocSignalObserver.observer = null;
      return true;
    }
    if (current is CompositeBlocSignalObserver) {
      final removed = current.remove(observer);
      if (current.observers.isEmpty) {
        BlocSignalObserver.observer = null;
      }
      return removed;
    }
    return false;
  }

  /// Called when a [BlocSignalBase] is created.
  void onCreate(BlocSignalBase<dynamic> bloc) {}

  /// Called when an event is dispatched to any event-driven container
  /// via `add`.
  void onEvent(BlocSignalBase<dynamic> bloc, Object? event) {}

  /// Called when processing of an event has completed (synchronously or
  /// asynchronously).
  ///
  /// Useful for telemetry and profiling observers to conclude event lifecycle
  /// spans even when an event handler does not emit a state transition.
  ///
  /// ```dart
  /// class MetricObserver extends BlocSignalObserver {
  ///   @override
  ///   void onEventCompleted(BlocSignalBase<dynamic> bloc, Object? event) {
  ///     super.onEventCompleted(bloc, event);
  ///     // Conclude span or measure total event processing latency.
  ///   }
  /// }
  /// ```
  void onEventCompleted(BlocSignalBase<dynamic> bloc, Object? event) {}

  /// Called when any [BlocSignalBase] transitions to a new state
  /// via [BlocSignalBase.emit].
  void onTransition(
    BlocSignalBase<dynamic> bloc,
    Object? event,
    Object? state,
  ) {}

  /// Called when a [BlocSignalBase] has a state change.
  void onChange(BlocSignalBase<dynamic> bloc, Change<dynamic> change) {}

  /// Called when an error is thrown during event processing or
  /// inside a state transition.
  void onError(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  ) {}

  /// Called when a container or concurrency transformer emits
  /// diagnostic or observability telemetry (for example: dropped events,
  /// task preemption, queue latencies, cache events, or rate-limiting).
  void onTelemetry(
    BlocSignalBase<dynamic> bloc,
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {}

  /// Called when a [BlocSignalBase] is closed.
  void onClose(BlocSignalBase<dynamic> bloc) {}
}

/// A composite [BlocSignalObserver] that broadcasts lifecycle notifications
/// to multiple inner observers in the order they were registered.
///
/// Exceptions ([Exception]) thrown by individual observers are isolated: an
/// exception thrown by one observer will not prevent subsequent observers from
/// receiving the hook, and the failure is forwarded to
/// [BlocSignalBase.onError]. Fatal Dart [Error] subtypes (such as
/// [AssertionError] or [StateError]) are not caught and fail fast.
class CompositeBlocSignalObserver extends BlocSignalObserver {
  /// Creates a [CompositeBlocSignalObserver] with the provided [observers],
  /// deduplicating identical instances in registration order.
  CompositeBlocSignalObserver([Iterable<BlocSignalObserver>? observers])
      : _observers = <BlocSignalObserver>[] {
    if (observers != null) {
      observers.forEach(add);
    }
  }

  final List<BlocSignalObserver> _observers;

  /// An unmodifiable view of the currently registered observers.
  List<BlocSignalObserver> get observers => List.unmodifiable(_observers);

  /// Registers an [observer] at the end of the composite pipeline if it is not
  /// already present (checked via [identical]).
  void add(BlocSignalObserver observer) {
    if (_observers.any((existing) => identical(existing, observer))) {
      return;
    }
    _observers.add(observer);
  }

  /// Removes the first occurrence of [observer] from the composite pipeline.
  ///
  /// Returns `true` if an observer was removed.
  bool remove(BlocSignalObserver observer) {
    return _observers.remove(observer);
  }

  /// Removes all observers from this composite pipeline.
  void clear() {
    _observers.clear();
  }

  @override
  void onCreate(BlocSignalBase<dynamic> bloc) {
    for (final observer in _observers.toList(growable: false)) {
      try {
        observer.onCreate(bloc);
      } on Exception catch (e, stackTrace) {
        bloc.onError(e, stackTrace);
      }
    }
  }

  @override
  void onEvent(BlocSignalBase<dynamic> bloc, Object? event) {
    for (final observer in _observers.toList(growable: false)) {
      try {
        observer.onEvent(bloc, event);
      } on Exception catch (e, stackTrace) {
        bloc.onError(e, stackTrace);
      }
    }
  }

  @override
  void onEventCompleted(BlocSignalBase<dynamic> bloc, Object? event) {
    for (final observer in _observers.toList(growable: false)) {
      try {
        observer.onEventCompleted(bloc, event);
      } on Exception catch (e, stackTrace) {
        bloc.onError(e, stackTrace);
      }
    }
  }

  @override
  void onTransition(
    BlocSignalBase<dynamic> bloc,
    Object? event,
    Object? state,
  ) {
    for (final observer in _observers.toList(growable: false)) {
      try {
        observer.onTransition(bloc, event, state);
      } on Exception catch (e, stackTrace) {
        bloc.onError(e, stackTrace);
      }
    }
  }

  @override
  void onChange(BlocSignalBase<dynamic> bloc, Change<dynamic> change) {
    for (final observer in _observers.toList(growable: false)) {
      try {
        observer.onChange(bloc, change);
      } on Exception catch (e, stackTrace) {
        bloc.onError(e, stackTrace);
      }
    }
  }

  @override
  void onError(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  ) {
    for (final observer in _observers.toList(growable: false)) {
      try {
        observer.onError(bloc, error, stackTrace);
      } on Exception catch (_) {
        // Prevent observer exception in onError from causing infinite recursion
      }
    }
  }

  @override
  void onTelemetry(
    BlocSignalBase<dynamic> bloc,
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {
    for (final observer in _observers.toList(growable: false)) {
      try {
        observer.onTelemetry(
          bloc,
          name,
          event: event,
          metadata: metadata,
        );
      } on Exception catch (e, stackTrace) {
        bloc.onError(e, stackTrace);
      }
    }
  }

  @override
  void onClose(BlocSignalBase<dynamic> bloc) {
    for (final observer in _observers.toList(growable: false)) {
      try {
        observer.onClose(bloc);
      } on Exception catch (e, stackTrace) {
        bloc.onError(e, stackTrace);
      }
    }
  }
}

/// A backward- and ecosystem-friendly alias for [CompositeBlocSignalObserver].
@Deprecated(
  'Use CompositeBlocSignalObserver instead. Will be removed in 2.0.0.',
)
typedef MultiBlocSignalObserver = CompositeBlocSignalObserver;

/// Emits operational telemetry diagnostics on [bloc] from custom or built-in
/// concurrency transformers.
///
/// Use this public entrypoint to attach telemetry events (such as dropped
/// events, preemption, or queue latencies) from custom concurrency
/// transformers without requiring subclassing or protected method access.
void emitContainerTelemetry(
  BlocSignalBase<dynamic> bloc,
  String name, {
  Object? event,
  Map<String, dynamic>? metadata,
}) {
  if (bloc case final TelemetryEmitter emitter) {
    emitter.emitTelemetry(name, event: event, metadata: metadata);
  } else {
    // 1.x fallback for bare BlocSignalBase subclasses without
    // TelemetryEmitter.
    // ignore: deprecated_member_use_from_same_package
    bloc.emitTelemetry(name, event: event, metadata: metadata);
  }
}

/// Internal helper to forward isolated callback errors to [bloc]'s
/// [BlocSignalBase.onError] without exposing `@protected` access outside
/// `bloc_signals_base.dart`.
@internal
void reportContainerError(
  BlocSignalBase<dynamic> bloc,
  Object error,
  StackTrace stackTrace,
) {
  bloc.onError(error, stackTrace);
}

/// Internal liveness marker for an active `add()` dispatch zone.
@internal
class ZoneDispatchContext {
  /// Creates a [ZoneDispatchContext] bound to [event].
  ZoneDispatchContext(this.event);

  /// The event associated with this dispatch zone.
  final Object? event;

  /// Whether the associated event dispatch has completed.
  bool isCompleted = false;
}

/// A base contract for all reactive state containers.
///
/// Manages the state signal, provides lifecycle hooks, and manages disposal.
abstract class BlocSignalBase<StateType> {
  /// Creates a [BlocSignalBase].
  const BlocSignalBase();

  /// Whether the state container is closed.
  ///
  /// A closed container will drop any subsequent events and state updates.
  bool get isClosed;

  /// Exposes read-only access to the state signal.
  ReadonlySignal<StateType> get state;

  /// Retrieves the current raw state value.
  ///
  /// This is the preferred modern getter for reading raw container state,
  /// establishing 1:1 symmetry with [state] (`bloc.state` / `bloc.value`),
  /// Flutter context extensions (`context.state` / `context.value`), and
  /// Flutter's `ValueListenable.value`.
  ///
  /// ```dart
  /// final counterBloc = CounterBloc();
  /// print(counterBloc.value); // 0
  /// ```
  StateType get value;

  /// Retrieves the current raw state value.
  ///
  /// This getter remains fully supported for backward compatibility with
  /// earlier releases, but [value] is preferred for concise and symmetrical
  /// code.
  StateType get stateValue;

  /// Compares [previous] and [current] state to determine if state has changed.
  ///
  /// Subclasses can override this method or pass `equals: identical` to force
  /// reference identity comparison.
  bool equals(StateType previous, StateType current);

  /// Canonical zone key used to track the ambient host [BlocSignalBase]
  /// instance.
  @Deprecated(
    'Use BlocSignalZoneKeys.ambientZoneBlocKey instead; '
    'will be removed in 2.0.0.',
  )
  static final Object ambientZoneBlocKey =
      BlocSignalZoneKeys.ambientZoneBlocKey;

  static final Object _defaultZoneDispatchContextKey = Object();

  /// Canonical zone key used to correlate an individual `add()` dispatch
  /// invocation across `onEvent`, handler execution, `onError`, `onTelemetry`,
  /// and `onEventCompleted`.
  @Deprecated(
    'Use BlocSignalZoneKeys.ambientZoneDispatchTokenKey instead; '
    'will be removed in 2.0.0.',
  )
  static final Object ambientZoneDispatchTokenKey =
      BlocSignalZoneKeys.ambientZoneDispatchTokenKey;

  /// Canonical zone key used to track the active cancellation token or
  /// internal cancellation slot for cooperative cancellation in
  /// `restartable()` event handlers.
  @Deprecated(
    'Use top-level ambientZoneCancellationTokenKey from '
    'package:bloc_signals/bloc_signals.dart instead; '
    'will be removed in 2.0.0.',
  )
  static final Object ambientZoneCancellationTokenKey =
      cancellation_zone_key.ambientZoneCancellationTokenKey;

  /// Internal zone key used to track the causing event of a transition.
  @Deprecated(
    'Use EventTransitionHost.zoneEventKey instead; will be removed in 2.0.0.',
  )
  @protected
  Object get zoneEventKey;

  /// Internal zone key used to track the host bloc instance.
  @Deprecated(
    'Use EventTransitionHost.zoneBlocKey instead; will be removed in 2.0.0.',
  )
  @protected
  Object get zoneBlocKey;

  /// Internal zone key tracking the [ZoneDispatchContext] liveness state of
  /// an `add()` dispatch invocation on this container instance.
  @Deprecated(
    'Use EventTransitionHost.zoneDispatchContextKey instead; '
    'will be removed in 2.0.0.',
  )
  @protected
  Object get zoneDispatchContextKey => _defaultZoneDispatchContextKey;

  /// Updates the state synchronously.
  ///
  /// If the [newState] is equal to the current state via [equals], the update
  /// is ignored. Otherwise, it triggers reactive effects and notifies the
  /// global [BlocSignalObserver].
  @protected
  @visibleForTesting
  void emit(StateType newState);

  /// Internal helper to dispatch transitions to event-driven containers.
  @Deprecated(
    'Use EventTransitionHost.handleTransition instead; '
    'will be removed in 2.0.0.',
  )
  @protected
  void handleTransition(Object event, StateType oldState, StateType newState);

  /// Called when a state change occurs.
  @protected
  @mustCallSuper
  void onChange(Change<StateType> change);

  /// Called when an exception is thrown in event processing or state
  /// transition.
  ///
  /// Notifies the global [BlocSignalObserver] if one is registered.
  @protected
  @mustCallSuper
  void onError(Object error, StackTrace stackTrace);

  /// Emits an error to this container and the global [BlocSignalObserver].
  ///
  /// Forwards directly to [onError].
  @protected
  @mustCallSuper
  void emitError(Object error, [StackTrace? stackTrace]);

  /// Backward-compatible alias for [emitError] to maintain classic BLoC
  /// protocol parity.
  @Deprecated('Use emitError instead. Will be removed in 2.0.0.')
  @protected
  @mustCallSuper
  void addError(Object error, [StackTrace? stackTrace]);

  /// Emits an operational telemetry diagnostic event to this container
  /// and the global [BlocSignalObserver].
  ///
  /// Telemetry events represent non-state operational physics (such as cache
  /// hits/misses, queue wait times, or dropped events) or business milestones
  /// (such as checkout initiated) that must not pollute UI domain state.
  ///
  /// ```dart
  /// emitTelemetry(
  ///   'cache_hit',
  ///   metadata: {'key': itemId, 'latency_ms': 5},
  /// );
  /// ```
  @Deprecated(
    'Use TelemetryEmitter.emitTelemetry inside containers or '
    'emitContainerTelemetry externally instead; will be removed in 2.0.0.',
  )
  @protected
  void emitTelemetry(
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  });

  /// Hook invoked when telemetry is emitted. Subclasses can override to
  /// enrich or filter telemetry before passing to the global observer.
  @Deprecated(
    'Use TelemetryEmitter.onTelemetry instead; will be removed in 2.0.0.',
  )
  @protected
  @mustCallSuper
  void onTelemetry(
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  });

  /// Creates a reactive [effect] that is automatically cleaned up when the
  /// state container is closed.
  ///
  /// Optionally accepts an [options] configuration object to customize effect
  /// options such as debug name or disposal callback.
  ///
  /// Calling [createEffect] after [close] throws an [AssertionError] in debug
  /// mode and returns a no-op cleanup closure in release mode without
  /// registering any subscriptions. Invoking the returned cleanup closure
  /// manually disposes the effect immediately, is idempotent on repeat calls,
  /// and removes it from internal tracking so [close] does not retain or
  /// re-dispose it.
  @Deprecated(
    'Use ManagedResourceScope.createEffect instead; will be removed in 2.0.0.',
  )
  @protected
  void Function() createEffect(
    void Function() callback, {
    EffectOptions? options,
    void Function()? onDispose,
  });

  /// Shuts down all internal effects registered via
  /// [ManagedResourceScope.createEffect] and disposes all managed resources
  /// registered via [ManagedResourceScope.manageResource].
  @mustCallSuper
  Future<void> close();

  /// Registers a [resource] with a cleanup callback [onDispose] to be invoked
  /// automatically in reverse (LIFO) registration order when [close] is
  /// called, and returns [resource] for inline initialization.
  ///
  /// `CubitSignalMixin` (and therefore `CubitSignal` and `BlocSignal`)
  /// provides automatic lifecycle tracking and post-close immediate disposal.
  /// Direct [BlocSignalBase] subclasses that do not mix in `CubitSignalMixin`
  /// must override [manageResource] if they want automatic resource disposal;
  /// the default implementation returns [resource] unchanged.
  ///
  /// If this container is already closed, [onDispose] is invoked immediately.
  ///
  /// ```dart
  /// class PollingCubit extends CubitSignal<int> {
  ///   PollingCubit(Stream<int> ticks) : super(initialState: 0) {
  ///     manageResource<StreamSubscription<int>>(
  ///       ticks.listen(emit),
  ///       (sub) => sub.cancel(),
  ///     );
  ///   }
  /// }
  /// ```
  @Deprecated(
    'Use ManagedResourceScope.manageResource instead; '
    'will be removed in 2.0.0.',
  )
  @protected
  R manageResource<R>(
    R resource,
    FutureOr<void> Function(R resource) onDispose,
  ) =>
      resource;

  /// Registers a [StreamSubscription] to be automatically cancelled when
  /// [close] is called, and returns [subscription] for inline initialization.
  ///
  /// If this container is already closed, [subscription] is cancelled
  /// immediately.
  ///
  /// ```dart
  /// class StreamCounterCubit extends CubitSignal<int> {
  ///   StreamCounterCubit(Stream<int> source) : super(initialState: 0) {
  ///     manageStreamSubscription(source.listen(emit));
  ///   }
  /// }
  /// ```
  @Deprecated(
    'Use ManagedResourceScope.manageStreamSubscription instead; '
    'will be removed in 2.0.0.',
  )
  @protected
  StreamSubscription<S> manageStreamSubscription<S>(
    StreamSubscription<S> subscription,
  ) =>
      manageResource<StreamSubscription<S>>(
        subscription,
        (sub) => sub.cancel(),
      );

  /// Registers a [Timer] to be automatically cancelled when [close] is called,
  /// and returns [timer] for inline initialization.
  ///
  /// If this container is already closed, [timer] is cancelled immediately.
  ///
  /// ```dart
  /// class HeartbeatCubit extends CubitSignal<int> {
  ///   HeartbeatCubit() : super(initialState: 0) {
  ///     manageTimer(
  ///       Timer.periodic(const Duration(seconds: 1), (_) => emit(value + 1)),
  ///     );
  ///   }
  /// }
  /// ```
  @Deprecated(
    'Use ManagedResourceScope.manageTimer instead; will be removed in 2.0.0.',
  )
  @protected
  Timer manageTimer(Timer timer) =>
      manageResource<Timer>(timer, (t) => t.cancel());

  /// Registers a [callback] to be invoked when this container is closed.
  ///
  /// If the container is already closed, [callback] is invoked immediately.
  @Deprecated(
    'Use CloseCallbackRegistry.registerCloseCallback instead; '
    'will be removed in 2.0.0.',
  )
  @internal
  void registerCloseCallback(void Function() callback) {}

  /// Hook invoked when container state is reset to its baseline (for example
  /// during persistence clearing).
  ///
  /// Mixins that maintain auxiliary state or history stacks (such as
  /// `ReplayMixin`) should override this method, clear their internal state,
  /// and call `super.onReset()`.
  @Deprecated(
    'Use ResettableContainer.onReset instead; will be removed in 2.0.0.',
  )
  @protected
  @mustCallSuper
  void onReset() {}

  /// Whether auxiliary history recording (such as undo/redo stacks) is
  /// currently suppressed on this container instance.
  @Deprecated(
    'Use HistorySuppressionHost.isHistorySuppressed instead; '
    'will be removed in 2.0.0.',
  )
  @protected
  bool get isHistorySuppressed;

  /// Executes [action] with auxiliary history recording suppressed on this
  /// container instance.
  ///
  /// Calls may be nested safely; suppression remains active until the
  /// outermost [runWithoutHistory] invocation returns.
  @Deprecated(
    'Use HistorySuppressionHost.runWithoutHistory instead; '
    'will be removed in 2.0.0.',
  )
  @protected
  void runWithoutHistory(void Function() action);
}
