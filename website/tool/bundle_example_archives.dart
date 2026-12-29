import 'dart:convert';
import 'dart:io';

/// Directory names excluded when archiving example packages.
const Set<String> _excludedDirectoryNames = <String>{
  '.dart_tool',
  '.idea',
  '.gradle',
  '.cxx',
  'build',
  'coverage',
  'ephemeral',
  'Pods',
  'xcuserdata',
  'DerivedData',
};

/// File basenames excluded when archiving example packages.
const Set<String> _excludedFileNames = <String>{
  'pubspec.lock',
  '.DS_Store',
  'local.properties',
  'key.properties',
  'Generated.xcconfig',
  'flutter_export_environment.sh',
  'flutter_native_integration.env',
  'Flutter-Generated.xcconfig',
  '.swift_pm.lock',
};

/// File basename prefixes excluded when archiving example packages.
const Set<String> _excludedFilePrefixes = <String>{'._', '.flutter-plugins'};

/// File basename suffixes excluded when archiving example packages.
const Set<String> _excludedFileSuffixes = <String>{'.iml', '.keystore', '.jks'};

/// Bundles each valid example package directory under [examplesDir] into a
/// deterministic POSIX ustar `.tar.gz` archive inside [outputDir].
///
/// Any existing `*.tar.gz` files directly inside [outputDir] are removed before
/// new archives are written; unrelated files are preserved.
///
/// Immediate children of [examplesDir] are archived when they are non-hidden
/// directories containing a regular `pubspec.yaml` file (top-level symlinks
/// and symlinked `pubspec.yaml` manifests are ignored). Files under
/// `.dart_tool/`, `.idea/`, `.gradle/`, `.cxx/`, `build/`, `coverage/`,
/// `ephemeral/`, `Pods/`, `xcuserdata/`, or `DerivedData/`, as well as
/// `pubspec.lock`, `.DS_Store`, `local.properties`, `key.properties`,
/// `Generated.xcconfig`, `flutter_export_environment.sh`,
/// `flutter_native_integration.env`, `Flutter-Generated.xcconfig`,
/// `.swift_pm.lock`, files matching prefixes `._*` or `.flutter-plugins*`,
/// and files matching suffixes `*.iml`, `*.keystore`, or `*.jks`, are
/// excluded.
///
/// Archived entry modes are normalized to `0755` for executable files (on
/// POSIX via execute permission bits; on Windows for `gradlew` and `*.sh`)
/// and `0644` for regular files (including `pubspec.yaml`).
///
/// Throws an [ArgumentError] if [examplesDir] does not exist.
List<File> bundleExampleArchives({
  required Directory examplesDir,
  required Directory outputDir,
}) {
  if (!examplesDir.existsSync()) {
    throw ArgumentError.value(
      examplesDir.path,
      'examplesDir',
      'Directory does not exist.',
    );
  }

  if (!outputDir.existsSync()) {
    outputDir.createSync(recursive: true);
  }

  // Remove stale .tar.gz archives directly inside outputDir without touching
  // unrelated assets.
  for (final entity in outputDir.listSync()) {
    if (entity is File && entity.path.endsWith('.tar.gz')) {
      entity.deleteSync();
    }
  }

  final exampleDirs =
      examplesDir.listSync(followLinks: false).whereType<Directory>().where((
          dir,
        ) {
          final name = _basename(dir.path);
          return !name.startsWith('.') &&
              FileSystemEntity.typeSync(
                    '${dir.path}/pubspec.yaml',
                    followLinks: false,
                  ) ==
                  FileSystemEntityType.file;
        }).toList()
        ..sort((a, b) => _basename(a.path).compareTo(_basename(b.path)));

  final writtenArchives = <File>[];
  for (final exampleDir in exampleDirs) {
    final name = _basename(exampleDir.path);
    final tarBytes = _buildUstarArchive(exampleDir);
    final gzipBytes = gzip.encode(tarBytes);
    final archiveFile = File('${outputDir.path}/$name.tar.gz')
      ..writeAsBytesSync(gzipBytes);
    writtenArchives.add(archiveFile);
  }

  return writtenArchives;
}

