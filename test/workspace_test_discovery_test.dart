import 'dart:io';

import 'package:test/test.dart';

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

  group('(Issue #334: R20, #561) Workspace Pubspec, Runner, '
      'and Per-Package Coverage Hygiene', () {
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
        if (RegExp(
          r'^publish_to:\s*none\b',
          multiLine: true,
        ).hasMatch(content)) {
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
  });
}
