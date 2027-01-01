import 'dart:async';

import 'package:bloc_signals/src/bloc_signals_base.dart';
import 'package:meta/meta.dart';
import 'package:preact_signals/preact_signals.dart' show SignalEquality;
import 'package:signals_core/signals_core.dart';

/// A mixin providing reactive state container capabilities for any Dart class.
///
/// Mixing [CubitSignalMixin] allows an existing class to implement
/// [BlocSignalBase] and gain reactive signals, synchronous state emissions,
/// automatic de-duplication, and lifecycle observation without occupying its
/// single `extends` inheritance slot.
///
/// ```dart
/// class UserProfileRepository extends BaseRepository
///     with CubitSignalMixin<UserProfileState> {
///   UserProfileRepository() {
///     initCubitSignal(initialState: const UserProfileInitial());
///   }
///
///   Future<void> fetchProfile(String id) async {
///     emit(const UserProfileLoading());
///     final user = await api.getUser(id);
///     emit(UserProfileLoaded(user));
///   }
/// }
/// ```
mixin CubitSignalMixin<StateType>
    implements
        BlocSignalBase<StateType>,
        ResettableContainer,
        HistorySuppressionHost,
        ManagedResourceScope,
        TelemetryEmitter,
        EventTransitionHost<StateType>,
        CloseCallbackRegistry {
  bool _isInitialized = false;
  bool _isClosed = false;

  /// Whether [initCubitSignal] has been called on this instance.
  bool get isInitialized => _isInitialized;

  @override
  bool get isClosed => _isClosed;

  late final Signal<StateType> _state;
  final Set<void Function()> _effectsToDispose = <void Function()>{};
  final List<FutureOr<void> Function()> _managedResources =
      <FutureOr<void> Function()>[];
  Future<void>? _closeFuture;
  int _effectCounter = 0;
  int _historySuppressionDepth = 0;

  bool Function(StateType previous, StateType current)? _customEquals;
  SignalEquality<StateType>? _optionsEquality;

  final Object _zoneEventKey = Object();
  final Object _zoneDispatchContextKey = Object();

  @override
  @protected
  Object get zoneEventKey => _zoneEventKey;

  @override
  @protected
  Object get zoneBlocKey => BlocSignalZoneKeys.ambientZoneBlocKey;

  @override
  @protected
  Object get zoneDispatchContextKey => _zoneDispatchContextKey;

  /// Initializes the state signal and lifecycle hooks for this container.
  ///
  /// Must be called in the constructor of the class that mixes in
  /// [CubitSignalMixin]. Accepts the required [initialState], an optional
  /// [equals] comparator callback, and optional [options] configuration.
  ///
  /// Throws a [StateError] if called more than once.
  ///
  /// ```dart
  /// class CounterController extends BaseController
  ///     with CubitSignalMixin<int> {
  ///   CounterController() {
  ///     initCubitSignal(initialState: 0);
  ///   }
  /// }
  /// ```
  @protected
  @mustCallSuper
  void initCubitSignal({
    required StateType initialState,
    bool Function(StateType previous, StateType current)? equals,
    SignalOptions<StateType>? options,
  }) {
    if (_isInitialized) {
      throw StateError('initCubitSignal was already called on $runtimeType.');
    }
    _isInitialized = true;
    _customEquals = equals;
    _optionsEquality = options?.equalityCheck;

    final debugName = options?.name ?? '$runtimeType.state';
    _state = signal<StateType>(
      initialState,
      options: SignalOptions<StateType>(
        name: debugName,
        autoDispose: options?.autoDispose ?? false,
        watched: options?.watched,
        unwatched: options?.unwatched,
        equality: options?.equalityCheck ??
            SignalEquality<StateType>.custom(
              (a, b) => this.equals(a, b),
            ),
      ),
    );

    try {
      BlocSignalObserver.observer?.onCreate(this);
    } on Exception catch (e, stackTrace) {
      onError(e, stackTrace);
    }
  }

  @override
  ReadonlySignal<StateType> get state {
    if (!_isInitialized) {
      throw StateError(
        'initCubitSignal() must be called in the constructor of $runtimeType '
        'before accessing state.',
      );
    }
    return _state;
  }

  @override
  StateType get value {
    if (!_isInitialized) {
      throw StateError(
        'initCubitSignal() must be called in the constructor of $runtimeType '
        'before accessing value.',
      );
    }
    return _state.value;
  }

  @override
  StateType get stateValue {
    if (!_isInitialized) {
      throw StateError(
        'initCubitSignal() must be called in the constructor of $runtimeType '
        'before accessing stateValue.',
      );
    }
    return _state.value;
  }

  @override
  bool equals(StateType previous, StateType current) {
    final optEquality = _optionsEquality;
    if (optEquality != null) {
      return optEquality.equals(previous, current);
    }
    final custom = _customEquals;
    if (custom != null) {
      return custom(previous, current);
    }
    return previous == current;
  }

  @override
  @protected
  @visibleForTesting
  void emit(StateType newState) {
    if (!_isInitialized) {
      throw StateError(
        'initCubitSignal() must be called in the constructor of $runtimeType '
        'before calling emit().',
      );
    }
    assert(
      !_isClosed,
      'Cannot emit new states after calling close() on $runtimeType.',
    );
    if (_isClosed) return;
    final oldState = _state.peek();
    if (equals(oldState, newState)) return;

    final rawEvent = Zone.current[zoneEventKey];
    final dispatchContext = Zone.current[zoneDispatchContextKey];
    final event = dispatchContext is ZoneDispatchContext &&
            identical(dispatchContext.event, rawEvent) &&
            dispatchContext.isCompleted
        ? null
        : rawEvent;
    if (event != null) {
      try {
        handleTransition(event as Object, oldState, newState);
      } on Exception catch (e, stackTrace) {
        onError(e, stackTrace);
      }
    } else {
      try {
        BlocSignalObserver.observer?.onTransition(this, null, newState);
      } on Exception catch (e, stackTrace) {
        onError(e, stackTrace);
      }
    }

    _state.value = newState;

    final change = Change<StateType>(
      currentState: oldState,
      nextState: newState,
    );
    try {
      onChange(change);
    } on Exception catch (e, stackTrace) {
      onError(e, stackTrace);
    }
  }

  @override
  @protected
  void handleTransition(Object event, StateType oldState, StateType newState) {}

  @override
  @protected
  @mustCallSuper
  void onChange(Change<StateType> change) {
    try {
      BlocSignalObserver.observer?.onChange(this, change);
    } on Exception catch (e, stackTrace) {
      onError(e, stackTrace);
    }
  }

  @override
  @protected
  @mustCallSuper
  void onError(Object error, StackTrace stackTrace) {
    final currentObserver = BlocSignalObserver.observer;
    if (currentObserver != null) {
      try {
        currentObserver.onError(this, error, stackTrace);
      } on Exception catch (_) {
        // Prevent observer exception in onError from causing infinite recursion
      }
    }
  }

  @override
  @protected
  @mustCallSuper
  void emitError(Object error, [StackTrace? stackTrace]) {
    onError(error, stackTrace ?? StackTrace.current);
  }

  @Deprecated('Use emitError instead. Will be removed in 2.0.0.')
  @override
  @protected
  @mustCallSuper
  void addError(Object error, [StackTrace? stackTrace]) =>
      emitError(error, stackTrace);

  @override
  @protected
  void emitTelemetry(
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {
    if (BlocSignalObserver.observer == null) return;
    onTelemetry(name, event: event, metadata: metadata);
  }

  @override
  @protected
  @mustCallSuper
  void onTelemetry(
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {
    try {
      BlocSignalObserver.observer?.onTelemetry(
        this,
        name,
        event: event,
        metadata: metadata,
      );
    } on Exception catch (e, stackTrace) {
      onError(e, stackTrace);
    }
  }

  /// Creates a reactive [effect] tracked by this container and automatically
  /// cleaned up when [close] is called.
  ///
  /// Throws an [AssertionError] in debug mode if called after [close], and
  /// returns a no-op cleanup closure in release mode without invoking
  /// [callback] or subscribing to any signals. Invoking the returned cleanup
  /// closure manually disposes the effect immediately, is idempotent on repeat
  /// calls, and removes it from internal tracking so [close] does not retain
  /// or re-dispose it.
  @override
  @protected
  void Function() createEffect(
    void Function() callback, {
    EffectOptions? options,
    void Function()? onDispose,
  }) {
    assert(
      !_isClosed,
      'Cannot create effects after calling close() on $runtimeType.',
    );
    if (_isClosed) return () {};
    final debugName =
        options?.name ?? '$runtimeType.effect#${++_effectCounter}';
    final dispose = effect(
      callback,
      options: EffectOptions(
        name: debugName,
        onDispose: onDispose ?? options?.onDispose,
      ),
    );
    var isDisposed = false;
    late final void Function() wrappedDispose;
    wrappedDispose = () {
      if (isDisposed) return;
      isDisposed = true;
      _effectsToDispose.remove(wrappedDispose);
      dispose();
    };
    _effectsToDispose.add(wrappedDispose);
    return wrappedDispose;
  }

  @override
  @protected
  @mustCallSuper
  void onReset() {}

  @override
  @protected
  bool get isHistorySuppressed => _historySuppressionDepth > 0;

  @override
  @protected
  void runWithoutHistory(void Function() action) {
    _historySuppressionDepth++;
    try {
      action();
    } finally {
      _historySuppressionDepth--;
    }
  }

  @override
  @internal
  void registerCloseCallback(void Function() callback) {
    if (_isClosed) {
      callback();
      return;
    }
    _effectsToDispose.add(callback);
  }

  @override
  @protected
  R manageResource<R>(
    R resource,
    FutureOr<void> Function(R resource) onDispose,
  ) {
    if (_isClosed) {
      _disposeManagedResourceNow(() => onDispose(resource));
      return resource;
    }
    _managedResources.add(() => onDispose(resource));
    return resource;
  }

  @override
  @protected
  StreamSubscription<S> manageStreamSubscription<S>(
    StreamSubscription<S> subscription,
  ) =>
      manageResource<StreamSubscription<S>>(
        subscription,
        (sub) => sub.cancel(),
      );

  @override
  @protected
  Timer manageTimer(Timer timer) =>
      manageResource<Timer>(timer, (t) => t.cancel());

  void _disposeManagedResourceNow(FutureOr<void> Function() disposer) {
    try {
      final result = disposer();
      if (result is Future<void>) {
        unawaited(_awaitDisposer(result));
      }
    } on Exception catch (e, stackTrace) {
      onError(e, stackTrace);
    }
  }

  Future<void> _awaitDisposer(Future<void> future) async {
    try {
      await future;
    } on Exception catch (e, stackTrace) {
      onError(e, stackTrace);
    }
  }

  @override
  @mustCallSuper
  Future<void> close() {
    final inFlight = _closeFuture;
    if (inFlight != null) return inFlight;
    if (_isClosed) return Future<void>.value();
    final completer = Completer<void>();
    _closeFuture = completer.future;
    _isClosed = true;
    unawaited(_performClose(completer));
    return completer.future;
  }

  Future<void> _performClose(Completer<void> completer) async {
    Object? firstFatalError;
    StackTrace? firstFatalStackTrace;

    void reportException(Exception e, StackTrace st) {
      try {
        onError(e, st);
      } on Object catch (error, errorSt) {
        // SCAR-ERR-02: Justified exception: record fatal Error from onError
        // so remaining teardown hooks still drain before rethrowing.
        firstFatalError ??= error;
        firstFatalStackTrace ??= errorSt;
      }
    }

    try {
      final effects = _effectsToDispose.toList(growable: false);
      _effectsToDispose.clear();
      for (final dispose in effects) {
        try {
          dispose();
        } on Exception catch (e, stackTrace) {
          reportException(e, stackTrace);
        } on Object catch (error, stackTrace) {
          // SCAR-ERR-02: Justified exception: record the first fatal Error so
          // remaining effects, managed resources, and observer.onClose still
          // drain before rethrowing.
          firstFatalError ??= error;
          firstFatalStackTrace ??= stackTrace;
        }
      }

      final resources = _managedResources.reversed.toList(growable: false);
      _managedResources.clear();
      for (final disposer in resources) {
        try {
          final result = disposer();
          if (result is Future<void>) {
            await result;
          }
        } on Exception catch (e, stackTrace) {
          reportException(e, stackTrace);
        } on Object catch (error, stackTrace) {
          // SCAR-ERR-02: Justified exception: record the first fatal Error so
          // remaining managed resources and observer.onClose still drain before
          // rethrowing.
          firstFatalError ??= error;
          firstFatalStackTrace ??= stackTrace;
        }
      }

      try {
        BlocSignalObserver.observer?.onClose(this);
      } on Exception catch (e, stackTrace) {
        reportException(e, stackTrace);
      } on Object catch (error, stackTrace) {
        // SCAR-ERR-02: Justified exception: record fatal Error from
        // observer.onClose while clearing _closeFuture cleanly.
        firstFatalError ??= error;
        firstFatalStackTrace ??= stackTrace;
      }
    } finally {
      _closeFuture = null;
      final fatalError = firstFatalError;
      if (fatalError != null) {
        completer.completeError(fatalError, firstFatalStackTrace);
      } else {
        completer.complete();
      }
    }
  }

  /// Formats [state] for [toString] output.
  ///
  /// Subclasses can override this method to customize or redact state
  /// descriptions without altering [toString]'s `<uninitialized>` guard.
  @protected
  String describeState(StateType state) => state.toString();

  @override
  String toString() {
    if (!_isInitialized) return '$runtimeType(<uninitialized>)';
    return '$runtimeType(${describeState(stateValue)})';
  }
}

/// A clean base class for method-driven state management.
///
/// Exposes state and [emit] directly for subclass methods.
abstract class CubitSignal<StateType> extends BlocSignalBase<StateType>
    with CubitSignalMixin<StateType> {
  /// Creates a [CubitSignal] with the specified [initialState].
  ///
  /// Accepts an optional [equals] comparator callback (for example
  /// `equals: identical` to force reference-identity equality updates), and
  /// optional [options] to configure signal debug names ([SignalOptions.name])
  /// or custom [SignalEquality].
  ///
  /// ```dart
  /// class CounterCubit extends CubitSignal<int> {
  ///   CounterCubit() : super(initialState: 0);
  ///
  ///   void increment() => emit(stateValue + 1);
  /// }
  /// ```
  CubitSignal({
    required StateType initialState,
    bool Function(StateType previous, StateType current)? equals,
    SignalOptions<StateType>? options,
  }) {
    initCubitSignal(
      initialState: initialState,
      equals: equals,
      options: options,
    );
  }
}