String _basename(String path) {
  final normalized = path.replaceAll(r'\', '/');
  final trimmed = normalized.endsWith('/')
      ? normalized.substring(0, normalized.length - 1)
      : normalized;
  final lastSlash = trimmed.lastIndexOf('/');
  return lastSlash == -1 ? trimmed : trimmed.substring(lastSlash + 1);
}

String _toRelativePosixPath(String rootPath, String entityPath) {
  final normalizedRoot = rootPath.replaceAll(r'\', '/');
  final rootWithSlash = normalizedRoot.endsWith('/')
      ? normalizedRoot
      : '$normalizedRoot/';
  final normalizedEntity = entityPath.replaceAll(r'\', '/');
  if (normalizedEntity.startsWith(rootWithSlash)) {
    return normalizedEntity.substring(rootWithSlash.length);
  }
  return normalizedEntity;
}

bool _isExcludedPath(String relativePosixPath) {
  final segments = relativePosixPath.split('/');
  for (var i = 0; i < segments.length - 1; i++) {
    if (_excludedDirectoryNames.contains(segments[i])) {
      return true;
    }
  }
  final basename = segments.last;
  return _excludedDirectoryNames.contains(basename) ||
      _excludedFileNames.contains(basename) ||
      _excludedFilePrefixes.any(basename.startsWith) ||
      _excludedFileSuffixes.any(basename.endsWith);
}

void _collectArchiveEntries(
  Directory currentDir,
  Directory rootDir,
  List<MapEntry<String, File>> entries,
) {
  for (final entity in currentDir.listSync(followLinks: false)) {
    if (entity is Link) continue;
    final name = _basename(entity.path);
    if (entity is Directory) {
      if (_excludedDirectoryNames.contains(name)) continue;
      _collectArchiveEntries(entity, rootDir, entries);
    } else if (entity is File) {
      final relativePath = _toRelativePosixPath(rootDir.path, entity.path);
      if (_isExcludedPath(relativePath)) continue;
      entries.add(MapEntry<String, File>(relativePath, entity));
    }
  }
}

List<int> _buildUstarArchive(Directory rootDir) {
  final entries = <MapEntry<String, File>>[];
  _collectArchiveEntries(rootDir, rootDir, entries);
  entries.sort((a, b) => a.key.compareTo(b.key));

  final bytes = <int>[];
  final zeroBlock = List<int>.filled(512, 0);

  for (final entry in entries) {
    List<int> content = entry.value.readAsBytesSync();
    if (entry.key == 'pubspec.yaml') {
      content = _rewriteSdkLowerBoundForDartPad(content);
    }
    final mode = _resolveArchiveMode(entry.key, entry.value);
    final header = _buildUstarHeader(entry.key, content.length, mode: mode);
    bytes
      ..addAll(header)
      ..addAll(content);

    final remainder = content.length % 512;
    if (remainder != 0) {
      bytes.addAll(List<int>.filled(512 - remainder, 0));
    }
  }

  // Standard tar end-of-archive marker: two 512-byte zero blocks.
  bytes
    ..addAll(zeroBlock)
    ..addAll(zeroBlock);

  return bytes;
}

String _resolveArchiveMode(String relativePosixPath, File file) {
  if (relativePosixPath == 'pubspec.yaml') {
    return '0000644\x00';
  }
  if (Platform.isWindows) {
    final basename = _basename(relativePosixPath);
    return (basename == 'gradlew' || basename.endsWith('.sh'))
        ? '0000755\x00'
        : '0000644\x00';
  }
  return (file.statSync().mode & 0x49) != 0 ? '0000755\x00' : '0000644\x00';
}

List<int> _buildUstarHeader(
  String relativePosixPath,
  int fileSize, {
  required String mode,
}) {
  final split = _splitUstarPath(relativePosixPath);
  final header = List<int>.filled(512, 0);

  _writeBytes(header, 0, utf8.encode(split.name));
  _writeAscii(header, 100, mode);
  _writeAscii(header, 108, '0000000\x00');
  _writeAscii(header, 116, '0000000\x00');
  _writeAscii(header, 124, '${fileSize.toRadixString(8).padLeft(11, '0')}\x00');
  _writeAscii(header, 136, '00000000000\x00');
  // Checksum field is filled with ASCII spaces during calculation.
  _writeAscii(header, 148, '        ');
  // Regular file typeflag ('0').
  header[156] = 0x30;
  // POSIX ustar magic ('ustar\0') and version ('00').
  _writeAscii(header, 257, 'ustar\x00');
  _writeAscii(header, 263, '00');
  if (split.prefix.isNotEmpty) {
    _writeBytes(header, 345, utf8.encode(split.prefix));
  }

  var checksum = 0;
  for (final byte in header) {
    checksum += byte;
  }
  final checksumField = '${checksum.toRadixString(8).padLeft(6, '0')}\x00 ';
  _writeAscii(header, 148, checksumField);

  return header;
}

({String prefix, String name}) _splitUstarPath(String relativePosixPath) {
  final encodedLength = utf8.encode(relativePosixPath).length;
  if (encodedLength <= 100) {
    return (prefix: '', name: relativePosixPath);
  }

  var splitIndex = relativePosixPath.lastIndexOf('/');
  while (splitIndex != -1) {
    final prefix = relativePosixPath.substring(0, splitIndex);
    final name = relativePosixPath.substring(splitIndex + 1);
    if (utf8.encode(prefix).length <= 155 && utf8.encode(name).length <= 100) {
      return (prefix: prefix, name: name);
    }
    splitIndex = relativePosixPath.lastIndexOf('/', splitIndex - 1);
  }

  throw FormatException(
    'Path exceeds POSIX ustar limits (prefix <= 155 bytes, name <= 100 bytes).',
    relativePosixPath,
  );
}

void _writeAscii(List<int> buffer, int offset, String value) {
  _writeBytes(buffer, offset, ascii.encode(value));
}

void _writeBytes(List<int> buffer, int offset, List<int> bytes) {
  for (var i = 0; i < bytes.length; i++) {
    buffer[offset + i] = bytes[i];
  }
}

final RegExp _dartPadLegacySdkConstraint = RegExp(
  r'^(\s*sdk:\s*)\^3\.[56]\.0(\s*)$',
  multiLine: true,
);

/// Raises `sdk: ^3.5.0` / `^3.6.0` to `sdk: ^3.7.0` inside archived
/// `pubspec.yaml` files so DartPad Preview's generated Flutter wrapper
/// (which uses `catch (_, _)`) compiles with wildcard variables enabled.
List<int> _rewriteSdkLowerBoundForDartPad(List<int> pubspecBytes) {
  final text = utf8.decode(pubspecBytes);
  final updated = text.replaceAllMapped(
    _dartPadLegacySdkConstraint,
    (match) => '${match.group(1)}^3.7.0${match.group(2)}',
  );
  if (updated == text) {
    return pubspecBytes;
  }
  return utf8.encode(updated);
}
