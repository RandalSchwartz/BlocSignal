import 'dart:async';

import 'package:bloc_signals/src/bloc_signals_base.dart';
import 'package:bloc_signals/src/concurrency/cancellation_token.dart';
import 'package:bloc_signals/src/concurrency/event_transformers.dart';
import 'package:bloc_signals/src/cubit_signal_mixin.dart';
import 'package:meta/meta.dart';
import 'package:preact_signals/preact_signals.dart' show SignalEquality;
import 'package:signals_core/signals_core.dart';

/// A mixin providing event-driven state container capabilities for any
/// [BlocSignalBase] class.
///
/// Mixing [BlocSignalMixin] enables event registration via [on], event
/// dispatch via [add], custom concurrency transformations via
/// [EventTransformer], and transition tracking via [onTransition].
///
/// ```dart
/// class AuthenticationBlocService extends BaseService
///     with
///         CubitSignalMixin<AuthState>,
///         BlocSignalMixin<AuthEvent, AuthState> {
///   AuthenticationBlocService() {
///     initCubitSignal(initialState: AuthInitial());
///
///     on<LoginRequested>((event, emit) async {
///       emit(AuthLoading());
///       final user = await authApi.login(event.username, event.password);
///       emit(AuthAuthenticated(user));
///     });
///
///     on<LogoutRequested>((event, emit) {
///       emit(AuthUnauthenticated());
///     });
///   }
/// }
/// ```
mixin BlocSignalMixin<Event, StateType> on BlocSignalBase<StateType> {
  final List<_HandlerRegistry<Event, StateType>> _handlers = [];

  /// Called when a transition occurs.
  ///
  /// Forwards the transition details to [BlocSignalObserver.onTransition]
  /// if a global observer is registered.
  @protected
  @mustCallSuper
  void onTransition(Transition<Event, StateType> transition) {
    try {
      BlocSignalObserver.observer
          ?.onTransition(this, transition.event, transition.nextState);
    } on Exception catch (e, stackTrace) {
      onError(e, stackTrace);
    }
  }

  @override
  @protected
  void handleTransition(Object event, StateType oldState, StateType newState) {
    onTransition(
      Transition<Event, StateType>(
        currentState: oldState,
        event: event as Event,
        nextState: newState,
      ),
    );
  }

  void _notifyEventCompleted(Event event) {
    final currentObserver = BlocSignalObserver.observer;
    if (currentObserver != null) {
      try {
        currentObserver.onEventCompleted(this, event);
      } on Exception catch (e, stackTrace) {
        onError(e, stackTrace);
      }
    }
  }

  /// Dispatches an event to the [onEvent] handler.
  ///
  /// Notifies the global [BlocSignalObserver] of the incoming event and catches
  /// exceptions thrown in [onEvent], delegating them to [onError]. Any [Error]
  /// instance (such as a [StateError] thrown when dispatching an unregistered
  /// event to an [on]-based bloc) is reported to [onError] and rethrown
  /// synchronously.
  void add(Event event) {
    if (isClosed) return;
    final dispatchToken = Object();
    final dispatchContext = ZoneDispatchContext(event);

    runZoned(
      () {
        final currentObserver = BlocSignalObserver.observer;
        if (currentObserver != null) {
          try {
            currentObserver.onEvent(this, event);
          } on Exception catch (e, stackTrace) {
            onError(e, stackTrace);
          }
        }

        try {
          final result = onEvent(event);
          if (result is Future) {
            unawaited(_handleAsyncResult(result, event, dispatchContext));
          } else {
            dispatchContext.isCompleted = true;
            _notifyEventCompleted(event);
          }
          // Intentional `on Object catch` (SCAR-ERR-02): notify `onError` and
          // complete event telemetry for any throwable before rethrowing fatal
          // `Error` subtypes synchronously.
        } on Object catch (e, stackTrace) {
          try {
            onError(e, stackTrace);
          } finally {
            dispatchContext.isCompleted = true;
            _notifyEventCompleted(event);
          }
          if (e is Error) rethrow;
        }
      },
      zoneValues: {
        // 1.x bound on BlocSignalBase until Stage 4 (2.0.0) switches to
        // EventTransitionHost.
        // ignore: deprecated_member_use_from_same_package
        zoneEventKey: event,
        // 1.x bound on BlocSignalBase until Stage 4 (2.0.0).
        // ignore: deprecated_member_use_from_same_package
        zoneBlocKey: this,
        BlocSignalZoneKeys.ambientZoneDispatchTokenKey: dispatchToken,
        // 1.x bound on BlocSignalBase until Stage 4 (2.0.0).
        // ignore: deprecated_member_use_from_same_package
        zoneDispatchContextKey: dispatchContext,
        ambientZoneCancellationTokenKey: CancellationTokenSlot(),
      },
    );
  }

  Future<void> _handleAsyncResult(
    Future<dynamic> result,
    Event event,
    ZoneDispatchContext dispatchContext,
  ) async {
    try {
      await result;
      // Intentional `on Object catch` (SCAR-ERR-02): report asynchronous
      // handler throwables to `onError` and rethrow fatal `Error` subtypes
      // while isolating `Exception` instances.
    } on Object catch (e, stackTrace) {
      onError(e, stackTrace);
      if (e is Error) {
        Error.throwWithStackTrace(e, stackTrace);
      }
    } finally {
      dispatchContext.isCompleted = true;
      _notifyEventCompleted(event);
    }
  }

  /// Registers an event handler for events of type [E].
  ///
  /// By default, handlers are invoked immediately when an event of type [E]
  /// is added. If [transformer] or [blocTransformer] is provided, it intercepts
  /// each incoming event to control concurrency (such as dropping, queuing,
  /// debouncing, or tracing).
  ///
  /// Provide [blocTransformer] when the concurrency transformer requires access
  /// to the host bloc container (for example to read [stateValue] or emit
  /// operational telemetry via [emitContainerTelemetry] or [TelemetryEmitter]).
  ///
  /// Only one of [transformer] or [blocTransformer] may be provided.
  ///
  /// ```dart
  /// class CounterBloc extends BlocSignal<CounterEvent, int> {
  ///   CounterBloc() : super(initialState: 0) {
  ///     // Basic handler:
  ///     on<Increment>((event, emit) => emit(stateValue + 1));
  ///
  ///     // Handler with standard concurrency transformer:
  ///     on<IncrementAsync>(
  ///       (event, emit) async {
  ///         await Future<void>.delayed(const Duration(milliseconds: 100));
  ///         emit(stateValue + 1);
  ///       },
  ///       transformer: restartable(),
  ///     );
  ///
  ///     // Handler with contextual host-aware transformer:
  ///     on<IncrementDebounced>(
  ///       (event, emit) => emit(stateValue + 1),
  ///       blocTransformer: (bloc, event, handler, emit) {
  ///         emitContainerTelemetry(bloc, 'debounced_event');
  ///         return handler(event, emit);
  ///       },
  ///     );
  ///   }
  /// }
  /// ```
  @protected
  void on<E extends Event>(
    FutureOr<void> Function(
      E event,
      void Function(StateType state) emit,
    ) handler, {
    EventTransformer<E, StateType>? transformer,
    BlocEventTransformer<E, StateType>? blocTransformer,
  }) {
    assert(
      transformer == null || blocTransformer == null,
      'Cannot provide both transformer and blocTransformer to on<$E>',
    );
    if (_handlers.any((h) => h.type == E)) {
      throw StateError(
        'on<$E> was called multiple times. '
        'There should only be a single event handler for each event.',
      );
    }
    _handlers.add(
      _HandlerRegistry<Event, StateType>(
        type: E,
        isType: (dynamic e) => e is E,
        handler: (dynamic event, void Function(StateType state) emit) {
          if (blocTransformer != null) {
            return blocTransformer(
              this,
              event as E,
              (e, em) => handler(e, em),
              emit,
            );
          }
          if (transformer != null) {
            return transformer(
              event as E,
              (e, em) => handler(e, em),
              emit,
            );
          }
          return handler(event as E, emit);
        },
      ),
    );
  }

  /// Binds this bloc instance to a contextual [BlocEventTransformer], adapting
  /// it into a standard [EventTransformer].
  ///
  /// This allows contextual transformers to be passed to [transformer] or
  /// composed with other [EventTransformer] utilities without manually
  /// forwarding `this`.
  ///
  /// ```dart
  /// on<SearchQueryChanged>(
  ///   _onSearchQueryChanged,
  ///   transformer: withBloc(myBlocTransformer),
  /// );
  /// ```
  EventTransformer<E, StateType> withBloc<E extends Event>(
    BlocEventTransformer<E, StateType> transformer,
  ) =>
      (event, handler, emit) => transformer(this, event, handler, emit);

  /// Handles incoming events and delegates them to registered handlers.
  ///
  /// Throws a [StateError] if handlers have been registered via [on] and no
  /// registered handler matches [event].
  ///
  /// Can be overridden to customize event routing or behavior.
  @mustCallSuper
  FutureOr<void> onEvent(Event event) {
    final matched =
        _handlers.where((h) => h.isType(event)).toList(growable: false);
    if (_handlers.isNotEmpty && matched.isEmpty) {
      throw StateError(
        'add(${event.runtimeType}) was called without a registered event '
        'handler. Make sure to register a handler via '
        'on<${event.runtimeType}>((event, emit) {...}) in the constructor.',
      );
    }
    if (matched.length == 1) {
      return matched[0].handler(event, emit);
    }
    List<Future<dynamic>>? futures;
    for (final registry in matched) {
      final result = runZoned(
        () => registry.handler(event, emit) as dynamic,
        zoneValues: {
          ambientZoneCancellationTokenKey: CancellationTokenSlot(),
        },
      );
      if (result is Future) {
        (futures ??= []).add(result);
      }
    }
    if (futures != null) {
      return Future.wait(futures).then<void>((_) {});
    }
  }
}

