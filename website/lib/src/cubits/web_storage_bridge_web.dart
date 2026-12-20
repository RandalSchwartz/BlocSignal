import 'package:web/web.dart' as web;

/// Platform browser storage bridge backed by `window.localStorage` on
/// `dart:js_interop` targets.
class WebStorageBridge() {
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
}
