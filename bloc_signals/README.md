<table border="0">
  <tr>
    <td width="230" align="center" valign="middle">
      <img src="https://raw.githubusercontent.com/RandalSchwartz/BlocSignal/main/assets/logo.png" width="210" alt="bloc_signals" />
    </td>
    <td valign="middle">
      <h1>⚡ bloc_signals</h1>
      <p><strong><em>"With the rigor of BLoC and the flex and speed of Signals"</em></strong></p>
      <p>
        A synchronous state management library bridging the Business Logic Component (BLoC) 
        pattern with a reactive signals foundation (using Rody Davis's <code>signals</code> package v7).
      </p>
    </td>
  </tr>
</table>

This package provides core pure-Dart reactive state containers (`BlocSignalBase`, `CubitSignal`, `BlocSignal`), event concurrency transformers (`Mutex`, `concurrent`, `droppable`, `sequential`, `restartable`, `debounce`, `throttle`), VM Service telemetry (`DevToolsBlocSignalObserver`, `DevToolsService`), and stream interop extensions.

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

## 📖 Background & Architecture References

`bloc_signals` bridges two foundational state management technologies:
- **[BLoC Architecture (bloclibrary.dev)](https://bloclibrary.dev)**: Business Logic Component event-driven state machines, state decoupling, and global lifecycle observation (`BlocSignalObserver`).
- **[Signals Primitives (signals.dart)](https://pub.dev/packages/signals)**: Rody Davis's signals v7 reactive primitives providing fine-grained dependency tracking and zero-latency value holding.

### Key Architectural Differences & Design Choices:
- ⚡ **Synchronous State Propagation**: State changes run synchronously when calling `emit(newState)` rather than asynchronously on microtask-queue Streams.
- 🔑 **Named Constructor Initial State (`initialState:`)**: Constructors require the named parameter `initialState:` (for example, `: super(initialState: 0)`), unlike Felix BLoC's positional `: super(0)`.
- 📊 **Explicit State Value Access (`value` / `stateValue`)**: Access raw `StateType` values directly via `value` (the preferred modern getter) or `stateValue` (fully supported for backward compatibility), for example `emit(value + 1)`. `state` exposes `ReadonlySignal<StateType>` for reactive signal bindings.
- 🔒 **Streamless Concurrency**: Support for `Mutex`, `concurrent()`, `droppable()`, `sequential()`, `restartable()`, `debounce()`, and `throttle()` event transformers using pure Dart higher-order functions with zero stream memory allocations.

---

## ⚡ Key Features

- 🚀 **Synchronous Propagation**: `emit()` updates state immediately in the exact same frame without microtask delay.
- 🎯 **Automatic De-duplication**: Identical states (`==` or custom equality) are automatically de-duplicated to prevent unnecessary downstream recalculations.
- 🔒 **Streamless Concurrency**: Support for `Mutex`, `concurrent()`, `droppable()`, `sequential()`, `restartable()`, `debounce()`, and `throttle()` event transformers without stream overhead.
- 🛠️ **DevTools & Telemetry**: Built-in VM Service RPC extensions (`DevToolsService`) and standard `dart:developer` event posting (`DevToolsBlocSignalObserver`).

---

## 🚀 Getting Started

Add `bloc_signals` to your `pubspec.yaml`:

```yaml
dependencies:
  bloc_signals: ^1.10.0
```

---

## 💡 Quick Examples

### 1. CubitSignal (Simple State Management)

```dart
import 'package:bloc_signals/bloc_signals.dart';

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void increment() => emit(stateValue + 1);
  void decrement() => emit(stateValue - 1);
}

void main() {
  final counter = CounterCubit();
  print(counter.stateValue); // 0
  counter.increment();
  print(counter.stateValue); // 1
  counter.close();
}
```

### 2. BlocSignal (Event-Driven State Management)

```dart
import 'package:bloc_signals/bloc_signals.dart';

sealed class CounterEvent {}
final class IncrementEvent extends CounterEvent {}
final class DecrementEvent extends CounterEvent {}

class CounterBloc extends BlocSignal<CounterEvent, int> {
  CounterBloc() : super(initialState: 0) {
    on<IncrementEvent>((event, emit) => emit(stateValue + 1));
    on<DecrementEvent>((event, emit) => emit(stateValue - 1));
  }
}

void main() {
  final bloc = CounterBloc();
  bloc.add(IncrementEvent()); // Synchronously transitions state to 1
  print(bloc.stateValue); // 1
  bloc.close();
}
```

> **Tip**: Because state transitions propagate synchronously in frame 0, keep transitions atomic ($S_n \to S_{n+1}$). Avoid multiple synchronous `emit()` calls along the same linear path, and name private helper methods that emit state explicitly (for example `_pruneAndEmit()` rather than `_prune()`).

### 3. Composable Mixins (Overcoming Single Inheritance)

Use `CubitSignalMixin` or `BlocSignalMixin` to turn any class with an existing superclass (for example, `ChangeNotifier`, `TextEditingController`, `AnimationController`, or `BaseRepository`) into a first-class `BlocSignalBase` state container without occupying its single `extends` slot:

```dart
class UserProfileRepository extends BaseRepository
    with CubitSignalMixin<UserProfileState> {
  UserProfileRepository() {
    initCubitSignal(initialState: const UserProfileInitial());
  }

  Future<void> fetchProfile(String id) async {
    emit(const UserProfileLoading());
    final user = await api.getUser(id);
    emit(UserProfileLoaded(user));
  }
}
```

### 4. Event Concurrency Transformers (`concurrent`, `droppable`, `sequential`, `restartable`, `debounce`, `throttle`)

```dart
class AsyncDataBloc extends BlocSignal<DataEvent, DataState> {
  AsyncDataBloc(Repository repo) : super(initialState: DataInitial()) {
    // Drop incoming FetchData events while current handler is active
    on<FetchData>(
      (event, emit) async {
        final data = await repo.load();
        emit(DataLoaded(data));
      },
      transformer: droppable(),
    );

    // Supersede in-flight queries and clean up cooperatively via the ambient
    // CancellationToken (onCancel / isCanceled)
    on<SearchQueryChanged>(
      (event, emit) async {
        final client = HttpClient();
        onCancel(() => client.close(force: true));
        final results = await repo.search(event.query, client: client);
        if (isCanceled) return;
        emit(SearchLoaded(results));
      },
      transformer: restartable(),
    );
  }
}
```

### 5. Custom Equality Comparators

```dart
class UserBloc extends CubitSignal<UserModel> {
  UserBloc(UserModel initial)
      : super(
          initialState: initial,
          equals: (a, b) => a.id == b.id, // Custom property equality
        );
}
```

### 6. Stream Interop Extensions

```dart
// Convert any BlocSignal into a Dart Stream
final Stream<int> stream = counterBloc.toStream();

// Convert a Stream into a BlocSignalBase<T> holding raw domain values
final streamBloc = stream.toBlocSignal(initialState: 0);

// Convert a Stream into a BlocSignalBase<AsyncState<T>> tracking loading/data/error
final asyncStreamBloc = stream.toAsyncBlocSignal();
```

### 7. Signal & Future Interop Extensions

```dart
// Convert any ReadonlySignal (Signal, Computed, AsyncSignal) to BlocSignalBase<T>
final countSignal = signal(0);
final countBloc = countSignal.toBlocSignal();

// Convert a Future<T> into a BlocSignalBase<T> with a required initialState
final userBloc = api.fetchUser(id).toBlocSignal(initialState: User.anonymous());

// Convert a Future<T> into a BlocSignalBase<AsyncState<T>> tracking loading/data/error
final asyncUserBloc = api.fetchUser(id).toAsyncBlocSignal();
```

### 8. Managed Resource Cleanup (`manageResource`, `manageStreamSubscription`, `manageTimer`)

Register subscriptions, timers, and custom disposable handles inline so `close()` disposes them automatically in reverse (LIFO) registration order:

```dart
class TickerCubit extends CubitSignal<int> {
  TickerCubit(Stream<int> externalTicks) : super(initialState: 0) {
    manageStreamSubscription(externalTicks.listen(emit));
    manageTimer(
      Timer.periodic(const Duration(seconds: 1), (_) => emit(value + 1)),
    );
  }
}
```

---

## 🏷️ Debug Names, Signal Options & Custom Equality

All `BlocSignalBase` containers (`CubitSignal`, `BlocSignal`), side-effect handlers (`createEffect`), and Flutter selectors (`BlocSignalSelector`) accept explicit options configuration (`SignalOptions`, `EffectOptions`, `ComputedOptions`) and generate descriptive automatic debug names for DevTools inspection.

### 1. Automatic & Custom Debug Names
By default, state signals and internal effects are assigned rich diagnostic names in VM Service / DevTools telemetry:
- State Signal: `'$runtimeType.state'` (for example `'CounterCubit.state'`)
- Custom Effects: `'$runtimeType.effect#1'`, `'$runtimeType.effect#2'`

You can customize debug names using the `options:` parameter:
```dart
final cubit = CounterCubit(
  options: SignalOptions<int>(name: 'CustomCounterCubit.state'),
);
```

### 2. Custom Equality & Identity Comparison (`identical`)
By default, state updates use standard value equality (`previous == current`). You can customize state de-duplication strategy using `equals:` or `options:`.

#### 💡 FAQ: How do I force Reference Identity Equality (`identical`)?
To ensure every `emit()` call triggers a state update regardless of `==` value equality, pass Dart's built-in `identical` top-level function tear-off:

```dart
// Option A: Passing `identical` tear-off to the constructor
class ForceRebuildCubit extends CubitSignal<StateModel> {
  ForceRebuildCubit(StateModel initial)
      : super(initialState: initial, equals: identical);
}

// Option B: Using SignalOptions.identity()
class IdentityBloc extends CubitSignal<StateModel> {
  IdentityBloc(StateModel initial)
      : super(
          initialState: initial,
          options: SignalOptions(equality: SignalEquality.identity()),
        );
}
```

#### ⚖️ Equality Evaluation Precedence Order
1. `options.equality` *(highest priority if specified in `SignalOptions`)*
2. `equals` constructor parameter or `@override bool equals(...)` method
3. Default value equality (`previous == current`)

---

## 🔍 DevTools & Telemetry Setup

Enable global DevTools telemetry in `main.dart`:

```dart
void main() {
  // Enables VM Service RPC extensions & developer.postEvent telemetry
  BlocSignalObserver.observer = DevToolsBlocSignalObserver();

  // Or compose multiple observers (duplicate instances are ignored automatically):
  // BlocSignalObserver.observer = MultiBlocSignalObserver([
  //   DevToolsBlocSignalObserver(),
  //   MyCustomObserver(),
  // ]);

  runApp(const MyApp());
}
```

---

## 🤖 AI Coding Assistant Skill & Guides

This package is supported by official pre-packaged AI Coding Skills and architectural documentation guides representing best practices, lifecycle contracts, and usage patterns for `BlocSignal`:

- 🔄 **[Migration Guide](https://github.com/RandalSchwartz/BlocSignal/blob/main/plugins/bloc-signals/skills/bloc-signals/migration.md)**: Transitioning from classic `package:bloc` / `package:flutter_bloc` to `BlocSignal`.
- 🌁 **[Universal Interoperability Guide](https://github.com/RandalSchwartz/BlocSignal/blob/main/plugins/bloc-signals/skills/bloc-signals/interoperability.md)**: Bridging state containers across BLoC, Riverpod, Provider, and Listenable primitives.
- 📦 **[AI Skill Bundle](https://github.com/RandalSchwartz/BlocSignal/tree/main/plugins/bloc-signals/skills/bloc-signals)**: Load the pre-packaged `bloc-signals` skill bundle for AI coding assistants (such as Claude Code, Antigravity, Gemini, Cursor, or Codex) to guide code generation and analysis.

---

## 📜 Credits & Acknowledgements

Inspired by **[bloc](https://pub.dev/packages/bloc)** by **[Felix Angelov](https://github.com/felangel)** and **[signals](https://pub.dev/packages/signals)** by **[Rody Davis](https://github.com/roddydavis)**.
