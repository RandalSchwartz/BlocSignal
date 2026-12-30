import 'dart:async';

import 'package:bloc/bloc.dart' as bloc_lib;
import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_bloc/bloc_signals_bloc.dart';
import 'package:signals_core/signals_core.dart';
import 'package:test/test.dart';

// --- Classic Bloc & Cubit fixtures ---

sealed class CounterEvent {
  const CounterEvent();
}

final class IncrementEvent extends CounterEvent {
  const IncrementEvent();
}

final class DecrementEvent extends CounterEvent {
  const DecrementEvent();
}

class ClassicCounterBloc extends bloc_lib.Bloc<CounterEvent, int> {
  ClassicCounterBloc({int initialState = 0}) : super(initialState) {
    on<IncrementEvent>((event, emit) => emit(state + 1));
    on<DecrementEvent>((event, emit) => emit(state - 1));
  }
}

class ErrorMockBloc extends bloc_lib.Bloc<CounterEvent, int> {
  ErrorMockBloc() : super(0);

  final _controller = StreamController<int>.broadcast();

  @override
  Stream<int> get stream => _controller.stream;

  void emitStreamError(Object error) {
    _controller.addError(error);
  }

  @override
  Future<void> close() async {
    await _controller.close();
    await super.close();
  }
}

class ClassicCounterCubit extends bloc_lib.Cubit<int> {
  ClassicCounterCubit({int initialState = 0}) : super(initialState);

  void increment() => emit(state + 1);
  void decrement() => emit(state - 1);
}

class ErrorMockCubit extends bloc_lib.Cubit<int> {
  ErrorMockCubit() : super(0);

  final _controller = StreamController<int>.broadcast();

  @override
  Stream<int> get stream => _controller.stream;

  void emitStreamError(Object error) {
    _controller.addError(error);
  }

  @override
  Future<void> close() async {
    await _controller.close();
    await super.close();
  }
}

// --- Modern BlocSignal & CubitSignal fixtures ---

class ModernCounterBloc extends BlocSignal<CounterEvent, int> {
  ModernCounterBloc({super.initialState = 0}) {
    on<IncrementEvent>((event, emit) => emit(stateValue + 1));
    on<DecrementEvent>((event, emit) => emit(stateValue - 1));
  }
}

class ModernCounterCubit extends CubitSignal<int> {
  ModernCounterCubit({super.initialState = 0});

  void increment() => emit(stateValue + 1);
  void decrement() => emit(stateValue - 1);
}

class TestObserver extends BlocSignalObserver {
  final List<Object?> events = [];
  final List<Object?> completedEvents = [];
  final List<Change<dynamic>> changes = [];
  final List<Object> errors = [];
  final List<BlocSignalBase<dynamic>> created = [];
  final List<BlocSignalBase<dynamic>> closed = [];
  bool throwOnEvent = false;
  bool throwOnEventCompleted = false;

  @override
  void onCreate(BlocSignalBase<dynamic> bloc) {
    created.add(bloc);
  }

  @override
  void onEvent(BlocSignalBase<dynamic> bloc, Object? event) {
    events.add(event);
    if (throwOnEvent) {
      throw Exception('onEvent boom');
    }
  }

  @override
  void onEventCompleted(BlocSignalBase<dynamic> bloc, Object? event) {
    completedEvents.add(event);
    if (throwOnEventCompleted) {
      throw Exception('onEventCompleted boom');
    }
  }

  @override
  void onChange(BlocSignalBase<dynamic> bloc, Change<dynamic> change) {
    changes.add(change);
  }

  @override
  void onError(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  ) {
    errors.add(error);
  }

  @override
  void onClose(BlocSignalBase<dynamic> bloc) {
    closed.add(bloc);
  }
}

