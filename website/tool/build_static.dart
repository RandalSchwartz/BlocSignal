import 'dart:io';

import 'package:blocsignal_website/src/models/static_routes.dart';

import 'bundle_example_archives.dart';

/// Builds the static web bundle for blocsignal.dev, compiling Dart to JS
/// and creating static route fallbacks for Firebase Hosting and static web servers.
Future<void> main() async {
  print('🚀 Starting static build for blocsignal.dev...');

  final websiteDir = Directory.current.path.endsWith('/website')
      ? Directory.current
      : Directory('website');

  final buildWww = Directory('${websiteDir.path}/build/www');
  if (!buildWww.existsSync()) {
    buildWww.createSync(recursive: true);
  }

  // 1. Compile Dart to JS
  print('📦 Compiling lib/main.dart to JS...');
  final compileResult = await Process.run('dart', [
    'compile',
    'js',
    'lib/main.dart',
    '--csp',
    '-O2',
    '-o',
    'build/www/main.dart.js',
  ], workingDirectory: websiteDir.path);

  if (compileResult.exitCode != 0) {
    print('❌ JS compilation failed:');
    print(compileResult.stderr);
    print(compileResult.stdout);
    exit(1);
  }
  print('✅ JS compilation succeeded.');

  // 2. Copy web/ static assets to build/www/
  print('📂 Copying web/ assets to build/www/...');
  final webDir = Directory('${websiteDir.path}/web');
  for (final entity in webDir.listSync(recursive: true)) {
    final relativePath = entity.path.substring(webDir.path.length + 1);
    final targetPath = '${buildWww.path}/$relativePath';

    if (entity is Directory) {
      Directory(targetPath).createSync(recursive: true);
    } else if (entity is File) {
      File(targetPath).parent.createSync(recursive: true);
      entity.copySync(targetPath);
    }
  }

  // 3. Bundle example package archives for cross-origin DartPad loading
  final examplesDir = Directory('${websiteDir.absolute.parent.path}/examples');
  final examplesOutDir = Directory('${buildWww.path}/examples');
  print('🗜️ Bundling example archives into build/www/examples/...');
  final archives = bundleExampleArchives(
    examplesDir: examplesDir,
    outputDir: examplesOutDir,
  );
  print('✅ Bundled ${archives.length} example archives.');

  // 4. Create route fallback directories with index.html
  final indexHtml = File('${buildWww.path}/index.html');
  if (!indexHtml.existsSync()) {
    print('❌ build/www/index.html not found!');
    exit(1);
  }

  const routes = allWebsiteStaticRoutes;

  print('🗺️ Generating static route fallbacks for ${routes.length} routes...');
  for (final route in routes) {
    Directory('${buildWww.path}/$route').createSync(recursive: true);
    indexHtml.copySync('${buildWww.path}/$route/index.html');
  }

  print('🎉 Static build complete! Output ready in build/www/');
}
