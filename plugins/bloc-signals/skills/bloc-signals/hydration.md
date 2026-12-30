# State Persistence & Hydration Guide (`package:bloc_signals_hydrate`)

This guide details state persistence and hydration in `BlocSignal` using `package:bloc_signals_hydrate`.

`HydratedCubitSignal` and `HydratedBlocSignal` automatically persist state changes to disk/storage and restore state synchronously during container instantiation across app restarts.

---

## 🚀 Key Features & Built-In Conveniences

- **Zero Overrides for Core & Primitive Types**:
  `HydratedMixin` provides default `fromJson` and `toJson` implementations that handle core primitives (`int`, `double`, `String`, `bool`, `Map`, `List`) with automatic type casting. Primitive state containers require **zero method overrides**!
- **Built-In Storage Adapters**:
  No need to manually write storage adapters! `package:bloc_signals_hydrate` provides tree-shakable adapters for `SharedPreferences` and `FlutterSecureStorage` via sub-library entrypoints:
  - `import 'package:bloc_signals_hydrate/shared_preferences.dart';`
  - `import 'package:bloc_signals_hydrate/secure_storage.dart';`
- **Synchronous Initial Hydration**:
  State is restored synchronously during constructor execution—meaning initial widget builds render hydrated data immediately with **zero frame flicker**.

---

## 1. Primitive State Hydration (such as `int`, `String`, `bool`)

Primitive and collection state containers require **zero method overrides** for `fromJson` or `toJson`. `HydratedMixin` handles serialization and deserialization out-of-the-box!

```dart
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';

// Primitive cubits require ZERO fromJson/toJson overrides!
class CounterCubit extends HydratedCubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}
```

---

## 2. Complex Object Hydration (`UserModel`, `CustomState`)

For custom class states or complex domain models, override `fromJson` and `toJson` on your `HydratedCubitSignal` or `HydratedBlocSignal`:

```dart
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';

class UserCubit extends HydratedCubitSignal<UserModel> {
  UserCubit() : super(initialState: UserModel.anonymous);

  @override
  UserModel? fromJson(dynamic json) {
    if (json is Map<String, dynamic>) {
      return UserModel.fromJson(json);
    }
    return null;
  }

  @override
  dynamic toJson(UserModel state) => state.toJson();
}
```

---

## 3. Storage Keys (`storageToken`) & Instance Scoping

Persistent keys in storage are determined by the `storageToken` getter on `HydratedMixin`:

```dart
String get storageToken => id != null
    ? '${Uri.encodeComponent(storagePrefix)}:${Uri.encodeComponent(id!)}'
    : Uri.encodeComponent(storagePrefix);
```

- **`storagePrefix`**: Defaults to `runtimeType.toString()` (for example `'CounterCubit'`). Always percent-encoded with `Uri.encodeComponent` (even when `id == null`) so custom prefixes with non-unreserved characters cannot collide with `prefix:id` tokens.
  > **Production Minification Warning**: In release Flutter Web (`dart2js` / `dart2wasm`) or obfuscated mobile/desktop builds, `runtimeType.toString()` is minified and can change between releases, orphaning persisted state or causing collisions. Always override `storagePrefix` with a stable string literal in production containers (for example `@override String get storagePrefix => 'counter_cubit';`).
- **`id`**: An optional instance identifier (defaults to `null`). When `id` is non-null, both `storagePrefix` and `id` are percent-encoded with `Uri.encodeComponent` and joined with `:` to guarantee collision-free keys (`#427`).

### Singletons vs Multi-Instance Cubits
- **Global / Singleton Cubits**: Leave `id` as `null` (default). Storage key is `Uri.encodeComponent(storagePrefix)` (for example `'CounterCubit'`).
- **Multi-Instance / Scoped Cubits**: Pass `id: 'user_123'` or `id: 'tab_home'`. The storage keys will be `'CounterCubit:user_123'` and `'CounterCubit:tab_home'` without separator collisions.

