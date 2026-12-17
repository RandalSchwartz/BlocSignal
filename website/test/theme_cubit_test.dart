@TestOn('vm || chrome')
library;

import 'dart:convert';

import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:blocsignal_website/src/cubits/theme_browser_stub.dart'
    if (dart.library.js_interop) 'package:blocsignal_website/src/cubits/theme_browser_web.dart';
import 'package:blocsignal_website/src/cubits/theme_cubit.dart';
import 'package:blocsignal_website/src/cubits/web_local_storage_hydrated_storage.dart';
import 'package:test/test.dart';

import 'theme_browser_test_stub.dart'
    if (dart.library.js_interop) 'theme_browser_test_web.dart';

class _FakeThemeBrowserBridge({
  var bool systemPrefersDark = true,
  final bool throwOnStorage = false,
  final bool throwOnDom = false,
}) implements ThemeBrowserBridge {
  final Map<String, String> storage = <String, String>{};
  final List<String> appliedThemes = <String>[];
  void Function(bool prefersDark)? _listener;
  int listenerRegisterCount = 0;
  int listenerUnregisterCount = 0;

  bool get hasActiveListener => _listener != null;

  void simulateSystemThemeChange({required bool prefersDark}) {
    systemPrefersDark = prefersDark;
    _listener?.call(prefersDark);
  }

  @override
  String? readStorage(String key) {
    if (throwOnStorage) throw Exception('localStorage read blocked');
    return storage[key];
  }

  @override
  void writeStorage(String key, String value) {
    if (throwOnStorage) throw Exception('localStorage write blocked');
    storage[key] = value;
  }

  @override
  void removeStorage(String key) {
    if (throwOnStorage) throw Exception('localStorage remove blocked');
    storage.remove(key);
  }

  @override
  List<String> listStorageKeys() {
    if (throwOnStorage) throw Exception('localStorage keys blocked');
    return List<String>.unmodifiable(storage.keys);
  }

  @override
  bool prefersDark() {
    if (throwOnDom) throw Exception('matchMedia blocked');
    return systemPrefersDark;
  }

  @override
  void applyTheme(String resolvedTheme) {
    if (throwOnDom) throw Exception('DOM dataset blocked');
    appliedThemes.add(resolvedTheme);
  }

  @override
  void registerSystemThemeListener(void Function(bool prefersDark) onChanged) {
    if (throwOnDom) throw Exception('matchMedia listener blocked');
    listenerRegisterCount++;
    _listener = onChanged;
  }

  @override
  void unregisterSystemThemeListener() {
    if (throwOnDom) throw Exception('matchMedia unregister blocked');
    listenerUnregisterCount++;
    _listener = null;
  }
}

class const _ThrowingHydratedStorage() extends HydratedStorage {
  @override
  dynamic read(String key) => throw Exception('storage read failed');

  @override
  void write(String key, dynamic value) =>
      throw Exception('storage write failed');

  @override
  void delete(String key) => throw Exception('storage delete failed');

  @override
  void clear() => throw Exception('storage clear failed');
}

class _RecordingObserver() extends BlocSignalObserver {
  final List<Object> errors = <Object>[];

  @override
  void onError(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  ) {
    errors.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

void main() {
  group('(Issue #590) ThemeCubit Boot & Hydration', () {
    test(
      'boots in system mode following prefersDark=true when storage empty',
      () {
        final bridge = _FakeThemeBrowserBridge();
        final storage = MemoryHydratedStorage();
        final cubit = ThemeCubit.withDependencies(
          browser: bridge,
          storage: storage,
        );
        addTearDown(cubit.close);

        expect(cubit.stateValue.preference, equals(ThemePreference.system));
        expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));
        expect(bridge.appliedThemes, equals(['dark']));
        expect(bridge.hasActiveListener, isTrue);
      },
    );

    test(
      'boots in system mode following prefersDark=false when storage empty',
      () {
        final bridge = _FakeThemeBrowserBridge(systemPrefersDark: false);
        final storage = MemoryHydratedStorage();
        final cubit = ThemeCubit.withDependencies(
          browser: bridge,
          storage: storage,
        );
        addTearDown(cubit.close);

        expect(cubit.stateValue.preference, equals(ThemePreference.system));
        expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
        expect(bridge.appliedThemes, equals(['light']));
      },
    );

    test('restores saved light preference from HydratedStorage', () {
      final bridge = _FakeThemeBrowserBridge();
      final storage = MemoryHydratedStorage()
        ..write('ThemeCubit', {'preference': 'light'});
      final cubit = ThemeCubit.withDependencies(
        browser: bridge,
        storage: storage,
      );
      addTearDown(cubit.close);

      expect(cubit.stateValue.preference, equals(ThemePreference.light));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
      expect(bridge.appliedThemes, equals(['light']));
    });

    test('restores saved dark preference from HydratedStorage', () {
      final bridge = _FakeThemeBrowserBridge(systemPrefersDark: false);
      final storage = MemoryHydratedStorage()
        ..write('ThemeCubit', {'preference': 'dark'});
      final cubit = ThemeCubit.withDependencies(
        browser: bridge,
        storage: storage,
      );
      addTearDown(cubit.close);

      expect(cubit.stateValue.preference, equals(ThemePreference.dark));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));
      expect(bridge.appliedThemes, equals(['dark']));
    });

