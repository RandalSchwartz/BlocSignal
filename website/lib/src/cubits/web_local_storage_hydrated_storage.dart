import 'dart:convert';

import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:blocsignal_website/src/cubits/web_storage_bridge_stub.dart'
    if (dart.library.js_interop) 'web_storage_bridge_web.dart';

/// [HydratedStorage] adapter backed by browser `localStorage` via
/// [WebStorageBridge].
///
/// Keys are namespaced with [prefix] (defaulting to
/// [kDefaultHydratedStoragePrefix]) so [clear] never touches unrelated
/// application keys.
class WebLocalStorageHydratedStorage(
  final WebStorageBridge _browser, {
  final String prefix = kDefaultHydratedStoragePrefix,
}) extends HydratedStorage {
  String _scopedKey(String key) => '$prefix$key';

  @override
  dynamic read(String key) {
    final raw = _browser.readStorage(_scopedKey(key));
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } on FormatException catch (error) {
      // Strip raw `source` and parser `message` so persisted data never leaks
      // into logs.
      throw FormatException(
        'Invalid JSON in hydrated storage',
        null,
        error.offset,
      );
    }
  }

  @override
  void write(String key, dynamic value) {
    _browser.writeStorage(_scopedKey(key), jsonEncode(value));
  }

  @override
  void delete(String key) {
    _browser.removeStorage(_scopedKey(key));
  }

  @override
  void clear() {
    _browser
        .listStorageKeys()
        .where((k) => k.startsWith(prefix))
        .toList()
        .forEach(_browser.removeStorage);
  }
}
