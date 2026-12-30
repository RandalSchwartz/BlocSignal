import 'dart:async';

import 'package:bloc_signals/bloc_signals.dart';
import 'package:signals_core/signals_core.dart';
import 'package:test/test.dart';

sealed class _AttrEvent {}

final class _AsyncEmitEvent extends _AttrEvent {
  _AsyncEmitEvent(this.gate, this.value);
  final Completer<void> gate;
  final int value;
}

final class _SpawnTimerEvent extends _AttrEvent {
  _SpawnTimerEvent(this.onTimerFired);
  final void Function() onTimerFired;
}

final class _SpawnPeriodicTimerEvent extends _AttrEvent {
  _SpawnPeriodicTimerEvent(this.ticksToRun, this.onDone);
  final int ticksToRun;
  final void Function() onDone;
}

final class _StreamListenEvent extends _AttrEvent {
  _StreamListenEvent(this.stream, this.handlerGate);
  final Stream<int> stream;
  final Completer<void> handlerGate;
}

final class _RegisterEffectEvent extends _AttrEvent {
  _RegisterEffectEvent(this.externalSignal);
  final Signal<int> externalSignal;
}

final class _NestedOuterEvent extends _AttrEvent {
  _NestedOuterEvent(this.innerEvent);
  final _AttrEvent innerEvent;
}

final class _SimpleSyncEvent extends _AttrEvent {
  _SimpleSyncEvent(this.value);
  final int value;
}

final class _ThrowEvent extends _AttrEvent {
  _ThrowEvent(this.throwable);
  final Object throwable;
}

final class _TimerAddsEvent extends _AttrEvent {
  _TimerAddsEvent(this.nextEvent, this.onTimerDone);
  final _AttrEvent nextEvent;
  final void Function() onTimerDone;
}

final class _RunCallbackEvent extends _AttrEvent {
  _RunCallbackEvent(this.callback);
  final FutureOr<void> Function(void Function(int) emit) callback;
}

class _ThrowingOnErrorObserver extends _RecordingObserver {
  _ThrowingOnErrorObserver(this.errorToThrow);
  final Error errorToThrow;

  @override
  void onError(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(bloc, error, stackTrace);
    throw errorToThrow;
  }
}

class _RecordingObserver extends BlocSignalObserver {
  final List<({Object? event, Object? state})> transitions = [];
  final List<Object?> completedEvents = [];
  final List<({Object error, Object? zoneEvent})> errors = [];

  @override
  void onTransition(
    BlocSignalBase<dynamic> bloc,
    Object? event,
    Object? state,
  ) {
    transitions.add((event: event, state: state));
  }

  @override
  void onEventCompleted(BlocSignalBase<dynamic> bloc, Object? event) {
    completedEvents.add(event);
  }

  @override
  void onError(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  ) {
    final zoneEvent =
        bloc is _AttrBloc ? Zone.current[bloc.exposedZoneEventKey] : null;
    errors.add((error: error, zoneEvent: zoneEvent));
  }
}

