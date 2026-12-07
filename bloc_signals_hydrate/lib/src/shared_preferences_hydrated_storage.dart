import 'dart:async';
import 'dart:convert';

import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_hydrate/src/hydrated_storage.dart';

/// A [HydratedStorage] backend implementation that persists state using
/// `SharedPreferences` (from `package:shared_preferences`).
///
/// Asynchronous [write], [delete], and [clear] operations are serialized per
/// underlying `SharedPreferences` client via an internal [Mutex] (with
/// per-instance fallback for non-`Expando`-eligible values) while preserving
/// the `const` constructor. Both synchronous `SharedPreferences` and
/// `SharedPreferencesWithCache` clients are supported; `SharedPreferencesAsync`
/// clients are rejected with [UnsupportedError] because [HydratedStorage.read]
/// must be synchronous.
///
/// **Security Warning**: `SharedPreferences` stores data in plaintext
/// (unencrypted XML/plist on mobile and `localStorage` on web). Do not use
/// [SharedPreferencesHydratedStorage] for sensitive state such as auth tokens,
/// credentials, or personally identifiable information; use
/// `SecureHydratedStorage` instead.
///
/// Example:
/// ```dart
/// import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
/// import 'package:bloc_signals_hydrate/shared_preferences.dart';
/// import 'package:shared_preferences/shared_preferences.dart';
///
/// void main() async {
///   WidgetsFlutterBinding.ensureInitialized();
///   final prefs = await SharedPreferences.getInstance();
///   HydratedStorage.storage = SharedPreferencesHydratedStorage(prefs);
///
///   runApp(const MyApp());
/// }
/// ```
class SharedPreferencesHydratedStorage implements HydratedStorage {
  /// Creates a [SharedPreferencesHydratedStorage] adapter wrapping `prefs`.
  ///
  /// Defaults [prefix] to [kDefaultHydratedStoragePrefix]
  /// (`'bloc_signals_hydrate_'`) so [read], [write], [delete], and [clear]
  /// only touch keys managed by `bloc_signals_hydrate`. Pass `prefix: ''`
  /// explicitly to read and write legacy unprefixed keys directly.
  const SharedPreferencesHydratedStorage(
    this._prefs, {
    this.prefix = kDefaultHydratedStoragePrefix,
  });

  static final Expando<Mutex> _mutexes =
      Expando<Mutex>('SharedPreferencesHydratedStorage.mutex');
  static final Expando<bool> _asyncClients =
      Expando<bool>('SharedPreferencesHydratedStorage.asyncClient');

  static bool _isExpandoEligible(Object? target) =>
      target != null &&
      target is! bool &&
      target is! num &&
      target is! String &&
      target is! Record;

  Mutex get _mutex {
    final Object? target = _prefs;
    if (_isExpandoEligible(target)) {
      return _mutexes[target!] ??= Mutex();
    }
    return _mutexes[this] ??= Mutex();
  }

  final dynamic _prefs;

  /// The prefix applied to all keys stored in SharedPreferences.
  final String prefix;

  String _prefixedKey(String key) => '$prefix$key';

  static const String _asyncClientErrorMessage =
      'SharedPreferencesAsync is not supported by '
      'SharedPreferencesHydratedStorage because HydratedStorage.read() '
      'must be synchronous. Use SharedPreferencesWithCache or legacy '
      'SharedPreferences instead.';

  void _throwIfKnownAsyncClient() {
    final Object? target = _prefs;
    if (_isExpandoEligible(target) && _asyncClients[target!] == true) {
      throw UnsupportedError(_asyncClientErrorMessage);
    }
  }

  Never _rejectAsyncClient(Future<dynamic> discarded) {
    final Object? target = _prefs;
    if (_isExpandoEligible(target)) {
      _asyncClients[target!] = true;
    }
    discarded.ignore();
    throw UnsupportedError(_asyncClientErrorMessage);
  }

  Iterable<dynamic> _readSyncKeys() {
    _throwIfKnownAsyncClient();
    dynamic rawKeys;
    try {
      // SharedPreferencesWithCache exposes synchronous `keys`.
      // ignore: avoid_dynamic_calls
      rawKeys = _prefs.keys;
      // Duck-typing fallback to legacy SharedPreferences.getKeys().
      // ignore: avoid_catching_errors
    } on NoSuchMethodError {
      // Legacy SharedPreferences exposes synchronous `getKeys()`.
      // ignore: avoid_dynamic_calls
      rawKeys = _prefs.getKeys();
    }
    if (rawKeys is Future<dynamic>) {
      _rejectAsyncClient(rawKeys);
    }
    return rawKeys is Iterable ? rawKeys : const <dynamic>[];
  }

  /// Reads and JSON-decodes the stored value for [key].
  ///
  /// Throws a [FormatException] if the stored string is not valid JSON so
  /// `HydratedMixin.initHydratedState` can route the error to `onError` and
  /// fall back to `initialState`.
  @override
  dynamic read(String key) {
    _throwIfKnownAsyncClient();
    // Duck-typing support for shared_preferences getString.
    // ignore: avoid_dynamic_calls
    final dynamic value = _prefs.getString(_prefixedKey(key));
    if (value is Future<dynamic>) {
      _rejectAsyncClient(value);
    }
    if (value == null || value is! String) return null;
    try {
      return jsonDecode(value);
    } on FormatException catch (error) {
      // Strip raw `source` and parser `message` so persisted secrets/PII never
      // leak into logs (for example via Web JSON.parse SyntaxError.message).
      throw FormatException(
        'Invalid JSON in hydrated storage',
        null,
        error.offset,
      );
    }
  }

  @override
  FutureOr<void> write(String key, dynamic value) => _mutex.protect(() async {
        _throwIfKnownAsyncClient();
        final encoded = jsonEncode(value);
        // Duck-typing support for shared_preferences setString.
        // ignore: avoid_dynamic_calls
        await _prefs.setString(_prefixedKey(key), encoded);
      });

  @override
  FutureOr<void> delete(String key) => _mutex.protect(() async {
        _throwIfKnownAsyncClient();
        // Duck-typing support for shared_preferences remove.
        // ignore: avoid_dynamic_calls
        await _prefs.remove(_prefixedKey(key));
      });

  @override
  FutureOr<void> clear() => _mutex.protect(() async {
        final rawKeys = _readSyncKeys();
        final keys = rawKeys.map((dynamic e) => e.toString()).toList();
        for (final key in keys) {
          if (prefix.isEmpty || key.startsWith(prefix)) {
            // Duck-typing support for shared_preferences remove.
            // ignore: avoid_dynamic_calls
            await _prefs.remove(key);
          }
        }
      });
}
