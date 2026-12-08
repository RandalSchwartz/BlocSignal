# bloc_signals_replay

[![pub package](https://img.shields.io/pub/v/bloc_signals_replay.svg)](https://pub.dev/packages/bloc_signals_replay)
[![style: very good analysis](https://img.shields.io/badge/style-very_good_analysis-222222.svg)](https://pub.dev/packages/very_good_analysis)

Replay, undo, and redo state tracking utilities for `BlocSignal` and `CubitSignal` state containers.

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

## ⚡ Overview

`bloc_signals_replay` brings automatic undo and redo state management capabilities to `BlocSignal` and `CubitSignal`, mirroring Felix Angelov's `replay_bloc` package architecture.

- **`ReplayMixin` / `ReplayCubit` / `ReplayCubitMixin`**: Undo and redo stack support for `BlocSignalBase` and method-driven `CubitSignal` containers.
- **`ReplayBloc` / `ReplayBlocMixin`**: Undo and redo stack support for event-driven `BlocSignal` containers, with synthetic `_Undo` and `_Redo` transition tracing.
- **`_ChangeStack`**: Configurable history limits and `shouldReplay` state filtering.

---

## 🚀 Quick Start

### Installation

Add `bloc_signals_replay` to your `pubspec.yaml`:

```yaml
dependencies:
  bloc_signals: ^1.11.0
  bloc_signals_replay: ^1.6.0
```

### `ReplayCubit`

Extend `ReplayCubit` to automatically track state changes:

```dart
import 'package:bloc_signals_replay/bloc_signals_replay.dart';

class CounterCubit extends ReplayCubit<int> {
  CounterCubit() : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}

void main() {
  final cubit = CounterCubit();

  cubit.increment(); // state is 1
  print(cubit.canUndo); // true

  cubit.undo();      // state reverts to 0
  print(cubit.canRedo); // true

  cubit.redo();      // state becomes 1
}
```

### `ReplayBloc`

Extend `ReplayBloc` for event-driven state containers:

```dart
import 'package:bloc_signals_replay/bloc_signals_replay.dart';

sealed class CounterEvent extends ReplayEvent {
  const CounterEvent();
}

final class Increment extends CounterEvent {
  const Increment();
}

class CounterBloc extends ReplayBloc<CounterEvent, int> {
  CounterBloc() : super(initialState: 0) {
    on<Increment>((event, emit) => emit(stateValue + 1));
  }
}

void main() {
  final bloc = CounterBloc();

  bloc.add(const Increment()); // state is 1
  bloc.undo();                 // state is 0
  bloc.redo();                 // state is 1
}
```

### Stack Bounds, State Filtering & Transition Coalescing

Pass a `limit` parameter, override `shouldReplay` to filter states, or override `shouldCoalesce(previousState, currentState, nextState)` to merge continuous edits (such as slider drags or rapid typing) into a single undo/redo step:

```dart
class BoundedCubit extends ReplayCubit<int> {
  // Cap undo stack depth to 5 states
  BoundedCubit() : super(initialState: 0, limit: 5);

  // Skip even states during replay
  @override
  bool shouldReplay(int state) => !state.isEven;

  // Coalesce consecutive increments within the same editing burst
  @override
  bool shouldCoalesce(int previousState, int currentState, int nextState) {
    return (nextState - currentState).abs() == 1 &&
        (currentState - previousState).abs() == 1;
  }
}
```

---

## Memory Management & Sensitive State History

Because `ReplayMixin` retains historical state instances in memory to power `undo()` and `redo()`, take the following precautions when managing large or sensitive state:

- **Bound History Depth (`limit`)**: Pass `limit:` (or `maxHistoryLength:`) in the constructor or assign `limit` at runtime to cap retained states. Set `limit = 0` during sensitive flows (for example password entry, authentication tokens, or personally identifiable information) to clear existing history and disable recording.
- **Clear at Session Boundaries (`clearHistory()`)**: Call `clearHistory()` explicitly at logout or session boundaries to immediately release retained state references. When composed with `HydratedMixin`, calling `await clear()` automatically invokes `onReset()` and clears the replay stack in both mixin composition orders.
- **Reactive `canUndo` & `canRedo`**: `canUndo`, `canRedo`, `canUndoSignal`, and `canRedoSignal` are backed by reactive `Computed<bool>` signals (`autoDispose: false`) and update atomically with `stateValue` inside `batch()`, so `context.select((c) => c.canUndo)`, `Watch`, `computed()`, and `effect()` rebuild automatically. If `shouldReplay` depends on non-signal mutable fields, call `@protected refreshReplayability()` whenever those external conditions change.
- **Automatic Cleanup on Disposal (`close()`)**: Calling `close()` automatically invokes `clearHistory()`, releasing all retained state references and resetting `canUndo` and `canRedo` to `false`.
