import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Metadata extracted from a published package's `pubspec.yaml`.
class PackageMetadata {
  /// Creates metadata for a published workspace package.
  const new({
    required this.name,
    required this.version,
    required this.description,
    required this.directory,
  });

  /// Package name (for example `bloc_signals`).
  final String name;

  /// Semantic version declared in `pubspec.yaml`.
  final String version;

  /// Short summary description declared in `pubspec.yaml`.
  final String description;

  /// Directory containing the package on disk.
  final Directory directory;
}

/// Callback invoked to generate dartdoc output for a single package.
typedef DocRunner = Future<int> Function(
  String packageName,
  Directory workingDirectory,
  Directory outputDir,
);

/// Discovers published `bloc_signals*` packages from the root workspace
/// `pubspec.yaml`, sorted deterministically.
///
/// Entries containing path separators (such as `bloc_signals_flutter/example`
/// or `examples/*`), `website`, and `benchmarks` are excluded.
List<String> discoverPublishedPackages(String rootPubspecContent) {
  final lines = const LineSplitter().convert(rootPubspecContent);
  final packages = <String>[];
  var inWorkspace = false;

  for (final line in lines) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) {
      continue;
    }

    if (!inWorkspace) {
      if (trimmed == 'workspace:') {
        inWorkspace = true;
      }
      continue;
    }

    final isIndented = line.startsWith(' ') || line.startsWith('\t');
    if (!isIndented) {
      break;
    }

    if (!trimmed.startsWith('-')) {
      continue;
    }

    final rawEntry = _stripYamlQuotes(trimmed.substring(1).trim());
    if (rawEntry.isEmpty || rawEntry.contains('/')) {
      continue;
    }

    if (rawEntry == 'bloc_signals' || rawEntry.startsWith('bloc_signals_')) {
      packages.add(rawEntry);
    }
  }

  packages.sort();
  return packages;
}

/// Filters [discovered] packages to the optional [requested] subset, sorted
/// deterministically.
///
/// Throws an [ArgumentError] if any requested package is not in [discovered].
List<String> filterPackages(List<String> discovered, List<String>? requested) {
  if (requested == null || requested.isEmpty) {
    return List<String>.unmodifiable(discovered);
  }

  final discoveredSet = discovered.toSet();
  final unknown =
      requested.where((name) => !discoveredSet.contains(name)).toList()..sort();
  if (unknown.isNotEmpty) {
    throw ArgumentError.value(
      unknown.join(', '),
      'packages',
      'Unknown package(s) requested',
    );
  }

  final filtered = requested.toSet().toList()..sort();
  return List<String>.unmodifiable(filtered);
}

final RegExp _packageNamePattern = RegExp(r'^[a-z][a-z0-9_]*$');

/// Reads `name`, `version`, and `description` from [packageName]'s
/// `pubspec.yaml` inside [repoRoot].
///
/// Validates that both [packageName] and the declared `name:` match
/// `^[a-z][a-z0-9_]*$` and are identical.
PackageMetadata readPackageMetadata(Directory repoRoot, String packageName) {
  if (!_packageNamePattern.hasMatch(packageName)) {
    throw ArgumentError.value(
      packageName,
      'packageName',
      r'Package name must match ^[a-z][a-z0-9_]*$',
    );
  }

  final packageDir = Directory(p.join(repoRoot.path, packageName));
  final pubspecFile = File(p.join(packageDir.path, 'pubspec.yaml'));
  if (!pubspecFile.existsSync()) {
    throw FileSystemException(
      'Package pubspec.yaml not found',
      pubspecFile.path,
    );
  }

  final content = pubspecFile.readAsStringSync();
  final name = _readYamlScalar(content, 'name');
  if (name == null || !_packageNamePattern.hasMatch(name)) {
    throw FormatException(
      'Invalid package name "$name" in ${pubspecFile.path}; '
      r'must match ^[a-z][a-z0-9_]*$',
    );
  }
  if (name != packageName) {
    throw FormatException(
      'Package name "$name" in ${pubspecFile.path} does not match '
      'workspace directory "$packageName"',
    );
  }

  final version = _readYamlScalar(content, 'version') ?? '0.0.0';
  final description = _readYamlScalar(content, 'description') ?? '';

  return PackageMetadata(
    name: name,
    version: version,
    description: description,
    directory: packageDir,
  );
}