void main() {
  group('Classic Bloc -> BlocSignal (ClassicBlocSignal)', () {
    late ClassicCounterBloc classicBloc;

    setUp(() {
      classicBloc = ClassicCounterBloc();
    });

    tearDown(() async {
      await classicBloc.close();
    });

    test('initial state and reactive signal read', () async {
      final blocSignal = classicBloc.toBlocSignal();
      expect(blocSignal.stateValue, equals(0));
      expect(blocSignal.state.value, equals(0));
      expect(blocSignal.bloc, same(classicBloc));

      classicBloc.add(const IncrementEvent());
      await Future<void>.delayed(Duration.zero);

      expect(blocSignal.stateValue, equals(1));
      await blocSignal.close();
    });

    test('bidirectional mutation via adapter add(event)', () async {
      final blocSignal = classicBloc.toBlocSignal()
        ..add(const IncrementEvent());
      await Future<void>.delayed(Duration.zero);

      expect(classicBloc.state, equals(1));
      expect(blocSignal.stateValue, equals(1));

      blocSignal.add(const DecrementEvent());
      await Future<void>.delayed(Duration.zero);

      expect(classicBloc.state, equals(0));
      expect(blocSignal.stateValue, equals(0));

      await blocSignal.close();
    });

    test('custom equals and SignalOptions', () async {
      final blocSignal = classicBloc.toBlocSignal(
        equals: (prev, curr) => prev == curr,
        options: const SignalOptions<int>(name: 'custom_classic_bloc'),
      );

      expect(blocSignal.state.name, equals('custom_classic_bloc'));
      await blocSignal.close();
    });

    test('stream error forwards to onError and observer', () async {
      final observer = TestObserver();
      BlocSignalObserver.observer = observer;

      final mockBloc = ErrorMockBloc();
      final blocSignal = mockBloc.toBlocSignal();

      mockBloc.emitStreamError(Exception('stream failure'));
      await Future<void>.delayed(Duration.zero);

      expect(observer.errors, isNotEmpty);
      expect(observer.errors.first.toString(), contains('stream failure'));

      BlocSignalObserver.observer = null;
      await blocSignal.close();
      await mockBloc.close();
    });

    test('autoClose = true closes underlying classic bloc', () async {
      final blocSignal = classicBloc.toBlocSignal(autoClose: true);
      expect(classicBloc.isClosed, isFalse);

      await blocSignal.close();
      expect(classicBloc.isClosed, isTrue);
      expect(blocSignal.isClosed, isTrue);
    });

    test('autoClose = false preserves underlying classic bloc', () async {
      final blocSignal = classicBloc.toBlocSignal(autoClose: false);
      expect(classicBloc.isClosed, isFalse);

      await blocSignal.close();
      expect(classicBloc.isClosed, isFalse);
      expect(blocSignal.isClosed, isTrue);
    });

    test('add dropped after close', () async {
      final blocSignal = classicBloc.toBlocSignal();
      await blocSignal.close();

      blocSignal.add(const IncrementEvent());
      await Future<void>.delayed(Duration.zero);

      expect(classicBloc.state, equals(0));
    });

    test('observer onEvent and onChange tracking', () async {
      final observer = TestObserver();
      BlocSignalObserver.observer = observer;

      final blocSignal = classicBloc.toBlocSignal()
        ..add(const IncrementEvent());
      await Future<void>.delayed(Duration.zero);

      expect(observer.events, contains(isA<IncrementEvent>()));
      expect(observer.changes.any((c) => c.nextState == 1), isTrue);

      BlocSignalObserver.observer = null;
      await blocSignal.close();
    });

    test('classic bloc close closes adapter', () async {
      final blocSignal = classicBloc.toBlocSignal();
      await classicBloc.close();
      await Future<void>.delayed(Duration.zero);

      expect(blocSignal.isClosed, isTrue);
    });
  });

  group('Classic Cubit -> CubitSignal (ClassicCubitSignal)', () {
    late ClassicCounterCubit classicCubit;

    setUp(() {
      classicCubit = ClassicCounterCubit();
    });

    tearDown(() async {
      await classicCubit.close();
    });

    test('initial state, typed .cubit access and signal updates', () async {
      final cubitSignal = classicCubit.toBlocSignal();
      expect(cubitSignal.stateValue, equals(0));
      expect(cubitSignal.cubit, same(classicCubit));

      cubitSignal.cubit.increment();
      await Future<void>.delayed(Duration.zero);

      expect(cubitSignal.stateValue, equals(1));
      expect(classicCubit.state, equals(1));

      await cubitSignal.close();
    });

    test('custom equals and SignalOptions', () async {
      final cubitSignal = classicCubit.toBlocSignal(
        equals: (prev, curr) => false,
        options: const SignalOptions<int>(name: 'custom_classic_cubit'),
      );

      expect(cubitSignal.state.name, equals('custom_classic_cubit'));
      await cubitSignal.close();
    });

    test('stream error forwards to cubitSignal.onError and observer', () async {
      final observer = TestObserver();
      BlocSignalObserver.observer = observer;

      final mockCubit = ErrorMockCubit();
      final cubitSignal = mockCubit.toBlocSignal();

      mockCubit.emitStreamError(Exception('cubit boom'));
      await Future<void>.delayed(Duration.zero);

      expect(observer.errors, isNotEmpty);
      expect(observer.errors.first.toString(), contains('cubit boom'));

      BlocSignalObserver.observer = null;
      await cubitSignal.close();
      await mockCubit.close();
    });

    test('autoClose = true closes underlying classic cubit', () async {
      final cubitSignal = classicCubit.toBlocSignal(autoClose: true);
      expect(classicCubit.isClosed, isFalse);

      await cubitSignal.close();
      expect(classicCubit.isClosed, isTrue);
      expect(cubitSignal.isClosed, isTrue);
    });

    test('autoClose = false preserves underlying classic cubit', () async {
      final cubitSignal = classicCubit.toBlocSignal(autoClose: false);
      expect(classicCubit.isClosed, isFalse);

      await cubitSignal.close();
      expect(classicCubit.isClosed, isFalse);
      expect(cubitSignal.isClosed, isTrue);
    });

    test('classic cubit close closes adapter', () async {
      final cubitSignal = classicCubit.toBlocSignal();
      await classicCubit.close();
      await Future<void>.delayed(Duration.zero);

      expect(cubitSignal.isClosed, isTrue);
    });
  });

  group('Modern BlocSignal -> Classic Bloc (BlocSignalToClassicBloc)', () {
    late ModernCounterBloc modernBloc;

    setUp(() {
      modernBloc = ModernCounterBloc();
    });

    tearDown(() async {
      await modernBloc.close();
    });

    test('initial state and stream propagation', () async {
      final classicAdapter = modernBloc.toClassicBloc();
      expect(classicAdapter.state, equals(0));
      expect(classicAdapter.value, equals(0));
      expect(classicAdapter.blocSignal, same(modernBloc));

      final emittedStates = <int>[];
      final sub = classicAdapter.stream.listen(emittedStates.add);

      modernBloc.add(const IncrementEvent());
      await Future<void>.delayed(Duration.zero);

      expect(classicAdapter.state, equals(1));
      expect(classicAdapter.value, equals(1));
      expect(emittedStates, contains(1));

      await sub.cancel();
      await classicAdapter.close();
    });

    test('reverse mutation: classicAdapter.add(event) forwards to modernBloc',
        () async {
      final classicAdapter = modernBloc.toClassicBloc()
        ..add(const IncrementEvent());
      await Future<void>.delayed(Duration.zero);

      expect(modernBloc.stateValue, equals(1));
      expect(classicAdapter.state, equals(1));

      classicAdapter.add(const DecrementEvent());
      await Future<void>.delayed(Duration.zero);

      expect(modernBloc.stateValue, equals(0));
      expect(classicAdapter.state, equals(0));

      await classicAdapter.close();
    });

    test('autoClose = true closes modernBloc', () async {
      final classicAdapter = modernBloc.toClassicBloc(autoClose: true);
      expect(modernBloc.isClosed, isFalse);

      await classicAdapter.close();
      expect(classicAdapter.isClosed, isTrue);
      expect(modernBloc.isClosed, isTrue);
    });

    test('autoClose = false preserves modernBloc', () async {
      final classicAdapter = modernBloc.toClassicBloc(autoClose: false);
      expect(modernBloc.isClosed, isFalse);

      await classicAdapter.close();
      expect(classicAdapter.isClosed, isTrue);
      expect(modernBloc.isClosed, isFalse);
    });
  });

  group('Modern CubitSignal -> Classic Cubit (BlocSignalToClassicCubit)', () {
    late ModernCounterCubit modernCubit;

    setUp(() {
      modernCubit = ModernCounterCubit();
    });

    tearDown(() async {
      await modernCubit.close();
    });

    test('initial state, typed getters and stream updates', () async {
      final classicCubit = modernCubit.toClassicCubit();
      expect(classicCubit.state, equals(0));
      expect(classicCubit.value, equals(0));
      expect(classicCubit.blocSignal, same(modernCubit));
      expect(classicCubit.cubit, same(modernCubit));

      final emittedStates = <int>[];
      final sub = classicCubit.stream.listen(emittedStates.add);

      modernCubit.increment();
      await Future<void>.delayed(Duration.zero);

      expect(classicCubit.state, equals(1));
      expect(classicCubit.value, equals(1));
      expect(emittedStates, contains(1));

      await sub.cancel();
      await classicCubit.close();
    });

    test('toClassicBloc on CubitSignal returns classic cubit adapter',
        () async {
      final classicCubit = modernCubit.toClassicBloc();
      expect(classicCubit.state, equals(0));

      modernCubit.increment();
      await Future<void>.delayed(Duration.zero);

      expect(classicCubit.state, equals(1));
      await classicCubit.close();
    });

    test('autoClose = true closes modernCubit', () async {
      final classicCubit = modernCubit.toClassicCubit(autoClose: true);
      expect(modernCubit.isClosed, isFalse);

      await classicCubit.close();
      expect(classicCubit.isClosed, isTrue);
      expect(modernCubit.isClosed, isTrue);
    });

    test('autoClose = false preserves modernCubit', () async {
      final classicCubit = modernCubit.toClassicCubit(autoClose: false);
      expect(modernCubit.isClosed, isFalse);

      await classicCubit.close();
      expect(classicCubit.isClosed, isTrue);
      expect(modernCubit.isClosed, isFalse);
    });
  });

  group('Generic BlocSignalBase toClassicBloc and toClassicCubit', () {
    test('toClassicBloc and toClassicCubit on BlocSignalBase', () async {
      final BlocSignalBase<int> base = ModernCounterCubit(initialState: 10);
      final classicCubit = base.toClassicCubit();
      final classicBloc = base.toClassicBloc();

      expect(classicCubit.state, equals(10));
      expect(classicBloc.state, equals(10));

      await classicCubit.close();
      await classicBloc.close();
      await base.close();
    });
  });

  group('Classic Adapter Latency Contract (Issue #303: F11)', () {
    test(
      'ClassicBlocSignal exhibits asynchronous stream latency from '
      'underlying classic bloc stream',
      () async {
        final classicBloc = ClassicCounterBloc();
        final blocSignal = classicBloc.toBlocSignal();

        expect(blocSignal.stateValue, equals(0));

        // Dispatch event:
        blocSignal.add(const IncrementEvent());

        // Immediately after add(), stateValue still holds old state (0)
        // because classic Bloc processes events through stream transformers.
        expect(blocSignal.stateValue, equals(0));

        // After 1 microtask, the event reaches the transformer handler,
        // but the state emission is queued on the broadcast stream.
        await Future<void>.microtask(() {});
        expect(blocSignal.stateValue, equals(0));

        // After the 2nd microtask, the state emission arrives at the adapter.
        await Future<void>.microtask(() {});
        expect(blocSignal.stateValue, equals(1));

        await blocSignal.close();
        await classicBloc.close();
      },
    );

    test(
      'ClassicCubitSignal exhibits 1-microtask propagation latency from '
      'underlying classic cubit stream',
      () async {
        final classicCubit = ClassicCounterCubit();
        final cubitSignal = classicCubit.toBlocSignal();

        expect(cubitSignal.stateValue, equals(0));

        // Invoke mutation on classic cubit:
        classicCubit.increment();

        // While cubit.state synchronously changed to 1, cubit.stream delivers
        // to listeners on the microtask loop, so cubitSignal.stateValue
        // remains 0 immediately.
        expect(classicCubit.state, equals(1));
        expect(cubitSignal.stateValue, equals(0));

        // After an event loop turn, the stream emission updates the signal.
        await Future<void>.microtask(() {});
        expect(cubitSignal.stateValue, equals(1));

        await cubitSignal.close();
        await classicCubit.close();
      },
    );
  });

  group('(Issue #470) ClassicBlocSignal event span pairing & isolation', () {
    test(
      'ClassicBlocSignal.add pairs onEvent and onEventCompleted and isolates '
      'throwing onEvent/onEventCompleted',
      () async {
        final observer = TestObserver()
          ..throwOnEvent = true
          ..throwOnEventCompleted = true;
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = null);

        final classicBloc = ClassicCounterBloc();
        addTearDown(classicBloc.close);
        final blocSignal = classicBloc.toBlocSignal();
        addTearDown(blocSignal.close);

        blocSignal.add(const IncrementEvent());
        await Future<void>.delayed(Duration.zero);

        expect(observer.events, contains(isA<IncrementEvent>()));
        expect(observer.completedEvents, contains(isA<IncrementEvent>()));
        expect(
          observer.errors.where((e) => e.toString().contains('onEvent boom')),
          hasLength(1),
        );
        expect(
          observer.errors.where(
            (e) => e.toString().contains('onEventCompleted boom'),
          ),
          hasLength(1),
        );
        expect(classicBloc.state, equals(1));
      },
    );

    test(
      'ClassicBlocSignal.add still calls onEventCompleted in finally when '
      'underlying bloc.add throws',
      () async {
        final observer = TestObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = null);

        final throwingBloc = _ThrowingAddClassicBloc();
        addTearDown(throwingBloc.close);
        final blocSignal = throwingBloc.toBlocSignal();
        addTearDown(blocSignal.close);

        expect(
          () => blocSignal.add(const IncrementEvent()),
          throwsStateError,
        );
        expect(observer.events, contains(isA<IncrementEvent>()));
        expect(observer.completedEvents, contains(isA<IncrementEvent>()));
        expect(observer.errors, contains(isA<StateError>()));
      },
    );

    test(
      'ClassicBlocSignal.add isolates Exception thrown by underlying bloc.add '
      'via onError and still calls onEventCompleted',
      () async {
        final observer = TestObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = null);

        final throwingBloc = _ThrowingExceptionAddClassicBloc();
        addTearDown(throwingBloc.close);
        final blocSignal = throwingBloc.toBlocSignal();
        addTearDown(blocSignal.close);

        expect(
          () => blocSignal.add(const IncrementEvent()),
          returnsNormally,
        );
        expect(observer.events, contains(isA<IncrementEvent>()));
        expect(observer.completedEvents, contains(isA<IncrementEvent>()));
        expect(observer.errors, contains(isA<FormatException>()));
      },
    );
  });

  group('(Issue #470) BlocSignalToClassic* close propagation', () {
    test(
      'BlocSignalToClassicBloc closes automatically when wrapped BlocSignal '
      'closes after construction or is already closed',
      () async {
        final modernBloc = ModernCounterBloc();
        final classicAdapter = modernBloc.toClassicBloc();
        expect(classicAdapter.isClosed, isFalse);

        await modernBloc.close();
        await Future<void>.delayed(Duration.zero);
        expect(classicAdapter.isClosed, isTrue);

        // Already closed before construction
        final preClosedClassic = modernBloc.toClassicBloc();
        await Future<void>.delayed(Duration.zero);
        expect(preClosedClassic.isClosed, isTrue);
        await preClosedClassic.close();
        expect(preClosedClassic.isClosed, isTrue);

        // Concurrent / second close() awaits in-flight closeFuture
        final concurrentBloc = ModernCounterBloc();
        final concurrentClassic = concurrentBloc.toClassicBloc(autoClose: true);
        unawaited(concurrentClassic.close());
        await concurrentClassic.close();
        expect(concurrentClassic.isClosed, isTrue);
        expect(concurrentBloc.isClosed, isTrue);
      },
    );

    test(
      'BlocSignalToClassicCubit closes automatically when wrapped CubitSignal '
      'closes after construction or is already closed',
      () async {
        final modernCubit = ModernCounterCubit();
        final classicCubit = modernCubit.toClassicCubit();
        expect(classicCubit.isClosed, isFalse);

        await modernCubit.close();
        await Future<void>.delayed(Duration.zero);
        expect(classicCubit.isClosed, isTrue);
        await classicCubit.close();
        expect(classicCubit.isClosed, isTrue);

        // Already closed before construction
        final preClosedClassic = modernCubit.toClassicCubit();
        await Future<void>.delayed(Duration.zero);
        expect(preClosedClassic.isClosed, isTrue);
        await preClosedClassic.close();
        expect(preClosedClassic.isClosed, isTrue);

        // Concurrent / second close() awaits in-flight closeFuture
        final concurrentCubit = ModernCounterCubit();
        final concurrentClassic =
            concurrentCubit.toClassicCubit(autoClose: true);
        unawaited(concurrentClassic.close());
        await concurrentClassic.close();
        expect(concurrentClassic.isClosed, isTrue);
        expect(concurrentCubit.isClosed, isTrue);
      },
    );

    test(
      'synchronous re-entrant close() inside BlocObserver.onClose returns '
      'identical shared close future',
      () async {
        final previousBlocObserver = bloc_lib.Bloc.observer;
        final reentrantObserver = _ReentrantOnCloseObserver();
        bloc_lib.Bloc.observer = reentrantObserver;
        addTearDown(() => bloc_lib.Bloc.observer = previousBlocObserver);

        final modernBloc = ModernCounterBloc();
        final classicBloc = modernBloc.toClassicBloc(autoClose: true);
        final outerBlocFuture = classicBloc.close();
        await outerBlocFuture;
        expect(
          identical(
            reentrantObserver.reentrantFutures[classicBloc],
            outerBlocFuture,
          ),
          isTrue,
        );

        final modernCubit = ModernCounterCubit();
        final classicCubit = modernCubit.toClassicCubit(autoClose: true);
        final outerCubitFuture = classicCubit.close();
        await outerCubitFuture;
        expect(
          identical(
            reentrantObserver.reentrantFutures[classicCubit],
            outerCubitFuture,
          ),
          isTrue,
        );
      },
    );

    test(
      'BlocObserver.onClose is invoked exactly once when closing '
      'BlocSignalToClassicBloc and BlocSignalToClassicCubit with '
      'autoClose=true',
      () async {
        final previousBlocObserver = bloc_lib.Bloc.observer;
        final countingObserver = _CountingClassicBlocObserver();
        bloc_lib.Bloc.observer = countingObserver;
        addTearDown(() => bloc_lib.Bloc.observer = previousBlocObserver);

        final modernBloc = ModernCounterBloc();
        final classicBloc = modernBloc.toClassicBloc(autoClose: true);
        await classicBloc.close();
        await Future<void>.delayed(Duration.zero);
        expect(countingObserver.closedBlocs[classicBloc], equals(1));

        final modernCubit = ModernCounterCubit();
        final classicCubit = modernCubit.toClassicCubit(autoClose: true);
        await classicCubit.close();
        await Future<void>.delayed(Duration.zero);
        expect(countingObserver.closedBlocs[classicCubit], equals(1));
      },
    );
  });

  group('(Issue #634) Capability Protocol Migration', () {
    test(
      'BlocSignalToClassicCubit falls back to BlocSignalBase.createEffect for '
      'bare BlocSignalBase subclasses',
      () async {
        final bare = _BareBlocSignalBaseContainer();
        final classic =
            BlocSignalToClassicCubit<_BareBlocSignalBaseContainer, int>(bare);

        expect(classic.state, equals(0));
        expect(bare.createEffectCalls, equals(1));

        bare.emit(5);
        expect(classic.state, equals(5));

        await bare.close();
        await Future<void>.delayed(Duration.zero);
        expect(classic.isClosed, isTrue);
      },
    );
  });
}