---

## 4. Troubleshooting & Best Practices

- **Frame 1 Synchronous Hydration**: Because hydration happens during class constructor execution (`hydrate()` / `initHydratedState`), your initial UI frame always displays restored state directly—no loading spinner or initial state flicker.
- **Direct Mixin Composition (`CubitSignalMixin` + `HydratedMixin`)**: `HydratedMixin` includes `hydrate()`, `isHydrated`, and `@override void emit(StateType newState)` persistence logic directly. When mixing `HydratedMixin` into a custom class with `CubitSignalMixin` or `BlocSignalMixin` (without extending `HydratedCubitSignal` or `HydratedBlocSignal`), call `hydrate()` in the constructor immediately after `initCubitSignal(initialState: initialState)`. `hydrate()` is idempotent—subsequent invocations after `isHydrated == true` are safe no-ops.
- **Combining `HydratedMixin` with `ReplayMixin` (`bloc_signals_replay`)**: `HydratedMixin` and `ReplayMixin` (or `ReplayCubitMixin` / `ReplayBlocMixin`) can be composed in either order (`extends HydratedCubitSignal<S> with ReplayMixin<S>` or `extends CubitSignal<S> with ReplayMixin<S>, HydratedMixin<S>`). `HydratedMixin.hydrate()` wraps `super.emit(restored)` via `HistorySuppressionHost.runWithoutHistory()` (with a `1.x` fallback on bare `BlocSignalBase` subclasses) so cold-boot restoration never pollutes undo history, and `HydratedMixin.clear()` executes `batch(() { onReset(); runWithoutHistory(() => super.emit(initialState)); })` through `ResettableContainer` and `HistorySuppressionHost` after `storage.delete()` so `ReplayMixin.onReset()` wipes retained history/redo stacks and resets to `initialState` atomically without re-persisting or allowing post-logout state resurrection. Restoring states via `undo()` and `redo()` invokes the full `this.emit` chain while `_isReplaying` is active, automatically persisting the restored state to `HydratedStorage` without duplicating replay history entries.
- **Listing Stored Keys**: The `HydratedStorage` interface (`read`, `write`, `delete`, `clear`) does not include a `listKeys()` method to keep storage contracts backend-agnostic. Query the underlying storage engine directly (for example `prefs.keys` on `SharedPreferencesWithCache` or `prefs.getKeys()` on legacy `SharedPreferences`).
- **Test Tear-Down**: Always invoke `HydratedStorage.reset()` inside `tearDown(() => ...)` in tests to prevent cross-test storage leakage.
- **Serialized Async Persistence & Logout Safety**: `HydratedMixin` serializes asynchronous `persist()` and `clear()` calls through an internal `Mutex` paired with a monotonic `_storageGeneration` tombstone, while `SecureHydratedStorage` and `SharedPreferencesHydratedStorage` serialize backend `write`, `delete`, and `clear` operations. A slow in-flight write can never complete after `clear()` to resurrect logged-out state, and superseded queued writes are skipped before touching disk.
- **Cached Collection Isolation (`#427`)**: `MemoryHydratedStorage` and `SecureHydratedStorage` deep-clone cached `Map` and `List` structures on `read()` via `cloneHydratedJsonValue` and store an isolated JSON snapshot on `write()` (`jsonDecode(jsonEncode(value))`) so in-place caller mutations can never corrupt cached storage.
- **Redacted Deserialization Errors & Corrupt Entry Rejection (`#421`, `#469`)**: `initHydratedState` omits raw decrypted/stored JSON payloads from `FormatException` messages when reporting corrupt records to `onError`. `SharedPreferencesHydratedStorage.read` and `SecureHydratedStorage.build`/`read` strip `source` (`source == null`) and use a static sanitized message (`'Invalid JSON in hydrated storage'`) on `FormatException`—and `SecureHydratedStorage` rejects corrupt non-JSON entries rather than caching raw strings—preventing sensitive persisted fields from leaking into logs or telemetry.
- **Encryption, Payload Caps & Schema Versioning (`#479`)**: Override `cipher` (`HydratedCipher`) for synchronous payload encryption/integrity verification (tamper exceptions fall back to `initialState` and route to `onError`), `maxPayloadBytes` to abort oversized writes with a `FormatException` before touching storage, and `storageVersion` + `migrate(json, fromVersion)` to evolve persisted schemas (including legacy unversioned payloads passed with `fromVersion == 0`). Returning `null` from `toJson` deletes the key directly without wrapping or encrypting `null`.