/// Escapes HTML special characters for safe interpolation in text and double-
/// quoted attribute contexts.
String escapeHtml(String input) {
  return input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}

/// Renders the root `index.html` for the unified Dartdoc API hub.
String renderHubIndexHtml(List<PackageMetadata> packages) {
  final cards = StringBuffer();
  for (final pkg in packages) {
    final safeName = escapeHtml(pkg.name);
    final safeVersion = escapeHtml(pkg.version);
    final safeDescription = escapeHtml(pkg.description);
    cards.writeln('''
      <a class="card" href="api/$safeName/index.html">
        <div class="card-header">
          <span class="pkg-name">$safeName</span>
          <span class="pkg-version">v$safeVersion</span>
        </div>
        <p class="pkg-desc">$safeDescription</p>
      </a>''');
  }

  return '''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>BlocSignal API Documentation</title>
  <link rel="canonical" href="https://blocsignal.dev/">
  <style>
    :root {
      color-scheme: light dark;
      --bg: #f8fafc;
      --surface: #ffffff;
      --border: #e2e8f0;
      --text: #0f172a;
      --muted: #475569;
      --accent: #0284c7;
      --badge-bg: #e0f2fe;
      --badge-text: #0369a1;
    }
    @media (prefers-color-scheme: dark) {
      :root {
        --bg: #0f172a;
        --surface: #1e293b;
        --border: #334155;
        --text: #f8fafc;
        --muted: #94a3b8;
        --accent: #38bdf8;
        --badge-bg: #0c4a6e;
        --badge-text: #7dd3fc;
      }
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      background: var(--bg);
      color: var(--text);
      line-height: 1.5;
    }
    main {
      max-width: 960px;
      margin: 0 auto;
      padding: 2.5rem 1.25rem 3.5rem;
    }
    header {
      margin-bottom: 2rem;
    }
    h1 {
      margin: 0 0 0.5rem;
      font-size: 2rem;
      letter-spacing: -0.02em;
    }
    .subtitle {
      margin: 0;
      color: var(--muted);
    }
    .subtitle a {
      color: var(--accent);
    }
    .grid {
      display: grid;
      grid-template-columns: repeat(auto-fill, minmax(260px, 1fr));
      gap: 1rem;
    }
    .card {
      display: flex;
      flex-direction: column;
      gap: 0.5rem;
      padding: 1rem 1.125rem;
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 10px;
      text-decoration: none;
      color: inherit;
      transition: border-color 120ms ease;
    }
    .card:hover,
    .card:focus-visible {
      border-color: var(--accent);
      outline: none;
    }
    .card-header {
      display: flex;
      flex-wrap: wrap;
      align-items: baseline;
      justify-content: space-between;
      gap: 0.5rem;
    }
    .pkg-name {
      min-width: 0;
      overflow-wrap: anywhere;
      font-weight: 600;
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
      font-size: 0.95rem;
    }
    .pkg-version {
      font-size: 0.75rem;
      padding: 0.1rem 0.45rem;
      border-radius: 999px;
      background: var(--badge-bg);
      color: var(--badge-text);
      white-space: nowrap;
    }
    .pkg-desc {
      margin: 0;
      color: var(--muted);
      font-size: 0.9rem;
    }
    footer {
      margin-top: 2.5rem;
      padding-top: 1.25rem;
      border-top: 1px solid var(--border);
      display: flex;
      flex-wrap: wrap;
      gap: 1rem;
      font-size: 0.9rem;
      color: var(--muted);
    }
    footer a {
      color: var(--accent);
      text-decoration: none;
    }
    footer a:hover {
      text-decoration: underline;
    }
  </style>
</head>
<body>
  <main>
    <header>
      <h1>BlocSignal API Documentation</h1>
      <p class="subtitle">
        Unified Dartdoc API reference for the BlocSignal workspace.
        Visit <a href="https://blocsignal.dev">blocsignal.dev</a> for guides,
        architecture notes, and interactive examples.
      </p>
    </header>
    <section class="grid" aria-label="Published packages">
$cards    </section>
    <footer>
      <a href="https://blocsignal.dev">Official Website (blocsignal.dev)</a>
      <a href="https://github.com/RandalSchwartz/BlocSignal">GitHub Repository</a>
    </footer>
  </main>
</body>
</html>
''';
}

