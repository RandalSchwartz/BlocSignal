import 'dart:async';

import 'package:bloc_signals/bloc_signals.dart';
import 'package:meta/meta.dart';
import 'package:signals_core/signals_core.dart';
import 'package:test/test.dart';

class _TestCubit extends CubitSignal<int> {
  _TestCubit() : super(initialState: 0);

  void increment() => emit(value + 1);

  Object get exposedZoneBlocKey => zoneBlocKey;
}

sealed class _TestEvent {}

final class _IncrementEvent extends _TestEvent {}

class _TestBloc extends BlocSignal<_TestEvent, int> {
  _TestBloc({EventTransformer<_IncrementEvent, int>? transformer})
      : super(initialState: 0) {
    on<_IncrementEvent>(
      (event, emit) => emit(value + 1),
      transformer: transformer,
    );
  }
}

class _DefaultResettable with ResettableContainer {
  bool resetCalled = false;

  @override
  @mustCallSuper
  void onReset() {
    super.onReset();
    resetCalled = true;
  }
}

class _RecordingObserver extends BlocSignalObserver {
  final List<({String name, Object? event, Map<String, dynamic>? metadata})>
      telemetry = [];

  @override
  void onTelemetry(
    BlocSignalBase<dynamic> bloc,
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {
    telemetry.add((name: name, event: event, metadata: metadata));
  }
}

/// Minimal [BlocSignalBase] subclass that intentionally does NOT implement
/// [TelemetryEmitter] or [CloseCallbackRegistry], used to verify 1.x fallback
/// paths.
class _MinimalBlocBase extends BlocSignalBase<int> {
  _MinimalBlocBase() : _state = signal<int>(0);

  final Signal<int> _state;
  bool _closed = false;
  int fallbackTelemetryCount = 0;
  String? lastTelemetryName;
  bool closeCallbackRegistered = false;

  @override
  bool get isClosed => _closed;

  @override
  ReadonlySignal<int> get state => _state;

  @override
  int get value => _state.value;

  @override
  int get stateValue => _state.value;

  @override
  bool equals(int previous, int current) => previous == current;

  @override
  @protected
  Object get zoneEventKey => _zoneEventKey;
  final Object _zoneEventKey = Object();

  @override
  @protected
  Object get zoneBlocKey => BlocSignalZoneKeys.ambientZoneBlocKey;

  @override
  @protected
  void emit(int newState) {
    _state.value = newState;
  }

  @override
  @protected
  void handleTransition(Object event, int oldState, int newState) {}

  @override
  @protected
  @mustCallSuper
  void onChange(Change<int> change) {}

  @override
  @protected
  @mustCallSuper
  void onError(Object error, StackTrace stackTrace) {}

  @override
  @protected
  @mustCallSuper
  void emitError(Object error, [StackTrace? stackTrace]) {
    onError(error, stackTrace ?? StackTrace.current);
  }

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
    fallbackTelemetryCount++;
    lastTelemetryName = name;
  }

  @override
  @protected
  @mustCallSuper
  void onTelemetry(
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {}

  @override
  @protected
  void Function() createEffect(
    void Function() callback, {
    EffectOptions? options,
    void Function()? onDispose,
  }) =>
      () {};

  @override
  @internal
  void registerCloseCallback(void Function() callback) {
    closeCallbackRegistered = true;
  }

  @override
  @protected
  bool get isHistorySuppressed => false;

  @override
  @protected
  void runWithoutHistory(void Function() action) => action();

  @override
  @mustCallSuper
  Future<void> close() async {
    _closed = true;
  }
}

/// Spy [BlocSignalBase] implementing [CloseCallbackRegistry] to
/// deterministically verify that concurrency transformers register close
/// callbacks.
class _CloseSpyBloc extends _MinimalBlocBase implements CloseCallbackRegistry {
  final List<void Function()> registeredCallbacks = [];

  @override
  @internal
  void registerCloseCallback(void Function() callback) {
    registeredCallbacks.add(callback);
    closeCallbackRegistered = true;
  }