class _CountingClassicBlocObserver extends bloc_lib.BlocObserver {
  final Map<bloc_lib.BlocBase<dynamic>, int> closedBlocs = {};

  @override
  void onClose(bloc_lib.BlocBase<dynamic> bloc) {
    super.onClose(bloc);
    closedBlocs[bloc] = (closedBlocs[bloc] ?? 0) + 1;
  }
}

class _ReentrantOnCloseObserver extends bloc_lib.BlocObserver {
  final Map<bloc_lib.BlocBase<dynamic>, Future<void>> reentrantFutures = {};

  @override
  void onClose(bloc_lib.BlocBase<dynamic> bloc) {
    super.onClose(bloc);
    if (!reentrantFutures.containsKey(bloc)) {
      reentrantFutures[bloc] = bloc.close();
    }
  }
}

class _ThrowingExceptionAddClassicBloc
    extends bloc_lib.Bloc<CounterEvent, int> {
  _ThrowingExceptionAddClassicBloc() : super(0);

  @override
  void add(CounterEvent event) {
    throw const FormatException('classic bloc add exception');
  }
}

class _ThrowingAddClassicBloc extends bloc_lib.Bloc<CounterEvent, int> {
  _ThrowingAddClassicBloc() : super(0);

  @override
  void add(CounterEvent event) {
    throw StateError('classic bloc add failed');
  }
}

class _BareBlocSignalBaseContainer extends BlocSignalBase<int> {
  _BareBlocSignalBaseContainer() : _state = signal<int>(0);

  final Signal<int> _state;
  bool _closed = false;
  int createEffectCalls = 0;
  final List<void Function()> _onDisposeCallbacks = [];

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
  Object get zoneEventKey => Object();

  @override
  Object get zoneBlocKey => BlocSignalZoneKeys.ambientZoneBlocKey;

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
  }) {
    createEffectCalls++;
    callback();
    if (onDispose != null) {
      _onDisposeCallbacks.add(onDispose);
    }
    return () {};
  }

  @override
  Future<void> close() async {
    _closed = true;
    for (final cb in _onDisposeCallbacks) {
      cb();
    }
    _onDisposeCallbacks.clear();
  }

  @override
  bool get isHistorySuppressed => false;

  @override
  void runWithoutHistory(void Function() action) => action();
}
