@TestOn('browser')
library;

import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:blocsignal_website/src/components/navbar.dart';
import 'package:blocsignal_website/src/cubits/theme_browser_stub.dart'
    if (dart.library.js_interop) 'package:blocsignal_website/src/cubits/theme_browser_web.dart';
import 'package:blocsignal_website/src/cubits/theme_cubit.dart';
import 'package:jaspr/client.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

class _FakeNavbarThemeBridge() implements ThemeBrowserBridge {
  final List<String> appliedThemes = <String>[];

  @override
  String? readStorage(String key) => null;

  @override
  void writeStorage(String key, String value) {}

  @override
  void removeStorage(String key) {}

  @override
  List<String> listStorageKeys() => const [];

  @override
  bool prefersDark() => true;

  @override
  void applyTheme(String resolvedTheme) {
    appliedThemes.add(resolvedTheme);
  }

  @override
  void registerSystemThemeListener(void Function(bool prefersDark) onChanged) {}

  @override
  void unregisterSystemThemeListener() {}
}

Future<void> _pumpFrame() async {
  await Future<void>.microtask(() {});
  await Future<void>.delayed(Duration.zero);
}

void main() {
  group('(Issue #590) Navbar Theme Toggle Component', () {
    late web.HTMLDivElement mountHost;
    var mountIndex = 0;

    setUp(() {
      mountIndex++;
      mountHost = web.HTMLDivElement()..id = 'navbar-theme-test-$mountIndex';
      web.document.body!.appendChild(mountHost);
    });

    tearDown(() {
      mountHost.remove();
    });

    test('renders desktop toggle with accessible aria-label/title and cycles ThemeCubit on click', () async {
      final bridge = _FakeNavbarThemeBridge();
      final cubit = ThemeCubit.withDependencies(
        browser: bridge,
        storage: MemoryHydratedStorage(),
      );
      addTearDown(cubit.close);

      runApp(
        BlocSignalProvider<ThemeCubit>.value(
          value: cubit,
          child: const Navbar(),
        ),
        attachTo: '#${mountHost.id}',
      );
      await _pumpFrame();

      final desktopBtn = mountHost.querySelector(
        '.theme-toggle-btn',
      ) as web.HTMLButtonElement?;
      expect(desktopBtn, isNotNull);
      expect(desktopBtn!.type, equals('button'));
      expect(desktopBtn.getAttribute('aria-label'), contains('System'));
      expect(desktopBtn.getAttribute('aria-label'), contains('Light'));
      expect(desktopBtn.getAttribute('title'), isNotEmpty);
      expect(
        desktopBtn
            .querySelector('.theme-toggle-icon')
            ?.getAttribute('aria-hidden'),
        equals('true'),
      );

      // Click 1: system(dark) -> light
      desktopBtn.click();
      await _pumpFrame();
      expect(cubit.stateValue.preference, equals(ThemePreference.light));
      expect(cubit.stateValue.resolvedTheme, equals(ResolvedTheme.light));
      expect(desktopBtn.getAttribute('aria-label'), contains('Light'));
      expect(desktopBtn.getAttribute('aria-label'), contains('Dark'));

      // Click 2: light -> dark
      desktopBtn.click();
      await _pumpFrame();
      expect(cubit.stateValue.preference, equals(ThemePreference.dark));
      expect(desktopBtn.getAttribute('aria-label'), contains('Dark'));
      expect(desktopBtn.getAttribute('aria-label'), contains('System'));

      // Click 3: dark -> system
      desktopBtn.click();
      await _pumpFrame();
      expect(cubit.stateValue.preference, equals(ThemePreference.system));
    });

    test(
      'renders mobile drawer theme toggle and cycles ThemeCubit on click',
      () async {
        final bridge = _FakeNavbarThemeBridge();
        final cubit = ThemeCubit.withDependencies(
          browser: bridge,
          storage: MemoryHydratedStorage(),
        );
        addTearDown(cubit.close);

        runApp(
          BlocSignalProvider<ThemeCubit>.value(
            value: cubit,
            child: const Navbar(),
          ),
          attachTo: '#${mountHost.id}',
        );
        await _pumpFrame();

        // Open mobile drawer.
        final hamburger =
            mountHost.querySelector('.nav-toggle') as web.HTMLButtonElement?;
        expect(hamburger, isNotNull);
        hamburger!.click();
        await _pumpFrame();

        final drawerBtn = mountHost.querySelector(
          '.drawer-theme-btn',
        ) as web.HTMLButtonElement?;
        expect(drawerBtn, isNotNull);
        expect(drawerBtn!.type, equals('button'));
        expect(drawerBtn.getAttribute('aria-label'), contains('System'));
        expect(drawerBtn.getAttribute('title'), isNotEmpty);

        drawerBtn.click();
        await _pumpFrame();
        expect(cubit.stateValue.preference, equals(ThemePreference.light));
        expect(drawerBtn.getAttribute('aria-label'), contains('Light'));
      },
    );

    test(
      'safely renders without crashing when ThemeCubit is not provided',
      () async {
        runApp(const Navbar(), attachTo: '#${mountHost.id}');
        await _pumpFrame();

        final desktopBtn = mountHost.querySelector(
          '.theme-toggle-btn',
        ) as web.HTMLButtonElement?;
        expect(desktopBtn, isNotNull);
        expect(() => desktopBtn!.click(), returnsNormally);
      },
    );
  });
}
