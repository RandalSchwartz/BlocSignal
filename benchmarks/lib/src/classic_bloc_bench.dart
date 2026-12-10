import 'dart:async';

import 'package:benchmark_harness/benchmark_harness.dart';
import 'package:bloc/bloc.dart' as classic;

/// Classic BLoC event hierarchy.
sealed class ClassicCounterEvent {
  const new();
}

/// Classic increment event.
final class ClassicIncrement extends ClassicCounterEvent {
  /// Creates a [ClassicIncrement] event.
  const new();
}

/// Classic Stream-based BLoC.
final class ClassicCounterBloc()
    extends classic.Bloc<ClassicCounterEvent, int> {
  /// Creates a [ClassicCounterBloc].
  this : super(0) {
    on<ClassicIncrement>((event, emit) => emit(state + 1));
  }
}

/// Classic Cubit.
final class ClassicCounterCubit() extends classic.Cubit<int> {
  /// Creates a [ClassicCounterCubit].
  this : super(0);

  /// Increments state.
  void increment() => emit(state + 1);
}

/// Measures end-to-end throughput for classic Stream BLoC event dispatches
/// with drained stream settlement.
class ClassicBlocThroughputBenchmark() extends AsyncBenchmarkBase {
  /// Creates a [ClassicBlocThroughputBenchmark].
  this : super('ClassicBloc.add (Drained Stream)');

  /// Active container instance.
  late ClassicCounterBloc bloc;

  @override
  Future<void> setup() async {
    bloc = ClassicCounterBloc();
  }

  @override
  Future<void> run() async {
    final streamDone = bloc.stream.take(1000).drain<void>();
    for (var i = 0; i < 1000; i++) {
      bloc.add(const ClassicIncrement());
    }
    await streamDone;
  }

  @override
  Future<void> teardown() async {
    await bloc.close();
  }
}

/// Measures end-to-end throughput for classic BLoC with active stream listener
/// and awaited batch settlement.
class ClassicBlocWithListenerBenchmark() extends AsyncBenchmarkBase {
  /// Creates a [ClassicBlocWithListenerBenchmark].
  this : super('ClassicBloc + Listener (Drained Stream)');

  /// Active container instance.
  late ClassicCounterBloc bloc;

  /// Active stream subscription.
  late StreamSubscription<int> sub;

  int _listenerCallCount = 0;
  Completer<void>? _batchCompleter;

  /// Number of times the stream listener was invoked in the last [run] batch.
  int get listenerCallCount => _listenerCallCount;

  @override
  Future<void> setup() async {
    bloc = ClassicCounterBloc();
    _listenerCallCount = 0;
    sub = bloc.stream.listen((_) {
      _listenerCallCount++;
      if (_listenerCallCount == 1000 &&
          _batchCompleter != null &&
          !_batchCompleter!.isCompleted) {
        _batchCompleter!.complete();
      }
    });
  }

  @override
  Future<void> run() async {
    _listenerCallCount = 0;
    final completer = Completer<void>();
    _batchCompleter = completer;
    for (var i = 0; i < 1000; i++) {
      bloc.add(const ClassicIncrement());
    }
    try {
      await completer.future;
    } finally {
      _batchCompleter = null;
    }
  }

  @override
  Future<void> teardown() async {
    await sub.cancel();
    await bloc.close();
  }
}

/// Measures throughput for classic Cubit state emissions.
class ClassicCubitThroughputBenchmark() extends BenchmarkBase {
  /// Creates a [ClassicCubitThroughputBenchmark].
  this : super('ClassicCubit.emit');

  /// Active container instance.
  late ClassicCounterCubit cubit;

  @override
  void setup() {
    cubit = ClassicCounterCubit();
  }

  @override
  void run() {
    for (var i = 0; i < 1000; i++) {
      cubit.increment();
    }
  }

  @override
  void teardown() {
    unawaited(cubit.close());
  }
}
