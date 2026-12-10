import 'package:benchmark_harness/benchmark_harness.dart';
import 'package:flutter/foundation.dart';

/// Counter [ChangeNotifier] implementation for Provider benchmarks.
class CounterChangeNotifier extends ChangeNotifier {
  int _count = 0;

  /// Retrieves current count.
  int get count => _count;

  /// Increments count and notifies listeners.
  void increment() {
    _count++;
    notifyListeners();
  }
}

/// Measures throughput for [ChangeNotifier] state notifications.
class ProviderThroughputBenchmark() extends BenchmarkBase {
  /// Creates a [ProviderThroughputBenchmark].
  this : super('Provider (ChangeNotifier)');

  /// Active notifier instance.
  late CounterChangeNotifier notifier;

  @override
  void setup() {
    notifier = CounterChangeNotifier();
  }

  @override
  void run() {
    for (var i = 0; i < 1000; i++) {
      notifier.increment();
    }
  }

  @override
  void teardown() {
    notifier.dispose();
  }
}

/// Measures throughput for Provider/[ChangeNotifier] with active listener.
class ProviderWithListenerBenchmark() extends BenchmarkBase {
  /// Creates a [ProviderWithListenerBenchmark].
  this : super('Provider + Listener');

  /// Active notifier instance.
  late CounterChangeNotifier notifier;
  late void Function() _listener;
  int _listenerCallCount = 0;

  /// Number of times the listener was invoked in the last [run] batch.
  int get listenerCallCount => _listenerCallCount;

  @override
  void setup() {
    notifier = CounterChangeNotifier();
    _listenerCallCount = 0;
    _listener = () {
      _listenerCallCount++;
    };
    notifier.addListener(_listener);
  }

  @override
  void run() {
    _listenerCallCount = 0;
    for (var i = 0; i < 1000; i++) {
      notifier.increment();
    }
  }

  @override
  void teardown() {
    notifier
      ..removeListener(_listener)
      ..dispose();
  }
}