/// Generates dartdoc API documentation for selected workspace packages and
/// writes the hub `index.html` and `.nojekyll` into [outputDir].
Future<int> buildDartdocHub({
  required Directory repoRoot,
  required Directory outputDir,
  List<String>? requestedPackages,
  DocRunner? docRunner,
}) async {
  final rootPubspecFile = File(p.join(repoRoot.path, 'pubspec.yaml'));
  if (!rootPubspecFile.existsSync()) {
    stderr.writeln('Error: ${rootPubspecFile.path} does not exist.');
    return 1;
  }

  final discovered = discoverPublishedPackages(
    rootPubspecFile.readAsStringSync(),
  );
  final selected = filterPackages(discovered, requestedPackages);
  final metadataList = selected
      .map((name) => readPackageMetadata(repoRoot, name))
      .toList();

  final canonicalRepoRoot = repoRoot.resolveSymbolicLinksSync();
  final candidateOutput = _resolveCanonicalPath(outputDir.path);
  if (candidateOutput == canonicalRepoRoot) {
    throw ArgumentError.value(
      outputDir.path,
      'outputDir',
      'Output directory must not be the repository root',
    );
  }
  if (p.dirname(candidateOutput) == candidateOutput) {
    throw ArgumentError.value(
      outputDir.path,
      'outputDir',
      'Output directory must not be the filesystem root',
    );
  }

  final resolvedOutput = Directory(candidateOutput)
    ..createSync(recursive: true);
  final canonicalOutput = resolvedOutput.resolveSymbolicLinksSync();
  final apiDir = Directory(p.join(canonicalOutput, 'api'))
    ..createSync(recursive: true);
  if (FileSystemEntity.isLinkSync(apiDir.path)) {
    throw FileSystemException(
      'Refusing to use symbolic link as api output directory',
      apiDir.path,
    );
  }
  final canonicalApiDir = apiDir.resolveSymbolicLinksSync();
  if (!p.isWithin(canonicalOutput, canonicalApiDir)) {
    throw FileSystemException(
      'API output directory escapes output root',
      canonicalApiDir,
    );
  }

  final runner = docRunner ?? _defaultDartDocRunner;

  for (final pkg in metadataList) {
    final targetDir = Directory(p.join(canonicalApiDir, pkg.name));
    if (FileSystemEntity.isLinkSync(targetDir.path)) {
      throw FileSystemException(
        'Refusing to delete or write through symbolic link target directory',
        targetDir.path,
      );
    }
    final resolvedTargetPath = targetDir.existsSync()
        ? targetDir.resolveSymbolicLinksSync()
        : p.normalize(p.join(canonicalApiDir, pkg.name));
    if (!p.isWithin(canonicalApiDir, resolvedTargetPath)) {
      throw FileSystemException(
        'Target directory resolves outside output api directory',
        resolvedTargetPath,
      );
    }
    if (targetDir.existsSync()) {
      targetDir.deleteSync(recursive: true);
    }

    final code = await runner(pkg.name, pkg.directory, targetDir);
    if (code != 0) {
      stderr.writeln('Error: dart doc failed for ${pkg.name} (exit $code).');
      return code;
    }
  }

  File(p.join(canonicalOutput, '.nojekyll')).writeAsStringSync('');
  File(p.join(canonicalOutput, 'index.html'))
      .writeAsStringSync(renderHubIndexHtml(metadataList));

  return 0;
}

