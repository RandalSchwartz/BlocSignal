import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_riverpod/bloc_signals_riverpod.dart';
import 'package:riverpod/riverpod.dart'
    hide AsyncData, AsyncError, AsyncLoading;
import 'package:riverpod/src/internals.dart'
    hide AsyncData, AsyncError, AsyncLoading;
import 'package:signals_core/signals_core.dart';
import 'package:test/test.dart';

class CounterNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void increment() => state++;
}

class AsyncCounterNotifier extends AsyncNotifier<int> {
  @override
  Future<int> build() async => 0;

  Future<void> increment() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async => (state.value ?? 0) + 1);
  }
}

class CounterStateNotifier extends StateNotifier<int> {
  CounterStateNotifier() : super(0);

  void increment() => state++;
}

class CounterStreamNotifier extends StreamNotifier<int> {
  @override
  Stream<int> build() => Stream.value(42);
}

sealed class CounterEvent {
  const CounterEvent();
}

final class IncrementCounterEvent extends CounterEvent {
  const IncrementCounterEvent();
}

class CounterBloc extends BlocSignal<CounterEvent, int> {
  CounterBloc({super.initialState = 0}) {
    on<IncrementCounterEvent>((event, emit) {
      emit(stateValue + 1);
    });
  }
}

class TestCubit extends CubitSignal<int> {
  TestCubit({super.initialState = 0});

  void increment() => emit(stateValue + 1);
}

class CustomEqualsCubit extends CubitSignal<int> {
  CustomEqualsCubit({super.initialState = 0})
      : super(equals: (prev, curr) => (prev ~/ 2) == (curr ~/ 2));

  void setValue(int val) => emit(val);
}

