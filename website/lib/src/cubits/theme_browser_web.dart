import 'dart:js_interop';

import 'package:blocsignal_website/src/cubits/web_storage_bridge_web.dart';
import 'package:web/web.dart' as web;

/// Platform browser bridge for `ThemeCubit` on `dart:js_interop` targets.
class ThemeBrowserBridge() implements WebStorageBridge {
  final WebStorageBridge _storage = WebStorageBridge();
  web.MediaQueryList? _mediaQuery;
  JSFunction? _mediaQueryListener;

  /// Reads a raw string value from `window.localStorage`.
  @override
  String? readStorage(String key) => _storage.readStorage(key);

  /// Writes a raw string value to `window.localStorage`.
  @override
  void writeStorage(String key, String value) =>
      _storage.writeStorage(key, value);

  /// Removes [key] from `window.localStorage`.
  @override
  void removeStorage(String key) => _storage.removeStorage(key);

  /// Lists all keys currently stored in `window.localStorage`.
  @override
  List<String> listStorageKeys() => _storage.listStorageKeys();

  /// Returns `true` when the OS prefers dark mode, defaulting to `true` on
  /// errors or unsupported environments.
  bool prefersDark() {
    // SCAR-ERR-02: Justified exception: window.matchMedia throws
    // UnsupportedError during SSR or in minimal headless contexts.
    try {
      return !web.window.matchMedia('(prefers-color-scheme: light)').matches;
    } on Object catch (_) {
      return true;
    }
  }

  /// Applies [resolvedTheme] (`'dark'` or `'light'`) to `document.documentElement`.
  void applyTheme(String resolvedTheme) {
    // SCAR-ERR-02: Justified exception: document access throws
    // UnsupportedError during SSR pre-rendering.
    try {
      final root = web.document.documentElement;
      if (root == null) return;
      root.setAttribute('data-theme', resolvedTheme);
      if (root.isA<web.HTMLElement>()) {
        (root as web.HTMLElement).style.setProperty(
          'color-scheme',
          resolvedTheme,
        );
      }
    } on Object catch (_) {}
  }

  /// Registers a `change` listener on `window.matchMedia('(prefers-color-scheme: light)')`.
  void registerSystemThemeListener(void Function(bool prefersDark) onChanged) {
    unregisterSystemThemeListener();
    // SCAR-ERR-02: Justified exception: window.matchMedia and Function.toJS
    // throw UnsupportedError during SSR pre-rendering.
    try {
      final mediaQuery = web.window.matchMedia('(prefers-color-scheme: light)');
      final listener = ((web.MediaQueryListEvent event) {
        onChanged(!event.matches);
      }).toJS;
      mediaQuery.addEventListener('change', listener);
      _mediaQuery = mediaQuery;
      _mediaQueryListener = listener;
    } on Object catch (_) {}
  }

  /// Detaches the registered OS color-scheme listener, if any.
  void unregisterSystemThemeListener() {
    // SCAR-ERR-02: Justified exception: removeEventListener may throw
    // UnsupportedError during SSR pre-rendering.
    try {
      final mediaQuery = _mediaQuery;
      final listener = _mediaQueryListener;
      if (mediaQuery != null && listener != null) {
        mediaQuery.removeEventListener('change', listener);
      }
    } on Object catch (_) {}
    _mediaQuery = null;
    _mediaQueryListener = null;
  }
}