  @override
  @mustCallSuper
  Future<void> close() async {
    for (final callback in List<void Function()>.of(registeredCallbacks)) {
      callback();
    }
    registeredCallbacks.clear();
    await super.close();
  }
}

void main() {
  tearDown(() {
    BlocSignalObserver.observer = null;
  });

  group('Capability protocols (Issue #633)', () {
    test('CubitSignal implements all 6 capability protocols', () {
      final cubit = _TestCubit();
      addTearDown(cubit.close);

      expect(cubit, isA<ResettableContainer>());
      expect(cubit, isA<HistorySuppressionHost>());
      expect(cubit, isA<ManagedResourceScope>());
      expect(cubit, isA<TelemetryEmitter>());
      expect(cubit, isA<EventTransitionHost<int>>());
      expect(cubit, isA<CloseCallbackRegistry>());
    });

    test('BlocSignal implements all 6 capability protocols', () {
      final bloc = _TestBloc();
      addTearDown(bloc.close);

      expect(bloc, isA<ResettableContainer>());
      expect(bloc, isA<HistorySuppressionHost>());
      expect(bloc, isA<ManagedResourceScope>());
      expect(bloc, isA<TelemetryEmitter>());
      expect(bloc, isA<EventTransitionHost<int>>());
      expect(bloc, isA<CloseCallbackRegistry>());
    });

    test('BlocSignalBase zone keys alias canonical owners via identical()', () {
      expect(
        identical(
          // 1.x alias compatibility check.
          // ignore: deprecated_member_use_from_same_package
          BlocSignalBase.ambientZoneBlocKey,
          BlocSignalZoneKeys.ambientZoneBlocKey,
        ),
        isTrue,
      );
      expect(
        identical(
          // 1.x alias compatibility check.
          // ignore: deprecated_member_use_from_same_package
          BlocSignalBase.ambientZoneDispatchTokenKey,
          BlocSignalZoneKeys.ambientZoneDispatchTokenKey,
        ),
        isTrue,
      );
      expect(
        identical(
          // 1.x alias compatibility check.
          // ignore: deprecated_member_use_from_same_package
          BlocSignalBase.ambientZoneCancellationTokenKey,
          ambientZoneCancellationTokenKey,
        ),
        isTrue,
      );
    });

    test('CubitSignalMixin.zoneBlocKey returns canonical BlocSignalZoneKeys',
        () {
      final cubit = _TestCubit();
      addTearDown(cubit.close);

      expect(
        identical(
          cubit.exposedZoneBlocKey,
          BlocSignalZoneKeys.ambientZoneBlocKey,
        ),
        isTrue,
      );
    });

    test('CancellationToken.current reads canonical zone key directly', () {
      final token = CancellationToken(zone: Zone.current);
      runZoned(
        () {
          expect(identical(CancellationToken.current, token), isTrue);
        },
        zoneValues: {ambientZoneCancellationTokenKey: token},
      );
    });

    test('ResettableContainer.onReset default no-op supports super.onReset()',
        () {
      final target = _DefaultResettable()..onReset();
      expect(target.resetCalled, isTrue);
    });

    test('emitContainerTelemetry dispatches via TelemetryEmitter', () {
      final observer = _RecordingObserver();
      BlocSignalObserver.observer = observer;
      final cubit = _TestCubit();
      addTearDown(cubit.close);

      emitContainerTelemetry(
        cubit,
        'protocol_test',
        event: 'evt',
        metadata: const {'k': 'v'},
      );

      expect(observer.telemetry, hasLength(1));
      expect(observer.telemetry.first.name, 'protocol_test');
      expect(observer.telemetry.first.event, 'evt');
      expect(observer.telemetry.first.metadata, const {'k': 'v'});
    });

    test('emitContainerTelemetry falls back cleanly for minimal BlocSignalBase',
        () {
      final minimal = _MinimalBlocBase();
      addTearDown(minimal.close);

      emitContainerTelemetry(minimal, 'fallback_event');

      expect(minimal.fallbackTelemetryCount, 1);
      expect(minimal.lastTelemetryName, 'fallback_event');
    });

    test(
        'event transformers skip CloseCallbackRegistry when host lacks '
        'protocol', () async {
      final minimal = _MinimalBlocBase();
      addTearDown(minimal.close);

      final restartableTx = restartable<int, int>(bloc: minimal);
      await restartableTx(1, (e, emit) => emit(e), (_) {});

      final debounceTx = debounce<int, int>(
        const Duration(milliseconds: 5),
        bloc: minimal,
      );
      await debounceTx(2, (e, emit) => emit(e), (_) {});

      final throttleTx = throttle<int, int>(
        Duration.zero,
        bloc: minimal,
      );
      await throttleTx(3, (e, emit) => emit(e), (_) {});
      await Future<void>.delayed(Duration.zero);

      expect(minimal.closeCallbackRegistered, isFalse);
    });

    test(
        'event transformers register close callbacks for CloseCallbackRegistry',
        () async {
      // restartable
      final restartableSpy = _CloseSpyBloc();
      addTearDown(restartableSpy.close);
      final restartableTx = restartable<int, int>(bloc: restartableSpy);
      await restartableTx(1, (e, emit) => emit(e), (_) {});
      expect(restartableSpy.registeredCallbacks, hasLength(1));
      await restartableSpy.close();
      expect(restartableSpy.registeredCallbacks, isEmpty);

      // debounce
      final debounceSpy = _CloseSpyBloc();
      addTearDown(debounceSpy.close);
      final debounceTx = debounce<int, int>(
        const Duration(seconds: 5),
        bloc: debounceSpy,
      );
      final debounceFuture = debounceTx(2, (e, emit) => emit(e), (_) {});
      expect(debounceSpy.registeredCallbacks, hasLength(1));
      await debounceSpy.close();
      await debounceFuture;
      expect(debounceSpy.registeredCallbacks, isEmpty);

      // throttle
      final throttleSpy = _CloseSpyBloc();
      addTearDown(throttleSpy.close);
      final throttleTx = throttle<int, int>(
        const Duration(seconds: 5),
        trailing: true,
        bloc: throttleSpy,
      );
      await throttleTx(3, (e, emit) => emit(e), (_) {});
      final trailingFuture = throttleTx(4, (e, emit) => emit(e), (_) {});
      expect(throttleSpy.registeredCallbacks, hasLength(1));
      await throttleSpy.close();
      await trailingFuture;
      expect(throttleSpy.registeredCallbacks, isEmpty);
    });
  });
}