    test('ignores invalid persisted preference and falls back to system', () {
      final bridge = _FakeThemeBrowserBridge(systemPrefersDark: false);
      final storage = MemoryHydratedStorage()
        ..write('ThemeCubit', {'preference': 'sepia'});
      final cubit = ThemeCubit.withDependencies(
        browser: bridge,
        storage: storage,
      );
      addTearDown(cubit.close);

      expect(cubit.stateValue.preference, equals(ThemePreference.system));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
    });

    test('fromJson handles non-Map, non-String preference, and restored system payload', () {
      final darkBridge = _FakeThemeBrowserBridge();
      final cubit = ThemeCubit.withDependencies(
        browser: darkBridge,
        storage: MemoryHydratedStorage(),
      );
      addTearDown(cubit.close);

      // Non-Map payloads return null.
      expect(cubit.fromJson('not-a-map'), isNull);
      expect(cubit.fromJson(42), isNull);
      expect(cubit.fromJson(null), isNull);

      // Non-String preference field returns null.
      expect(cubit.fromJson({'preference': 42}), isNull);
      expect(cubit.fromJson({'preference': null}), isNull);
      expect(cubit.fromJson(<String, dynamic>{}), isNull);

      // Restored 'system' payload resolves against current OS preference.
      final restoredDark = cubit.fromJson({'preference': 'system'});
      expect(
        restoredDark,
        equals(
          const ThemeState(
            preference: ThemePreference.system,
            resolvedTheme: ResolvedTheme.dark,
          ),
        ),
      );

      final lightBridge = _FakeThemeBrowserBridge(systemPrefersDark: false);
      final lightStorage = MemoryHydratedStorage()
        ..write('ThemeCubit', {'preference': 'system'});
      final lightCubit = ThemeCubit.withDependencies(
        browser: lightBridge,
        storage: lightStorage,
      );
      addTearDown(lightCubit.close);
      expect(lightCubit.stateValue.preference, equals(ThemePreference.system));
      expect(lightCubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
    });
  });

  group('(Issue #590) ThemeCubit Transitions, Cycling & Persistence', () {
    test('setPreference updates state, persists JSON, and syncs DOM', () async {
      final bridge = _FakeThemeBrowserBridge();
      final storage = MemoryHydratedStorage();
      final cubit = ThemeCubit.withDependencies(
        browser: bridge,
        storage: storage,
      );
      addTearDown(cubit.close);

      cubit.setPreference(ThemePreference.light);
      expect(cubit.stateValue.preference, equals(ThemePreference.light));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
      expect(bridge.appliedThemes.last, equals('light'));
      await Future<void>.microtask(() {});
      expect(storage.read('ThemeCubit'), equals({'preference': 'light'}));

      cubit.setPreference(ThemePreference.dark);
      expect(cubit.stateValue.preference, equals(ThemePreference.dark));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));
      expect(bridge.appliedThemes.last, equals('dark'));
      await Future<void>.microtask(() {});
      expect(storage.read('ThemeCubit'), equals({'preference': 'dark'}));

      cubit.setPreference(ThemePreference.system);
      expect(cubit.stateValue.preference, equals(ThemePreference.system));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));
      expect(bridge.appliedThemes.last, equals('dark'));
      await Future<void>.microtask(() {});
      expect(storage.read('ThemeCubit'), equals({'preference': 'system'}));
    });

    test('cycleTheme from system(dark) reaches light -> dark -> system in 3 clicks', () {
      final bridge = _FakeThemeBrowserBridge();
      final storage = MemoryHydratedStorage();
      final cubit = ThemeCubit.withDependencies(
        browser: bridge,
        storage: storage,
      );
      addTearDown(cubit.close);

      // Initial: system (resolved dark)
      expect(cubit.stateValue.preference, equals(ThemePreference.system));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));
      expect(cubit.nextPreference(), equals(ThemePreference.light));

      // Click 1 -> light (immediate visible change)
      cubit.cycleTheme();
      expect(cubit.stateValue.preference, equals(ThemePreference.light));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
      expect(cubit.nextPreference(), equals(ThemePreference.dark));

      // Click 2 -> dark
      cubit.cycleTheme();
      expect(cubit.stateValue.preference, equals(ThemePreference.dark));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));
      expect(cubit.nextPreference(), equals(ThemePreference.system));

      // Click 3 -> system
      cubit.cycleTheme();
      expect(cubit.stateValue.preference, equals(ThemePreference.system));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));
    });

    test('cycleTheme from system(light) reaches dark -> light -> system in 3 clicks', () {
      final bridge = _FakeThemeBrowserBridge(systemPrefersDark: false);
      final storage = MemoryHydratedStorage();
      final cubit = ThemeCubit.withDependencies(
        browser: bridge,
        storage: storage,
      );
      addTearDown(cubit.close);

      // Initial: system (resolved light)
      expect(cubit.stateValue.preference, equals(ThemePreference.system));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
      expect(cubit.nextPreference(), equals(ThemePreference.dark));

      // Click 1 -> dark (immediate visible change)
      cubit.cycleTheme();
      expect(cubit.stateValue.preference, equals(ThemePreference.dark));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));
      expect(cubit.nextPreference(), equals(ThemePreference.light));

      // Click 2 -> light
      cubit.cycleTheme();
      expect(cubit.stateValue.preference, equals(ThemePreference.light));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
      expect(cubit.nextPreference(), equals(ThemePreference.system));

      // Click 3 -> system
      cubit.cycleTheme();
      expect(cubit.stateValue.preference, equals(ThemePreference.system));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
    });
  });

  group('(Issue #590) ThemeCubit OS matchMedia Listener & Teardown', () {
    test('updates resolvedTheme and DOM on OS change only in system mode', () {
      final bridge = _FakeThemeBrowserBridge();
      final storage = MemoryHydratedStorage();
      final cubit = ThemeCubit.withDependencies(
        browser: bridge,
        storage: storage,
      );
      addTearDown(cubit.close);

      // System mode responds to OS changes.
      bridge.simulateSystemThemeChange(prefersDark: false);
      expect(cubit.stateValue.preference, equals(ThemePreference.system));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
      expect(bridge.appliedThemes.last, equals('light'));

      bridge.simulateSystemThemeChange(prefersDark: true);
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));
      expect(bridge.appliedThemes.last, equals('dark'));

      // Explicit light mode ignores OS changes.
      cubit.setPreference(ThemePreference.light);
      final appliedBefore = bridge.appliedThemes.length;
      bridge.simulateSystemThemeChange(prefersDark: true);
      expect(cubit.stateValue.preference, equals(ThemePreference.light));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
      expect(bridge.appliedThemes.length, equals(appliedBefore));

      // Explicit dark mode ignores OS changes.
      cubit.setPreference(ThemePreference.dark);
      final appliedBeforeDark = bridge.appliedThemes.length;
      bridge.simulateSystemThemeChange(prefersDark: false);
      expect(cubit.stateValue.preference, equals(ThemePreference.dark));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));
      expect(bridge.appliedThemes.length, equals(appliedBeforeDark));
    });

    test('close() detaches system theme listener cleanly', () async {
      final bridge = _FakeThemeBrowserBridge();
      final storage = MemoryHydratedStorage();
      final cubit = ThemeCubit.withDependencies(
        browser: bridge,
        storage: storage,
      );

      expect(bridge.hasActiveListener, isTrue);
      await cubit.close();
      expect(cubit.isClosed, isTrue);
      expect(bridge.hasActiveListener, isFalse);
      expect(bridge.listenerUnregisterCount, equals(1));
    });

    test('#Closed -> #Closed: mutations, OS events, and repeat close() are no-ops after close()', () async {
      final bridge = _FakeThemeBrowserBridge();
      final storage = MemoryHydratedStorage();
      final cubit = ThemeCubit.withDependencies(
        browser: bridge,
        storage: storage,
      )..setPreference(ThemePreference.light);
      final stateAtClose = cubit.stateValue;
      final appliedCountAtClose = bridge.appliedThemes.length;

      await cubit.close();
      expect(cubit.isClosed, isTrue);

      // Post-close mutations must not mutate state or apply DOM themes.
      expect(() => cubit.setPreference(ThemePreference.dark), returnsNormally);
      expect(cubit.cycleTheme, returnsNormally);
      bridge.simulateSystemThemeChange(prefersDark: true);
      expect(cubit.stateValue, equals(stateAtClose));
      expect(bridge.appliedThemes.length, equals(appliedCountAtClose));

      // Repeat close() completes safely.
      await expectLater(cubit.close(), completes);
      expect(cubit.isClosed, isTrue);
    });
  });

  group('(Issue #590) ThemeCubit Error Resilience', () {
    test('survives throwing storage and throwing DOM bridge and reports exceptions to onError', () async {
      final observer = _RecordingObserver();
      final previousObserver = BlocSignalObserver.observer;
      BlocSignalObserver.observer = observer;
      try {
        final bridge = _FakeThemeBrowserBridge(throwOnDom: true);
        final cubit = ThemeCubit.withDependencies(
          browser: bridge,
          storage: const _ThrowingHydratedStorage(),
        );
        addTearDown(cubit.close);

        expect(cubit.stateValue.preference, equals(ThemePreference.system));
        expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.dark));

        // Mutations still update in-memory state cleanly without throwing.
        cubit.setPreference(ThemePreference.light);
        expect(cubit.stateValue.preference, equals(ThemePreference.light));
        expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));

        await cubit.close();
        expect(cubit.isClosed, isTrue);
      } finally {
        BlocSignalObserver.observer = previousObserver;
      }

      expect(observer.errors, isNotEmpty);
    });
  });

  group('(Issue #590) WebLocalStorageHydratedStorage', () {
    test('reads, writes, deletes, and clears only prefixed keys', () {
      final bridge = _FakeThemeBrowserBridge()
        ..storage['unrelated_app_key'] = '"keep-me"';
      final storage = WebLocalStorageHydratedStorage(bridge);

      expect(storage.read('ThemeCubit'), isNull);

      storage.write('ThemeCubit', {'preference': 'light'});
      expect(
        bridge.storage['${kDefaultHydratedStoragePrefix}ThemeCubit'],
        equals('{"preference":"light"}'),
      );
      expect(storage.read('ThemeCubit'), equals({'preference': 'light'}));

      storage.delete('ThemeCubit');
      expect(storage.read('ThemeCubit'), isNull);
      expect(bridge.storage.containsKey('unrelated_app_key'), isTrue);

      storage
        ..write('ThemeCubit', {'preference': 'dark'})
        ..write('OtherCubit', {'count': 1})
        ..clear();
      expect(storage.read('ThemeCubit'), isNull);
      expect(storage.read('OtherCubit'), isNull);
      expect(bridge.storage['unrelated_app_key'], equals('"keep-me"'));
    });

    test('throws sanitized FormatException on corrupt JSON and propagates Dart Errors', () {
      final corruptBridge = _FakeThemeBrowserBridge()
        ..storage['${kDefaultHydratedStoragePrefix}ThemeCubit'] =
            '{not-json-secret';
      final corruptStorage = WebLocalStorageHydratedStorage(corruptBridge);
      expect(
        () => corruptStorage.read('ThemeCubit'),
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

      // ThemeCubit routes the sanitized FormatException via HydratedMixin
      // and degrades cleanly to initialState.
      final observer = _RecordingObserver();
      final previousObserver = BlocSignalObserver.observer;
      BlocSignalObserver.observer = observer;
      try {
        final cubit = ThemeCubit.withDependencies(
          browser: corruptBridge,
          storage: corruptStorage,
        );
        addTearDown(cubit.close);
        expect(cubit.stateValue.preference, equals(ThemePreference.system));
      } finally {
        BlocSignalObserver.observer = previousObserver;
      }
      expect(observer.errors, anyElement(isA<FormatException>()));

      // Non-JSON-encodable values propagate JsonUnsupportedObjectError.
      final validBridge = _FakeThemeBrowserBridge();
      final validStorage = WebLocalStorageHydratedStorage(validBridge);
      expect(
        () => validStorage.write('ThemeCubit', Object()),
        throwsA(isA<JsonUnsupportedObjectError>()),
      );

      // Bridge exceptions propagate from WebLocalStorageHydratedStorage
      // instead of being silently swallowed.
      final throwingBridge = _FakeThemeBrowserBridge(throwOnStorage: true);
      final throwingStorage = WebLocalStorageHydratedStorage(throwingBridge);
      expect(() => throwingStorage.read('ThemeCubit'), throwsException);
      expect(
        () => throwingStorage.write('ThemeCubit', {'preference': 'light'}),
        throwsException,
      );
      expect(() => throwingStorage.delete('ThemeCubit'), throwsException);
      expect(throwingStorage.clear, throwsException);
    });
  });

  registerPlatformThemeTests();
}
