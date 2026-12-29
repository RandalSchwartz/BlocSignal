import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../website/tool/bundle_example_archives.dart';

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

String _readNullTerminatedString(List<int> bytes, int start, int length) {
  final end = start + length;
  var cursor = start;
  while (cursor < end && bytes[cursor] != 0) {
    cursor++;
  }
  return utf8.decode(bytes.sublist(start, cursor));
}

bool _isAllZeros(List<int> bytes, int offset, int length) {
  for (var i = offset; i < offset + length; i++) {
    if (bytes[i] != 0) return false;
  }
  return true;
}

Map<String, ({String mode, List<int> content})> _parseUstarArchiveWithModes(
  File archiveFile,
) {
  final tarBytes = gzip.decode(archiveFile.readAsBytesSync());
  expect(
    tarBytes.length % 512,
    equals(0),
    reason: '${archiveFile.path} decompressed size must be a multiple of 512',
  );

  final entries = <String, ({String mode, List<int> content})>{};
  var offset = 0;
  while (offset + 512 <= tarBytes.length) {
    if (_isAllZeros(tarBytes, offset, 512)) {
      break;
    }

    final header = tarBytes.sublist(offset, offset + 512);
    offset += 512;

    // Validate magic ('ustar\0') and version ('00').
    final magicBytes = header.sublist(257, 263);
    expect(
      magicBytes,
      equals(const <int>[117, 115, 116, 97, 114, 0]),
      reason: r'Header magic must be "ustar\0"',
    );
    final version = ascii.decode(header.sublist(263, 265));
    expect(version, equals('00'), reason: 'Header version must be "00"');

    // Validate header checksum.
    final storedChecksumText = _readNullTerminatedString(header, 148, 8).trim();
    final storedChecksum = int.parse(storedChecksumText, radix: 8);
    var computedChecksum = 0;
    for (var i = 0; i < 512; i++) {
      computedChecksum += (i >= 148 && i < 156) ? 0x20 : header[i];
    }
    expect(
      computedChecksum,
      equals(storedChecksum),
      reason: 'Header checksum mismatch in ${archiveFile.path}',
    );

    final name = _readNullTerminatedString(header, 0, 100);
    final mode = _readNullTerminatedString(header, 100, 8).trim();
    final prefix = _readNullTerminatedString(header, 345, 155);
    final fullPath = prefix.isEmpty ? name : '$prefix/$name';

    final sizeText = _readNullTerminatedString(header, 124, 12).trim();
    final size = sizeText.isEmpty ? 0 : int.parse(sizeText, radix: 8);

    expect(
      offset + size,
      lessThanOrEqualTo(tarBytes.length),
      reason: 'Entry "$fullPath" exceeds archive length',
    );
    entries[fullPath] = (
      mode: mode,
      content: tarBytes.sublist(offset, offset + size),
    );

    final paddedSize = ((size + 511) ~/ 512) * 512;
    offset += paddedSize;
  }

  return entries;
}

Map<String, List<int>> _parseUstarArchive(File archiveFile) {
  return _parseUstarArchiveWithModes(archiveFile)
      .map((path, entry) => MapEntry<String, List<int>>(path, entry.content));
}

bool _isExcludedEntry(String posixPath) {
  final segments = posixPath.split('/');
  for (final segment in segments) {
    if (segment == '.dart_tool' ||
        segment == '.idea' ||
        segment == 'build' ||
        segment == 'coverage' ||
        segment == 'ephemeral' ||
        segment == '.gradle' ||
        segment == '.cxx' ||
        segment == 'Pods' ||
        segment == 'xcuserdata' ||
        segment == 'DerivedData') {
      return true;
    }
  }
  final basename = segments.last;
  return basename == 'pubspec.lock' ||
      basename == '.DS_Store' ||
      basename == 'local.properties' ||
      basename == 'key.properties' ||
      basename == 'Generated.xcconfig' ||
      basename == 'flutter_export_environment.sh' ||
      basename == 'flutter_native_integration.env' ||
      basename == 'Flutter-Generated.xcconfig' ||
      basename == '.swift_pm.lock' ||
      basename.startsWith('._') ||
      basename.startsWith('.flutter-plugins') ||
      basename.endsWith('.iml') ||
      basename.endsWith('.keystore') ||
      basename.endsWith('.jks');
}