class _AttrBloc extends BlocSignal<_AttrEvent, int> {
  _AttrBloc() : super(initialState: 0) {
    on<_AsyncEmitEvent>((event, emit) async {
      await event.gate.future;
      emit(event.value);
    });

    on<_SpawnTimerEvent>((event, emit) {
      emit(1);
      manageTimer(
        Timer(const Duration(milliseconds: 5), () {
          emit(2);
          event.onTimerFired();
        }),
      );
    });

    on<_SpawnPeriodicTimerEvent>((event, emit) {
      var ticks = 0;
      late final Timer timer;
      timer = manageTimer(
        Timer.periodic(const Duration(milliseconds: 5), (_) {
          ticks++;
          emit(100 + ticks);
          if (ticks >= event.ticksToRun) {
            timer.cancel();
            event.onDone();
          }
        }),
      );
      emit(100);
    });

    on<_StreamListenEvent>((event, emit) async {
      manageStreamSubscription(
        event.stream.listen((v) {
          emit(v);
        }),
      );
      await event.handlerGate.future;
    });

    on<_RegisterEffectEvent>((event, emit) {
      var initial = true;
      createEffect(() {
        final v = event.externalSignal.value;
        if (initial) {
          initial = false;
          return;
        }
        emit(v);
      });
      emit(10);
    });

    on<_NestedOuterEvent>((event, emit) {
      emit(10);
      add(event.innerEvent);
      emit(30);
    });

    on<_SimpleSyncEvent>((event, emit) {
      emit(event.value);
    });

    on<_ThrowEvent>((event, emit) {
      emit(50);
      final throwable = event.throwable;
      if (throwable is Exception) {
        throw throwable;
      }
      throw throwable as Error;
    });

    on<_TimerAddsEvent>((event, emit) {
      emit(1);
      manageTimer(
        Timer(const Duration(milliseconds: 5), () {
          add(event.nextEvent);
          event.onTimerDone();
        }),
      );
    });

    on<_RunCallbackEvent>((event, emit) => event.callback(emit));
  }

  void emitDirect(int value) => emit(value);

  void registerEffect(void Function() fn) => createEffect(fn);

  Timer trackTimer(Timer timer) => manageTimer(timer);

  Object get exposedZoneEventKey => zoneEventKey;
}