---

## 5. Wiring Storage Adapters (`SharedPreferences` & `FlutterSecureStorage`)

Use the built-in storage adapters exported directly from sub-libraries in `package:bloc_signals_hydrate`:

### `SharedPreferences`

> **Supported Clients & Plaintext Security Warning (`#427`, `#558`)**: `SharedPreferencesHydratedStorage` supports synchronous `SharedPreferences` and `SharedPreferencesWithCache` (using its synchronous `keys` getter), and rejects `SharedPreferencesAsync` with `UnsupportedError` because `HydratedStorage.read()` must be synchronous. `SharedPreferences` persists values in unencrypted plaintext (XML/plist files on mobile and `localStorage` on web). Do not store auth tokens, credentials, or sensitive personal data in `SharedPreferencesHydratedStorage`; use `SecureHydratedStorage` instead.
```dart
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:bloc_signals_hydrate/shared_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  
  // Use the built-in SharedPreferencesHydratedStorage adapter directly!
  HydratedStorage.storage = SharedPreferencesHydratedStorage(prefs);

  runApp(const MyApp());
}
```

### `FlutterSecureStorage` (Keychain / KeyStore / Web Crypto)
```dart
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:bloc_signals_hydrate/secure_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Pre-load secure storage map for zero-flicker synchronous frame 1 hydration
  final secureStorage = const FlutterSecureStorage();
  HydratedStorage.storage = await SecureHydratedStorage.build(secureStorage);

  runApp(const MyApp());
}
```

Both `SharedPreferencesHydratedStorage` and `SecureHydratedStorage` default `prefix` to `kDefaultHydratedStoragePrefix` (`'bloc_signals_hydrate_'`) so `SecureHydratedStorage.build()`, `read()`, `delete()`, and `clear()` only touch keys managed by `bloc_signals_hydrate`. Pass `prefix: ''` explicitly if you need to read or write legacy unprefixed keys directly (for example `SecureHydratedStorage.build(secureStorage, prefix: '')`).

---

## 6. Complete Flutter Hydrated Counter App

```dart
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:bloc_signals_hydrate/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 1. Primitive Cubit requires ZERO fromJson/toJson overrides!
class CounterCubit extends HydratedCubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}

// 2. Entrypoint
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  
  // 3. Use built-in SharedPreferencesHydratedStorage adapter
  HydratedStorage.storage = SharedPreferencesHydratedStorage(prefs);

  runApp(
    MaterialApp(
      home: BlocSignalProvider<CounterCubit>(
        create: (context) => CounterCubit(),
        child: const CounterScreen(),
      ),
    ),
  );
}

class CounterScreen extends StatelessWidget {
  const CounterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final counterCubit = context.read<CounterCubit>();

    return Scaffold(
      appBar: AppBar(title: const Text('Hydrated Counter')),
      body: Center(
        child: BlocSignalBuilder<CounterCubit, int>(
          builder: (context, count) {
            return Text(
              '$count',
              style: Theme.of(context).textTheme.headlineLarge,
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: counterCubit.increment,
        child: const Icon(Icons.add),
      ),
    );
  }
}
```

---

## 7. Persisted Form Field Synchronization (`TextFormField` with `ValueKey`)

When hydrating form fields (`TextFormField`) with `HydratedCubitSignal`, avoid mutating a `TextEditingController.text` property inside a `build` method or `useEffect` hook:

```dart
BlocSignalBuilder<SettingsCubit, SettingsState>(
  builder: (context, state) {
    return TextFormField(
      // Pair ValueKey with initialValue to re-initialize input field on state hydration
      key: ValueKey('username_${state.username}'),
      initialValue: state.username,
      onChanged: (value) {
        context.read<SettingsCubit>().updateUsername(value);
      },
    );
  },
);
```

Pairing `initialValue` with a state-derived `ValueKey` allows fields to hydrate cleanly without triggering Flutter's `setState() called during build` assertion.

---

## 8. `HydratedCubitSignal` vs `PersistentSignal` (`signals.dart`)

If evaluating state persistence approaches, `bloc_signals_hydrate` and `signals.dart`'s native `PersistentSignal` cater to different architectural patterns:

| Feature | `HydratedCubitSignal` / `HydratedBlocSignal` | `PersistentSignal` (`signals.dart`) |
| :--- | :--- | :--- |
| **Architecture Pattern** | BLoC container pattern (`fromJson` / `toJson`) | Raw key-value signal primitive |
| **Hydration Timing** | Synchronous during constructor execution (zero frame flicker) | Asynchronous or synchronous depending on adapter |
| **Observer Telemetry** | Integrated into BLoC `onError` / `onChange` observer pipeline | Handled per-signal or via storage callbacks |
| **Primitive Support** | Direct primitive return (`toJson(int state) => state`) | Value adapter layers |

### Interoperability: Bridging `PersistentSignal` into `BlocSignal`

If you already use `PersistentSignal` from `package:signals`, you can easily bridge it into a `CubitSignal` using `createEffect()`:

```dart
class CounterCubit extends CubitSignal<int> {
  CounterCubit(this.persistent) : super(initialState: persistent.value) {
    // Sync updates from PersistentSignal into Cubit state
    createEffect(() => emit(persistent.value));
  }

  final PersistentSignal<int> persistent;

  void increment() => persistent.value++;
}
```

---

## 9. Storage Scoping & Asynchronous Reliability

### Scoped Storage Prefixes
For multi-tenant applications or multi-user sessions, both `SharedPreferencesHydratedStorage` and `SecureHydratedStorage` accept an optional `prefix:` parameter to isolate keys:

```dart
final tenantStorage = SharedPreferencesHydratedStorage(
  prefs,
  prefix: 'tenant_${activeTenantId}_',
);
HydratedStorage.storage = tenantStorage;
```

### Disk-First Atomic Writes & Error Routing
- **Atomic Disk Commits**: Storage adapters write directly to persistent disk before updating internal in-memory caches, guaranteeing cache consistency during unexpected process termination.
- **Asynchronous Exception Routing & `Error` Propagation (`#340`, `#469`)**:
  - In `initHydratedState`, storage/deserialization `Exception` instances, non-`Error` platform objects (such as Web `DOMException`), and recoverable deserialization `Error` subtypes (`TypeError`, `ArgumentError`, `RangeError`, `StateError`, `UnsupportedError`) are caught and forwarded to `onError()`, falling back to `initialState`. Fatal VM errors (`AssertionError`, `OutOfMemoryError`, `StackOverflowError`) propagate immediately.
  - In `persist()` and `clear()`, `toJson()` remains strictly `on Exception catch` so user serialization `Error`s fail fast, while storage I/O boundaries (`storage.write`, `storage.delete`, and `result.then<void>(..., onError: ...)` on fast-path `Future<T>` returns) isolate `Exception` and non-`Error` platform objects (such as Web `QuotaExceededError` / `DOMException`) via `onError()` while Dart `Error` subtypes still propagate via `Error.throwWithStackTrace` without triggering `ArgumentError` on non-`void` `Future<T>` implementations.
- **Constructor Write-Back Prevention**: State restoration during constructor initialization is recognized as hydration rather than a mutation, eliminating redundant disk write cycles on startup.