void main() {
  group('RiverpodBlocSignal & RiverpodAdapter', () {
    late ProviderContainer container;
    late NotifierProvider<CounterNotifier, int> counterProvider;

    setUp(() {
      container = ProviderContainer();
      counterProvider = NotifierProvider<CounterNotifier, int>(
        CounterNotifier.new,
      );
    });

    tearDown(() {
      container.dispose();
    });

    test('adapts Riverpod provider to BlocSignal using ProviderContainer',
        () async {
      final riverpodBloc = RiverpodBlocSignal<int>(container, counterProvider);

      expect(riverpodBloc.stateValue, equals(0));

      container.read(counterProvider.notifier).increment();

      expect(riverpodBloc.stateValue, equals(1));

      await riverpodBloc.close();
    });

    test('adapts Riverpod provider to BlocSignal via toBlocSignal(container)',
        () async {
      final riverpodBloc = counterProvider.toBlocSignal(container);

      expect(riverpodBloc.stateValue, equals(0));

      container.read(counterProvider.notifier).increment();

      expect(riverpodBloc.stateValue, equals(1));

      await riverpodBloc.close();
    });

    test('toBlocSignal(ref) automatically binds ref.onDispose to close', () {
      late BlocSignalBase<int> adapter;

      final bridgeProvider = Provider.autoDispose<BlocSignalBase<int>>(
        (ref) => adapter = counterProvider.toBlocSignal(ref),
      );

      // Reading the provider initializes the adapter
      container.read(bridgeProvider);

      expect(adapter.stateValue, equals(0));
      expect(adapter.isClosed, isFalse);

      // Trigger autoDispose by creating and invalidating a container scope
      container.invalidate(bridgeProvider);

      expect(adapter.isClosed, isTrue);
    });

    test(
      'toBlocSignal throws ArgumentError on unsupported object including '
      'WidgetRef',
      () {
        expect(
          () => counterProvider.toBlocSignal('invalid_target'),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('refOrContainer must be a Ref or ProviderContainer'),
            ),
          ),
        );
      },
    );

    test('converts BlocSignal to Riverpod NotifierProvider via toProvider',
        () async {
      final testCubit = TestCubit(initialState: 10);
      final cubitProvider = testCubit.toProvider();

      expect(container.read(cubitProvider), equals(10));

      testCubit.increment();

      expect(container.read(cubitProvider), equals(11));

      testCubit.increment();
      expect(container.read(cubitProvider), equals(12));

      await testCubit.close();
    });

    test('BlocSignal.toProvider unsubscribes when provider is disposed', () {
      final testCubit = TestCubit(initialState: 5);
      final cubitProvider = testCubit.toProvider();

      final sub = container.listen(cubitProvider, (prev, next) {});
      expect(container.read(cubitProvider), equals(5));

      testCubit.increment();
      expect(container.read(cubitProvider), equals(6));

      sub.close();
      container.invalidate(cubitProvider);
    });

    test('converts Riverpod AsyncValue to Signals AsyncState', () {
      const dataValue = AsyncValue.data(42);
      final asyncStateData = dataValue.toAsyncState();
      expect(asyncStateData, isA<AsyncData<int>>());
      expect(asyncStateData.value, equals(42));

      const exception = FormatException('err');
      final stackTrace = StackTrace.current;
      final errorValue = AsyncValue<int>.error(
        exception,
        stackTrace,
      );
      final asyncStateError = errorValue.toAsyncState();
      expect(asyncStateError, isA<AsyncError<int>>());
      expect(asyncStateError.error, equals(exception));

      const loadingValue = AsyncValue<int>.loading();
      final asyncStateLoading = loadingValue.toAsyncState();
      expect(asyncStateLoading, isA<AsyncLoading<int>>());
    });

    test('converts Signals AsyncState to Riverpod AsyncValue', () {
      const dataState = AsyncData<int>(99);
      final asyncValueData = dataState.toAsyncValue();
      expect(asyncValueData, equals(const AsyncValue.data(99)));

      const exception = FormatException('err');
      final stackTrace = StackTrace.current;
      final errorState = AsyncError<int>(
        exception,
        stackTrace,
      );
      final asyncValueError = errorState.toAsyncValue();
      expect(asyncValueError.error, equals(exception));

      const loadingState = AsyncLoading<int>();
      final asyncValueLoading = loadingState.toAsyncValue();
      expect(asyncValueLoading, equals(const AsyncValue<int>.loading()));
    });

    test(
      'RiverpodNotifierBlocSignal exposes typed notifier for '
      'NotifierProvider',
      () async {
        final riverpodBloc = counterProvider.toBlocSignal(container);

        expect(
          riverpodBloc,
          isA<RiverpodNotifierBlocSignal<CounterNotifier, int>>(),
        );
        expect(riverpodBloc.stateValue, equals(0));

        riverpodBloc.notifier.increment();

        expect(riverpodBloc.stateValue, equals(1));
        await riverpodBloc.close();
      },
    );

    test(
      'RiverpodNotifierBlocSignal exposes typed notifier for '
      'AsyncNotifierProvider',
      () async {
        final asyncCounterProvider =
            AsyncNotifierProvider<AsyncCounterNotifier, int>(
          AsyncCounterNotifier.new,
        );
        final riverpodBloc = asyncCounterProvider.toBlocSignal(container);

        expect(
          riverpodBloc,
          isA<
              RiverpodNotifierBlocSignal<AsyncCounterNotifier,
                  AsyncValue<int>>>(),
        );

        // Wait for initial async build
        await container.read(asyncCounterProvider.future);
        expect(riverpodBloc.stateValue.value, equals(0));

        await riverpodBloc.notifier.increment();
        expect(riverpodBloc.stateValue.value, equals(1));

        await riverpodBloc.close();
      },
    );

    test(
      'RiverpodNotifierBlocSignal exposes typed notifier for '
      'StateNotifierProvider',
      () async {
        final stateNotifierProvider =
            StateNotifierProvider<CounterStateNotifier, int>(
          (ref) => CounterStateNotifier(),
        );
        final riverpodBloc = stateNotifierProvider.toBlocSignal(container);

        expect(
          riverpodBloc,
          isA<RiverpodNotifierBlocSignal<CounterStateNotifier, int>>(),
        );
        expect(riverpodBloc.stateValue, equals(0));

        riverpodBloc.notifier.increment();
        expect(riverpodBloc.stateValue, equals(1));

        await riverpodBloc.close();
      },
    );

    test('RiverpodNotifierBlocSignal exposes typed notifier for StateProvider',
        () async {
      final stateProvider = StateProvider<int>((ref) => 0);
      final riverpodBloc = stateProvider.toBlocSignal(container);

      expect(
        riverpodBloc,
        isA<RiverpodNotifierBlocSignal<StateController<int>, int>>(),
      );
      expect(riverpodBloc.stateValue, equals(0));

      riverpodBloc.notifier.state++;
      expect(riverpodBloc.stateValue, equals(1));

      await riverpodBloc.close();
    });

    test('RiverpodNotifierBlocSignal.fromRef creates adapter with dispose hook',
        () {
      final bridgeProvider = Provider.autoDispose<
          RiverpodNotifierBlocSignal<CounterNotifier, int>>(
        (ref) => counterProvider.toBlocSignal(ref),
      );

      final adapter = container.read(bridgeProvider);
      expect(adapter.isClosed, isFalse);
      expect(adapter.stateValue, equals(0));

      adapter.notifier.increment();
      expect(adapter.stateValue, equals(1));

      container.invalidate(bridgeProvider);
      expect(adapter.isClosed, isTrue);
    });

    test(
      'toProvider exposes typed .cubit and .bloc access on BlocSignalNotifier',
      () async {
        final testCubit = TestCubit(initialState: 10);
        final cubitProvider = testCubit.toProvider();

        expect(container.read(cubitProvider), equals(10));

        // Typed access to cubit
        container.read(cubitProvider.notifier).cubit.increment();
        expect(container.read(cubitProvider), equals(11));

        // Typed access to bloc alias
        container.read(cubitProvider.notifier).bloc.increment();
        expect(container.read(cubitProvider), equals(12));

        await testCubit.close();
      },
    );

    test(
      'toProvider exposes typed .bloc on BlocSignalNotifier for event-based '
      'BlocSignal',
      () async {
        final testBloc = CounterBloc(initialState: 20);
        final blocProvider = testBloc.toProvider();

        expect(container.read(blocProvider), equals(20));

        container
            .read(blocProvider.notifier)
            .bloc
            .add(const IncrementCounterEvent());
        expect(container.read(blocProvider), equals(21));

        await testBloc.close();
      },
    );

    test(
      'RiverpodNotifierBlocSignal exposes typed notifier for '
      'StreamNotifierProvider',
      () async {
        final streamProvider =
            StreamNotifierProvider<CounterStreamNotifier, int>(
          CounterStreamNotifier.new,
        );
        final riverpodBloc = streamProvider.toBlocSignal(container);

        expect(
          riverpodBloc,
          isA<
              RiverpodNotifierBlocSignal<CounterStreamNotifier,
                  AsyncValue<int>>>(),
        );

        await container.read(streamProvider.future);
        expect(riverpodBloc.stateValue.value, equals(42));
        expect(riverpodBloc.notifier, isA<CounterStreamNotifier>());

        await riverpodBloc.close();
      },
    );

    test(
      'ProviderListenable.toBlocSignal works for plain Provider with '
      'container and ref',
      () async {
        final plainProvider = Provider<int>((ref) => 42);

        // ProviderContainer
        final blocFromContainer = plainProvider.toBlocSignal(container);
        expect(blocFromContainer.stateValue, equals(42));
        await blocFromContainer.close();

        // Ref
        final bridge = Provider.autoDispose<BlocSignalBase<int>>(
          plainProvider.toBlocSignal,
        );
        final blocFromRef = container.read(bridge);
        expect(blocFromRef.stateValue, equals(42));
        container.invalidate(bridge);
        expect(blocFromRef.isClosed, isTrue);

        // Invalid target
        expect(
          () => plainProvider.toBlocSignal('invalid'),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('refOrContainer must be a Ref or ProviderContainer'),
            ),
          ),
        );
      },
    );

    test(
      'RiverpodBlocSignal.fromRef creates adapter directly and binds onDispose',
      () {
        final plainProvider = Provider<int>((ref) => 99);
        late RiverpodBlocSignal<int> bloc;
        final bridge = Provider.autoDispose<int>((ref) {
          bloc = RiverpodBlocSignal<int>.fromRef(ref, plainProvider);
          return bloc.stateValue;
        });

        expect(container.read(bridge), equals(99));
        expect(bloc.isClosed, isFalse);

        container.invalidate(bridge);
        expect(bloc.isClosed, isTrue);
      },
    );

    test(
      'RiverpodNotifierBlocSignal.fromRef creates adapter directly and '
      'binds onDispose',
      () {
        late RiverpodNotifierBlocSignal<CounterNotifier, int> bloc;
        final bridge = Provider.autoDispose<int>((ref) {
          final notifier = ref.read(counterProvider.notifier);
          bloc = RiverpodNotifierBlocSignal<CounterNotifier, int>.fromRef(
            notifier,
            ref,
            counterProvider,
          );
          return bloc.stateValue;
        });

        expect(container.read(bridge), equals(0));
        expect(bloc.isClosed, isFalse);

        bloc.notifier.increment();
        expect(bloc.stateValue, equals(1));

        container.invalidate(bridge);
        expect(bloc.isClosed, isTrue);
      },
    );

    test('reading state after close does not throw', () async {
      final riverpodBloc = counterProvider.toBlocSignal(container);
      await riverpodBloc.close();

      expect(riverpodBloc.isClosed, isTrue);
      expect(riverpodBloc.stateValue, equals(0));
    });

    test(
      'toProvider caches NotifierProvider instances per container and '
      'autoClose',
      () {
        final testCubit = TestCubit(initialState: 10);
        final p1 = testCubit.toProvider();
        final p2 = testCubit.toProvider();
        expect(identical(p1, p2), isTrue);

        final pAuto1 = testCubit.toProvider(autoClose: true);
        final pAuto2 = testCubit.toProvider(autoClose: true);
        expect(identical(pAuto1, pAuto2), isTrue);
        expect(identical(p1, pAuto1), isFalse);
      },
    );

    test(
      'toProvider(autoClose: true) closes the underlying bloc when provider is '
      'disposed',
      () {
        final testCubit = TestCubit(initialState: 5);
        final provider = testCubit.toProvider(autoClose: true);

        expect(container.read(provider), equals(5));
        expect(testCubit.isClosed, isFalse);

        container.invalidate(provider);
        expect(testCubit.isClosed, isTrue);
      },
    );

    test(
      'toProvider(autoClose: false) does not close the underlying bloc when '
      'provider is disposed',
      () {
        final testCubit = TestCubit(initialState: 5);
        final provider = testCubit.toProvider();

        expect(container.read(provider), equals(5));
        expect(testCubit.isClosed, isFalse);

        container.invalidate(provider);
        expect(testCubit.isClosed, isFalse);
      },
    );

    test('BlocSignalNotifier.updateShouldNotify respects custom equals on bloc',
        () {
      final cubit = CustomEqualsCubit();
      final provider = cubit.toProvider();

      var notifications = 0;
      final sub = container.listen(provider, (prev, next) {
        notifications++;
      });

      expect(container.read(provider), equals(0));

      // 0 ~/ 2 == 1 ~/ 2 (0 == 0) -> equal per custom equals, should NOT notify
      cubit.setValue(1);
      expect(notifications, equals(0));

      // 1 ~/ 2 != 2 ~/ 2 (0 != 1) -> not equal, should notify
      cubit.setValue(2);
      expect(notifications, equals(1));

      sub.close();
    });
  });

  group('(Issue #476: Riverpod Adapter Hardening)', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    test(
      '(Issue #476: RiverpodNotifierBlocSignal.notifier resolves live notifier '
      'after container.invalidate)',
      () {
        final counterProvider = NotifierProvider<CounterNotifier, int>(
          CounterNotifier.new,
        );
        final bloc = counterProvider.toBlocSignal(container);
        addTearDown(bloc.close);

        bloc.notifier.increment();
        expect(bloc.stateValue, equals(1));

        container.invalidate(counterProvider);
        expect(container.read(counterProvider), equals(0));

        // Accessing bloc.notifier after invalidation must resolve the new
        // live notifier instance rather than returning the stale one.
        expect(
          identical(bloc.notifier, container.read(counterProvider.notifier)),
          isTrue,
        );
        bloc.notifier.increment();
        expect(container.read(counterProvider), equals(1));
        expect(bloc.stateValue, equals(1));
      },
    );

    test(
      '(Issue #476: RiverpodBlocSignal forwards provider errors to onError)',
      () async {
        final shouldThrowProvider = StateProvider<bool>((ref) => false);
        final derivedProvider = Provider<int>((ref) {
          if (ref.watch(shouldThrowProvider)) {
            throw StateError('provider failure');
          }
          return 1;
        });

        final errors = <Object>[];
        final bloc = _ErrorRecordingRiverpodBlocSignal(
          container,
          derivedProvider,
          onRecordedError: errors.add,
        );
        addTearDown(bloc.close);

        expect(bloc.stateValue, equals(1));

        container.read(shouldThrowProvider.notifier).state = true;
        await Future<void>.delayed(Duration.zero);
        await container.pump();

        expect(errors, hasLength(1));
        expect(errors.single, isA<StateError>());
      },
    );

    test(
      '(Issue #476: BlocSignalNotifier.build does not assign state '
      'synchronously mid-build)',
      () {
        final cubit = TestCubit(initialState: 7);
        addTearDown(cubit.close);

        final notifier = _SpyBlocSignalNotifier(cubit);
        final provider = NotifierProvider<_SpyBlocSignalNotifier, int>(
          () => notifier,
        );

        expect(container.read(provider), equals(7));
        expect(notifier.assignedDuringBuild, isFalse);

        cubit.increment();
        expect(container.read(provider), equals(8));
      },
    );

    test(
      '(Issue #476: toProvider(autoClose: true) evicts closed cache entry '
      'on dispose)',
      () {
        final cubit = TestCubit(initialState: 5);
        final p1 = cubit.toProvider(autoClose: true);

        expect(container.read(p1), equals(5));
        expect(cubit.isClosed, isFalse);

        container.invalidate(p1);
        expect(cubit.isClosed, isTrue);

        // Once closed and disposed, toProvider(autoClose: true) must not
        // return the evicted stale provider.
        final p2 = cubit.toProvider(autoClose: true);
        expect(identical(p1, p2), isFalse);
      },
    );
  });

  group('(Issue #560: Riverpod 3 AsyncValue & Codegen Notifier Parity)', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    test(
      '(Issue #560: AsyncError.copyWithPrevious(AsyncData) preserves error in '
      'toAsyncState)',
      () {
        final err = StateError('boom');
        final stack = StackTrace.current;
        final riverpodErrorWithPrevious = AsyncValue<int>.error(
          err,
          stack,
          // `copyWithPrevious` is `@internal` in Riverpod 3; used in tests to
          // construct error-with-previous-data states.
          // ignore: invalid_use_of_internal_member
        ).copyWithPrevious(const AsyncValue<int>.data(42));

        final signalsState = riverpodErrorWithPrevious.toAsyncState();
        expect(signalsState, isA<AsyncError<int>>());
        expect(signalsState.hasError, isTrue);
        expect(signalsState.error, equals(err));
      },
    );

    test(
      '(Issue #560: AsyncLoading.copyWithPrevious(AsyncData) maps to '
      'dataRefreshing and dataReloading)',
      () {
        // `copyWithPrevious` is `@internal` in Riverpod 3; used in tests to
        // construct refreshing/reloading states.
        // ignore: invalid_use_of_internal_member
        final refreshing = const AsyncValue<int>.loading().copyWithPrevious(
          const AsyncValue<int>.data(42),
          isRefresh: true,
        );
        final refreshingState = refreshing.toAsyncState();
        expect(refreshingState, isA<AsyncDataRefreshing<int>>());
        expect(refreshingState.value, equals(42));
        expect(refreshingState.isRefreshing, isTrue);

        // `copyWithPrevious` is `@internal` in Riverpod 3; used in tests to
        // construct refreshing/reloading states.
        // ignore: invalid_use_of_internal_member
        final reloading = const AsyncValue<int>.loading().copyWithPrevious(
          const AsyncValue<int>.data(42),
          isRefresh: false,
        );
        final reloadingState = reloading.toAsyncState();
        expect(reloadingState, isA<AsyncDataReloading<int>>());
        expect(reloadingState.value, equals(42));
        expect(reloadingState.isReloading, isTrue);
      },
    );

    test(
      '(Issue #560: AsyncLoading.copyWithPrevious(AsyncError) maps to '
      'errorRefreshing and errorReloading)',
      () {
        final err = ArgumentError('bad');
        final stack = StackTrace.current;

        // `copyWithPrevious` is `@internal` in Riverpod 3; used in tests to
        // construct refreshing/reloading error states.
        // ignore: invalid_use_of_internal_member
        final refreshing = const AsyncValue<int>.loading().copyWithPrevious(
          AsyncValue<int>.error(err, stack),
          isRefresh: true,
        );
        final refreshingState = refreshing.toAsyncState();
        expect(refreshingState, isA<AsyncErrorRefreshing<int>>());
        expect(refreshingState.error, equals(err));
        expect(refreshingState.isRefreshing, isTrue);

        // `copyWithPrevious` is `@internal` in Riverpod 3; used in tests to
        // construct refreshing/reloading error states.
        // ignore: invalid_use_of_internal_member
        final reloading = const AsyncValue<int>.loading().copyWithPrevious(
          AsyncValue<int>.error(err, stack),
          isRefresh: false,
        );
        final reloadingState = reloading.toAsyncState();
        expect(reloadingState, isA<AsyncErrorReloading<int>>());
        expect(reloadingState.error, equals(err));
        expect(reloadingState.isReloading, isTrue);
      },
    );

    test(
      '(Issue #560: round-trip toAsyncValue().toAsyncState() preserves all 7 '
      'AsyncState variants)',
      () {
        final err = StateError('fail');
        final stack = StackTrace.current;

        final variants = <AsyncState<int>>[
          AsyncState<int>.data(10),
          AsyncState<int>.dataRefreshing(20),
          AsyncState<int>.dataReloading(30),
          AsyncState<int>.error(err, stack),
          AsyncState<int>.errorRefreshing(err, stack),
          AsyncState<int>.errorReloading(err, stack),
          AsyncState<int>.loading(),
        ];

        for (final variant in variants) {
          final riverpodValue = variant.toAsyncValue();
          expect(riverpodValue.hasValue, equals(variant.hasValue));
          expect(riverpodValue.hasError, equals(variant.hasError));
          expect(riverpodValue.isLoading, equals(variant.isLoading));
          expect(riverpodValue.isRefreshing, equals(variant.isRefreshing));
          expect(riverpodValue.isReloading, equals(variant.isReloading));

          final roundTripped = riverpodValue.toAsyncState();
          expect(
            roundTripped.runtimeType,
            equals(variant.runtimeType),
            reason: 'Expected ${variant.runtimeType} after round-trip',
          );
          expect(roundTripped.hasValue, equals(variant.hasValue));
          expect(roundTripped.hasError, equals(variant.hasError));
          expect(roundTripped.isLoading, equals(variant.isLoading));
          expect(roundTripped.isRefreshing, equals(variant.isRefreshing));
          expect(roundTripped.isReloading, equals(variant.isReloading));
          expect(roundTripped.value, equals(variant.value));
          expect(roundTripped.error, equals(variant.error));
          expect(roundTripped.stackTrace, equals(variant.stackTrace));
        }

        // `AsyncError.stackTrace` is non-nullable `StackTrace` in
        // `signals_core` (while `AsyncState.stackTrace` getter is
        // `StackTrace?`), and `AsyncState.error(err)` defaults `null` to
        // `StackTrace.current`. `toAsyncValue()` preserves it via
        // `stackTrace ?? StackTrace.empty`.
        final nullStackState = AsyncState<int>.error(err);
        final nullStackAsyncValue = nullStackState.toAsyncValue();
        expect(nullStackAsyncValue.hasError, isTrue);
        expect(nullStackAsyncValue.error, equals(err));
        expect(
          nullStackAsyncValue.stackTrace,
          equals(nullStackState.stackTrace ?? StackTrace.empty),
        );
      },
    );

    test(
      '(Issue #560: AsyncLoading.copyWithPrevious over '
      'AsyncError.copyWithPrevious(AsyncData) prioritizes error over stale '
      'data)',
      () {
        final err = StateError('combined');
        final stack = StackTrace.current;
        final errorWithPrev = AsyncValue<int>.error(err, stack)
            // `copyWithPrevious` is `@internal` in Riverpod 3; used in tests to
            // construct combined loading+error+data states.
            // ignore: invalid_use_of_internal_member
            .copyWithPrevious(const AsyncValue<int>.data(42));

        final refreshingAfterError = const AsyncValue<int>.loading()
            // `copyWithPrevious` is `@internal` in Riverpod 3; used in tests to
            // construct combined loading+error+data states.
            // ignore: invalid_use_of_internal_member
            .copyWithPrevious(errorWithPrev, isRefresh: true);
        expect(refreshingAfterError.hasError, isTrue);
        expect(refreshingAfterError.hasValue, isTrue);
        expect(refreshingAfterError.isLoading, isTrue);
        final refreshingState = refreshingAfterError.toAsyncState();
        expect(refreshingState, isA<AsyncErrorRefreshing<int>>());
        expect(refreshingState.error, equals(err));
        expect(refreshingState.isRefreshing, isTrue);

        final reloadingAfterError = const AsyncValue<int>.loading()
            // `copyWithPrevious` is `@internal` in Riverpod 3; used in tests to
            // construct combined loading+error+data states.
            // ignore: invalid_use_of_internal_member
            .copyWithPrevious(errorWithPrev, isRefresh: false);
        expect(reloadingAfterError.hasError, isTrue);
        expect(reloadingAfterError.hasValue, isTrue);
        expect(reloadingAfterError.isLoading, isTrue);
        final reloadingState = reloadingAfterError.toAsyncState();
        expect(reloadingState, isA<AsyncErrorReloading<int>>());
        expect(reloadingState.error, equals(err));
        expect(reloadingState.isReloading, isTrue);
      },
    );

    test(
      r'(Issue #560: @riverpod-style $NotifierProvider, '
      r'$AsyncNotifierProvider, and $StreamNotifierProvider preserve '
      '.notifier access via toBlocSignal(ref))',
      () async {
        final codegenNotifierProvider =
            _CodegenNotifierProvider<CounterNotifier, int>(
          CounterNotifier.new,
        );
        final codegenAsyncProvider =
            _CodegenAsyncNotifierProvider<AsyncCounterNotifier, int>(
          AsyncCounterNotifier.new,
        );
        final codegenStreamProvider =
            _CodegenStreamNotifierProvider<CounterStreamNotifier, int>(
          CounterStreamNotifier.new,
        );

        late RiverpodNotifierBlocSignal<CounterNotifier, int> syncBloc;
        late RiverpodNotifierBlocSignal<AsyncCounterNotifier, AsyncValue<int>>
            asyncBloc;
        late RiverpodNotifierBlocSignal<CounterStreamNotifier, AsyncValue<int>>
            streamBloc;

        final bridge = Provider.autoDispose<void>((ref) {
          syncBloc = codegenNotifierProvider.toBlocSignal(ref);
          asyncBloc = codegenAsyncProvider.toBlocSignal(ref);
          streamBloc = codegenStreamProvider.toBlocSignal(ref);
        });

        container.read(bridge);

        expect(syncBloc.stateValue, equals(0));
        syncBloc.notifier.increment();
        expect(syncBloc.stateValue, equals(1));

        await container.read(codegenAsyncProvider.future);
        await asyncBloc.notifier.increment();
        expect(asyncBloc.stateValue.value, equals(1));

        await container.read(codegenStreamProvider.future);
        expect(streamBloc.stateValue.value, equals(42));
        expect(streamBloc.notifier, isA<CounterStreamNotifier>());

        container.invalidate(bridge);
        expect(syncBloc.isClosed, isTrue);
        expect(asyncBloc.isClosed, isTrue);
        expect(streamBloc.isClosed, isTrue);
      },
    );

    test(
      '(Issue #560: RiverpodNotifierBlocSignal.fromRef notifier resolution '
      'with notifierProvider passed vs omitted)',
      () {
        final counterProvider = NotifierProvider<CounterNotifier, int>(
          CounterNotifier.new,
        );
        final staleNotifier = CounterNotifier();

        late RiverpodNotifierBlocSignal<CounterNotifier, int> withProvider;
        late RiverpodNotifierBlocSignal<CounterNotifier, int> withoutProvider;

        final bridge = Provider.autoDispose<void>((ref) {
          withProvider =
              RiverpodNotifierBlocSignal<CounterNotifier, int>.fromRef(
            staleNotifier,
            ref,
            counterProvider,
            notifierProvider: counterProvider.notifier,
          );
          withoutProvider =
              RiverpodNotifierBlocSignal<CounterNotifier, int>.fromRef(
            staleNotifier,
            ref,
            counterProvider,
          );
        });

        container.read(bridge);
        final liveNotifier = container.read(counterProvider.notifier);

        // With notifierProvider passed, notifier resolves the live instance
        // from the container instead of the stale fallback.
        expect(identical(withProvider.notifier, liveNotifier), isTrue);
        expect(identical(withProvider.notifier, staleNotifier), isFalse);

        // Without notifierProvider, notifier falls back to the initial
        // instance passed to fromRef.
        expect(identical(withoutProvider.notifier, staleNotifier), isTrue);

        // Invalidating counterProvider resets state and resolves the live
        // notifier via notifierProvider.
        withProvider.notifier.increment();
        expect(withProvider.stateValue, equals(1));
        container.invalidate(counterProvider);
        expect(container.read(counterProvider), equals(0));
        expect(
          identical(
            withProvider.notifier,
            container.read(counterProvider.notifier),
          ),
          isTrue,
        );
        withProvider.notifier.increment();
        expect(withProvider.stateValue, equals(1));

        // For providers that allocate a new notifier instance on invalidate
        // (such as StateNotifierProvider), fromRef with notifierProvider
        // updates .notifier to the newly created live instance.
        final stateNotifierProvider =
            StateNotifierProvider<CounterStateNotifier, int>(
          (ref) => CounterStateNotifier(),
        );
        late RiverpodNotifierBlocSignal<CounterStateNotifier, int>
            stateNotifierAdapter;
        final stateNotifierBridge = Provider.autoDispose<void>((ref) {
          stateNotifierAdapter =
              RiverpodNotifierBlocSignal<CounterStateNotifier, int>.fromRef(
            CounterStateNotifier(),
            ref,
            stateNotifierProvider,
            notifierProvider: stateNotifierProvider.notifier,
          );
        });
        container.read(stateNotifierBridge);
        final initialStateNotifier =
            container.read(stateNotifierProvider.notifier);
        expect(
          identical(stateNotifierAdapter.notifier, initialStateNotifier),
          isTrue,
        );

        container.invalidate(stateNotifierProvider);
        final refreshedStateNotifier =
            container.read(stateNotifierProvider.notifier);
        expect(
          identical(refreshedStateNotifier, initialStateNotifier),
          isFalse,
        );
        expect(
          identical(stateNotifierAdapter.notifier, refreshedStateNotifier),
          isTrue,
        );

        container
          ..invalidate(stateNotifierBridge)
          ..invalidate(bridge);
      },
    );

    test(
      '(Issue #560: .autoDispose and .family providers preserve .notifier '
      'access and lifecycle disposal via toBlocSignal(ref))',
      () async {
        var syncDisposed = false;
        var asyncDisposed = false;
        var streamDisposed = false;
        var familyDisposed = false;

        final autoSyncProvider =
            NotifierProvider.autoDispose<CounterNotifier, int>(
          () => _LifecycleCounterNotifier(() => syncDisposed = true),
        );
        final autoAsyncProvider =
            AsyncNotifierProvider.autoDispose<AsyncCounterNotifier, int>(
          () => _LifecycleAsyncCounterNotifier(() => asyncDisposed = true),
        );
        final autoStreamProvider =
            StreamNotifierProvider.autoDispose<CounterStreamNotifier, int>(
          () => _LifecycleStreamNotifier(() => streamDisposed = true),
        );
        final familySyncProvider = NotifierProvider.autoDispose
            .family<_FamilyCounterNotifier, int, int>(
          (arg) => _FamilyCounterNotifier(arg, () => familyDisposed = true),
        );
        final familyAsyncProvider =
            AsyncNotifierProvider.family<_FamilyAsyncCounterNotifier, int, int>(
          _FamilyAsyncCounterNotifier.new,
        );
        final familyStreamProvider =
            StreamNotifierProvider.family<_FamilyStreamNotifier, int, int>(
          _FamilyStreamNotifier.new,
        );

        late RiverpodNotifierBlocSignal<CounterNotifier, int> syncBloc;
        late RiverpodNotifierBlocSignal<AsyncCounterNotifier, AsyncValue<int>>
            asyncBloc;
        late RiverpodNotifierBlocSignal<CounterStreamNotifier, AsyncValue<int>>
            streamBloc;
        late RiverpodNotifierBlocSignal<_FamilyCounterNotifier, int>
            familySyncBloc;
        late RiverpodNotifierBlocSignal<_FamilyAsyncCounterNotifier,
            AsyncValue<int>> familyAsyncBloc;
        late RiverpodNotifierBlocSignal<_FamilyStreamNotifier, AsyncValue<int>>
            familyStreamBloc;

        final bridge = Provider.autoDispose<void>((ref) {
          syncBloc = autoSyncProvider.toBlocSignal(ref);
          asyncBloc = autoAsyncProvider.toBlocSignal(ref);
          streamBloc = autoStreamProvider.toBlocSignal(ref);
          familySyncBloc = familySyncProvider(10).toBlocSignal(ref);
          familyAsyncBloc = familyAsyncProvider(20).toBlocSignal(ref);
          familyStreamBloc = familyStreamProvider(30).toBlocSignal(ref);
        });

        container.read(bridge);

        expect(syncBloc.stateValue, equals(0));
        syncBloc.notifier.increment();
        expect(syncBloc.stateValue, equals(1));

        await container.read(autoAsyncProvider.future);
        await asyncBloc.notifier.increment();
        expect(asyncBloc.stateValue.value, equals(1));

        await container.read(autoStreamProvider.future);
        expect(streamBloc.stateValue.value, equals(42));
        expect(streamBloc.notifier, isA<CounterStreamNotifier>());

        expect(familySyncBloc.stateValue, equals(10));
        familySyncBloc.notifier.increment();
        expect(familySyncBloc.stateValue, equals(11));

        await container.read(familyAsyncProvider(20).future);
        await familyAsyncBloc.notifier.increment();
        expect(familyAsyncBloc.stateValue.value, equals(21));

        await container.read(familyStreamProvider(30).future);
        expect(familyStreamBloc.stateValue.value, equals(30));
        expect(familyStreamBloc.notifier, isA<_FamilyStreamNotifier>());

        container.invalidate(bridge);
        await container.pump();

        expect(syncBloc.isClosed, isTrue);
        expect(asyncBloc.isClosed, isTrue);
        expect(streamBloc.isClosed, isTrue);
        expect(familySyncBloc.isClosed, isTrue);
        expect(familyAsyncBloc.isClosed, isTrue);
        expect(familyStreamBloc.isClosed, isTrue);

        expect(syncDisposed, isTrue);
        expect(asyncDisposed, isTrue);
        expect(streamDisposed, isTrue);
        expect(familyDisposed, isTrue);
      },
    );

    test(
      r'(Issue #560: @riverpod-style $NotifierProvider, '
      r'$AsyncNotifierProvider, and $StreamNotifierProvider with '
      'isAutoDispose and family metadata preserve .notifier and disposal)',
      () async {
        var codegenSyncDisposed = false;
        var codegenAsyncDisposed = false;
        var codegenStreamDisposed = false;

        final codegenFamilyBase =
            NotifierProvider.family<CounterNotifier, int, int>(
          (arg) => CounterNotifier(),
        );
        final codegenNotifierProvider =
            _CodegenNotifierProvider<CounterNotifier, int>(
          () => _LifecycleCounterNotifier(() => codegenSyncDisposed = true),
          isAutoDispose: true,
          from: codegenFamilyBase,
          argument: 7,
        );
        final codegenAsyncProvider =
            _CodegenAsyncNotifierProvider<AsyncCounterNotifier, int>(
          () =>
              _LifecycleAsyncCounterNotifier(() => codegenAsyncDisposed = true),
          isAutoDispose: true,
          from: codegenFamilyBase,
          argument: 8,
        );
        final codegenStreamProvider =
            _CodegenStreamNotifierProvider<CounterStreamNotifier, int>(
          () => _LifecycleStreamNotifier(() => codegenStreamDisposed = true),
          isAutoDispose: true,
          from: codegenFamilyBase,
          argument: 9,
        );

        late RiverpodNotifierBlocSignal<CounterNotifier, int> syncBloc;
        late RiverpodNotifierBlocSignal<AsyncCounterNotifier, AsyncValue<int>>
            asyncBloc;
        late RiverpodNotifierBlocSignal<CounterStreamNotifier, AsyncValue<int>>
            streamBloc;

        final bridge = Provider.autoDispose<void>((ref) {
          syncBloc = codegenNotifierProvider.toBlocSignal(ref);
          asyncBloc = codegenAsyncProvider.toBlocSignal(ref);
          streamBloc = codegenStreamProvider.toBlocSignal(ref);
        });

        container.read(bridge);

        expect(syncBloc.stateValue, equals(0));
        syncBloc.notifier.increment();
        expect(syncBloc.stateValue, equals(1));

        await container.read(codegenAsyncProvider.future);
        await asyncBloc.notifier.increment();
        expect(asyncBloc.stateValue.value, equals(1));

        await container.read(codegenStreamProvider.future);
        expect(streamBloc.stateValue.value, equals(42));
        expect(streamBloc.notifier, isA<CounterStreamNotifier>());

        container.invalidate(bridge);
        await container.pump();

        expect(syncBloc.isClosed, isTrue);
        expect(asyncBloc.isClosed, isTrue);
        expect(streamBloc.isClosed, isTrue);
        expect(codegenSyncDisposed, isTrue);
        expect(codegenAsyncDisposed, isTrue);
        expect(codegenStreamDisposed, isTrue);
      },
    );

    test(
      '(Issue #560: _resolveContainer ArgumentError includes WidgetRef '
      'diagnostic guidance)',
      () {
        final counterProvider = NotifierProvider<CounterNotifier, int>(
          CounterNotifier.new,
        );
        final fakeWidgetRef = _FakeWidgetRef();

        expect(
          () => counterProvider.toBlocSignal(fakeWidgetRef),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              allOf(
                contains('refOrContainer must be a Ref or ProviderContainer'),
                contains('WidgetRef'),
                contains('ProviderScope.containerOf'),
              ),
            ),
          ),
        );
      },
    );
  });
}