void main() {
  group('(Issue #556: Zone event attribution liveness)', () {
    late _RecordingObserver observer;
    BlocSignalObserver? previousObserver;

    setUp(() {
      previousObserver = BlocSignalObserver.observer;
      observer = _RecordingObserver();
      BlocSignalObserver.observer = observer;
    });

    tearDown(() {
      BlocSignalObserver.observer = previousObserver;
    });

    test(
      'async handler emit() after await remains attributed to causing event',
      () async {
        final bloc = _AttrBloc();
        addTearDown(bloc.close);

        final gate = Completer<void>();
        final event = _AsyncEmitEvent(gate, 42);
        bloc.add(event);

        gate.complete();
        await Future<void>.delayed(Duration.zero);

        expect(observer.transitions, equals([(event: event, state: 42)]));
        expect(observer.completedEvents, equals([event]));
      },
    );

    test(
      'Timer started inside sync handler emits with event == null after '
      'handler completes',
      () async {
        final bloc = _AttrBloc();
        addTearDown(bloc.close);

        final done = Completer<void>();
        final event = _SpawnTimerEvent(done.complete);
        bloc.add(event);

        await done.future;

        expect(
          observer.transitions,
          equals([
            (event: event, state: 1),
            (event: null, state: 2),
          ]),
        );
        expect(observer.completedEvents, equals([event]));
      },
    );

    test(
      'Timer.periodic started inside sync handler emits with event == null '
      'after handler completes',
      () async {
        final bloc = _AttrBloc();
        addTearDown(bloc.close);

        final done = Completer<void>();
        final event = _SpawnPeriodicTimerEvent(2, done.complete);
        bloc.add(event);

        await done.future;

        expect(
          observer.transitions,
          equals([
            (event: event, state: 100),
            (event: null, state: 101),
            (event: null, state: 102),
          ]),
        );
      },
    );

    test(
      'Stream.listen started inside async handler attributes during in-flight '
      'await and emits with event == null after completion',
      () async {
        final bloc = _AttrBloc();
        addTearDown(bloc.close);

        final controller = StreamController<int>();
        addTearDown(controller.close);
        final handlerGate = Completer<void>();
        final event = _StreamListenEvent(controller.stream, handlerGate);

        bloc.add(event);
        controller.add(1);
        await Future<void>.delayed(Duration.zero);

        handlerGate.complete();
        await Future<void>.delayed(Duration.zero);

        controller.add(2);
        await Future<void>.delayed(Duration.zero);

        expect(
          observer.transitions,
          equals([
            (event: event, state: 1),
            (event: null, state: 2),
          ]),
        );
      },
    );

    test(
      'createEffect registered inside handler emits with event == null when '
      'triggered post-handler',
      () {
        final bloc = _AttrBloc();
        addTearDown(bloc.close);

        final external = signal<int>(0);
        final event = _RegisterEffectEvent(external);
        bloc.add(event);

        external.value = 99;

        expect(
          observer.transitions,
          equals([
            (event: event, state: 10),
            (event: null, state: 99),
          ]),
        );
      },
    );

    test(
      'nested reentrant add() preserves outer event attribution after inner '
      'sync add() finishes',
      () {
        final bloc = _AttrBloc();
        addTearDown(bloc.close);

        final inner = _SimpleSyncEvent(20);
        final outer = _NestedOuterEvent(inner);
        bloc.add(outer);

        expect(
          observer.transitions,
          equals([
            (event: outer, state: 10),
            (event: inner, state: 20),
            (event: outer, state: 30),
          ]),
        );
        expect(observer.completedEvents, equals([inner, outer]));
      },
    );

    test(
      'sync handler throwing Exception or Error routes error while active, '
      'marks dispatch completed for post-error Timer and effect, and completes '
      'even if onError throws fatal Error',
      () async {
        final bloc = _AttrBloc();
        addTearDown(bloc.close);

        final ex = Exception('bad');
        final externalEx = signal<int>(0);
        final timerExDone = Completer<void>();
        final e1 = _RunCallbackEvent((emit) {
          emit(50);
          var initial = true;
          bloc
            ..registerEffect(() {
              final v = externalEx.value;
              if (initial) {
                initial = false;
                return;
              }
              emit(v);
            })
            ..trackTimer(
              Timer(const Duration(milliseconds: 5), () {
                emit(51);
                timerExDone.complete();
              }),
            );
          throw ex;
        });
        bloc.add(e1);

        externalEx.value = 52;
        await timerExDone.future;

        final err = StateError('fatal');
        final externalErr = signal<int>(0);
        final timerErrDone = Completer<void>();
        final e2 = _RunCallbackEvent((emit) {
          emit(60);
          var initial = true;
          bloc
            ..registerEffect(() {
              final v = externalErr.value;
              if (initial) {
                initial = false;
                return;
              }
              emit(v);
            })
            ..trackTimer(
              Timer(const Duration(milliseconds: 5), () {
                emit(61);
                timerErrDone.complete();
              }),
            );
          throw err;
        });
        expect(() => bloc.add(e2), throwsStateError);

        externalErr.value = 62;
        await timerErrDone.future;

        expect(observer.errors, hasLength(2));
        expect(observer.errors[0].error, same(ex));
        expect(observer.errors[0].zoneEvent, same(e1));
        expect(observer.errors[1].error, same(err));
        expect(observer.errors[1].zoneEvent, same(e2));
        expect(observer.completedEvents, equals([e1, e2]));
        expect(
          observer.transitions,
          equals([
            (event: e1, state: 50),
            (event: null, state: 52),
            (event: null, state: 51),
            (event: e2, state: 60),
            (event: null, state: 62),
            (event: null, state: 61),
          ]),
        );

        // When onError itself throws a fatal Error during sync handler catch,
        // dispatchContext.isCompleted and onEventCompleted must still run.
        final fatalObserverError = StateError('observer boom');
        final throwingObserver = _ThrowingOnErrorObserver(fatalObserverError);
        BlocSignalObserver.observer = throwingObserver;

        final externalFatal = signal<int>(0);
        final timerFatalDone = Completer<void>();
        final e3 = _RunCallbackEvent((emit) {
          emit(70);
          var initial = true;
          bloc
            ..registerEffect(() {
              final v = externalFatal.value;
              if (initial) {
                initial = false;
                return;
              }
              emit(v);
            })
            ..trackTimer(
              Timer(const Duration(milliseconds: 5), () {
                emit(71);
                timerFatalDone.complete();
              }),
            );
          throw Exception('triggers throwing observer');
        });
        expect(() => bloc.add(e3), throwsA(same(fatalObserverError)));

        externalFatal.value = 72;
        await timerFatalDone.future;

        expect(throwingObserver.completedEvents, equals([e3]));
        expect(
          throwingObserver.transitions,
          equals([
            (event: e3, state: 70),
            (event: null, state: 72),
            (event: null, state: 71),
          ]),
        );
      },
    );

    test(
      'async handler throwing Exception or Error routes error while active, '
      'marks dispatch completed for post-error Timer and effect, and completes '
      'even if onError throws fatal Error',
      () async {
        final bloc = _AttrBloc();
        addTearDown(bloc.close);

        final ex = Exception('async bad');
        final externalEx = signal<int>(0);
        final timerExDone = Completer<void>();
        final e1 = _RunCallbackEvent((emit) async {
          emit(10);
          var initial = true;
          bloc
            ..registerEffect(() {
              final v = externalEx.value;
              if (initial) {
                initial = false;
                return;
              }
              emit(v);
            })
            ..trackTimer(
              Timer(const Duration(milliseconds: 10), () {
                emit(11);
                timerExDone.complete();
              }),
            );
          await Future<void>.microtask(() {});
          throw ex;
        });
        bloc.add(e1);
        await Future<void>.delayed(Duration.zero);

        externalEx.value = 12;
        await timerExDone.future;

        final err = StateError('async fatal');
        final externalErr = signal<int>(0);
        final timerErrDone = Completer<void>();
        final e2 = _RunCallbackEvent((emit) async {
          emit(20);
          var initial = true;
          bloc
            ..registerEffect(() {
              final v = externalErr.value;
              if (initial) {
                initial = false;
                return;
              }
              emit(v);
            })
            ..trackTimer(
              Timer(const Duration(milliseconds: 10), () {
                emit(21);
                timerErrDone.complete();
              }),
            );
          await Future<void>.microtask(() {});
          throw err;
        });

        await runZonedGuarded(
          () async {
            bloc.add(e2);
            await Future<void>.delayed(Duration.zero);
          },
          (error, _) {
            expect(error, same(err));
          },
        );

        externalErr.value = 22;
        await timerErrDone.future;

        expect(observer.errors, hasLength(2));
        expect(observer.errors[0].error, same(ex));
        expect(observer.errors[0].zoneEvent, same(e1));
        expect(observer.errors[1].error, same(err));
        expect(observer.errors[1].zoneEvent, same(e2));
        expect(observer.completedEvents, equals([e1, e2]));
        expect(
          observer.transitions,
          equals([
            (event: e1, state: 10),
            (event: null, state: 12),
            (event: null, state: 11),
            (event: e2, state: 20),
            (event: null, state: 22),
            (event: null, state: 21),
          ]),
        );

        // When onError throws a fatal Error during async handler catch,
        // dispatchContext.isCompleted and onEventCompleted must still run.
        final fatalObserverError = StateError('async observer boom');
        final throwingObserver = _ThrowingOnErrorObserver(fatalObserverError);
        BlocSignalObserver.observer = throwingObserver;

        final externalFatal = signal<int>(0);
        final timerFatalDone = Completer<void>();
        final e3 = _RunCallbackEvent((emit) async {
          emit(30);
          var initial = true;
          bloc
            ..registerEffect(() {
              final v = externalFatal.value;
              if (initial) {
                initial = false;
                return;
              }
              emit(v);
            })
            ..trackTimer(
              Timer(const Duration(milliseconds: 10), () {
                emit(31);
                timerFatalDone.complete();
              }),
            );
          await Future<void>.microtask(() {});
          throw Exception('triggers async throwing observer');
        });

        await runZonedGuarded(
          () async {
            bloc.add(e3);
            await Future<void>.delayed(Duration.zero);
          },
          (error, _) {
            expect(error, same(fatalObserverError));
          },
        );

        externalFatal.value = 32;
        await timerFatalDone.future;

        expect(throwingObserver.completedEvents, equals([e3]));
        expect(
          throwingObserver.transitions,
          equals([
            (event: e3, state: 30),
            (event: null, state: 32),
            (event: null, state: 31),
          ]),
        );
      },
    );

    test(
      'cross-bloc completed eventA does not leak or suppress active eventB, '
      'and blocA.emit inside active blocB Zone reports event == null',
      () async {
        final blocA = _AttrBloc();
        final blocB = _AttrBloc();
        addTearDown(() async {
          await blocA.close();
          await blocB.close();
        });

        final gateB = Completer<void>();
        final eventB = _RunCallbackEvent((emitB) async {
          await gateB.future;
          // blocA's eventA has already completed, while blocB's eventB is
          // active in this Zone. blocA.emitDirect must report event == null,
          // and blocB.emitB must remain attributed to eventB.
          blocA.emitDirect(200);
          emitB(300);
        });
        final eventA = _RunCallbackEvent((emitA) {
          emitA(100);
          blocB.add(eventB);
        });

        blocA.add(eventA);
        expect(observer.completedEvents, equals([eventA]));

        gateB.complete();
        await Future<void>.delayed(Duration.zero);

        expect(
          observer.transitions,
          equals([
            (event: eventA, state: 100),
            (event: null, state: 200),
            (event: eventB, state: 300),
          ]),
        );
        expect(observer.completedEvents, equals([eventA, eventB]));
      },
    );

    test(
      'post-handler Timer calling bloc.add(NewEvent) properly attributes '
      'transitions to NewEvent',
      () async {
        final bloc = _AttrBloc();
        addTearDown(bloc.close);

        final done = Completer<void>();
        final next = _SimpleSyncEvent(77);
        final first = _TimerAddsEvent(next, done.complete);
        bloc.add(first);

        await done.future;

        expect(
          observer.transitions,
          equals([
            (event: first, state: 1),
            (event: next, state: 77),
          ]),
        );
        expect(observer.completedEvents, equals([first, next]));
      },
    );

    test(
      '(Issue #556) direct BlocSignalBase subclass exposes default '
      'zoneDispatchContextKey consistently',
      () async {
        final bare = _BareBlocSignalBase();
        addTearDown(bare.close);

        final firstKey = bare.exposedZoneDispatchContextKey;
        final secondKey = bare.exposedZoneDispatchContextKey;

        expect(firstKey, isA<Object>());
        expect(identical(firstKey, secondKey), isTrue);
      },
    );
  });
}

