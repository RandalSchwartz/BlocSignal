## 1.2.2

- **Refactor (hydrate)**: Prefer `ResettableContainer` for `onReset()` and `HistorySuppressionHost` for `runWithoutHistory()` inside `HydratedMixin`, retaining `1.x` fallback branches for bare `BlocSignalBase` subclasses (#634).
- **Dependencies**: Bump `bloc_signals` to `^1.12.0`.

## 1.2.1

- **Dependencies**: Align intra-workspace `bloc_signals*` dependency constraints to current workspace floors (#561).
- **Fix (hydrate)**: Serialize fast-path `persist()` writes and `clear()` through a unified `_SyncFastPathMutex` and handle non-`void` `Future<T>` rejections via `.then<void>` without `ArgumentError`, reject `SharedPreferencesAsync` `Future` returns on `read()` and `clear()` with `UnsupportedError` (memoizing rejected clients via `Expando<bool>` so subsequent `write()`/`delete()` fail fast without touching `keys`/`getKeys()` on minimal clients) while supporting `SharedPreferencesWithCache.keys` and shared-client `Expando<Mutex>` keying, enforce strict 64-bit integer coercion (`_strictToInt`) with nullable-first (`T?` before `T`) collection probing including `List<bool>` / `Map<String, bool>` / `Map<String, String?>` / `List<num>` / `Map<String, num>` in `fromJson`, and percent-encode `storagePrefix` in `storageToken` even when `id == null` (note: changes persisted keys for containers whose custom `storagePrefix` contains non-unreserved characters such as `:`, `/`, `@`, or whitespace when `id == null`) (#558).

## 1.2.0

- **Feat (hydrate)**: Add synchronous `HydratedCipher` encryption/integrity verification hook (`cipher`), UTF-8 `maxPayloadBytes` write cap enforcement, and `storageVersion` + `migrate(json, fromVersion)` schema evolution support on `HydratedMixin` (#479).

## 1.1.3

- **Fix (hydrate)**: Suppress history recording during `HydratedMixin.hydrate()` and `HydratedMixin.clear()` via `runWithoutHistory()`, and invoke `onReset()` inside `batch()` on `clear()` so composed `ReplayMixin` stacks do not pollute undo history on cold boot or resurrect wiped state after logout (#471).
- **Fix (hydrate)**: Isolate recoverable deserialization `Error` subtypes (`TypeError`, `ArgumentError`, `RangeError`, `StateError`, `UnsupportedError`) and non-`Error` platform objects (such as Web `DOMException` / `QuotaExceededError`) via `onError`, strip `source` from `FormatException` in `SharedPreferencesHydratedStorage.read`, and reject corrupt non-JSON entries in `SecureHydratedStorage` with sanitized `FormatException` instead of caching raw strings (#469).
- **Dependencies**: Bump `bloc_signals` to `^1.8.0`.

## 1.1.2

- **Fix (hydrate)**: Isolate cached `Map` and `List` collections in `MemoryHydratedStorage` and `SecureHydratedStorage`, harden `HydratedMixin.storageToken` with `Uri.encodeComponent` framing, and document `storagePrefix` minification and `SharedPreferencesHydratedStorage` plaintext storage warnings (#427).
- **Fix (hydrate)**: Omit raw stored JSON payload from `FormatException` error messages in `initHydratedState` (#421).

## 1.1.1

- **Fix (hydrate)**: Serialize async storage `write`, `delete`, and `clear` operations in `HydratedMixin`, `SecureHydratedStorage`, and `SharedPreferencesHydratedStorage` with generation tombstones to prevent post-logout state resurrection (#416).
- **Fix (hydrate)**: Namespace default `prefix` to `bloc_signals_hydrate_` on `SecureHydratedStorage` and `SharedPreferencesHydratedStorage` to prevent full-app keychain preload and `clear()` wipe (#417).

## 1.1.0

- **Dependencies**: Align intra-workspace `bloc_signals` dependency constraint to `^1.5.0` (#334).
- **Feat (hydrate)**: Move `hydrate()` (with idempotency and `isHydrated` getter) and `emit()` persistence logic into `HydratedMixin` so custom containers mixing `CubitSignalMixin` and `HydratedMixin` automatically persist state emissions without duplicating logic across `HydratedCubitSignal` and `HydratedBlocSignal` (#333).
- **Fix (hydrate)**: Narrow `initHydratedState`, `persist`, and `clear` error handling from `on Object catch` and unfiltered `.catchError` to `on Exception catch` and `test: (e) => e is Exception` so programming defects (`Error` subtypes) surface immediately while runtime storage and serialization exceptions continue routing to `onError` (#340).

## 1.0.4

- **Fix (hydrate)**: Replace silent `e?.toString()` list element coercion with strict `e as String?` casting in `HydratedMixin.fromJson`, preventing non-string JSON list elements (`[1, 2, 3]`, `[{'a': 1}]`) from being corrupted into strings when `StateType` is assignable from `List<String?>` (#318).

## 1.0.3

- **Fix (hydrate)**: Guard `clear()` with `if (isClosed) return;` before resetting state to `initialState`, allowing storage deletion without triggering post-close emit assertions (#297).

## 1.0.2

- Fix async persistence errors escaping `onError`: Attach unhandled future error handlers on `storage.write` and `storage.delete` to route disk and serialization failures to `onError` and `BlocSignalObserver`.
- Fix memory and disk cache divergence in `SecureHydratedStorage`: Update in-memory cache only after successful serialization and storage writes.
- Gate rejected and duplicate state emissions: Ensure persistence only writes when container is active and state actually changed; preserve monotonic state order under nested emits.
- Constructor hydration write-back prevention: Avoid redundant storage rewrites when adopting restored state during constructor execution.
- Add explicit uninitialized storage diagnostics: Eliminate silent production data loss when `HydratedStorage.storage` is not initialized by routing `StateError` to `onError`.
- Surface decode and corrupt payload errors: Route `FormatException` to `onError` when stored JSON cannot be deserialized into `StateType`.
- Namespaced storage & non-destructive `clear()`: Add optional `prefix:` parameter to `SharedPreferencesHydratedStorage` and `SecureHydratedStorage`, ensuring `clear()` removes only scoped keys rather than purging unrelated application data, with 100% backward compatibility (`prefix: ''` by default).

## 1.0.1

- Clarify in documentation and README that primitive and collection state containers (`int`, `double`, `String`, `bool`, `Map`, `List`) require zero method overrides for `fromJson` or `toJson`.
- Emphasize built-in `SharedPreferences` and `SecureStorage` sub-library adapters.

## 1.0.0

- Official 1.0.0 production release.
- Update `bloc_signals` dependency constraint to `^1.0.0`.

## 0.9.0

- Staging release candidate for the 1.0.0 production milestone.
- Add storage exception recovery test suite for corrupted payload recovery in `HydratedCubitSignal`.
- Update `bloc_signals` dependency constraint to `^0.9.0`.

## 0.2.1

- Add assertion-backed `MemoryHydratedStorage` fallback to `HydratedStorage.storage` in testing and debug mode, printing a clear diagnostic warning when accessed prior to explicit initialization.
- Add `HydratedStorage.isInitialized` getter and `HydratedStorage.reset()` helper.
- Preserve 100% production tree-shaking for release builds by enclosing fallback inside an assertion block.

## 0.1.7


- Add assertion-backed `MemoryHydratedStorage` fallback to `HydratedStorage.storage` in testing and debug mode, printing a clear diagnostic warning when accessed prior to explicit initialization.
- Add `HydratedStorage.isInitialized` getter and `HydratedStorage.reset()` helper.
- Preserve 100% production tree-shaking for release builds by enclosing fallback inside an assertion block.

## 0.1.6


- Add built-in `SharedPreferencesHydratedStorage` adapter available via `import 'package:bloc_signals_hydrate/shared_preferences.dart';`.
- Add built-in `SecureHydratedStorage` adapter (`FlutterSecureStorage` / Keychain / KeyStore / Web Crypto) with async pre-loading (`SecureHydratedStorage.build`) for zero-flicker synchronous frame 1 state hydration available via `import 'package:bloc_signals_hydrate/secure_storage.dart';`.
- Maintain 100% pure Dart package compatibility with zero Flutter SDK dependencies in core `pubspec.yaml`.

## 0.2.0


- Add built-in `SharedPreferencesHydratedStorage` adapter available via `import 'package:bloc_signals_hydrate/shared_preferences.dart';`.
- Add built-in `SecureHydratedStorage` adapter (`FlutterSecureStorage` / Keychain / KeyStore / Web Crypto) with async pre-loading (`SecureHydratedStorage.build`) for zero-flicker synchronous frame 1 state hydration available via `import 'package:bloc_signals_hydrate/secure_storage.dart';`.
- Maintain 100% pure Dart package compatibility with zero Flutter SDK dependencies in core `pubspec.yaml`.

## 0.1.5


- Provide default `fromJson` and `toJson` implementations in `HydratedMixin` so primitive state containers (`int`, `double`, `String`, `bool`, `Map`) require zero method overrides.
- Add smart collection type-casting to `HydratedMixin.fromJson` to automatically cast raw `jsonDecode` outputs (`List<dynamic>`, `Map<dynamic, dynamic>`) to typed collections (`List<T>`, `Map<K, V>`) without requiring manual `fromJson` overrides.
- Add runnable `@example` code blocks across `HydratedStorage`, `MemoryHydratedStorage`, `HydratedMixin`, `HydratedCubitSignal`, and `HydratedBlocSignal`.
- Update `bloc_signals` dependency to `^0.2.8`.

## 0.1.3

- Add `HydratedCubitSignal` vs `PersistentSignal` (`signals.dart`) architectural comparison guide and interop documentation to README.

## 0.1.2

- Add comprehensive ecosystem package cross-linking table and motto to README.
- Add quick inlined hydration code examples.
- Update `bloc_signals` dependency to `^0.2.6`.

## 0.1.1

- Added explicit constructor documentation comments for `HydratedStorage` and `MemoryHydratedStorage`.
- Added standalone executable `example/example.dart` demonstrating persistence workflows.
- Achieved 160/160 pub points on pub.dev.

## 0.1.0

- Initial release of `bloc_signals_hydrate`.
- Added `HydratedStorage` interface and zero-dependency `MemoryHydratedStorage`.
- Added `HydratedMixin`, `HydratedCubitSignal`, and `HydratedBlocSignal`.
- Supported `dynamic` / `Object?` JSON serialization (`int`, `String`, `List`, `Map`, `bool`) without map wrapping.
- Supported synchronous initial constructor hydration.
- Added `clear()` method for key deletion and state resets.