class _HandlerRegistry<Event, StateType> {
  _HandlerRegistry({
    required this.type,
    required this.isType,
    required this.handler,
  });

  final Type type;
  final bool Function(dynamic) isType;
  final FutureOr<dynamic> Function(
    dynamic event,
    void Function(StateType state) emit,
  ) handler;
}

/// A synchronous state management container integrating BLoC design patterns
/// with Rody Davis's signals v7.
///
/// State updates are immediate and synchronous, ensuring glitch-free rendering
/// and seamless integration with reactive contexts.
abstract class BlocSignal<Event, StateType> extends BlocSignalBase<StateType>
    with CubitSignalMixin<StateType>, BlocSignalMixin<Event, StateType> {
  /// Creates a [BlocSignal] with the specified [initialState].
  ///
  /// Accepts an optional [equals] comparator callback (for example
  /// `equals: identical` to force reference-identity equality updates), and
  /// optional [options] to configure signal debug names ([SignalOptions.name])
  /// or custom [SignalEquality].
  ///
  /// ```dart
  /// class CounterBloc extends BlocSignal<CounterEvent, int> {
  ///   CounterBloc() : super(initialState: 0) {
  ///     on<Increment>((event, emit) => emit(stateValue + 1));
  ///   }
  /// }
  /// ```
  BlocSignal({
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
