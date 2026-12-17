import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Platform browser bridge for `ThemeCubit` on `dart:js_interop` targets.
class ThemeBrowserBridge() {
  web.MediaQueryList? _mediaQuery;
  JSFunction? _mediaQueryListener;

  /// Reads a raw string value from `window.localStorage`.
  String? readStorage(String key) {
    // SCAR-ERR-02: Justified exception: browser storage access may throw
    // SecurityError/DOMException or UnsupportedError in SSR/private contexts.
    try {
      return web.window.localStorage.getItem(key);
    } on Object catch (_) {
      return null;
    }
  }

  /// Writes a raw string value to `window.localStorage`.
  void writeStorage(String key, String value) {
    // SCAR-ERR-02: Justified exception: browser storage access may throw
    // QuotaExceededError/SecurityError or UnsupportedError in SSR contexts.
    try {
      web.window.localStorage.setItem(key, value);
    } on Object catch (_) {}
  }

  /// Removes [key] from `window.localStorage`.
  void removeStorage(String key) {
    // SCAR-ERR-02: Justified exception: browser storage access may throw
    // SecurityError or UnsupportedError in SSR contexts.
    try {
      web.window.localStorage.removeItem(key);
    } on Object catch (_) {}
  }

  /// Lists all keys currently stored in `window.localStorage`.
  List<String> listStorageKeys() {
    // SCAR-ERR-02: Justified exception: browser storage access may throw
    // SecurityError or UnsupportedError in SSR contexts.
    try {
      final storage = web.window.localStorage;
      final keys = <String>[];
      final length = storage.length;
      for (var i = 0; i < length; i++) {
        final key = storage.key(i);
        if (key != null) {
          keys.add(key);
        }
      }
      return List<String>.unmodifiable(keys);
    } on Object catch (_) {
      return const [];
    }
  }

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
