import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:blocsignal_website/src/cubits/theme_browser_stub.dart'
    if (dart.library.js_interop) 'package:blocsignal_website/src/cubits/theme_browser_web.dart';
import 'package:blocsignal_website/src/cubits/theme_cubit.dart';
import 'package:blocsignal_website/src/cubits/web_local_storage_hydrated_storage.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

/// Registers Chrome browser integration tests exercising the real
/// `ThemeBrowserBridge` against `window.localStorage`, `window.matchMedia`,
/// and `document.documentElement`.
void registerPlatformThemeTests() {
  group('(Issue #590) ThemeCubit Real Browser Integration (Chrome)', () {
    const hydratedKey = '${kDefaultHydratedStoragePrefix}ThemeCubit';
    const otherHydratedKey = '${kDefaultHydratedStoragePrefix}OtherCubit';
    const unrelatedKey = 'unrelated_theme_test_key';

    String? originalThemeAttr;
    String? originalColorScheme;

    void cleanStorageAndDom() {
      web.window.localStorage.removeItem(hydratedKey);
      web.window.localStorage.removeItem(otherHydratedKey);
      web.window.localStorage.removeItem(unrelatedKey);
      final root = web.document.documentElement;
      if (root != null) {
        if (originalThemeAttr != null) {
          root.setAttribute('data-theme', originalThemeAttr!);
        } else {
          root.removeAttribute('data-theme');
        }
        if (root.isA<web.HTMLElement>()) {
          final style = (root as web.HTMLElement).style;
          if (originalColorScheme != null && originalColorScheme!.isNotEmpty) {
            style.setProperty('color-scheme', originalColorScheme!);
          } else {
            style.removeProperty('color-scheme');
          }
        }
      }
    }

    setUp(() {
      final root = web.document.documentElement;
      originalThemeAttr = root?.getAttribute('data-theme');
      if (root != null && root.isA<web.HTMLElement>()) {
        originalColorScheme = (root as web.HTMLElement).style.getPropertyValue(
          'color-scheme',
        );
      }
      web.window.localStorage.removeItem(hydratedKey);
      web.window.localStorage.removeItem(otherHydratedKey);
      web.window.localStorage.removeItem(unrelatedKey);
      root?.removeAttribute('data-theme');
    });

    tearDown(cleanStorageAndDom);

    test('production ThemeCubit() syncs documentElement dataset/color-scheme and persists across reloads', () async {
      final cubit1 = ThemeCubit();
      addTearDown(cubit1.close);

      final root = web.document.documentElement! as web.HTMLElement;
      final initialResolved = cubit1.stateValue.resolvedTheme.name;
      expect(root.getAttribute('data-theme'), equals(initialResolved));
      expect(
        root.dataset.getProperty('theme'.toJS).dartify(),
        equals(initialResolved),
      );
      expect(
        root.style.getPropertyValue('color-scheme'),
        equals(initialResolved),
      );

      // Switch to light and verify DOM + real window.localStorage.
      cubit1.setPreference(ThemePreference.light);
      await Future<void>.microtask(() {});
      expect(root.getAttribute('data-theme'), equals('light'));
      expect(root.style.getPropertyValue('color-scheme'), equals('light'));
      expect(
        web.window.localStorage.getItem(hydratedKey),
        equals('{"preference":"light"}'),
      );

      await cubit1.close();

      // Simulate page reload by constructing a fresh production ThemeCubit().
      final cubit2 = ThemeCubit();
      addTearDown(cubit2.close);
      expect(cubit2.stateValue.preference, equals(ThemePreference.light));
      expect(cubit2.stateValue.resolvedTheme, equals(ResolvedTheme.light));
      expect(root.getAttribute('data-theme'), equals('light'));

      // Switch to dark and verify persistence.
      cubit2.setPreference(ThemePreference.dark);
      await Future<void>.microtask(() {});
      expect(root.getAttribute('data-theme'), equals('dark'));
      expect(root.style.getPropertyValue('color-scheme'), equals('dark'));
      expect(
        web.window.localStorage.getItem(hydratedKey),
        equals('{"preference":"dark"}'),
      );
    });

    test('WebLocalStorageHydratedStorage with real ThemeBrowserBridge handles CRUD, sanitized FormatException, and Error propagation', () {
      final bridge = ThemeBrowserBridge();
      final storage = WebLocalStorageHydratedStorage(bridge);

      web.window.localStorage.setItem(unrelatedKey, '"keep-me"');
      expect(storage.read('ThemeCubit'), isNull);

      storage.write('ThemeCubit', {'preference': 'light'});
      expect(
        web.window.localStorage.getItem(hydratedKey),
        equals('{"preference":"light"}'),
      );
      expect(storage.read('ThemeCubit'), equals({'preference': 'light'}));

      storage.delete('ThemeCubit');
      expect(storage.read('ThemeCubit'), isNull);
      expect(
        web.window.localStorage.getItem(unrelatedKey),
        equals('"keep-me"'),
      );

      storage
        ..write('ThemeCubit', {'preference': 'dark'})
        ..write('OtherCubit', {'count': 1})
        ..clear();
      expect(storage.read('ThemeCubit'), isNull);
      expect(storage.read('OtherCubit'), isNull);
      expect(
        web.window.localStorage.getItem(unrelatedKey),
        equals('"keep-me"'),
      );

      // Corrupt JSON throws sanitized FormatException (source == null).
      web.window.localStorage.setItem(hydratedKey, '{corrupt-secret-json');
      expect(
        () => storage.read('ThemeCubit'),
        throwsA(
          isA<FormatException>()
              .having(
                (e) => e.message,
                'message',
                'Invalid JSON in hydrated storage',
              )
              .having((e) => e.source, 'source', isNull),
        ),
      );

      // Non-encodable Dart Error propagates rather than being swallowed.
      expect(
        () => storage.write('ThemeCubit', Object()),
        throwsA(isA<JsonUnsupportedObjectError>()),
      );
    });

    test('production ThemeCubit() degrades gracefully to system mode when real localStorage holds corrupt JSON', () async {
      web.window.localStorage.setItem(hydratedKey, '{corrupt-json');
      final cubit = ThemeCubit();
      addTearDown(cubit.close);

      expect(cubit.stateValue.preference, equals(ThemePreference.system));
      final root = web.document.documentElement!;
      expect(
        root.getAttribute('data-theme'),
        equals(cubit.stateValue.resolvedTheme.name),
      );
    });
  });
}
