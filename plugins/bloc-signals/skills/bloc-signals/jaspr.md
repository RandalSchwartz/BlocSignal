# Jaspr Web Integration (`bloc_signals_jaspr`)

`bloc_signals_jaspr` provides Jaspr web component state binding for `BlocSignal` and `CubitSignal` containers, maintaining **100% API and component parity with `bloc_signals_flutter`**.

---

## ⚡ Core Jaspr Components

| Component | Usage & Description |
| :--- | :--- |
| **`BlocSignalProvider<T>`** | Provides a `BlocSignal` or `CubitSignal` instance down the Jaspr component tree via `InheritedComponent`. Supports `lazy:` creation, `.value` injection, and `didUpdateComponent` `create:` ↔ `.value(...)` / `lazy` transitions. |
| **`MultiBlocSignalProvider`** | Combines multiple `BlocSignalProvider` instances into a single linear component hierarchy via `List<BlocSignalProviderSingleChildComponent>` (alias `BlocSignalProviderSingleChildWidget`). |
| **`BlocSignalBuilder<T, S>`** | Rebuilds Jaspr components dynamically whenever container state updates with optional `buildWhen` filtering (tracking consecutive `_previousState` pairs across suppressed rebuilds), non-reflexive `equals` initial-pass suppression, `mounted` guards, `!identical(...)` swap checks, and automatic subscription teardown. |
| **`BlocSignalListener<T, S>`** | Fires side-effect callbacks (such as notifications or JS interop calls) on state updates with optional `listenWhen` predicate filtering, `take` execution quotas, `takeWhile` predicates, `.transition` constructor for `(context, previous, current)` callbacks, initial-pass non-reflexive `equals` and `mounted` guards, and `!identical(...)` provider swap rebinding. |
| **`BlocSignalConsumer<T, S>`** | Combines `BlocSignalBuilder` and `BlocSignalListener`, supporting `buildWhen`, `listenWhen`, `take`, `takeWhile`, and `.transition` for `(context, previous, current)` callbacks. |
| **`BlocSignalSelector<T, S, V>`** | Subscribes to fine-grained computed state slices and rebuilds only when selection changes (with initial-pass non-reflexive `equals` suppression, `mounted` guards, and `!identical(...)` swap checks). |
| **`MultiBlocSignalListener`** | Combines multiple `BlocSignalListener` instances cleanly via `List<BlocSignalListenerSingleChildComponent>` (alias `BlocSignalListenerSingleChildWidget`). |

---

## 💡 BuildContext Extensions

- **`context.read<T>()`**: Reads container instance without registering a component rebuild dependency (throws `BlocSignalProviderNotFoundError<T>`, a `StateError` subclass, if absent).
- **`context.maybeRead<T>()`**: Optional variant of `context.read<T>()` returning `null` when no matching `BlocSignalProvider<T>` ancestor is present.
- **`context.watch<T>()`**: Listens to provider updates and rebuilds component on container reference swap.
- **`context.maybeWatch<T>()`**: Optional variant of `context.watch<T>()` returning `null` when no matching `BlocSignalProvider<T>` ancestor is present.
- **`context.select<T, R>(selector, {equals})`**: Subscribes to a `Computed`-memoized state derivation with optional custom `equals` and marks component dirty only when selection changes. Registers an inherited dependency (`listen: true`) so provider container swaps automatically rebind the subscription even above `const` component subtrees.
- **`context.value<T, S>()`**: Watches state emissions on `T` and returns current value `S`, registering an element rebuild dependency for component `build()` methods.
- **`context.state<T, S>()`**: Looks up container `T` and returns underlying `ReadonlySignal<S>` without registering an element rebuild dependency, ideal for `computed()` or `effect()` signal graphs.

---

## 🛡️ Best Practices & Anti-Patterns

### 1. Prefer Declarative Builders Over Raw `.subscribe()` in `StatefulComponent`
* **Anti-Pattern (Double `setState` & Unhandled Subscriptions)**:
  ```dart
  // ❌ AVOID: Double-triggering setState and unhandled subscription closures
  @override
  void initState() {
    super.initState();
    _bloc.state.subscribe((val) {
      if (mounted) setState(() {}); // Fires redundant setState alongside onClick
    });
  }
  ```
  Calling `_bloc.state.subscribe(...)` manually inside `initState` causes:
  1. **Double Re-renders**: UI handlers (like `onClick`) calling `setState()` alongside `_bloc.add()` trigger two back-to-back framework rebuild passes on every event.
  2. **Batch UI Thrashing**: High-frequency loops or benchmarks (for example 1,000 events) force 1,000 individual `setState()` calls during the loop.
  3. **Resource Retain**: The subscription handle returned by `.subscribe()` must be captured and cancelled in `dispose()`.

* **Idiomatic Approach**:
  Use `BlocSignalBuilder` to let the framework manage subscription lifecycle and dirty flags automatically:
  ```dart
  // ✅ RECOMMENDED: Declarative binding with automatic lifecycle teardown
  @override
  Component build(BuildContext context) {
    return BlocSignalBuilder<CounterCubit, int>(
      builder: (context, count) => h1([Component.text('Count: $count')]),
    );
  }
  ```

### 2. Fine-Grained Reactive Updates with `BlocSignalSelector`
Use `BlocSignalSelector` when child components only need to re-render when a specific slice of the container state changes:
```dart
// Rebuilds ONLY when the derived doubled count changes
BlocSignalSelector<CounterBloc, int, int>(
  selector: (state) => state * 2,
  builder: (context, doubled) => span([Component.text('Doubled: $doubled')]),
)
```

---

## 📝 Jaspr Web Example

### Classic Dart 3.5 Syntax
```dart
import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}

class CounterApp extends StatelessComponent {
  const CounterApp({super.key});

  @override
  Component build(BuildContext context) {
    return BlocSignalProvider(
      create: (context) => CounterCubit(),
      child: div([
        BlocSignalBuilder<CounterCubit, int>(
          builder: (context, count) {
            return h1([Component.text('Count: $count')]);
          },
        ),
        button(
          onClick: () => context.read<CounterCubit>().increment(),
          [Component.text('Increment')],
        ),
      ]),
    );
  }
}
```

### Modern Dart 3.13 Primary Constructor Syntax
```dart
import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class CounterCubit() extends CubitSignal<int> {
  this : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}

class const CounterApp({super.key}) extends StatelessComponent {
  @override
  Component build(BuildContext context) {
    return BlocSignalProvider<CounterCubit>(
      create: (_) => CounterCubit(),
      child: div([
        BlocSignalSelector<CounterCubit, int, int>(
          selector: (state) => state,
          builder: (context, count) => h1([Component.text('Count: $count')]),
        ),
        button(
          onClick: () => context.read<CounterCubit>().increment(),
          [Component.text('Increment')],
        ),
      ]),
    );
  }
}
```

## Lifecycle & `GlobalKey` Reparenting Safety

`BlocSignalBuilder`, `BlocSignalListener`, `BlocSignalSelector`, `context.select`, and `context.value` handle `GlobalKey` reparenting during sibling `deactivate()` without prematurely disposing active subscriptions, and wrap predicate/selector/listener callbacks in `untracked()` so external signal reads never create accidental reactive dependencies.

