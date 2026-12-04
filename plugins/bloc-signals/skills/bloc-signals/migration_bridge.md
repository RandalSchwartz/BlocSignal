# Progressive Migration Bridge Guide (`bloc_signals_bloc` & `Stream` Interop)

Use `package:bloc_signals_bloc` for full bidirectional read-and-mutate coexistence between classic `package:bloc` / `flutter_bloc` and `BlocSignal`, or use core `bloc_signals` raw `Stream` bridges for one-way streams without extra dependencies.

---

## 0. Idiomatic Classic BLoC Coexistence (`package:bloc_signals_bloc`)

When migrating a classic `package:bloc` / `flutter_bloc` codebase incrementally, prefer `bloc_signals_bloc` over raw `Stream` bridges because it preserves event dispatching (`add`), typed Cubit mutation (`.cubit`), and `flutter_bloc` widget compatibility:

| Conversion | Extension Method | Ownership Default |
| :--- | :--- | :--- |
| **Classic `Bloc` -> `BlocSignal`** | `classicBloc.toBlocSignal()` (`ClassicBlocSignal`) | `autoClose: false` |
| **Classic `Cubit` -> `CubitSignal`** | `classicCubit.toBlocSignal()` (`ClassicCubitSignal`, typed `.cubit`) | `autoClose: false` |
| **`BlocSignal` -> Classic `Bloc`** | `modernBloc.toClassicBloc()` (`BlocSignalToClassicBloc`) | `autoClose: false` |
| **`CubitSignal` -> Classic `Cubit`** | `modernCubit.toClassicCubit()` (`BlocSignalToClassicCubit`) | `autoClose: false` |

```dart
import 'package:bloc_signals_bloc/bloc_signals_bloc.dart';
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';

// Adapt a classic Bloc or Cubit without transferring ownership (autoClose: false):
final authAdapter = classicAuthBloc.toBlocSignal();
final themeAdapter = classicThemeCubit.toBlocSignal();
themeAdapter.cubit.toggleTheme();

// Adapt a modern BlocSignal or CubitSignal for legacy flutter_bloc widgets:
final classicBlocAdapter = modernCartBloc.toClassicBloc();
final classicCubitAdapter = modernFilterCubit.toClassicCubit();
```

Pass `autoClose: true` only when the adapter should close the wrapped container on disposal. Never call `.toBlocSignal()`, `.toClassicBloc()`, or `.toClassicCubit()` inline inside `build()`.

---

## 🔄 Raw Stream Interop Summary (`package:bloc_signals`)

| Conversion | Extension Method | Use Case |
| :--- | :--- | :--- |
| **`BlocSignal` -> `Stream`** | `blocSignal.toStream()` / `blocSignal.stream` | Consume state updates from a `BlocSignal` using standard `StreamBuilder`, RxDart, or legacy `BlocBuilder`. |
| **`Stream` / BLoC -> `BlocSignal`** | `legacyStream.toBlocSignal(initialState: ...)` | Wrap any standard Dart `Stream` or legacy `Bloc`/`Cubit` stream in a `BlocSignal` container for consumption in `BlocSignalBuilder` or reactive signals. |

---

## 1. Consuming `BlocSignal` in Legacy Stream / `BlocBuilder` Widgets

If you migrate a backend container to `BlocSignal` but want to keep existing UI widgets unchanged during early migration:

```dart
import 'package:bloc_signals/bloc_signals.dart';

final myBlocSignal = CounterBloc();

// 1. Standard Dart StreamBuilder
// (Store stream reference in initState or a State field to preserve stream identity across builds)
late final stream = myBlocSignal.toStream();

StreamBuilder<int>(
  stream: stream,
  builder: (context, snapshot) => Text('${snapshot.data}'),
);

// 2. RxDart / Stream transformations
myBlocSignal.toStream()
    .debounceTime(const Duration(milliseconds: 300))
    .listen((state) => print('Debounced: $state'));
```

---

## 2. Consuming Legacy BLoC / Cubits in `BlocSignalBuilder`

If you want to use reactive `BlocSignalBuilder` or signal effects with an existing legacy `Bloc` or `Cubit`:

```dart
import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';

final legacyBloc = LegacyCounterBloc();

// Convert legacy BLoC stream into a BlocSignal container
final blocSignal = legacyBloc.stream.toBlocSignal(
  initialState: legacyBloc.state,
);

// Consume directly in Flutter UI via BlocSignalBuilder
BlocSignalBuilder<StreamBlocSignal<int>, int>(
  bloc: blocSignal as StreamBlocSignal<int>,
  builder: (context, count) => Text('Count: $count'),
);
```

---

## 3. Automatic Cleanup

`StreamBlocSignal` automatically listens to the underlying stream when instantiated and cancels its stream subscription when `close()` is called on the container:

```dart
final signalContainer = legacyBloc.stream.toBlocSignal(initialState: legacyBloc.state);

// When done:
await signalContainer.close(); // Subscription cleanly cancelled!
```

---

## ⚠️ Common Interop Gotchas

1. **Do not call `.toStream()` inline in `build()`**: Returns a new `Stream` instance on every build pass, forcing `StreamBuilder` to re-subscribe and reset state. Store the stream in a `State` field / `initState()`.
2. **Do not call `.toBlocSignal(...)` inline in `build()`**: Subscribes to the underlying stream on creation. Creating instances inline in `build()` leaks subscriptions on every rebuild. Instantiate once in `initState()` and call `.close()` in `dispose()`.
