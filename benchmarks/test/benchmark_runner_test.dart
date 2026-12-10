import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../bin/run_benchmarks.dart' as runner;

void main() {
  test('Run cross-framework performance benchmarks', () async {
    final tempDir = Directory.systemTemp.createTempSync('benchmark_runner_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    final outputPath = '${tempDir.path}/RESULTS.md';
    await runner.main(['--output', outputPath]);
    final outputFile = File(outputPath);
    expect(outputFile.existsSync(), isTrue);
    expect(
      outputFile.readAsStringSync(),
      contains('# ⚡ BlocSignal Performance Benchmark Results'),
    );
  });
}
