import 'dart:io';

import 'package:blocsignal_website/src/cubits/theme_browser_stub.dart';
import 'package:blocsignal_website/src/cubits/theme_cubit.dart';
import 'package:test/test.dart';

/// Resolves a file under `website/web/` whether tests run from `website/` or
/// the monorepo root.
File _resolveWebAsset(String relativePath) {
  final direct = File('web/$relativePath');
  if (direct.existsSync()) return direct;
  return File('website/web/$relativePath');
}

/// Registers Dart VM tests for the stub browser bridge, production
/// `ThemeCubit()` factory, and static `#BootFromDom` CSP invariants.
void registerPlatformThemeTests() {
  group('(Issue #590) ThemeCubit Production Factory & Stub Bridge (VM)', () {
    test(
      'production ThemeCubit() boots cleanly with VM stub defaults',
      () async {
        final cubit = ThemeCubit();
        addTearDown(cubit.close);

        expect(cubit.stateValue.preference, equals(ThemePreference.system));
        expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));

        cubit.setPreference(ThemePreference.light);
        expect(cubit.stateValue.preference, equals(ThemePreference.light));
        expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));

        await cubit.close();
        expect(cubit.isClosed, isTrue);
      },
    );

    test('ThemeBrowserBridge stub methods return safe VM/SSR defaults', () {
      final bridge = ThemeBrowserBridge();
      expect(bridge.readStorage('any'), isNull);
      expect(() => bridge.writeStorage('any', 'val'), returnsNormally);
      expect(() => bridge.removeStorage('any'), returnsNormally);
      expect(bridge.listStorageKeys(), isEmpty);
      expect(bridge.prefersDark(), isTrue);
      expect(() => bridge.applyTheme('light'), returnsNormally);
      expect(() => bridge.registerSystemThemeListener((_) {}), returnsNormally);
      expect(bridge.unregisterSystemThemeListener, returnsNormally);
    });
  });

  group('(Issue #590) #BootFromDom Pre-Paint Script & CSP Invariants', () {
    test('web/index.html loads /theme-init.js synchronously in <head> with zero inline scripts', () {
      final indexFile = _resolveWebAsset('index.html');
      expect(indexFile.existsSync(), isTrue);
      final html = indexFile.readAsStringSync();

      final headMatch = RegExp(
        r'<head>([\s\S]*?)</head>',
        caseSensitive: false,
      ).firstMatch(html);
      expect(headMatch, isNotNull);
      final headContent = headMatch!.group(1)!;

      // Synchronous pre-paint external script (no defer or async).
      expect(headContent, contains('<script src="/theme-init.js"></script>'));

      // Zero inline <script> blocks (every <script> tag must declare src=).
      final scriptTags = RegExp(
        r'<script\b([^>]*)>([\s\S]*?)</script>',
        caseSensitive: false,
      ).allMatches(html);
      expect(scriptTags, isNotEmpty);
      for (final match in scriptTags) {
        final attrs = match.group(1)!;
        final body = match.group(2)!.trim();
        expect(
          attrs,
          contains('src='),
          reason: 'All <script> tags must be external for strict CSP',
        );
        expect(
          body,
          isEmpty,
          reason: 'Inline script bodies violate strict CSP',
        );
      }
    });

    test('web/theme-init.js reads hydrated ThemeCubit key and sets dataset.theme + colorScheme', () {
      final scriptFile = _resolveWebAsset('theme-init.js');
      expect(scriptFile.existsSync(), isTrue);
      final js = scriptFile.readAsStringSync();

      expect(js, contains('bloc_signals_hydrate_ThemeCubit'));
      expect(js, contains('(prefers-color-scheme: light)'));
      expect(js, contains('document.documentElement.dataset.theme'));
      expect(js, contains('document.documentElement.style.colorScheme'));
    });
  });
}
