import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../tool/build_dartdoc_hub.dart';

void main() {
  group('Dartdoc API Hub Builder (Issue #185)', () {
    const expectedPublishedPackages = <String>[
      'bloc_signals',
      'bloc_signals_bloc',
      'bloc_signals_devtools',
      'bloc_signals_flutter',
      'bloc_signals_genui',
      'bloc_signals_genui_flutter',
      'bloc_signals_genui_jaspr',
      'bloc_signals_hydrate',
      'bloc_signals_jaspr',
      'bloc_signals_lint',
      'bloc_signals_otel',
      'bloc_signals_replay',
      'bloc_signals_riverpod',
      'bloc_signals_test',
    ];

    test('(Issue #185) discovers all 14 published bloc_signals* packages '
        'sorted deterministically and excludes non-package entries', () {
      final rootPubspec = File('pubspec.yaml').readAsStringSync();
      final discovered = discoverPublishedPackages(rootPubspec);

      expect(discovered, equals(expectedPublishedPackages));
      expect(discovered, hasLength(14));
      expect(discovered, isNot(contains('website')));
      expect(discovered, isNot(contains('benchmarks')));
      expect(discovered, isNot(contains('bloc_signals_flutter/example')));
      expect(discovered.any((name) => name.startsWith('examples/')), isFalse);
    });

    test('(Issue #185) filters requested --packages subset and rejects '
        'unknown package names', () {
      final subset = filterPackages(expectedPublishedPackages, const <String>[
        'bloc_signals_flutter',
        'bloc_signals',
      ]);
      expect(
        subset,
        equals(const <String>['bloc_signals', 'bloc_signals_flutter']),
      );

      final all = filterPackages(expectedPublishedPackages, null);
      expect(all, equals(expectedPublishedPackages));

      expect(
        () => filterPackages(expectedPublishedPackages, const <String>[
          'bloc_signals',
          'nonexistent_pkg',
        ]),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('(Issue #185) reads version and description from package '
        'pubspec.yaml', () {
      final tempDir = Directory.systemTemp.createTempSync('dartdoc_hub_meta_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final pkgDir = Directory(p.join(tempDir.path, 'bloc_signals_sample'))
        ..createSync(recursive: true);
      File(p.join(pkgDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: bloc_signals_sample
description: "Sample reactive package with <tags> & quotes."
version: 2.3.4
''');

      final meta = readPackageMetadata(tempDir, 'bloc_signals_sample');
      expect(meta.name, equals('bloc_signals_sample'));
      expect(meta.version, equals('2.3.4'));
      expect(
        meta.description,
        equals('Sample reactive package with <tags> & quotes.'),
      );
      expect(meta.directory.path, equals(pkgDir.path));
    });

    test('(Issue #185) reads folded multi-line description from package '
        'pubspec.yaml', () {
      final tempDir = Directory.systemTemp.createTempSync('dartdoc_hub_fold_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final pkgDir = Directory(p.join(tempDir.path, 'bloc_signals_folded'))
        ..createSync(recursive: true);
      File(p.join(pkgDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: bloc_signals_folded
description: >
  First line of the description
  continued on a second line.
version: 1.0.0
''');

      final meta = readPackageMetadata(tempDir, 'bloc_signals_folded');
      expect(
        meta.description,
        equals('First line of the description continued on a second line.'),
      );
    });

    test('(Issue #185) renders XSS-safe HTML index with canonical portal, '
        'relative api links, light/dark styling, and footer links', () {
      final html = renderHubIndexHtml(<PackageMetadata>[
        PackageMetadata(
          name: 'bloc_signals_<xss>',
          version: '1.0.0" onclick="alert(1)',
          description: '<script>alert("xss")</script> & docs',
          directory: Directory('bloc_signals'),
        ),
      ]);

      expect(
        html,
        contains('<link rel="canonical" href="https://blocsignal.dev/">'),
      );
      expect(html, contains('prefers-color-scheme: dark'));
      expect(html, contains('api/bloc_signals_&lt;xss&gt;/index.html'));
      expect(html, contains('1.0.0&quot; onclick=&quot;alert(1)'));
      expect(
        html,
        contains(
          '&lt;script&gt;alert(&quot;xss&quot;)&lt;/script&gt; &amp; docs',
        ),
      );
      expect(html, isNot(contains('<script>')));
      expect(html, contains('https://blocsignal.dev'));
      expect(html, contains('https://github.com/RandalSchwartz/BlocSignal'));
    });

    test('(Issue #185) creates output dir, replaces stale package subdir, '
        'writes .nojekyll and index.html', () async {
      final tempDir = Directory.systemTemp.createTempSync('dartdoc_hub_out_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final repoDir = Directory(p.join(tempDir.path, 'repo'))
        ..createSync(recursive: true);
      final outputDir = Directory(p.join(tempDir.path, 'pages'));

      File(p.join(repoDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: test_workspace
workspace:
  - bloc_signals
''');
      final pkgDir = Directory(p.join(repoDir.path, 'bloc_signals'))
        ..createSync(recursive: true);
      File(p.join(pkgDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: bloc_signals
version: 1.2.3
description: Core reactive package.
''');

      final staleFile =
          File(p.join(outputDir.path, 'api', 'bloc_signals', 'stale.txt'))
            ..createSync(recursive: true)
            ..writeAsStringSync('old');

      final invoked = <String>[];
      final exitCode = await buildDartdocHub(
        repoRoot: repoDir,
        outputDir: outputDir,
        docRunner: (pkg, workingDir, pkgOutDir) async {
          invoked.add(pkg);
          expect(staleFile.existsSync(), isFalse);
          expect(workingDir.path, equals(pkgDir.path));
          pkgOutDir.createSync(recursive: true);
          File(p.join(pkgOutDir.path, 'index.html')).writeAsStringSync('ok');
          return 0;
        },
      );

      expect(exitCode, equals(0));
      expect(invoked, equals(const <String>['bloc_signals']));
      expect(File(p.join(outputDir.path, '.nojekyll')).existsSync(), isTrue);
      final indexFile = File(p.join(outputDir.path, 'index.html'));
      expect(indexFile.existsSync(), isTrue);
      expect(
        indexFile.readAsStringSync(),
        contains('api/bloc_signals/index.html'),
      );
    });

    test(
      '(Issue #185) propagates non-zero exit code when dart doc fails',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'dartdoc_hub_fail_',
        );
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final repoDir = Directory(p.join(tempDir.path, 'repo'))
          ..createSync(recursive: true);
        final outputDir = Directory(p.join(tempDir.path, 'pages'));

        File(p.join(repoDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: test_workspace
workspace:
  - bloc_signals
  - bloc_signals_test
''');
        for (final pkg in const <String>['bloc_signals', 'bloc_signals_test']) {
          final pkgDir = Directory(p.join(repoDir.path, pkg))
            ..createSync(recursive: true);
          File(p.join(pkgDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: $pkg
version: 1.0.0
description: Package $pkg.
''');
        }

        final invoked = <String>[];
        final exitCode = await buildDartdocHub(
          repoRoot: repoDir,
          outputDir: outputDir,
          docRunner: (pkg, workingDir, pkgOutDir) async {
            invoked.add(pkg);
            return pkg == 'bloc_signals' ? 65 : 0;
          },
        );

        expect(exitCode, equals(65));
        expect(invoked, equals(const <String>['bloc_signals']));
        expect(File(p.join(outputDir.path, '.nojekyll')).existsSync(), isFalse);
        expect(
          File(p.join(outputDir.path, 'index.html')).existsSync(),
          isFalse,
        );
      },
    );

    test('(Issue #185) rejects invalid package names, path traversal, and '
        'pubspec name mismatches in readPackageMetadata', () {
      final tempDir = Directory.systemTemp.createTempSync('dartdoc_hub_sec_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      expect(
        () => readPackageMetadata(tempDir, '../evil'),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => readPackageMetadata(tempDir, 'Invalid-Name'),
        throwsA(isA<ArgumentError>()),
      );

      final pkgDir = Directory(p.join(tempDir.path, 'bloc_signals_alpha'))
        ..createSync(recursive: true);
      File(p.join(pkgDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: bloc_signals_beta
version: 1.0.0
description: Mismatched name.
''');
      expect(
        () => readPackageMetadata(tempDir, 'bloc_signals_alpha'),
        throwsA(isA<FormatException>()),
      );

      File(p.join(pkgDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: InvalidName
version: 1.0.0
description: Invalid name.
''');
      expect(
        () => readPackageMetadata(tempDir, 'bloc_signals_alpha'),
        throwsA(isA<FormatException>()),
      );
    });

    test(
      '(Issue #185) rejects symlink target directory inside output api',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'dartdoc_hub_link_',
        );
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final repoDir = Directory(p.join(tempDir.path, 'repo'))
          ..createSync(recursive: true);
        final outputDir = Directory(p.join(tempDir.path, 'pages'));
        final outsideDir = Directory(p.join(tempDir.path, 'outside'))
          ..createSync(recursive: true);
        final sentinel = File(p.join(outsideDir.path, 'keep.txt'))
          ..writeAsStringSync('do not delete');

        File(p.join(repoDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: test_workspace
workspace:
  - bloc_signals
''');
        final pkgDir = Directory(p.join(repoDir.path, 'bloc_signals'))
          ..createSync(recursive: true);
        File(p.join(pkgDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: bloc_signals
version: 1.0.0
description: Core reactive package.
''');

        final apiDir = Directory(p.join(outputDir.path, 'api'))
          ..createSync(recursive: true);
        Link(p.join(apiDir.path, 'bloc_signals')).createSync(outsideDir.path);

        await expectLater(
          () => buildDartdocHub(
            repoRoot: repoDir,
            outputDir: outputDir,
            docRunner: (pkg, workingDir, pkgOutDir) async => 0,
          ),
          throwsA(isA<FileSystemException>()),
        );
        expect(sentinel.existsSync(), isTrue);
      },
    );

    test(
      '(Issue #185) rejects outputDir equal to repoRoot or filesystem root',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'dartdoc_hub_root_',
        );
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final repoDir = Directory(p.join(tempDir.path, 'repo'))
          ..createSync(recursive: true);
        File(p.join(repoDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: test_workspace
workspace:
  - bloc_signals
''');
        final pkgDir = Directory(p.join(repoDir.path, 'bloc_signals'))
          ..createSync(recursive: true);
        File(p.join(pkgDir.path, 'pubspec.yaml')).writeAsStringSync('''
name: bloc_signals
version: 1.0.0
description: Core reactive package.
''');

        await expectLater(
          () => buildDartdocHub(
            repoRoot: repoDir,
            outputDir: repoDir,
            docRunner: (pkg, workingDir, pkgOutDir) async => 0,
          ),
          throwsA(isA<ArgumentError>()),
        );

        final fsRoot = Directory(p.separator);
        await expectLater(
          () => buildDartdocHub(
            repoRoot: repoDir,
            outputDir: fsRoot,
            docRunner: (pkg, workingDir, pkgOutDir) async => 0,
          ),
          throwsA(isA<ArgumentError>()),
        );
      },
    );

    test('(Issue #185) CLI exits 64 for empty --output, --output=., and empty '
        '--packages values', () {
      for (final args in const <List<String>>[
        <String>['--output='],
        <String>['--output', '   '],
        <String>['--packages='],
        <String>['--packages', ' , '],
      ]) {
        final result = Process.runSync(Platform.resolvedExecutable, <String>[
          'run',
          'tool/build_dartdoc_hub.dart',
          ...args,
        ]);
        expect(
          result.exitCode,
          equals(64),
          reason:
              'Expected exit 64 for args $args, got ${result.exitCode} '
              '(stderr: ${result.stderr})',
        );
        expect(result.stderr.toString(), contains('Usage:'));
      }

      final dotResult = Process.runSync(Platform.resolvedExecutable, <String>[
        'run',
        'tool/build_dartdoc_hub.dart',
        '--output=.',
      ]);
      expect(dotResult.exitCode, isNonZero);
    });

    test('(Issue #185) renders responsive wrapping CSS on card header and '
        'package name', () {
      final html = renderHubIndexHtml(<PackageMetadata>[
        PackageMetadata(
          name: 'bloc_signals_genui_flutter',
          version: '1.0.0',
          description: 'Long package name test.',
          directory: Directory('bloc_signals_genui_flutter'),
        ),
      ]);

      expect(html, contains('flex-wrap: wrap;'));
      expect(html, contains('min-width: 0;'));
      expect(html, contains('overflow-wrap: anywhere;'));
    });
  });
}
