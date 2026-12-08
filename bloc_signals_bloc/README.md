<table border="0">
  <tr>
    <td width="230" align="center" valign="middle">
      <img src="https://raw.githubusercontent.com/RandalSchwartz/BlocSignal/main/assets/logo.png" width="210" alt="bloc_signals_bloc" />
    </td>
    <td valign="middle">
      <h1>⚡ bloc_signals_bloc</h1>
      <p><strong><em>"With the rigor of BLoC and the flex and speed of Signals"</em></strong></p>
      <p>
        Bidirectional interoperability adapters and extensions connecting <code>BlocSignal</code> / <code>CubitSignal</code> 
        state containers with classic <a href="https://pub.dev/packages/bloc">package:bloc</a> and <a href="https://pub.dev/packages/flutter_bloc">flutter_bloc</a>.
      </p>
    </td>
  </tr>
</table>

Supports both **bloc 8.x** and **bloc 9.x** out of the box.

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

- 🔄 **Bidirectional `classicBloc.toBlocSignal()`**: Convert any classic `Bloc` into a `ClassicBlocSignal` exposing reactive signal reading (`.stateValue` / `.state`) and mutation via `.add(event)`.
- 🔀 **Bidirectional `classicCubit.toBlocSignal()`**: Convert any classic `Cubit` into a `ClassicCubitSignal` exposing typed `.cubit` method access alongside reactive signals.
- ⚡ **Reverse `blocSignal.toClassicBloc()` / `.toClassicCubit()`**: Drop modern streamless `BlocSignal` containers directly into legacy `flutter_bloc` UI widgets (`BlocBuilder`, `BlocListener`, `BlocConsumer`, `BlocSelector`) with zero widget rewrites.
- 🎯 **Reactive Signals for Classic Blocs**: Bridge classic stream-based Blocs into reactive signals for modern Flutter UI bindings (emissions propagate with classic BLoC's microtask stream latency).
- 🔒 **Lifecycle & AutoClose**: Configurable `autoClose: true` for clean scoped disposal.

---

## 🚀 Getting Started

Add `bloc_signals_bloc` to your `pubspec.yaml`:

```yaml
dependencies:
  bloc: ^8.1.0 # or ^9.0.0
  bloc_signals: ^1.10.0
  bloc_signals_bloc: ^1.0.4
```

---

## 💡 Quick Examples

### 1. Classic BLoC → `BlocSignal` (Bidirectional Read & Mutate)

```dart
import 'package:bloc_signals_bloc/bloc_signals_bloc.dart';

final classicBloc = CounterBloc();

// Convert classic Bloc into a reactive BlocSignal:
final blocSignal = classicBloc.toBlocSignal();

// 1. Reactive read:
print(blocSignal.stateValue);

// 2. Dispatch events directly through the signal container:
blocSignal.add(IncrementEvent());
```

### 2. Modern `BlocSignal` → Classic BLoC (Legacy UI Compatibility)

```dart
import 'package:bloc_signals_bloc/bloc_signals_bloc.dart';

final modernBloc = ModernCounterBloc();

// Adapt modern BlocSignal into a classic Bloc for legacy widgets:
final classicAdapter = modernBloc.toClassicBloc();

// Consumed directly by legacy flutter_bloc widgets:
BlocBuilder<BlocSignalToClassicBloc<CounterEvent, int>, int>(
  bloc: classicAdapter,
  builder: (context, state) => Text('$state'),
);
```

---

## 🔄 Lifecycle Semantics

| Direction | Mechanism | Lifecycle Coupling |
| :--- | :--- | :--- |
| **Classic → `BlocSignal`** <br> (`toBlocSignal`) | Subscribes to `bloc.stream` and forwards state emissions; `ClassicBlocSignal.add` isolates `BlocSignalObserver.onEvent` exceptions via `onError` and pairs `onEventCompleted` in `finally`. | `autoClose: false` (default) keeps the classic Bloc open. `autoClose: true` closes the underlying classic Bloc when the adapter closes. |
| **`BlocSignal` → Classic** <br> (`toClassicBloc` / `toClassicCubit`) | Subscribes to `blocSignal.state` and emits classic stream events. | `autoClose: false` (default) keeps the `BlocSignal` open when the classic adapter closes; `autoClose: true` closes the `BlocSignal`. In both modes, closing the wrapped `BlocSignalBase` automatically closes `BlocSignalToClassicBloc` / `BlocSignalToClassicCubit` cleanly. |

---

## 🤖 AI Coding Assistant Skill

This package is supported by an official pre-packaged [AI Coding Skill](https://github.com/RandalSchwartz/BlocSignal/tree/main/plugins/bloc-signals/skills/bloc-signals) representing architectural best practices, migration patterns, and bidirectional state bridge rules for `BlocSignal`.
