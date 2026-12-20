import 'dart:io';

import 'package:test/test.dart';

import '../tool/run_workspace_tests.dart' as workspace_runner;

void main() {
  group('Workspace Test Discovery (#79)', () {
    test('dart_test.yaml exists in bloc_signals_test and restricts discovery to test/', () {
      final configFile = File('bloc_signals_test/dart_test.yaml');
      expect(configFile.existsSync(), isTrue);

      final content = configFile.readAsStringSync();
      expect(content, contains('paths:'));
      expect(content, contains('test/'));
    });

    test('root dart_test.yaml exists and restricts test paths', () {
      final configFile = File('dart_test.yaml');
      expect(configFile.existsSync(), isTrue);

      final content = configFile.readAsStringSync();
      expect(content, contains('paths:'));
      expect(content, contains('test/'));
    });

    test(
      'tool/run_workspace_tests.dart exists and targets workspace packages',
      () {
        final scriptFile = File('tool/run_workspace_tests.dart');
        expect(scriptFile.existsSync(), isTrue);

        final content = scriptFile.readAsStringSync();
        expect(content, contains('bloc_signals'));
        expect(content, contains('bloc_signals_test'));
        expect(content, contains('bloc_signals_flutter'));
      },
    );

    test(
      'all docs source files referenced in docs_registry.dart exist on disk',
      () {
        final docsRegistryFile = File(
          'website/lib/src/models/docs_registry.dart',
        );
        final docsContentFile = File(
          'website/lib/src/components/docs/docs_content.dart',
        );
        expect(docsRegistryFile.existsSync(), isTrue);
        expect(docsContentFile.existsSync(), isTrue);

        final registryText = docsRegistryFile.readAsStringSync();
        final contentText = docsContentFile.readAsStringSync();
        final content = '$registryText\n$contentText';
        final pathRegex = RegExp(
          r"'website/lib/src/components/docs/pages/[^']+\.dart'",
        );
        final matches = pathRegex.allMatches(content);
        expect(matches, isNotEmpty);

        for (final match in matches) {
          final matchedPath = match.group(0)!.replaceAll("'", '');
          final file = File(matchedPath);
          expect(
            file.existsSync(),
            isTrue,
            reason: 'Docs source file does not exist on disk: $matchedPath',
          );
        }
      },
    );
  });

  Map<String, String> loadPublishedPackageVersions() {
    final rootDir = Directory.current;
    final pkgDirs = rootDir.listSync().whereType<Directory>().where((d) {
      final name = d.uri.pathSegments.where((s) => s.isNotEmpty).last;
      return name == 'bloc_signals' || name.startsWith('bloc_signals_');
    }).toList()..sort((a, b) => a.path.compareTo(b.path));

    final versions = <String, String>{};
    final versionRegex = RegExp(r'^version:\s*(\S+)\s*$', multiLine: true);
    for (final dir in pkgDirs) {
      final pubspecFile = File('${dir.path}/pubspec.yaml');
      if (!pubspecFile.existsSync()) continue;
      final content = pubspecFile.readAsStringSync();
      if (RegExp(r'^publish_to:\s*none\b', multiLine: true).hasMatch(content)) {
        continue;
      }
      final pkgName = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
      final match = versionRegex.firstMatch(content);
      if (match != null) {
        versions[pkgName] = match.group(1)!;
      }
    }
    return versions;
  }

  group('(Issue #334: R20, #561) Workspace Pubspec, Runner, '
      'and Per-Package Coverage Hygiene', () {
    List<String> loadWorkspaceMembers() {
      final rootPubspec = File('pubspec.yaml').readAsStringSync();
      final members = <String>[];
      var inWorkspace = false;
      for (final line in rootPubspec.split('\n')) {
        if (RegExp(r'^workspace:\s*$').hasMatch(line)) {
          inWorkspace = true;
          continue;
        }
        if (inWorkspace) {
          final itemMatch = RegExp(r'^\s+-\s+(\S+)\s*$').firstMatch(line);
          if (itemMatch != null) {
            members.add(itemMatch.group(1)!);
          } else if (line.trim().isNotEmpty && !line.trim().startsWith('#')) {
            break;
          }
        }
      }
      return members;
    }

    test('every workspace member intra-workspace bloc_signals* dependency '
        'matches ^<current_version> and hydrate pubspec has no consecutive '
        'blank lines', () {
      final versions = loadPublishedPackageVersions();
      expect(versions.length, equals(14));

      final members = loadWorkspaceMembers();
      expect(members.length, equals(47));

      final depLineRegex = RegExp(
        r'^\s{2}(bloc_signals(?:_[a-z_]+)?):\s*(.+?)\s*$',
      );

      for (final member in members) {
        final pubspecFile = File('$member/pubspec.yaml');
        expect(
          pubspecFile.existsSync(),
          isTrue,
          reason: 'Missing pubspec.yaml for workspace member $member',
        );
        final lines = pubspecFile.readAsStringSync().split('\n');
        String? currentSection;
        for (final line in lines) {
          if (RegExp(r'^[a-z_]+:\s*$').hasMatch(line)) {
            currentSection = line.trim().replaceAll(':', '');
            continue;
          }
          if (currentSection != 'dependencies' &&
              currentSection != 'dev_dependencies') {
            continue;
          }
          final match = depLineRegex.firstMatch(line);
          if (match == null) continue;
          final depName = match.group(1)!;
          final constraint = match.group(2)!.split('#').first.trim();
          final expectedVersion = versions[depName];
          if (expectedVersion == null) continue;

          expect(
            constraint,
            equals('^$expectedVersion'),
            reason:
                '${pubspecFile.path} ($currentSection) must depend on '
                '$depName: ^$expectedVersion, found $constraint',
          );
        }
      }

      final hydratePubspec = File('bloc_signals_hydrate/pubspec.yaml')
          .readAsStringSync();
      expect(
        hydratePubspec,
        isNot(contains('\n\n\n')),
        reason:
            'bloc_signals_hydrate/pubspec.yaml must not contain '
            'consecutive blank lines',
      );
    });

    test('all 14 package README.md files and root README.md have aligned '
        'install snippets, Pub Points column, and updated devtools '
        'description', () {
      final versions = loadPublishedPackageVersions();
      expect(versions.length, equals(14));

      final rootReadme = File('README.md').readAsStringSync();
      expect(
        rootReadme,
        contains(
          'Dedicated Flutter DevTools extension UI for inspecting '
          'BlocSignal containers',
        ),
      );
      expect(
        rootReadme,
        isNot(contains('Universal DevTools telemetry observer')),
      );

      final yamlBlockRegex = RegExp(r'```yaml\n([\s\S]*?)```');
      final pkgVersionLineRegex = RegExp(
        r'^\s*(bloc_signals(?:_[a-z_]+)?):\s*\^(\d+\.\d+\.\d+)\s*(?:#.*)?$',
        multiLine: true,
      );
      final lintPluginVersionRegex = RegExp(
        r'bloc_signals_lint:\s*\n\s+version:\s*\^(\d+\.\d+\.\d+)',
      );

      for (final entry in versions.entries) {
        final pkgName = entry.key;
        final readmeFile = File('$pkgName/README.md');
        expect(readmeFile.existsSync(), isTrue);
        final content = readmeFile.readAsStringSync();

        expect(
          content,
          matches(RegExp(r'\|\s*Pub Points\s*\|')),
          reason: '${readmeFile.path} catalog table must include Pub Points',
        );
        expect(
          content,
          contains('img.shields.io/pub/points/$pkgName'),
          reason:
              '${readmeFile.path} catalog table must include Pub Points badge '
              'for $pkgName',
        );
        expect(
          content,
          contains(
            'Dedicated Flutter DevTools extension UI for inspecting '
            'BlocSignal containers',
          ),
          reason:
              '${readmeFile.path} must use updated bloc_signals_devtools '
              'description',
        );
        expect(
          content,
          isNot(contains('Universal DevTools telemetry observer')),
          reason:
              '${readmeFile.path} must not contain stale '
              'Universal DevTools telemetry observer description',
        );

        var foundInstallVersion = false;
        for (final block in yamlBlockRegex.allMatches(content)) {
          final yamlBody = block.group(1)!;
          for (final match in pkgVersionLineRegex.allMatches(yamlBody)) {
            foundInstallVersion = true;
            final depName = match.group(1)!;
            final foundVersion = match.group(2)!;
            final expectedVersion = versions[depName];
            if (expectedVersion != null) {
              expect(
                foundVersion,
                equals(expectedVersion),
                reason:
                    '${readmeFile.path} yaml snippet for $depName must be '
                    '^$expectedVersion, found ^$foundVersion',
              );
            }
          }
          for (final match in lintPluginVersionRegex.allMatches(yamlBody)) {
            foundInstallVersion = true;
            final foundVersion = match.group(1)!;
            final expectedVersion = versions['bloc_signals_lint']!;
            expect(
              foundVersion,
              equals(expectedVersion),
              reason:
                  '${readmeFile.path} lint plugin version snippet must be '
                  '^$expectedVersion, found ^$foundVersion',
            );
          }
        }

        expect(
          foundInstallVersion,
          isTrue,
          reason:
              '${readmeFile.path} must include an installation yaml snippet '
              'with current ^<version>',
        );
      }
    });

    test('tool/run_workspace_tests.dart discovers and includes all examples/* '
        'directories that have both pubspec.yaml and a test subdirectory', () {
      final examplesDir = Directory('examples');
      expect(examplesDir.existsSync(), isTrue);

      final expectedExamples =
          examplesDir
              .listSync()
              .whereType<Directory>()
              .where(
                (d) =>
                    File('${d.path}/pubspec.yaml').existsSync() &&
                    Directory('${d.path}/test').existsSync(),
              )
              .map(
                (d) =>
                    'examples/'
                    '${d.uri.pathSegments.where((s) => s.isNotEmpty).last}',
              )
              .toList()
            ..sort();

      expect(expectedExamples.length, greaterThanOrEqualTo(30));

      final runnerContent = File('tool/run_workspace_tests.dart')
          .readAsStringSync();

      expect(runnerContent, contains("Directory('examples')"));
      expect(runnerContent, contains('/pubspec.yaml'));
      expect(runnerContent, contains('/test'));
    });

    test('tool/calculate_coverage.dart prints Package Coverage Summary, '
        'derives examples/<name> names, auto-discovers examples/, and '
        'enforces --per-package-min and --min thresholds', () {
      final coverageScriptContent = File('tool/calculate_coverage.dart')
          .readAsStringSync();
      expect(coverageScriptContent, contains("'bloc_signals_genui_jaspr'"));
      expect(coverageScriptContent, contains("Directory('examples')"));
      expect(coverageScriptContent, contains('/pubspec.yaml'));
      expect(coverageScriptContent, contains('/coverage'));

      final tempDir = Directory.systemTemp.createTempSync(
        'bloc_signals_r20_cov_',
      );
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final pkgADir = Directory('${tempDir.path}/pkg_a/coverage')
        ..createSync(recursive: true);
      final pkgBDir = Directory('${tempDir.path}/examples/demo_app/coverage')
        ..createSync(recursive: true);

      final pkgALcov = File('${pkgADir.path}/lcov.info')
        ..writeAsStringSync(
          'SF:lib/a.dart\n'
          'DA:1,1\n'
          'DA:2,1\n'
          'DA:3,1\n'
          'DA:4,1\n'
          'end_of_record\n',
        ); // 100% (4/4)

      final pkgBLcov = File('${pkgBDir.path}/lcov.info')
        ..writeAsStringSync(
          'SF:lib/b.dart\n'
          'DA:1,1\n'
          'DA:2,0\n'
          'DA:3,0\n'
          'DA:4,0\n'
          'end_of_record\n',
        ); // 25% (1/4), overall = 5/8 = 62.5%

      // 1. Both packages meet --per-package-min=20 and --min=60
      final passResult = Process.runSync('dart', [
        'run',
        'tool/calculate_coverage.dart',
        '--min=60',
        '--per-package-min=20',
        pkgALcov.path,
        pkgBLcov.path,
      ]);
      expect(
        passResult.exitCode,
        equals(0),
        reason:
            'Expected exit code 0 when thresholds are met, '
            'stdout: ${passResult.stdout}\nstderr: ${passResult.stderr}',
      );
      expect(
        passResult.stdout.toString().toUpperCase(),
        contains('PACKAGE COVERAGE SUMMARY'),
      );
      expect(passResult.stdout.toString(), contains('pkg_a'));
      expect(passResult.stdout.toString(), contains('examples/demo_app'));

      // 2. Overall meets --min=60 (62.5%), but examples/demo_app (25%) fails
      // --per-package-min=50.
      final failPerPkgResult = Process.runSync('dart', [
        'run',
        'tool/calculate_coverage.dart',
        '--min=60',
        '--per-package-min=50',
        pkgALcov.path,
        pkgBLcov.path,
      ]);
      expect(
        failPerPkgResult.exitCode,
        isNot(equals(0)),
        reason:
            'Expected non-zero exit code when examples/demo_app is below '
            '--per-package-min=50',
      );
      expect(failPerPkgResult.stdout.toString(), contains('examples/demo_app'));
    });

    test('supports --example-min passing, failing, invalid input, fallback, '
        'and standalone enforcement via subprocess', () {
      final tempDir = Directory.systemTemp.createTempSync(
        'calc_cov_example_min_',
      );
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final pkgADir = Directory('${tempDir.path}/pkg_a/coverage')
        ..createSync(recursive: true);
      final pkgALcov = File('${pkgADir.path}/lcov.info')
        ..writeAsStringSync(
          'SF:lib/a.dart\n'
          'DA:1,1\n'
          'DA:2,0\n'
          'DA:3,0\n'
          'DA:4,0\n'
          'DA:5,0\n'
          'DA:6,0\n'
          'DA:7,0\n'
          'DA:8,0\n'
          'DA:9,0\n'
          'DA:10,0\n'
          'end_of_record\n',
        ); // 10% (1/10)

      final exDir = Directory('${tempDir.path}/examples/demo_app/coverage')
        ..createSync(recursive: true);
      final exLcov = File('${exDir.path}/lcov.info')
        ..writeAsStringSync(
          'SF:lib/b.dart\n'
          'DA:1,1\n'
          'DA:2,1\n'
          'DA:3,0\n'
          'DA:4,0\n'
          'end_of_record\n',
        ); // 50% (2/4)

      // 1. Passing --example-min=50 with --per-package-min=10
      final passResult = Process.runSync('dart', [
        'run',
        'tool/calculate_coverage.dart',
        '--per-package-min=10',
        '--example-min=50',
        pkgALcov.path,
        exLcov.path,
      ]);
      expect(
        passResult.exitCode,
        equals(0),
        reason:
            'Expected exit code 0 when thresholds pass:\n'
            '${passResult.stdout}\n${passResult.stderr}',
      );

      // 2. Failing --example-min=60 (example is 50%)
      final failExampleResult = Process.runSync('dart', [
        'run',
        'tool/calculate_coverage.dart',
        '--per-package-min=10',
        '--example-min=60',
        pkgALcov.path,
        exLcov.path,
      ]);
      expect(failExampleResult.exitCode, equals(1));
      expect(
        failExampleResult.stdout.toString(),
        contains('examples/demo_app'),
      );

      // 3. Invalid --example-min input
      final invalidEqResult = Process.runSync('dart', [
        'run',
        'tool/calculate_coverage.dart',
        '--example-min=not_a_number',
        exLcov.path,
      ]);
      expect(invalidEqResult.exitCode, equals(1));
      expect(
        invalidEqResult.stderr.toString(),
        contains('Invalid --example-min threshold value'),
      );

      final invalidSpaceResult = Process.runSync('dart', [
        'run',
        'tool/calculate_coverage.dart',
        '--example-min',
        'abc',
        exLcov.path,
      ]);
      expect(invalidSpaceResult.exitCode, equals(1));
      expect(
        invalidSpaceResult.stderr.toString(),
        contains('Invalid --example-min threshold value'),
      );

      // 4. Fallback: --per-package-min without --example-min applies to
      // examples.
      final fallbackFailResult = Process.runSync('dart', [
        'run',
        'tool/calculate_coverage.dart',
        '--per-package-min=60',
        exLcov.path,
      ]);
      expect(fallbackFailResult.exitCode, equals(1));
      expect(
        fallbackFailResult.stdout.toString(),
        contains('examples/demo_app'),
      );

      // 5. Standalone --example-min without --per-package-min ignores pkg_a
      final standalonePassResult = Process.runSync('dart', [
        'run',
        'tool/calculate_coverage.dart',
        '--example-min',
        '50',
        pkgALcov.path,
        exLcov.path,
      ]);
      expect(
        standalonePassResult.exitCode,
        equals(0),
        reason:
            'Standalone --example-min should not fail on pkg_a (10%):\n'
            '${standalonePassResult.stdout}\n${standalonePassResult.stderr}',
      );

      final standaloneFailResult = Process.runSync('dart', [
        'run',
        'tool/calculate_coverage.dart',
        '--example-min=51',
        pkgALcov.path,
        exLcov.path,
      ]);
      expect(standaloneFailResult.exitCode, equals(1));
      expect(
        standaloneFailResult.stdout.toString(),
        contains('examples/demo_app'),
      );
    });
  });

  group('(Issue #562) Workspace Test Runner Targets, Routing & Coverage', () {
    test('tool/run_workspace_tests.dart includes benchmarks and '
        'bloc_signals_flutter/example', () {
      final runnerContent = File('tool/run_workspace_tests.dart')
          .readAsStringSync();
      expect(runnerContent, contains("'benchmarks'"));
      expect(runnerContent, contains("'bloc_signals_flutter/example'"));
    });

    test(
      'isFlutterPackage routes pure-Dart vs Flutter pubspecs behaviorally',
      () {
        final tempDir = Directory.systemTemp.createTempSync('flutter_route_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        final pureDartDir = Directory('${tempDir.path}/pure_dart')
          ..createSync();
        File('${pureDartDir.path}/pubspec.yaml').writeAsStringSync('''
name: pure_dart
dependencies:
  test: ^1.25.0
''');
        expect(workspace_runner.isFlutterPackage(pureDartDir.path), isFalse);

        final flutterDepDir = Directory('${tempDir.path}/flutter_dep')
          ..createSync();
        File('${flutterDepDir.path}/pubspec.yaml').writeAsStringSync('''
name: flutter_dep
dependencies:
  flutter:
    sdk: flutter
''');
        expect(workspace_runner.isFlutterPackage(flutterDepDir.path), isTrue);

        final flutterTestDir = Directory('${tempDir.path}/flutter_test_dep')
          ..createSync();
        File('${flutterTestDir.path}/pubspec.yaml').writeAsStringSync('''
name: flutter_test_dep
dev_dependencies:
  flutter_test:
    sdk: flutter
''');
        expect(workspace_runner.isFlutterPackage(flutterTestDir.path), isTrue);

        expect(
          workspace_runner.isFlutterPackage('${tempDir.path}/missing_pkg'),
          isFalse,
        );
      },
    );

    test('extractCoverageDir and cleanStaleVmJsonFiles handle custom dirs and '
        'stale .vm.json files', () {
      expect(workspace_runner.extractCoverageDir([]), equals('coverage'));
      expect(
        workspace_runner.extractCoverageDir(['--coverage']),
        equals('coverage'),
      );
      expect(
        workspace_runner.extractCoverageDir(['--coverage=custom_cov']),
        equals('custom_cov'),
      );

      final tempDir = Directory.systemTemp.createTempSync('stale_vm_json_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final staleVm = File('${tempDir.path}/test/old_test.dart.vm.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{"coverage": []}');
      final keepFile = File('${tempDir.path}/lcov.info')
        ..writeAsStringSync('end_of_record\n');

      workspace_runner.cleanStaleVmJsonFiles(tempDir.path);
      expect(staleVm.existsSync(), isFalse);
      expect(keepFile.existsSync(), isTrue);

      // Non-existent directory should not throw.
      workspace_runner.cleanStaleVmJsonFiles('${tempDir.path}/nonexistent');
    });

    test('coverage:format_coverage generates lcov.info from .vm.json', () {
      final tempDir = Directory.systemTemp.createTempSync('format_cov_lcov_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      File('${tempDir.path}/sample.vm.json')
          .writeAsStringSync('{"coverage": []}');
      final lcovOut = File('${tempDir.path}/lcov.info');

      final result = Process.runSync('dart', [
        'run',
        'coverage:format_coverage',
        '--lcov',
        '--in=${tempDir.path}',
        '--out=${lcovOut.path}',
      ]);
      expect(
        result.exitCode,
        equals(0),
        reason:
            'coverage:format_coverage failed:\n'
            '${result.stdout}\n${result.stderr}',
      );
      expect(lcovOut.existsSync(), isTrue);
    });

    test('tool/run_workspace_tests.dart does not strip --coverage for '
        'examples/*', () {
      final runnerContent = File('tool/run_workspace_tests.dart')
          .readAsStringSync();
      expect(
        runnerContent,
        isNot(contains('isWebsite || isRoot || isExample')),
      );
      expect(
        runnerContent,
        isNot(contains("final isExample = pkg.startsWith('examples/')")),
      );
    });

    test('analysis_options.yaml files do not exclude examples or tools and '
        'website includes very_good_analysis', () {
      final rootAnalysis = File('analysis_options.yaml').readAsStringSync();
      expect(
        rootAnalysis,
        isNot(matches(RegExp(r'''(?:^|\s|['"-])examples/\*\*'''))),
      );
      expect(
        rootAnalysis,
        isNot(matches(RegExp(r'''(?:^|\s|['"-])tool/\*\*'''))),
      );

      final pkgDirs = Directory.current.listSync().whereType<Directory>().where(
        (d) {
          final name = d.uri.pathSegments.where((s) => s.isNotEmpty).last;
          return name == 'bloc_signals' || name.startsWith('bloc_signals_');
        },
      );
      for (final dir in pkgDirs) {
        final pkgAnalysis = File('${dir.path}/analysis_options.yaml');
        if (pkgAnalysis.existsSync()) {
          expect(
            pkgAnalysis.readAsStringSync(),
            isNot(matches(RegExp(r'''(?:^|\s|['"-])example/\*\*'''))),
            reason: '${pkgAnalysis.path} must not exclude example/**',
          );
        }
      }

      final websiteAnalysis = File('website/analysis_options.yaml')
          .readAsStringSync();
      expect(
        websiteAnalysis,
        contains('include: package:very_good_analysis/analysis_options.yaml'),
      );
    });

    test('.github/workflows/ci.yml enforces aligned coverage thresholds', () {
      final ciContent = File('.github/workflows/ci.yml').readAsStringSync();
      expect(
        ciContent,
        contains(
          'dart run tool/calculate_coverage.dart '
          '--min=94 --per-package-min=95 --example-min=45',
        ),
      );
    });
  });

  group(
    '(Issue #607) CONTRIBUTING.md and Skill Version Banner Drift Checks',
    () {
      test(
        '(Issue #607) CONTRIBUTING.md catalogs all 14 published bloc_signals* '
        'packages and omits stale descriptions and headings',
        () {
          final versions = loadPublishedPackageVersions();
          expect(versions.length, equals(14));

          final contributing = File('CONTRIBUTING.md').readAsStringSync();
          final catalogStart = contributing.indexOf(
            '### Member Packages (repository root):',
          );
          expect(catalogStart, isNonNegative);
          final catalogEnd = contributing.indexOf(
            '### Getting Started:',
            catalogStart,
          );
          expect(catalogEnd, greaterThan(catalogStart));
          final catalogSection = contributing.substring(
            catalogStart,
            catalogEnd,
          );
          for (final pkgName in versions.keys) {
            expect(
              catalogSection,
              matches(
                RegExp('^\\* `${RegExp.escape(pkgName)}`:', multiLine: true),
              ),
              reason:
                  'CONTRIBUTING.md Member Packages catalog must list '
                  'published package $pkgName',
            );
          }

          expect(
            catalogSection,
            contains(
              'Dedicated Flutter DevTools extension UI for inspecting '
              'BlocSignal containers',
            ),
            reason:
                'CONTRIBUTING.md Member Packages catalog must contain the '
                'current bloc_signals_devtools description',
          );
          expect(
            contributing,
            isNot(contains('Universal DevTools telemetry observer')),
            reason:
                'CONTRIBUTING.md must not contain stale '
                '"Universal DevTools telemetry observer" description',
          );
          expect(
            contributing,
            isNot(contains('(`packages/` / root)')),
            reason:
                'CONTRIBUTING.md must not contain stale '
                '(`packages/` / root) heading',
          );
          final sdkPolicyStart = contributing.indexOf(
            '### 2. Dual SDK Baseline Policy',
          );
          expect(sdkPolicyStart, isNonNegative);
          final sdkPolicyEnd = contributing.indexOf(
            '### 3. Strict Linter Rules',
            sdkPolicyStart,
          );
          expect(sdkPolicyEnd, greaterThan(sdkPolicyStart));
          final sdkPolicySection = contributing.substring(
            sdkPolicyStart,
            sdkPolicyEnd,
          );
          expect(
            sdkPolicySection,
            matches(RegExp(r'bloc_signals_lint[^\n]*sdk:\s*\^3\.13\.0')),
            reason:
                'CONTRIBUTING.md Dual SDK Baseline Policy must document the '
                'bloc_signals_lint sdk: ^3.13.0 exception',
          );
          final constructorErgonomicsLine = RegExp(
            r'^\* \*\*Constructor Ergonomics\*\*:[^\n]*$',
            multiLine: true,
          ).firstMatch(contributing)?.group(0);
          expect(
            constructorErgonomicsLine,
            isNotNull,
            reason:
                'CONTRIBUTING.md must contain a * **Constructor Ergonomics**: '
                'bullet line',
          );
          expect(
            constructorErgonomicsLine,
            contains('`value`'),
            reason:
                'CONTRIBUTING.md Constructor Ergonomics bullet must mention '
                'the preferred value getter alongside stateValue',
          );
          expect(
            constructorErgonomicsLine,
            contains('`stateValue`'),
            reason:
                'CONTRIBUTING.md Constructor Ergonomics bullet must mention '
                'the backward-compatible stateValue alias alongside value',
          );
        },
      );

      test('(Issue #607) core.md and flutter.md skill version banners match '
          'pubspec major.minor.x', () {
        final versions = loadPublishedPackageVersions();

        String toMajorMinorX(String version) {
          final parts = version.split('.');
          return '${parts[0]}.${parts[1]}.x';
        }

        final coreExpected = toMajorMinorX(versions['bloc_signals']!);
        final coreSkill = File(
          'plugins/bloc-signals/skills/bloc-signals/core.md',
        ).readAsStringSync();
        final coreBannerMatch = RegExp(
          r'^This reference matches `bloc_signals` (\d+\.\d+\.x)\.',
          multiLine: true,
        ).firstMatch(coreSkill);
        expect(
          coreBannerMatch?.group(1),
          equals(coreExpected),
          reason:
              'plugins/bloc-signals/skills/bloc-signals/core.md version banner '
              'must match bloc_signals $coreExpected',
        );

        final flutterExpected = toMajorMinorX(
          versions['bloc_signals_flutter']!,
        );
        final flutterSkill = File(
          'plugins/bloc-signals/skills/bloc-signals/flutter.md',
        ).readAsStringSync();
        final flutterBannerMatch = RegExp(
          r'^This reference matches `bloc_signals_flutter` (\d+\.\d+\.x)\.',
          multiLine: true,
        ).firstMatch(flutterSkill);
        expect(
          flutterBannerMatch?.group(1),
          equals(flutterExpected),
          reason:
              'plugins/bloc-signals/skills/bloc-signals/flutter.md version '
              'banner must match bloc_signals_flutter $flutterExpected',
        );
      });
    },
  );
}
