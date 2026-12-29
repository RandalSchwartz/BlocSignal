@TestOn('vm')
library;

import 'dart:io';

import 'package:blocsignal_website/src/models/dartpad_links.dart';
import 'package:test/test.dart';

Directory _resolveRepoDirectory(String relativePath) {
  var dir = Directory.current;
  while (dir.path != dir.parent.path) {
    final candidate = Directory('${dir.path}/$relativePath');
    if (candidate.existsSync()) {
      return candidate;
    }
    dir = dir.parent;
  }
  return Directory(relativePath);
}

void main() {
  group('(Issue #619) dartpad_links helpers', () {
    test('defines expected base URLs', () {
      expect(dartpadBaseUrl, equals('https://preview.dartpad.dev'));
      expect(
        dartpadExamplesArchiveBaseUrl,
        equals('https://blocsignal.dev/examples'),
      );
    });

    test('dartpadArchiveUrl normalizes leading examples/ and trailing /', () {
      final fromPath = dartpadArchiveUrl('examples/mine_sweeper');
      final fromTrailingSlash = dartpadArchiveUrl('examples/mine_sweeper/');
      final fromName = dartpadArchiveUrl('mine_sweeper');

      expect(fromTrailingSlash, equals(fromPath));
      expect(fromName, equals(fromPath));

      final uri = Uri.parse(fromPath);
      expect(uri.scheme, equals('https'));
      expect(uri.host, equals('preview.dartpad.dev'));
      expect(
        uri.queryParameters['url'],
        equals('https://blocsignal.dev/examples/mine_sweeper.tar.gz'),
      );
    });

    test('dartpadPackageUrl builds package URL with optional file param', () {
      final withoutFile = Uri.parse(dartpadPackageUrl('bloc_signals'));
      expect(withoutFile.scheme, equals('https'));
      expect(withoutFile.host, equals('preview.dartpad.dev'));
      expect(withoutFile.queryParameters['package'], equals('bloc_signals'));
      expect(withoutFile.queryParameters.containsKey('file'), isFalse);

      final withFile = Uri.parse(
        dartpadPackageUrl(
          'bloc_signals',
          file: 'example/bloc_signals_example.dart',
        ),
      );
      expect(withFile.queryParameters['package'], equals('bloc_signals'));
      expect(
        withFile.queryParameters['file'],
        equals('example/bloc_signals_example.dart'),
      );
    });

    test(
      'dartpadRunnablePackageEntrypoints contains exact 10 runnable packages',
      () {
        expect(
          dartpadRunnablePackageEntrypoints.keys,
          unorderedEquals(<String>[
            'bloc_signals',
            'bloc_signals_otel',
            'bloc_signals_flutter',
            'bloc_signals_bloc',
            'bloc_signals_riverpod',
            'bloc_signals_hydrate',
            'bloc_signals_replay',
            'bloc_signals_devtools',
            'bloc_signals_genui',
            'bloc_signals_genui_flutter',
          ]),
        );
      },
    );

    test('dartpadPackageUrlFor returns null for excluded packages', () {
      for (final pkg in const <String>[
        'bloc_signals_jaspr',
        'bloc_signals_genui_jaspr',
        'bloc_signals_lint',
        'bloc_signals_test',
        'nonexistent_package',
      ]) {
        expect(
          dartpadPackageUrlFor(pkg),
          isNull,
          reason: '$pkg must not expose a DartPad link',
        );
      }
    });

    test(
      'dartpadPackageUrlFor returns expected URL for every runnable package',
      () {
        for (final entry in dartpadRunnablePackageEntrypoints.entries) {
          final rawUrl = dartpadPackageUrlFor(entry.key);
          expect(rawUrl, isNotNull);
          final uri = Uri.parse(rawUrl!);
          expect(uri.host, equals('preview.dartpad.dev'));
          expect(uri.queryParameters['package'], equals(entry.key));
          expect(uri.queryParameters['file'], equals(entry.value));
        }
      },
    );
  });

  group('(Issue #619) dartpad_links disk parity', () {
    test('all 10 runnable package entrypoints exist on disk', () {
      for (final entry in dartpadRunnablePackageEntrypoints.entries) {
        final pkgDir = _resolveRepoDirectory(entry.key);
        expect(
          pkgDir.existsSync(),
          isTrue,
          reason: 'Package directory ${entry.key} must exist',
        );
        final entrypointFile = File('${pkgDir.path}/${entry.value}');
        expect(
          entrypointFile.existsSync(),
          isTrue,
          reason: 'Entrypoint ${entry.key}/${entry.value} must exist on disk',
        );
      }
    });

    test('all repo examples/*/pubspec.yaml produce valid archive URLs', () {
      final examplesDir = _resolveRepoDirectory('examples');
      expect(examplesDir.existsSync(), isTrue);

      final exampleDirs =
          examplesDir
              .listSync()
              .whereType<Directory>()
              .where((d) => File('${d.path}/pubspec.yaml').existsSync())
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));

      expect(exampleDirs, isNotEmpty);

      for (final dir in exampleDirs) {
        final name = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
        final uri = Uri.parse(dartpadArchiveUrl('examples/$name'));
        expect(
          uri.queryParameters['url'],
          equals('https://blocsignal.dev/examples/$name.tar.gz'),
        );
      }
    });

    test('all archive paths referenced in showcase sections exist on disk', () {
      final websiteDir = _resolveRepoDirectory('website');
      final examplesDir = _resolveRepoDirectory('examples');
      final pathPattern = RegExp(r"(?:path|localPath):\s*'examples/([^']+)'");

      final referencedNames = <String>{};
      for (final relPath in const <String>[
        'lib/src/components/examples_section.dart',
        'lib/src/components/ported_examples_section.dart',
      ]) {
        final source = File('${websiteDir.path}/$relPath').readAsStringSync();
        for (final match in pathPattern.allMatches(source)) {
          referencedNames.add(match.group(1)!);
        }
      }

      expect(referencedNames, isNotEmpty);
      for (final name in referencedNames) {
        final pubspec = File('${examplesDir.path}/$name/pubspec.yaml');
        expect(
          pubspec.existsSync(),
          isTrue,
          reason: 'examples/$name/pubspec.yaml must exist on disk',
        );
      }
    });
  });
}