String _resolveCanonicalPath(String rawPath) {
  final normalized = p.normalize(p.absolute(rawPath));
  if (FileSystemEntity.typeSync(normalized, followLinks: false) !=
      FileSystemEntityType.notFound) {
    return Directory(normalized).resolveSymbolicLinksSync();
  }

  final missingSegments = <String>[];
  var current = normalized;
  while (FileSystemEntity.typeSync(current, followLinks: false) ==
      FileSystemEntityType.notFound) {
    final parent = p.dirname(current);
    if (parent == current) {
      return normalized;
    }
    missingSegments.insert(0, p.basename(current));
    current = parent;
  }

  final resolvedAncestor = Directory(current).resolveSymbolicLinksSync();
  return p.normalize(p.joinAll(<String>[resolvedAncestor, ...missingSegments]));
}

Future<int> _defaultDartDocRunner(
  String packageName,
  Directory workingDirectory,
  Directory outputDir,
) async {
  stdout.writeln('Generating dartdoc for $packageName...');
  final process = await Process.start(
    'dart',
    <String>['doc', '--output', outputDir.path],
    workingDirectory: workingDirectory.path,
    mode: ProcessStartMode.inheritStdio,
  );
  return await process.exitCode;
}

String? _readYamlScalar(String content, String key) {
  final lines = const LineSplitter().convert(content);
  final prefix = '$key:';

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (line.startsWith(' ') || line.startsWith('\t')) {
      continue;
    }
    if (!line.startsWith(prefix)) {
      continue;
    }

    final rawValue = line.substring(prefix.length).trim();
    if (rawValue == '>' ||
        rawValue == '>-' ||
        rawValue == '|' ||
        rawValue == '|-') {
      final buffer = <String>[];
      for (var j = i + 1; j < lines.length; j++) {
        final next = lines[j];
        if (next.trim().isEmpty) {
          continue;
        }
        if (!next.startsWith(' ') && !next.startsWith('\t')) {
          break;
        }
        buffer.add(next.trim());
      }
      final separator = rawValue.startsWith('|') ? '\n' : ' ';
      return buffer.join(separator);
    }

    return _stripYamlQuotes(rawValue);
  }

  return null;
}

String _stripYamlQuotes(String value) {
  if (value.length >= 2) {
    final first = value[0];
    final last = value[value.length - 1];
    if ((first == '"' && last == '"') || (first == "'" && last == "'")) {
      return value.substring(1, value.length - 1);
    }
  }
  return value;
}

/// CLI entrypoint for building the unified Dartdoc API hub.
Future<void> main(List<String> args) async {
  var outputPath = 'build/pages';
  List<String>? requestedPackages;

  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--output' && i + 1 < args.length) {
      outputPath = args[++i];
      if (outputPath.trim().isEmpty) {
        _printUsageAndExit('Option --output must not be empty.');
        return;
      }
    } else if (arg.startsWith('--output=')) {
      outputPath = arg.substring('--output='.length);
      if (outputPath.trim().isEmpty) {
        _printUsageAndExit('Option --output must not be empty.');
        return;
      }
    } else if (arg == '--packages' && i + 1 < args.length) {
      final parsed = _parsePackageList(args[++i]);
      if (parsed.isEmpty) {
        _printUsageAndExit(
          'Option --packages must specify at least one package name.',
        );
        return;
      }
      requestedPackages = parsed;
    } else if (arg.startsWith('--packages=')) {
      final parsed = _parsePackageList(arg.substring('--packages='.length));
      if (parsed.isEmpty) {
        _printUsageAndExit(
          'Option --packages must specify at least one package name.',
        );
        return;
      }
      requestedPackages = parsed;
    } else {
      _printUsageAndExit('Unknown or incomplete argument: $arg');
      return;
    }
  }

  try {
    exitCode = await buildDartdocHub(
      repoRoot: Directory.current,
      outputDir: Directory(outputPath),
      requestedPackages: requestedPackages,
    );
  } on Object catch (error) {
    stderr.writeln('Error: $error');
    exitCode = 1;
  }
}

void _printUsageAndExit(String message) {
  stderr
    ..writeln(message)
    ..writeln(
      'Usage: dart run tool/build_dartdoc_hub.dart '
      '[--output <dir>] [--packages <pkg1,pkg2>]',
    );
  exitCode = 64;
}

List<String> _parsePackageList(String csv) {
  return csv
      .split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();
}
