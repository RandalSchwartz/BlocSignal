// Cascade invocations are ignored to keep test setup clean and readable.
// ignore_for_file: cascade_invocations

import 'dart:async';

import 'package:bloc_signals/bloc_signals.dart';
import 'package:test/test.dart';

sealed class CounterEvent {}

final class Increment extends CounterEvent {}

final class SlowIncrement extends CounterEvent {
  SlowIncrement(this.delayMs, this.value);
  final int delayMs;
  final int value;
}

class TelemetryCounterCubit extends CubitSignal<int> {
  TelemetryCounterCubit({super.initialState = 0});

  void incrementWithTelemetry() {
    emitTelemetry('counter_incremented', metadata: {'current': stateValue});
    emit(stateValue + 1);
  }

  void triggerEmitError() {
    emitError(Exception('Failed to compute state'));
  }

  void triggerAddError() {
    // Verifies backward compatibility of deprecated addError alias.
    // ignore: deprecated_member_use_from_same_package
    addError(Exception('Legacy error'));
  }

  Object get publicZoneBlocKey => zoneBlocKey;
}

class TelemetryCounterBloc extends BlocSignal<CounterEvent, int> {
  TelemetryCounterBloc({super.initialState = 0}) {
    on<Increment>((event, emit) {
      emitTelemetry('increment_received', event: event);
      emit(stateValue + 1);
    });
  }
}

class _DroppableTelemetryBloc extends BlocSignal<CounterEvent, int> {
  _DroppableTelemetryBloc() : super(initialState: 0) {
    on<SlowIncrement>(
      (event, emit) async {
        await Future<void>.delayed(Duration(milliseconds: event.delayMs));
        emit(stateValue + event.value);
      },
      transformer: droppable(),
    );
  }
}

class _SequentialTelemetryBloc extends BlocSignal<CounterEvent, int> {
  _SequentialTelemetryBloc() : super(initialState: 0) {
    on<SlowIncrement>(
      (event, emit) async {
        await Future<void>.delayed(Duration(milliseconds: event.delayMs));
        emit(stateValue + event.value);
      },
      transformer: sequential(),
    );
  }
}

class _RestartableTelemetryBloc extends BlocSignal<CounterEvent, int> {
  _RestartableTelemetryBloc() : super(initialState: 0) {
    on<SlowIncrement>(
      (event, emit) async {
        await Future<void>.delayed(Duration(milliseconds: event.delayMs));
        emit(stateValue + event.value);
      },
      transformer: restartable(),
    );
  }
}

class _RecordingObserver extends BlocSignalObserver {
  final telemetryLogs = <({
    BlocSignalBase<dynamic> bloc,
    String name,
    Object? event,
    Map<String, dynamic>? metadata,
  })>[];

  final errorLogs = <({
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  })>[];

