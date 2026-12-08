<table border="0">
  <tr>
    <td width="230" align="center" valign="middle">
      <img src="https://raw.githubusercontent.com/RandalSchwartz/BlocSignal/main/assets/logo.png" width="210" alt="bloc_signals_hydrate" />
    </td>
    <td valign="middle">
      <h1>⚡ bloc_signals_hydrate</h1>
      <p><strong><em>"With the rigor of BLoC and the flex and speed of Signals"</em></strong></p>
      <p>
        State persistence and hydration adapters for <code>BlocSignal</code> state containers.
      </p>
    </td>
  </tr>
</table>

`HydratedCubitSignal` and `HydratedBlocSignal` automatically persist state changes to storage and restore state synchronously during container instantiation across app restarts.

---

## 🌐 Ecosystem Packages

The `BlocSignal` monorepo consists of 14 modular packages:

| Package                          | Version                                                                                                                        | Pub Points                                                                                                                                                   | Description                                                              |
| :------------------------------- | :----------------------------------------------------------------------------------------------------------------------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------------- | :----------------------------------------------------------------------- |
| **`bloc_signals`**               | [![pub](https://img.shields.io/pub/v/bloc_signals.svg)](https://pub.dev/packages/bloc_signals)                                 | [![pub points](https://img.shields.io/pub/points/bloc_signals?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals/score)                 | Core pure Dart reactive state primitives bridging BLoC & Signals         |
| **`bloc_signals_flutter`**       | [![pub](https://img.shields.io/pub/v/bloc_signals_flutter.svg)](https://pub.dev/packages/bloc_signals_flutter)                 | [![pub points](https://img.shields.io/pub/points/bloc_signals_flutter?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_flutter/score) | Flutter UI bindings, providers, builders, listeners & selectors          |
| **`bloc_signals_bloc`**          | [![pub](https://img.shields.io/pub/v/bloc_signals_bloc.svg)](https://pub.dev/packages/bloc_signals_bloc)                       | [![pub points](https://img.shields.io/pub/points/bloc_signals_bloc?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_bloc/score)       | Classic BLoC 8/9 interop adapters & bidirectional event bridges          |
| **`bloc_signals_jaspr`**         | [![pub](https://img.shields.io/pub/v/bloc_signals_jaspr.svg)](https://pub.dev/packages/bloc_signals_jaspr)                     | [![pub points](https://img.shields.io/pub/points/bloc_signals_jaspr?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_jaspr/score)     | Jaspr web component integration and state binding for BlocSignal         |
| **`bloc_signals_riverpod`**      | [![pub](https://img.shields.io/pub/v/bloc_signals_riverpod.svg)](https://pub.dev/packages/bloc_signals_riverpod)               | [![pub points](https://img.shields.io/pub/points/bloc_signals_riverpod?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_riverpod/score) | Bidirectional Riverpod 3 interop adapters & provider extensions          |
| **`bloc_signals_hydrate`**       | [![pub](https://img.shields.io/pub/v/bloc_signals_hydrate.svg)](https://pub.dev/packages/bloc_signals_hydrate)                 | [![pub points](https://img.shields.io/pub/points/bloc_signals_hydrate?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_hydrate/score) | Automated synchronous local state persistence & hydration                |
| **`bloc_signals_replay`**        | [![pub](https://img.shields.io/pub/v/bloc_signals_replay.svg)](https://pub.dev/packages/bloc_signals_replay)                   | [![pub points](https://img.shields.io/pub/points/bloc_signals_replay?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_replay/score)   | Undo & redo state history tracking for CubitSignal and BlocSignal        |
| **`bloc_signals_otel`**          | [![pub](https://img.shields.io/pub/v/bloc_signals_otel.svg)](https://pub.dev/packages/bloc_signals_otel)                       | [![pub points](https://img.shields.io/pub/points/bloc_signals_otel?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_otel/score)       | OpenTelemetry tracing and span generation for state transitions          |
| **`bloc_signals_devtools`**      | [![pub](https://img.shields.io/pub/v/bloc_signals_devtools.svg)](https://pub.dev/packages/bloc_signals_devtools)               | [![pub points](https://img.shields.io/pub/points/bloc_signals_devtools?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_devtools/score) | Dedicated Flutter DevTools extension UI for inspecting BlocSignal containers             |
| **`bloc_signals_test`**          | [![pub](https://img.shields.io/pub/v/bloc_signals_test.svg)](https://pub.dev/packages/bloc_signals_test)                       | [![pub points](https://img.shields.io/pub/points/bloc_signals_test?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_test/score)       | Declarative unit testing utilities (`blocSignalTest`)                    |
| **`bloc_signals_lint`**          | [![pub](https://img.shields.io/pub/v/bloc_signals_lint.svg)](https://pub.dev/packages/bloc_signals_lint)                       | [![pub points](https://img.shields.io/pub/points/bloc_signals_lint?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_lint/score)       | Custom analyzer lint rules & automated IDE quick-fixes                   |
| **`bloc_signals_genui`**         | [![pub](https://img.shields.io/pub/v/bloc_signals_genui.svg)](https://pub.dev/packages/bloc_signals_genui)                     | [![pub points](https://img.shields.io/pub/points/bloc_signals_genui?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_genui/score)     | Pure-Dart A2UI streaming state machine & Generative UI runtime adapter   |
| **`bloc_signals_genui_flutter`** | [![pub](https://img.shields.io/pub/v/bloc_signals_genui_flutter.svg)](https://pub.dev/packages/bloc_signals_genui_flutter)     | [![pub points](https://img.shields.io/pub/points/bloc_signals_genui_flutter?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_genui_flutter/score) | Declarative Flutter surface containers & A2UI catalog widget adapters    |
| **`bloc_signals_genui_jaspr`**   | [![pub](https://img.shields.io/pub/v/bloc_signals_genui_jaspr.svg)](https://pub.dev/packages/bloc_signals_genui_jaspr)         | [![pub points](https://img.shields.io/pub/points/bloc_signals_genui_jaspr?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_genui_jaspr/score)     | Declarative Jaspr web components & DOM catalog adapters for A2UI         |

---

## ⚡ Key Features

- 📦 **`dynamic` / `Object?` JSON Support**: `fromJson(dynamic json)` and `toJson(StateType state)` accept primitives (`num`, `String`, `bool`, `List`, `Map`). Primitive states do **not** require map wrappers like `{"value": 42}`!
- ⚡ **Synchronous Initial Hydration**: State is restored synchronously during constructor execution—meaning initial widget builds render hydrated data immediately with **zero frame flicker**.
- 🔒 **Serialized Async Persistence**: Storage writes, deletes, and `clear()` calls are serialized via FIFO `Mutex` locks and generation tombstones so rapid state updates or logout `clear()` calls never resurrect stale state.
- 🛠️ **Zero-Dependency Default**: Ships with `MemoryHydratedStorage` for fast in-memory unit testing out-of-the-box.

---

## 🚀 Getting Started

Add `bloc_signals_hydrate` to your `pubspec.yaml`:

```yaml
dependencies:
  bloc_signals: ^1.10.0
  bloc_signals_hydrate: ^1.2.0
```

---

## 💡 Quick Examples

### 1. Primitive State Hydration (`HydratedCubitSignal`)

Primitive and collection state containers (`int`, `double`, `String`, `bool`, `Map`, `List`) require **zero method overrides** for `fromJson` or `toJson`!

```dart
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';

// Zero fromJson/toJson overrides required for primitive state types!
class CounterCubit extends HydratedCubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}
```

### 2. Complex Object Hydration (`HydratedBlocSignal`)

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

### 3. Storage Keys & Instance Scoping

Storage keys are derived via the `storageToken` getter (`id != null ? '${Uri.encodeComponent(storagePrefix)}:${Uri.encodeComponent(id!)}' : Uri.encodeComponent(storagePrefix)`). `storagePrefix` is always percent-encoded via `Uri.encodeComponent` so keys with `id == null` cannot collide with `prefix:id` tokens.

* **Singletons**: Omit `id` (defaults to `null`). Storage key automatically uses `storagePrefix` (for example `'CounterCubit'`).
* **Multi-Instance**: Pass `id` via constructor to scope storage per user/session (`CounterCubit(id: 'user_123')` -> key `'CounterCubit:user_123'`).
* **Custom Keys**: Override `storageToken` or `storagePrefix` directly for custom key formats (recommended for production Web/JS/Wasm builds where `runtimeType.toString()` is minified):

```dart
class CounterCubit extends HydratedCubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  // 100% custom storage key stored in SharedPreferences
  @override
  String get storageToken => 'app_v2_counter_key';
}
```

### 3b. Mixing `HydratedMixin` Directly with `CubitSignalMixin`

When composing `HydratedMixin` onto a class using `CubitSignalMixin` or `BlocSignalMixin` (without extending `HydratedCubitSignal` or `HydratedBlocSignal`), call `hydrate()` in the constructor after `initCubitSignal`:

```dart
class Counter with CubitSignalMixin<int>, HydratedMixin<int> {
  Counter() {
    initCubitSignal(initialState: initialState);
    hydrate();
  }

  @override
  int get initialState => 0;

  void increment() => emit(stateValue + 1);
}
```

### 4. Built-in Storage Adapters (`SharedPreferences` & `FlutterSecureStorage`)

`package:bloc_signals_hydrate` provides pre-built, tree-shakable adapters for `SharedPreferences` and `FlutterSecureStorage` via sub-library entrypoints:

#### `SharedPreferences`
> **Supported Clients**: `SharedPreferencesHydratedStorage` supports synchronous `SharedPreferences` and `SharedPreferencesWithCache` (using its synchronous `keys` getter). `SharedPreferencesAsync` is rejected with `UnsupportedError` because `HydratedStorage.read()` must be synchronous for Frame 1 hydration.

```dart
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:bloc_signals_hydrate/shared_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  HydratedStorage.storage = SharedPreferencesHydratedStorage(prefs);

  runApp(const MyApp());
}
```

#### `FlutterSecureStorage` (Keychain / KeyStore / Web Crypto)
```dart
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:bloc_signals_hydrate/secure_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Pre-load secure storage map for synchronous frame 1 hydration
  final secureStorage = const FlutterSecureStorage();
  HydratedStorage.storage = await SecureHydratedStorage.build(secureStorage);

  runApp(const MyApp());
}
```

Both `SharedPreferencesHydratedStorage` and `SecureHydratedStorage` default `prefix` to `kDefaultHydratedStoragePrefix` (`'bloc_signals_hydrate_'`) so `SecureHydratedStorage.build()`, `read()`, `delete()`, and `clear()` only touch keys managed by `bloc_signals_hydrate`. Pass `prefix: ''` explicitly if you need to read or write legacy unprefixed keys directly (for example `SecureHydratedStorage.build(secureStorage, prefix: '')`).

### 5. Encryption (`HydratedCipher`), Payload Caps (`maxPayloadBytes`) & Schema Migration (`storageVersion` / `migrate`)

Override `cipher`, `maxPayloadBytes`, `storageVersion`, and `migrate` on any `HydratedCubitSignal`, `HydratedBlocSignal`, or `HydratedMixin` to encrypt persisted payloads, guard against oversized writes, and evolve schemas cleanly across app releases:

```dart
class SettingsCubit extends HydratedCubitSignal<SettingsState> {
  SettingsCubit({HydratedCipher? cipher})
      : _cipher = cipher,
        super(initialState: const SettingsState());

  final HydratedCipher? _cipher;

  @override
  HydratedCipher? get cipher => _cipher;

  @override
  int? get maxPayloadBytes => 64 * 1024; // Reject payloads larger than 64 KiB

  @override
  int get storageVersion => 2;

  @override
  dynamic migrate(dynamic json, int fromVersion) {
    if (fromVersion < 2 && json is Map<String, dynamic>) {
      return {...json, 'themeMode': json['darkMode'] == true ? 'dark' : 'light'};
    }
    return json;
  }

  @override
  SettingsState? fromJson(dynamic json) =>
      json is Map<String, dynamic> ? SettingsState.fromJson(json) : null;

  @override
  dynamic toJson(SettingsState state) => state.toJson();
}
```


---

## ⚖️ `HydratedCubitSignal` vs `PersistentSignal` (`signals.dart`)

If you are evaluating state persistence approaches, both `bloc_signals_hydrate` and `signals.dart`'s native `PersistentSignal` provide state persistence, but cater to different architectural patterns:

| Feature | `HydratedCubitSignal` / `HydratedBlocSignal` | `PersistentSignal` (`signals.dart`) |
| :--- | :--- | :--- |
| **Architecture Pattern** | BLoC container pattern (`fromJson` / `toJson`) | Raw key-value signal primitive |
| **Hydration Timing** | Synchronous during constructor execution (zero frame flicker) | Asynchronous or synchronous depending on adapter |
| **Observer Telemetry** | Integrated into BLoC `onError` / `onChange` observer pipeline | Handled per-signal or via storage callbacks |
| **Primitive Support** | Direct primitive return (`toJson(int state) => state`) | Value adapter layers |

### Interoperability: Bridging `PersistentSignal` into `BlocSignal`

If you already use `PersistentSignal` from `package:signals`, you can easily bridge it into a `CubitSignal` using an `effect()`:

```dart
class CounterCubit extends CubitSignal<int> {
  CounterCubit(this.persistent) : super(initialState: persistent.value) {
    // Sync updates from PersistentSignal into Cubit state
    effect(() => emit(persistent.value));
  }

  final PersistentSignal<int> persistent;

  void increment() => persistent.value++;
}
```

---

## 🤖 AI Coding Assistant Skill

This package is supported by an official pre-packaged [AI Coding Skill](https://github.com/RandalSchwartz/BlocSignal/tree/main/plugins/bloc-signals/skills/bloc-signals) representing state persistence guidelines, synchronous initial hydration semantics, and storage adapter rules for `BlocSignal`.

If you develop with AI coding assistants (such as Claude Code, Antigravity, Gemini, Cursor, or Codex), you can load the [`bloc-signals`](https://github.com/RandalSchwartz/BlocSignal/tree/main/plugins/bloc-signals/skills/bloc-signals) skill bundle to guide your assistant's code generation and analysis.

---

## 📜 License

MIT License. See [LICENSE](LICENSE) for details.