class _BareBlocSignalBase extends BlocSignalBase<int> {
  final Signal<int> _state = signal<int>(0);
  final _zoneEventKey = Object();
  final _zoneBlocKey = Object();
  bool _isClosed = false;

  // Exercising 1.x default zoneDispatchContextKey on bare BlocSignalBase.
  // ignore: deprecated_member_use_from_same_package
  Object get exposedZoneDispatchContextKey => zoneDispatchContextKey;

  @override
  bool get isClosed => _isClosed;

  @override
  ReadonlySignal<int> get state => _state;

  @override
  int get value => _state.value;

  @override
  int get stateValue => _state.value;

  @override
  bool equals(int previous, int current) => previous == current;

  @override
  Object get zoneEventKey => _zoneEventKey;

  @override
  Object get zoneBlocKey => _zoneBlocKey;

  @override
  void emit(int newState) {
    _state.value = newState;
  }

  @override
  void handleTransition(Object event, int oldState, int newState) {}

  @override
  void onChange(Change<int> change) {}

  @override
  void onError(Object error, StackTrace stackTrace) {}

  @override
  void emitError(Object error, [StackTrace? stackTrace]) {}

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  void emitTelemetry(
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {}

  @override
  void onTelemetry(
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {}

  @override
  void Function() createEffect(
    void Function() callback, {
    EffectOptions? options,
    void Function()? onDispose,
  }) =>
      () {};

  @override
  Future<void> close() async {
    _isClosed = true;
    _state.dispose();
  }

  @override
  bool get isHistorySuppressed => false;

  @override
  void runWithoutHistory(void Function() action) => action();
}