  @override
  void onTelemetry(
    BlocSignalBase<dynamic> bloc,
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {
    telemetryLogs.add(
      (
        bloc: bloc,
        name: name,
        event: event,
        metadata: metadata != null ? Map<String, dynamic>.from(metadata) : null,
      ),
    );
  }

  @override
  void onError(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  ) {
    errorLogs.add((bloc: bloc, error: error, stackTrace: stackTrace));
  }
}

class _FaultyObserver extends BlocSignalObserver {
  @override
  void onTelemetry(
    BlocSignalBase<dynamic> bloc,
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {
    throw Exception('Observer pipeline exploded');
  }
}

class _FatalErrorObserver extends BlocSignalObserver {
  @override
  void onTelemetry(
    BlocSignalBase<dynamic> bloc,
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {
    throw StateError('Observer fatal invariant violated');
  }
}

void main() {
  group('Diagnostic Triad & Telemetry on BlocSignalBase', () {
    late _RecordingObserver observer;

    setUp(() {
      observer = _RecordingObserver();
      BlocSignalObserver.observer = observer;
    });

    tearDown(() {
      BlocSignalObserver.observer = null;
    });

    test('CubitSignal emits telemetry to global observer', () {
      final cubit = TelemetryCounterCubit();
      cubit.incrementWithTelemetry();

      expect(cubit.stateValue, equals(1));
      expect(observer.telemetryLogs, hasLength(1));
      final log = observer.telemetryLogs.first;
      expect(log.bloc, equals(cubit));
      expect(log.name, equals('counter_incremented'));
      expect(log.metadata, equals({'current': 0}));
    });

    test('emitError forwards to onError and observer', () {
      final cubit = TelemetryCounterCubit();
      cubit.triggerEmitError();

      expect(observer.errorLogs, hasLength(1));
      expect(
        observer.errorLogs.first.error.toString(),
        contains('Failed to compute state'),
      );
    });

    test('addError maintains backward compatibility as alias to emitError', () {
      final cubit = TelemetryCounterCubit();
      cubit.triggerAddError();

      expect(observer.errorLogs, hasLength(1));
      expect(
        observer.errorLogs.first.error.toString(),
        contains('Legacy error'),
      );
    });

    test('BlocSignal emits telemetry with event context', () {
      final bloc = TelemetryCounterBloc();
      bloc.add(Increment());

      expect(bloc.stateValue, equals(1));
      expect(observer.telemetryLogs, hasLength(1));
      final log = observer.telemetryLogs.first;
      expect(log.name, equals('increment_received'));
      expect(log.event, isA<Increment>());
    });

    test('observer exceptions inside onTelemetry are isolated to onError', () {
      final faulty = _FaultyObserver();
      BlocSignalObserver.observer = faulty;

      final cubit = TelemetryCounterCubit();
      // Should not throw exception to caller:
      expect(cubit.incrementWithTelemetry, returnsNormally);
      expect(cubit.stateValue, equals(1));
    });

    test(
      '(Issue #340) observer Error (StateError) inside onTelemetry is NOT '
      'swallowed and fails fast',
      () {
        BlocSignalObserver.observer = _FatalErrorObserver();
        final cubit = TelemetryCounterCubit();
        addTearDown(cubit.close);

        expect(cubit.incrementWithTelemetry, throwsStateError);
      },
    );

    test('short-circuits telemetry immediately when observer is null', () {
      BlocSignalObserver.observer = null;
      final cubit = TelemetryCounterCubit();
      expect(cubit.incrementWithTelemetry, returnsNormally);
    });
  });

  group('Built-in Concurrency Transformer Telemetry', () {
    late _RecordingObserver observer;

    setUp(() {
      observer = _RecordingObserver();
      BlocSignalObserver.observer = observer;
    });

    tearDown(() {
      BlocSignalObserver.observer = null;
    });

    test('droppable emits event_dropped telemetry when busy', () async {
      final bloc = _DroppableTelemetryBloc();
      bloc.add(SlowIncrement(50, 10));
      bloc.add(SlowIncrement(10, 20));

      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(bloc.stateValue, equals(10));

      final droppedLogs = observer.telemetryLogs
          .where((l) => l.name == BlocTelemetryKeys.eventDropped)
          .toList();

      expect(droppedLogs, hasLength(1));
      expect(
        droppedLogs.first.metadata,
        equals(
          {
            'transformer': 'droppable',
            'reason': 'in_flight',
          },
        ),
      );
      expect(droppedLogs.first.event, isA<SlowIncrement>());
    });

    test('sequential emits event_queued telemetry with queue wait time',
        () async {
      final bloc = _SequentialTelemetryBloc();
      bloc.add(SlowIncrement(30, 1));
      bloc.add(SlowIncrement(10, 2));

      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(bloc.stateValue, equals(3));

      final queuedLogs = observer.telemetryLogs
          .where((l) => l.name == BlocTelemetryKeys.eventQueued)
          .toList();

      expect(queuedLogs, hasLength(1));
      expect(queuedLogs.first.metadata?['transformer'], equals('sequential'));
      expect(queuedLogs.first.metadata?['queue_wait_ms'], isA<int>());
    });

    test('zoneBlocKey exposes ambientZoneBlocKey', () {
      final cubit = TelemetryCounterCubit();
      expect(
        cubit.publicZoneBlocKey,
        equals(BlocSignalZoneKeys.ambientZoneBlocKey),
      );
    });

    test('restartable emits task_preempted telemetry on supersede', () async {
      final bloc = _RestartableTelemetryBloc();
      bloc.add(SlowIncrement(50, 100));
      await Future<void>.delayed(const Duration(milliseconds: 5));
      bloc.add(SlowIncrement(10, 200));

      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(bloc.stateValue, equals(200));

      final preemptedLogs = observer.telemetryLogs
          .where((l) => l.name == BlocTelemetryKeys.taskPreempted)
          .toList();

      expect(preemptedLogs, hasLength(1));
      final preemptedEvent = preemptedLogs.first.event! as SlowIncrement;
      expect(preemptedEvent.value, equals(100));
      expect(
        preemptedLogs.first.metadata,
        equals(
          {
            'transformer': 'restartable',
            'reason': 'superseded',
          },
        ),
      );
    });

    test(
      'restartable does not emit false task_preempted when active async '
      'handler completes before superseded slow handler (Issue #324: R10)',
      () async {
        final completer1 = Completer<void>();
        final completer2 = Completer<void>();
        final completer3 = Completer<void>();

        final bloc = _MixedRestartableTelemetryBloc({
          1: completer1.future,
          2: completer2.future,
          3: completer3.future,
        });
        addTearDown(bloc.close);

        // Event 1 (slow) starts.
        bloc.add(SlowIncrement(0, 1));
        await Future<void>.microtask(() {});

        // Event 2 (fast) supersedes Event 1.
        bloc.add(SlowIncrement(0, 2));
        await Future<void>.microtask(() {});

        // Event 2 completes while Event 1 is still pending.
        completer2.complete();
        await Future<void>.microtask(() {});
        expect(bloc.stateValue, equals(2));

        // Event 3 arrives while Event 1 is still pending.
        bloc.add(SlowIncrement(0, 3));
        await Future<void>.microtask(() {});

        completer3.complete();
        completer1.complete();
        await Future<void>.microtask(() {});
        expect(bloc.stateValue, equals(3));

        final preemptedLogs = observer.telemetryLogs
            .where((l) => l.name == BlocTelemetryKeys.taskPreempted)
            .toList();

        expect(preemptedLogs, hasLength(1));
        final preemptedEvent = preemptedLogs.first.event! as SlowIncrement;
        expect(preemptedEvent.value, equals(1));
      },
    );

    test(
      'restartable synchronous fast-path completion after superseding slow '
      'async handler does not emit false task_preempted on subsequent event '
      '(Issue #324: R10)',
      () async {
        final completer1 = Completer<void>();
        final completer3 = Completer<void>();

        final bloc = _MixedRestartableTelemetryBloc(
          {
            1: completer1.future,
            3: completer3.future,
          },
          syncValues: {2},
        );
        addTearDown(bloc.close);

        // Event 1 (slow async) starts.
        bloc.add(SlowIncrement(0, 1));
        await Future<void>.microtask(() {});

        // Event 2 (synchronous fast-path) supersedes Event 1 and completes
        // immediately in the same frame while Event 1 is still pending.
        bloc.add(SlowIncrement(0, 2));
        expect(bloc.stateValue, equals(2));

        // Event 3 arrives while Event 1 is still pending.
        bloc.add(SlowIncrement(0, 3));
        await Future<void>.microtask(() {});

        completer3.complete();
        completer1.complete();
        await Future<void>.microtask(() {});
        expect(bloc.stateValue, equals(3));

        final preemptedLogs = observer.telemetryLogs
            .where((l) => l.name == BlocTelemetryKeys.taskPreempted)
            .toList();

        expect(preemptedLogs, hasLength(1));
        final preemptedEvent = preemptedLogs.first.event! as SlowIncrement;
        expect(preemptedEvent.value, equals(1));
      },
    );

    test(
      'restartable synchronous throwing handler clears active execution token '
      'cleanly without leaking state to subsequent events (Issue #324: R10)',
      () async {
        final completer1 = Completer<void>();
        final completer3 = Completer<void>();

        final bloc = _MixedRestartableTelemetryBloc(
          {
            1: completer1.future,
            3: completer3.future,
          },
          throwingValues: {2},
        );
        addTearDown(bloc.close);

        // Event 1 (slow async) starts.
        bloc.add(SlowIncrement(0, 1));
        await Future<void>.microtask(() {});

        // Event 2 supersedes Event 1 and throws synchronously.
        bloc.add(SlowIncrement(0, 2));
        expect(observer.errorLogs, hasLength(1));

        // Event 3 arrives while Event 1 is still pending; since Event 2 threw
        // and terminated synchronously, Event 3 must NOT report Event 2 as
        // preempted.
        bloc.add(SlowIncrement(0, 3));
        await Future<void>.microtask(() {});

        completer3.complete();
        completer1.complete();
        await Future<void>.microtask(() {});
        expect(bloc.stateValue, equals(3));

        final preemptedLogs = observer.telemetryLogs
            .where((l) => l.name == BlocTelemetryKeys.taskPreempted)
            .toList();

        expect(preemptedLogs, hasLength(1));
        final preemptedEvent = preemptedLogs.first.event! as SlowIncrement;
        expect(preemptedEvent.value, equals(1));
      },
    );
  });

  group('(Issue #475) Per-Invocation Zone Dispatch Token Correlation', () {
    tearDown(() {
      BlocSignalObserver.observer = null;
    });

    test(
      '(Issue #475) ambientZoneDispatchTokenKey is unique per add() and '
      'present in onEvent, handler, and onEventCompleted',
      () async {
        final tokenLogs = <({
          String phase,
          Object? event,
          Object? token,
        })>[];

        final observer = _DispatchTokenRecordingObserver(tokenLogs);
        BlocSignalObserver.observer = observer;

        final bloc = _TokenTestBloc(
          onHandle: (event) {
            tokenLogs.add(
              (
                phase: 'handler',
                event: event,
                token: Zone
                    .current[BlocSignalZoneKeys.ambientZoneDispatchTokenKey],
              ),
            );
          },
        );

        final event1 = Increment();
        final event2 = Increment();

        bloc
          ..add(event1)
          ..add(event2);

        await Future<void>.microtask(() {});
        await bloc.close();

        final onEventTokens = tokenLogs
            .where((l) => l.phase == 'onEvent')
            .map((l) => l.token)
            .toList();
        final handlerTokens = tokenLogs
            .where((l) => l.phase == 'handler')
            .map((l) => l.token)
            .toList();
        final completedTokens = tokenLogs
            .where((l) => l.phase == 'onEventCompleted')
            .map((l) => l.token)
            .toList();

        expect(onEventTokens, hasLength(2));
        expect(handlerTokens, hasLength(2));
        expect(completedTokens, hasLength(2));

        expect(onEventTokens[0], isNotNull);
        expect(onEventTokens[1], isNotNull);
        expect(identical(onEventTokens[0], onEventTokens[1]), isFalse);

        expect(identical(handlerTokens[0], onEventTokens[0]), isTrue);
        expect(identical(completedTokens[0], onEventTokens[0]), isTrue);
        expect(identical(handlerTokens[1], onEventTokens[1]), isTrue);
        expect(identical(completedTokens[1], onEventTokens[1]), isTrue);
      },
    );
  });
}

class _DispatchTokenRecordingObserver extends BlocSignalObserver {
  _DispatchTokenRecordingObserver(this.logs);