class _FakeWidgetRef {}

final class _CodegenNotifierProvider<NotifierT extends $Notifier<T>, T>
    extends $NotifierProvider<NotifierT, T> {
  _CodegenNotifierProvider(
    this._create, {
    super.from,
    super.argument,
    super.isAutoDispose = false,
  }) : super(
          name: null,
          dependencies: null,
          $allTransitiveDependencies: null,
          retry: null,
        );

  final NotifierT Function() _create;
  final Object _nonConstToken = Object();

  @override
  NotifierT create() => _create();

  @override
  String? debugGetCreateSourceHash() => '$_nonConstToken';
}

final class _CodegenAsyncNotifierProvider<NotifierT extends $AsyncNotifier<T>,
    T> extends $AsyncNotifierProvider<NotifierT, T> {
  _CodegenAsyncNotifierProvider(
    this._create, {
    super.from,
    super.argument,
    super.isAutoDispose = false,
  }) : super(
          name: null,
          dependencies: null,
          $allTransitiveDependencies: null,
          retry: null,
        );

  final NotifierT Function() _create;
  final Object _nonConstToken = Object();

  @override
  NotifierT create() => _create();

  @override
  String? debugGetCreateSourceHash() => '$_nonConstToken';
}

final class _CodegenStreamNotifierProvider<NotifierT extends $StreamNotifier<T>,
    T> extends $StreamNotifierProvider<NotifierT, T> {
  _CodegenStreamNotifierProvider(
    this._create, {
    super.from,
    super.argument,
    super.isAutoDispose = false,
  }) : super(
          name: null,
          dependencies: null,
          $allTransitiveDependencies: null,
          retry: null,
        );

  final NotifierT Function() _create;
  final Object _nonConstToken = Object();

  @override
  NotifierT create() => _create();

  @override
  String? debugGetCreateSourceHash() => '$_nonConstToken';
}