void main() {
  group('bundleExampleArchives (Issue #618)', () {
    late Directory tempRoot;
    late Directory examplesDir;
    late Directory outputDir;

    setUp(() {
      tempRoot = Directory.systemTemp.createTempSync(
        'bloc_signals_example_archives_',
      );
      examplesDir = Directory('${tempRoot.path}/examples')..createSync();
      outputDir = Directory('${tempRoot.path}/output')..createSync();
    });

    tearDown(() {
      if (tempRoot.existsSync()) {
        tempRoot.deleteSync(recursive: true);
      }
    });

    void writeSampleFile(String relativePath, String content) {
      final file = File('${examplesDir.path}/$relativePath');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(content);
    }

    test('(Issue #618: F01) removes stale *.tar.gz files in outputDir while '
        'preserving unrelated files', () {
      writeSampleFile('alpha/pubspec.yaml', 'name: alpha\n');
      final staleArchive = File('${outputDir.path}/stale_example.tar.gz')
        ..writeAsBytesSync(const <int>[1, 2, 3]);
      final unrelatedFile = File('${outputDir.path}/README.txt')
        ..writeAsStringSync('keep me');

      final written = bundleExampleArchives(
        examplesDir: examplesDir,
        outputDir: outputDir,
      );

      expect(staleArchive.existsSync(), isFalse);
      expect(unrelatedFile.existsSync(), isTrue);
      expect(unrelatedFile.readAsStringSync(), equals('keep me'));
      expect(
        written.map((f) => f.uri.pathSegments.last),
        equals(['alpha.tar.gz']),
      );
    });

    test('(Issue #618: F02) excludes IDE, ephemeral, build, lock, and local '
        'artifact files while keeping valid source files', () {
      writeSampleFile('sample/pubspec.yaml', 'name: sample\n');
      writeSampleFile('sample/lib/main.dart', 'void main() {}\n');
      writeSampleFile('sample/.dart_tool/package_config.json', '{}');
      writeSampleFile('sample/.idea/workspace.xml', '<project/>');
      writeSampleFile('sample/build/app.js', '// built');
      writeSampleFile('sample/coverage/lcov.info', 'TN:');
      writeSampleFile('sample/ios/Flutter/ephemeral/generated.json', '{}');
      writeSampleFile('sample/pubspec.lock', 'packages: {}');
      writeSampleFile('sample/.DS_Store', 'macos');
      writeSampleFile('sample/._main.dart', 'appledouble');
      writeSampleFile('sample/lib/._helper.dart', 'nested appledouble');
      writeSampleFile('sample/lib/.DS_Store', 'nested ds_store');
      writeSampleFile('sample/android/local.properties', 'sdk.dir=/tmp');
      writeSampleFile('sample/ios/Flutter/Generated.xcconfig', 'KEY=VAL');
      writeSampleFile(
        'sample/ios/Flutter/flutter_export_environment.sh',
        'export FLUTTER_ROOT=/tmp',
      );
      writeSampleFile(
        'sample/ios/Flutter/flutter_native_integration.env',
        'KEY=VAL',
      );
      writeSampleFile(
        'sample/macos/Flutter/ephemeral/Flutter-Generated.xcconfig',
        'KEY=VAL',
      );
      writeSampleFile('sample/ios/.swift_pm.lock', 'locked');
      writeSampleFile('sample/sample.iml', '<module/>');
      writeSampleFile('sample/android/sample_android.iml', '<module/>');

      final written = bundleExampleArchives(
        examplesDir: examplesDir,
        outputDir: outputDir,
      );

      expect(written, hasLength(1));
      final entries = _parseUstarArchive(written.single);
      expect(entries.keys.toList(), equals(['lib/main.dart', 'pubspec.yaml']));
      expect(
        utf8.decode(entries['lib/main.dart']!),
        equals('void main() {}\n'),
      );
      expect(utf8.decode(entries['pubspec.yaml']!), equals('name: sample\n'));
    });

    test('(Issue #618: F03) skips non-directory entries, hidden directories, '
        'and directories without pubspec.yaml', () {
      writeSampleFile('analysis_options.yaml', 'include: package:lints\n');
      writeSampleFile('.hidden/pubspec.yaml', 'name: hidden\n');
      writeSampleFile('no_pubspec/lib/main.dart', 'void main() {}\n');
      writeSampleFile('valid_one/pubspec.yaml', 'name: valid_one\n');
      writeSampleFile('valid_two/pubspec.yaml', 'name: valid_two\n');

      final written = bundleExampleArchives(
        examplesDir: examplesDir,
        outputDir: outputDir,
      );

      final names = written.map((f) => f.uri.pathSegments.last).toList();
      expect(names, equals(['valid_one.tar.gz', 'valid_two.tar.gz']));
    });

    test('(Issue #618: F04) splits POSIX ustar paths longer than 100 bytes '
        'cleanly across prefix and name', () {
      const longRelativePath =
          'lib/src/features/extremely_deep_nested_directory_hierarchy/'
          'with_long_segment_names/to_exceed_one_hundred_bytes/widget.dart';
      expect(utf8.encode(longRelativePath).length, greaterThan(100));

      writeSampleFile('long_paths/pubspec.yaml', 'name: long_paths\n');
      writeSampleFile('long_paths/$longRelativePath', '// deep file\n');

      final written = bundleExampleArchives(
        examplesDir: examplesDir,
        outputDir: outputDir,
      );

      expect(written, hasLength(1));
      final entries = _parseUstarArchive(written.single);
      expect(entries, contains(longRelativePath));
      expect(utf8.decode(entries[longRelativePath]!), equals('// deep file\n'));
    });

    test('(Issue #618: F05) throws ArgumentError when examplesDir does not '
        'exist', () {
      final missingDir = Directory('${tempRoot.path}/does_not_exist');

      expect(
        () => bundleExampleArchives(
          examplesDir: missingDir,
          outputDir: outputDir,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('(Issue #618: F06) smoke-bundles all 30 real examples/* directories '
        'into valid ustar archives with zero excluded entries', () {
      final realExamplesDir = _resolveRepoDirectory('examples');
      expect(realExamplesDir.existsSync(), isTrue);

      final written = bundleExampleArchives(
        examplesDir: realExamplesDir,
        outputDir: outputDir,
      );

      expect(written, hasLength(30));

      for (final archive in written) {
        final entries = _parseUstarArchiveWithModes(archive);
        expect(
          entries,
          contains('pubspec.yaml'),
          reason: '${archive.path} must include pubspec.yaml',
        );
        final excluded = entries.keys.where(_isExcludedEntry).toList();
        expect(
          excluded,
          isEmpty,
          reason: '${archive.path} must not contain excluded files: $excluded',
        );
        for (final entry in entries.entries) {
          expect(
            entry.value.mode,
            anyOf(equals('0000644'), equals('0000755')),
            reason:
                '${archive.path}:${entry.key} must have normalized mode '
                '0000644 or 0000755',
          );
        }
      }
    });

    test(
      '(Issue #618: F07) ignores symlinks (dangling and external) without '
      'dereferencing them into the archive',
      () {
        writeSampleFile(
          'symlink_sample/pubspec.yaml',
          'name: symlink_sample\n',
        );
        writeSampleFile('symlink_sample/lib/main.dart', 'void main() {}\n');

        final externalSecret = File('${tempRoot.path}/external_secret.txt')
          ..writeAsStringSync('do not archive');
        Link('${examplesDir.path}/symlink_sample/external_link.txt')
            .createSync(externalSecret.path);
        Link('${examplesDir.path}/symlink_sample/dangling_link.dart')
            .createSync('${tempRoot.path}/does_not_exist_target.dart');

        final externalDir = Directory('${tempRoot.path}/external_dir')
          ..createSync();
        File('${externalDir.path}/inside.dart').writeAsStringSync('// secret');
        Link('${examplesDir.path}/symlink_sample/linked_dir')
            .createSync(externalDir.path);

        final written = bundleExampleArchives(
          examplesDir: examplesDir,
          outputDir: outputDir,
        );

        expect(written, hasLength(1));
        final entries = _parseUstarArchive(written.single);
        expect(
          entries.keys.toList(),
          equals(['lib/main.dart', 'pubspec.yaml']),
        );
      },
      skip: Platform.isWindows
          ? 'Creating symlinks on Windows may require elevated privileges.'
          : null,
    );

    test('(Issue #618: F08) throws FormatException when a single filename '
        'segment exceeds 100 UTF-8 bytes', () {
      final longFilename = '${'a' * 101}.dart';
      expect(utf8.encode(longFilename).length, greaterThan(100));

      writeSampleFile('long_name/pubspec.yaml', 'name: long_name\n');
      writeSampleFile('long_name/lib/$longFilename', '// too long\n');

      expect(
        () => bundleExampleArchives(
          examplesDir: examplesDir,
          outputDir: outputDir,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('(Issue #618: F09) throws FormatException when total path exceeds '
        'POSIX ustar prefix (155 bytes) + "/" + name (100 bytes)', () {
      // 156-byte prefix (78 + "/" + 77) with a 100-byte filename (95 + ".dart")
      // => 257 bytes total; cannot fit in prefix (<=155) + "/" + name (<=100).
      final prefix = '${'d' * 78}/${'d' * 77}';
      final filename = '${'f' * 95}.dart';
      expect(utf8.encode(prefix).length, equals(156));
      expect(utf8.encode(filename).length, equals(100));
      final longPrefixPath = '$prefix/$filename';
      expect(utf8.encode(longPrefixPath).length, equals(257));

      writeSampleFile('too_deep/pubspec.yaml', 'name: too_deep\n');
      writeSampleFile('too_deep/$longPrefixPath', '// exceeds ustar\n');

      expect(
        () => bundleExampleArchives(
          examplesDir: examplesDir,
          outputDir: outputDir,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test(
      '(Issue #618: F11) ignores top-level symlinked directories under '
      'examplesDir',
      () {
        writeSampleFile('real_example/pubspec.yaml', 'name: real_example\n');
        final externalExample = Directory('${tempRoot.path}/external_example')
          ..createSync();
        File('${externalExample.path}/pubspec.yaml')
            .writeAsStringSync('name: external_example\n');
        Link('${examplesDir.path}/linked_example')
            .createSync(externalExample.path);

        final written = bundleExampleArchives(
          examplesDir: examplesDir,
          outputDir: outputDir,
        );

        expect(
          written.map((f) => f.uri.pathSegments.last),
          equals(['real_example.tar.gz']),
        );
      },
      skip: Platform.isWindows
          ? 'Creating symlinks on Windows may require elevated privileges.'
          : null,
    );

    test(
      '(Issue #618: F12) skips example directories whose pubspec.yaml is a '
      'symlink',
      () {
        writeSampleFile('real_example/pubspec.yaml', 'name: real_example\n');
        final externalPubspec = File('${tempRoot.path}/external_pubspec.yaml')
          ..writeAsStringSync('name: symlinked_pubspec\n');
        final badDir = Directory('${examplesDir.path}/symlinked_pubspec')
          ..createSync();
        Link('${badDir.path}/pubspec.yaml').createSync(externalPubspec.path);

        final written = bundleExampleArchives(
          examplesDir: examplesDir,
          outputDir: outputDir,
        );

        expect(
          written.map((f) => f.uri.pathSegments.last),
          equals(['real_example.tar.gz']),
        );
      },
      skip: Platform.isWindows
          ? 'Creating symlinks on Windows may require elevated privileges.'
          : null,
    );

    test('(Issue #618: F10) creates non-existent nested outputDir recursively '
        'and populates valid .tar.gz archives', () {
      writeSampleFile('nested_out/pubspec.yaml', 'name: nested_out\n');
      writeSampleFile('nested_out/lib/main.dart', 'void main() {}\n');

      final nestedOutputDir = Directory(
        '${tempRoot.path}/not_yet_created/nested/examples',
      );
      expect(nestedOutputDir.existsSync(), isFalse);

      final written = bundleExampleArchives(
        examplesDir: examplesDir,
        outputDir: nestedOutputDir,
      );

      expect(nestedOutputDir.existsSync(), isTrue);
      expect(written, hasLength(1));
      expect(written.single.existsSync(), isTrue);
      final entries = _parseUstarArchive(written.single);
      expect(entries.keys.toList(), equals(['lib/main.dart', 'pubspec.yaml']));
    });

    test('rewrites sdk: ^3.5.0 and ^3.6.0 to ^3.7.0 in archived pubspec.yaml '
        'for DartPad Preview wrapper compatibility', () {
      const legacyPubspec = '''
name: legacy_app
environment:
  sdk: ^3.5.0
''';
      const legacy36Pubspec = '''
name: legacy_36_app
environment:
  sdk: ^3.6.0
''';
      const modernPubspec = '''
name: modern_app
environment:
  sdk: ^3.13.0
''';
      writeSampleFile('legacy_app/pubspec.yaml', legacyPubspec);
      writeSampleFile('legacy_36_app/pubspec.yaml', legacy36Pubspec);
      writeSampleFile('modern_app/pubspec.yaml', modernPubspec);

      final written = bundleExampleArchives(
        examplesDir: examplesDir,
        outputDir: outputDir,
      );

      final legacy36Entries = _parseUstarArchive(written[0]);
      final legacyEntries = _parseUstarArchive(written[1]);
      final modernEntries = _parseUstarArchive(written[2]);
      expect(
        utf8.decode(legacy36Entries['pubspec.yaml']!),
        contains('sdk: ^3.7.0'),
      );
      expect(
        utf8.decode(legacyEntries['pubspec.yaml']!),
        contains('sdk: ^3.7.0'),
      );
      expect(
        utf8.decode(modernEntries['pubspec.yaml']!),
        contains('sdk: ^3.13.0'),
      );
      // Source files on disk stay untouched.
      expect(
        File('${examplesDir.path}/legacy_app/pubspec.yaml').readAsStringSync(),
        equals(legacyPubspec),
      );
      expect(
        File('${examplesDir.path}/legacy_36_app/pubspec.yaml')
            .readAsStringSync(),
        equals(legacy36Pubspec),
      );
    });

    test('(Issue #621: F01) excludes signing credentials, plugin metadata, '
        'and native build cache directories at root and nested depths', () {
      writeSampleFile('hardened/pubspec.yaml', 'name: hardened\n');
      writeSampleFile('hardened/lib/main.dart', 'void main() {}\n');

      // Signing credentials & keystores (root and nested).
      writeSampleFile('hardened/key.properties', 'storePassword=secret\n');
      writeSampleFile(
        'hardened/android/key.properties',
        'storePassword=secret\n',
      );
      writeSampleFile('hardened/debug.keystore', 'keystore');
      writeSampleFile('hardened/android/app/upload.keystore', 'keystore');
      writeSampleFile('hardened/release.jks', 'jks');
      writeSampleFile('hardened/android/app/release.jks', 'jks');

      // Flutter plugin metadata (root and nested).
      writeSampleFile('hardened/.flutter-plugins', 'plugins');
      writeSampleFile('hardened/.flutter-plugins-dependencies', '{}');
      writeSampleFile('hardened/sub/.flutter-plugins', 'plugins');
      writeSampleFile('hardened/sub/.flutter-plugins-dependencies', '{}');

      // Native build cache directories (root and nested).
      writeSampleFile('hardened/.gradle/cache.bin', 'gradle');
      writeSampleFile('hardened/android/.gradle/7.6/fileHashes.bin', 'gradle');
      writeSampleFile('hardened/.cxx/cmake.json', '{}');
      writeSampleFile('hardened/android/app/.cxx/Debug/config.json', '{}');
      writeSampleFile('hardened/Pods/Manifest.lock', 'pods');
      writeSampleFile('hardened/ios/Pods/Target/file.h', '// pod');
      writeSampleFile('hardened/xcuserdata/user.xcscheme', '<scheme/>');
      writeSampleFile(
        'hardened/ios/Runner.xcodeproj/xcuserdata/user.xcuserdatad/x.plist',
        '<plist/>',
      );
      writeSampleFile('hardened/DerivedData/info.plist', '<plist/>');
      writeSampleFile('hardened/macos/DerivedData/Build/app.bin', 'bin');

      final written = bundleExampleArchives(
        examplesDir: examplesDir,
        outputDir: outputDir,
      );

      expect(written, hasLength(1));
      final entries = _parseUstarArchive(written.single);
      expect(entries.keys.toList(), equals(['lib/main.dart', 'pubspec.yaml']));
      expect(
        utf8.decode(entries['lib/main.dart']!),
        equals('void main() {}\n'),
      );
      expect(utf8.decode(entries['pubspec.yaml']!), equals('name: hardened\n'));
    });

    test('(Issue #621: F02) preserves executable mode 0000755 for scripts '
        'and normalizes regular files to 0000644', () {
      void chmod(String path, String mode) {
        expect(Process.runSync('chmod', [mode, path]).exitCode, equals(0));
      }

      const samplePubspec = '''
name: modes_sample
environment:
  sdk: ^3.5.0
''';
      writeSampleFile('modes_sample/pubspec.yaml', samplePubspec);
      writeSampleFile('modes_sample/lib/main.dart', 'void main() {}\n');
      writeSampleFile('modes_sample/android/gradlew', '#!/bin/sh\necho ok\n');
      writeSampleFile('modes_sample/scripts/helper.sh', '#!/bin/sh\n');
      writeSampleFile('modes_sample/scripts/group_exec.sh', '#!/bin/sh\n');
      writeSampleFile('modes_sample/scripts/notes.txt', 'not executable\n');

      if (!Platform.isWindows) {
        chmod('${examplesDir.path}/modes_sample/android/gradlew', '0755');
        chmod('${examplesDir.path}/modes_sample/scripts/helper.sh', '0644');
        chmod('${examplesDir.path}/modes_sample/scripts/group_exec.sh', '0654');
        chmod('${examplesDir.path}/modes_sample/scripts/notes.txt', '0644');
        chmod('${examplesDir.path}/modes_sample/lib/main.dart', '0644');
        chmod('${examplesDir.path}/modes_sample/pubspec.yaml', '0755');
      }

      final written = bundleExampleArchives(
        examplesDir: examplesDir,
        outputDir: outputDir,
      );

      expect(written, hasLength(1));
      final entries = _parseUstarArchiveWithModes(written.single);

      expect(entries['android/gradlew']?.mode, equals('0000755'));
      expect(entries['scripts/group_exec.sh']?.mode, equals('0000755'));
      expect(entries['lib/main.dart']?.mode, equals('0000644'));
      expect(entries['pubspec.yaml']?.mode, equals('0000644'));
      expect(
        utf8.decode(entries['pubspec.yaml']!.content),
        contains('sdk: ^3.7.0'),
      );
      expect(entries['scripts/notes.txt']?.mode, equals('0000644'));
      if (!Platform.isWindows) {
        expect(entries['scripts/helper.sh']?.mode, equals('0000644'));
      } else {
        expect(entries['scripts/helper.sh']?.mode, equals('0000755'));
      }
    });
  });
}
