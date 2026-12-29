/// Base URL for the DartPad preview web application.
const String dartpadBaseUrl = 'https://preview.dartpad.dev';

/// Base URL where packaged example `.tar.gz` archives are hosted.
const String dartpadExamplesArchiveBaseUrl = 'https://blocsignal.dev/examples';

/// Runnable workspace package names mapped to their DartPad entrypoint file.
///
/// Packages that require Jaspr web compilation, analyzer plugins, or test
/// runners (`bloc_signals_jaspr`, `bloc_signals_genui_jaspr`,
/// `bloc_signals_lint`, and `bloc_signals_test`) are intentionally excluded.
const Map<String, String> dartpadRunnablePackageEntrypoints = {
  'bloc_signals': 'example/bloc_signals_example.dart',
  'bloc_signals_otel': 'example/bloc_signals_otel_example.dart',
  'bloc_signals_flutter': 'example/lib/main.dart',
  'bloc_signals_bloc': 'example/example.dart',
  'bloc_signals_riverpod': 'example/example.dart',
  'bloc_signals_hydrate': 'example/example.dart',
  'bloc_signals_replay': 'example/example.dart',
  'bloc_signals_devtools': 'example/example.dart',
  'bloc_signals_genui': 'example/example.dart',
  'bloc_signals_genui_flutter': 'example/example.dart',
};

/// Builds a DartPad URL that loads a hosted example `.tar.gz` archive.
///
/// Accepts either a repository-relative path (for example
/// `'examples/mine_sweeper'`) or a bare directory name (`'mine_sweeper'`),
/// normalizing any leading `'examples/'` and trailing `'/'`.
String dartpadArchiveUrl(String examplePathOrName) {
  var name = examplePathOrName;
  if (name.startsWith('examples/')) {
    name = name.substring('examples/'.length);
  }
  while (name.endsWith('/')) {
    name = name.substring(0, name.length - 1);
  }
  final archiveUrl = '$dartpadExamplesArchiveBaseUrl/$name.tar.gz';
  return Uri.parse('$dartpadBaseUrl/')
      .replace(queryParameters: {'url': archiveUrl})
      .toString();
}

/// Builds a DartPad URL targeting a pub package and optional entrypoint file.
String dartpadPackageUrl(String packageName, {String? file}) {
  final params = <String, String>{'package': packageName, 'file': ?file};
  return Uri.parse('$dartpadBaseUrl/')
      .replace(queryParameters: params)
      .toString();
}

/// Returns a DartPad URL for [packageName] when it has a runnable entrypoint.
///
/// Returns `null` for excluded packages that cannot run in DartPad.
String? dartpadPackageUrlFor(String packageName) {
  final entrypoint = dartpadRunnablePackageEntrypoints[packageName];
  if (entrypoint == null) return null;
  return dartpadPackageUrl(packageName, file: entrypoint);
}