  final List<({String phase, Object? event, Object? token})> logs;

  @override
  void onEvent(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    logs.add(
      (
        phase: 'onEvent',
        event: event,
        token: Zone.current[BlocSignalZoneKeys.ambientZoneDispatchTokenKey],
      ),
    );
  }

  @override
  void onEventCompleted(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEventCompleted(bloc, event);
    logs.add(
      (
        phase: 'onEventCompleted',
        event: event,
        token: Zone.current[BlocSignalZoneKeys.ambientZoneDispatchTokenKey],
      ),
    );
  }
}

class _TokenTestBloc extends BlocSignal<CounterEvent, int> {
  _TokenTestBloc({required void Function(CounterEvent event) onHandle})
      : super(initialState: 0) {
    on<Increment>((event, emit) {
      onHandle(event);
      emit(stateValue + 1);
    });
  }
}

class _MixedRestartableTelemetryBloc extends BlocSignal<CounterEvent, int> {
  _MixedRestartableTelemetryBloc(
    this._futures, {
    this.syncValues = const {},
    this.throwingValues = const {},
  }) : super(initialState: 0) {
    on<SlowIncrement>(
      (event, emit) {
        if (throwingValues.contains(event.value)) {
          throw Exception('Sync failure for ${event.value}');
        }
        if (syncValues.contains(event.value)) {
          emit(event.value);
          return null;
        }
        return _futures[event.value]!.then((_) {
          emit(event.value);
        });
      },
      transformer: restartable(),
    );
  }

  final Map<int, Future<void>> _futures;
  final Set<int> syncValues;
  final Set<int> throwingValues;
}
