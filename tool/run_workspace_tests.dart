import 'dart:io';

/// Runs tests across all workspace packages in isolation to prevent
/// path resolution and symbol compilation collisions.
Future<void> main(List<String> args) async {
  final examplePackages =
      Directory('examples')
          .listSync()
          .whereType<Directory>()
          .where(
            (dir) =>
                File('${dir.path}/pubspec.yaml').existsSync() &&
                Directory('${dir.path}/test').existsSync(),
          )
          .map(
            (dir) =>
                'examples/'
                '${dir.uri.pathSegments.where((s) => s.isNotEmpty).last}',
          )
          .toList()
        ..sort();

  final packages = [
    '.', // Root workspace tests
    'bloc_signals',
    'bloc_signals_flutter',
    'bloc_signals_bloc',
    'bloc_signals_jaspr',
    'bloc_signals_replay',
    'bloc_signals_otel',
    'bloc_signals_test',
    'bloc_signals_lint',
    'bloc_signals_riverpod',
    'bloc_signals_hydrate',
    'bloc_signals_devtools',
    'bloc_signals_genui',
    'bloc_signals_genui_flutter',
    'bloc_signals_genui_jaspr',
    'benchmarks',
    'bloc_signals_flutter/example',
    ...examplePackages,
    'website',
  ];

  print('🧪 Running workspace tests across ${packages.length} targets...\n');

  var failed = false;
  final hasCoverage = args.any(
    (a) => a == '--coverage' || a.startsWith('--coverage='),
  );
  final coverageDir = extractCoverageDir(args);

  for (final pkg in packages) {
    final isWebsite = pkg == 'website';
    final isRoot = pkg == '.';
    final isFlutter = isFlutterPackage(pkg);
    final executable = (!isWebsite && isFlutter) ? 'flutter' : 'dart';
    final stripCoverage = isWebsite || isRoot;
    final filteredArgs = stripCoverage
        ? args.where((a) => !a.startsWith('--coverage')).toList()
        : args
              .map(
                (a) => (executable == 'dart' && a == '--coverage')
                    ? '--coverage=$coverageDir'
                    : a,
              )
              .toList();
    final commandArgs = isWebsite
        ? ['test', '-p', 'chrome', ...filteredArgs]
        : ['test', if (pkg == 'bloc_signals_lint') '-j1', ...filteredArgs];

    if (executable == 'dart' && !stripCoverage && hasCoverage) {
      final targetCoveragePath = Directory(coverageDir).isAbsolute
          ? coverageDir
          : '$pkg/$coverageDir';
      cleanStaleVmJsonFiles(targetCoveragePath);
    }

    print('➡️ Running tests in $pkg ($executable ${commandArgs.join(' ')})');

    final process = await Process.start(
      executable,
      commandArgs,
      workingDirectory: Directory(pkg).absolute.path,
      mode: ProcessStartMode.inheritStdio,
    );
    final exitCode = await process.exitCode;

    if (exitCode != 0) {
      print('❌ Test failure in package $pkg');
      failed = true;
    } else {
      if (executable == 'dart' && !stripCoverage && hasCoverage) {
        final formatArgs = [
          'run',
          'coverage:format_coverage',
          '--lcov',
          '--in=$coverageDir',
          '--out=$coverageDir/lcov.info',
          if (Directory('$pkg/lib').existsSync()) '--report-on=lib',
        ];
        final formatProcess = await Process.start(
          'dart',
          formatArgs,
          workingDirectory: Directory(pkg).absolute.path,
          mode: ProcessStartMode.inheritStdio,
        );
        if (await formatProcess.exitCode != 0) {
          print('❌ Coverage formatting failure in package $pkg');
          failed = true;
          continue;
        }
      }
      print('✅ Passed package $pkg\n');
    }

    if (isWebsite) {
      const vmTestArgs = [
        'test',
        '-p',
        'vm',
        'test/docs_state_modeling_snippets_vm_test.dart',
        'test/minesweeper_cubit_test.dart',
        'test/navigation_cubit_test.dart',
        'test/theme_cubit_test.dart',
      ];
      print(
        '➡️ Running VM SSR tests in $pkg ($executable ${vmTestArgs.join(' ')})',
      );
      final vmProcess = await Process.start(
        executable,
        vmTestArgs,
        workingDirectory: Directory(pkg).absolute.path,
        mode: ProcessStartMode.inheritStdio,
      );
      if (await vmProcess.exitCode != 0) {
        print('❌ VM SSR test failure in package $pkg');
        failed = true;
      } else {
        print('✅ Passed VM SSR tests in $pkg\n');
      }
    }
  }

  print(
    '🔍 Validating DevTools extension packaging in bloc_signals_devtools...',
  );
  final devtoolsValidation = Process.runSync('dart', [
    'run',
    'devtools_extensions',
    'validate',
    '--package=bloc_signals_devtools',
  ]);
  if (devtoolsValidation.stdout.toString().isNotEmpty) {
    stdout.write(devtoolsValidation.stdout);
  }
  if (devtoolsValidation.stderr.toString().isNotEmpty) {
    stderr.write(devtoolsValidation.stderr);
  }
  if (devtoolsValidation.exitCode != 0) {
    print('❌ DevTools extension validation failed.');
    failed = true;
  } else {
    print('✅ DevTools extension validation passed.\n');
  }

  if (failed) {
    print('💥 One or more package test suites failed.');
    exit(1);
  } else {
    print('🎉 All workspace package tests passed successfully!');
  }
}

/// Extracts the configured coverage output directory from [args].
///
/// Returns `'coverage'` when `--coverage` is passed without a `=<dir>` value
/// or when no `--coverage` flag is present.
String extractCoverageDir(List<String> args) {
  for (final arg in args) {
    if (arg.startsWith('--coverage=')) {
      final dir = arg.substring('--coverage='.length).trim();
      if (dir.isNotEmpty) return dir;
    }
  }
  return 'coverage';
}

/// Deletes stale `.vm.json` files inside [coverageDirPath] so
/// `coverage:format_coverage` never merges old coverage data.
void cleanStaleVmJsonFiles(String coverageDirPath) {
  final dir = Directory(coverageDirPath);
  if (!dir.existsSync()) return;
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('.vm.json')) {
      entity.deleteSync();
    }
  }
}

/// Returns `true` when [pkg] declares a `flutter` or `flutter_test` dependency
/// in its `pubspec.yaml`.
bool isFlutterPackage(String pkg) {
  final pubspec = File('$pkg/pubspec.yaml');
  if (!pubspec.existsSync()) return false;
  final content = pubspec.readAsStringSync();
  return RegExp(
    r'^\s{2}(?:flutter|flutter_test)\s*:',
    multiLine: true,
  ).hasMatch(content);
}