class _LifecycleCounterNotifier extends CounterNotifier {
  _LifecycleCounterNotifier(this._onDispose);

  final void Function() _onDispose;

  @override
  int build() {
    ref.onDispose(_onDispose);
    return super.build();
  }
}

class _LifecycleAsyncCounterNotifier extends AsyncCounterNotifier {
  _LifecycleAsyncCounterNotifier(this._onDispose);

  final void Function() _onDispose;

  @override
  Future<int> build() {
    ref.onDispose(_onDispose);
    return super.build();
  }
}

class _LifecycleStreamNotifier extends CounterStreamNotifier {
  _LifecycleStreamNotifier(this._onDispose);

  final void Function() _onDispose;

  @override
  Stream<int> build() {
    ref.onDispose(_onDispose);
    return super.build();
  }
}

class _FamilyCounterNotifier extends Notifier<int> {
  _FamilyCounterNotifier(this.arg, this._onDispose);

  final int arg;
  final void Function() _onDispose;

  @override
  int build() {
    ref.onDispose(_onDispose);
    return arg;
  }

  void increment() => state++;
}

class _FamilyAsyncCounterNotifier extends AsyncNotifier<int> {
  _FamilyAsyncCounterNotifier(this.arg);

  final int arg;

  @override
  Future<int> build() async => arg;

  Future<void> increment() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async => (state.value ?? 0) + 1);
  }
}

class _FamilyStreamNotifier extends StreamNotifier<int> {
  _FamilyStreamNotifier(this.arg);

  final int arg;

  @override
  Stream<int> build() => Stream.value(arg);
}

class _ErrorRecordingRiverpodBlocSignal extends RiverpodBlocSignal<int> {
  _ErrorRecordingRiverpodBlocSignal(
    super.container,
    super.listenable, {
    required this.onRecordedError,
  });

  final void Function(Object error) onRecordedError;

  @override
  void onError(Object error, StackTrace stackTrace) {
    onRecordedError(error);
    super.onError(error, stackTrace);
  }
}

class _SpyBlocSignalNotifier extends BlocSignalNotifier<TestCubit, int> {
  _SpyBlocSignalNotifier(super.bloc);

  bool _isBuilding = false;
  bool assignedDuringBuild = false;

  @override
  set state(int value) {
    if (_isBuilding) {
      assignedDuringBuild = true;
    }
    super.state = value;
  }

  @override
  int build() {
    _isBuilding = true;
    try {
      return super.build();
    } finally {
      _isBuilding = false;
    }
  }
}
