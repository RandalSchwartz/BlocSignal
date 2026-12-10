import 'dart:io';

import 'package:benchmark_harness/benchmark_harness.dart';
import 'package:benchmarks/benchmarks.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../bin/run_benchmarks.dart' as runner;

void main() {
  const updateResults = bool.fromEnvironment('UPDATE_RESULTS');

  test('Run cross-framework performance benchmarks', () async {
    final tempDir = Directory.systemTemp.createTempSync('benchmark_runner_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    final resolvedPath = Directory.current.path.endsWith('benchmarks')
        ? 'RESULTS.md'
        : 'benchmarks/RESULTS.md';
    final outputFile = File(
      updateResults ? resolvedPath : '${tempDir.path}/RESULTS.md',
    );
    await runner.main(updateResults ? const [] : ['--output', outputFile.path]);
    expect(outputFile.existsSync(), isTrue);
    final markdown = outputFile.readAsStringSync();
    expect(markdown, contains('# ⚡ BlocSignal Performance Benchmark Results'));
    expect(markdown, isNot(contains('~0.43x')));

    // Verify dynamic prose ratios match the computed table ratios.
    final classicRow = RegExp(
      r'\| \*\*Classic Bloc\.add \(Drained Stream\)\*\* \| ([0-9.]+) μs \| [^|]+ \| ([0-9.]+)x \|',
    ).firstMatch(markdown);
    final blocSignalRow = RegExp(
      r'\| \*\*BlocSignal\.add\*\* \| ([0-9.]+) μs \| [^|]+ \| ([0-9.]+)x \|',
    ).firstMatch(markdown);
    expect(classicRow, isNotNull);
    expect(blocSignalRow, isNotNull);
    final classicScore = double.parse(classicRow!.group(1)!);
    final blocSignalScore = double.parse(blocSignalRow!.group(1)!);
    expect(markdown, contains('**${classicRow.group(2)}x** raw signal'));
    final vsMatch = RegExp(r'\(([0-9.]+)x `BlocSignal\.add`')
        .firstMatch(markdown);
    expect(vsMatch, isNotNull);
    expect(
      double.parse(vsMatch!.group(1)!),
      closeTo(classicScore / blocSignalScore, 0.02),
    );
    expect(markdown, contains('at ${blocSignalRow.group(2)}x raw signal'));
  });

  test('ProviderBench uses Flutter ChangeNotifier and disposes cleanly', () {
    final notifier = CounterChangeNotifier();
    addTearDown(notifier.dispose);
    expect(notifier, isA<ChangeNotifier>());

    final throughputBench = ProviderThroughputBenchmark()
      ..setup()
      ..run();
    expect(throughputBench.notifier.count, 1000);
    throughputBench.teardown();
    expect(
      () => throughputBench.notifier.addListener(() {}),
      throwsA(anyOf(isA<FlutterError>(), isStateError)),
    );

    final listenerBench = ProviderWithListenerBenchmark()
      ..setup()
      ..run();
    expect(listenerBench.notifier.count, 1000);
    expect(listenerBench.listenerCallCount, greaterThanOrEqualTo(1000));
    listenerBench.teardown();
    expect(
      () => listenerBench.notifier.addListener(() {}),
      throwsA(anyOf(isA<FlutterError>(), isStateError)),
    );
  });

  test(
    'ClassicBloc benchmarks use AsyncBenchmarkBase and drain stream emissions',
    () async {
      final throughputBench = ClassicBlocThroughputBenchmark();
      expect(throughputBench, isA<AsyncBenchmarkBase>());
      await throughputBench.setup();
      await throughputBench.run();
      expect(throughputBench.bloc.state, 1000);
      await throughputBench.teardown();

      final listenerBench = ClassicBlocWithListenerBenchmark();
      expect(listenerBench, isA<AsyncBenchmarkBase>());
      await listenerBench.setup();
      await listenerBench.run();
      expect(listenerBench.bloc.state, 1000);
      expect(listenerBench.listenerCallCount, greaterThanOrEqualTo(1000));
      await listenerBench.teardown();
    },
  );

  test(
    'BenchmarkRunner normalizes BenchmarkBase by /10.0 vs AsyncBenchmarkBase',
    () async {
      final syncRunner = runner.BenchmarkRunner(
        'sync',
        _StubSyncBenchmark(1000),
      );
      final asyncRunner = runner.BenchmarkRunner(
        'async',
        _StubAsyncBenchmark(1000),
      );
      final unknownRunner = runner.BenchmarkRunner('unknown', Object());

      expect(await syncRunner.run(), 100.0);
      expect(await asyncRunner.run(), 1000.0);
      expect(unknownRunner.run, throwsStateError);
    },
  );
}

class _StubSyncBenchmark extends BenchmarkBase {
  new(this._score) : super('stub_sync');

  final double _score;

  @override
  double measure() => _score;
}

class _StubAsyncBenchmark extends AsyncBenchmarkBase {
  new(this._score) : super('stub_async');

  final double _score;

  @override
  Future<double> measure() async => _score;
}
