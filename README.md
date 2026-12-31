<table border="0">
  <tr>
    <td width="230" align="center" valign="middle">
      <img src="https://raw.githubusercontent.com/RandalSchwartz/BlocSignal/main/assets/logo.png" width="210" alt="BlocSignal Logo" />
    </td>
    <td valign="middle">
      <h1>⚡ BlocSignal</h1>
      <p><strong><em>"With the rigor of BLoC and the flex and speed of Signals"</em></strong></p>
      <p>
        A state management framework for Dart and Flutter that bridges the 
        Business Logic Component (BLoC) pattern with Rody Davis's <code>signals</code> (v7) primitives.
      </p>
    </td>
  </tr>
</table> 

<p align="center">
  <a href="https://github.com/RandalSchwartz/BlocSignal/actions/workflows/ci.yml"><img src="https://github.com/RandalSchwartz/BlocSignal/actions/workflows/ci.yml/badge.svg" alt="CI Status" /></a>
  <a href="https://github.com/RandalSchwartz/BlocSignal/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT" /></a>
  <a href="https://pub.dev/packages/very_good_analysis"><img src="https://img.shields.io/badge/style-very_good_analysis-B22C89.svg" alt="Style: very_good_analysis" /></a>
  <a href="https://github.com/RandalSchwartz/BlocSignal"><img src="https://img.shields.io/badge/coverage-100%25-brightgreen.svg" alt="100% Test Coverage" /></a>
  <a href="https://randalschwartz.github.io/BlocSignal/"><img src="https://img.shields.io/badge/API%20Docs-main-blue.svg" alt="API Docs (main)" /></a>
</p>

The `BlocSignal` monorepo consists of 14 published packages on pub.dev:

### 📦 Published Packages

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

- 🚀 **Synchronous State Propagation**: Eliminates microtask-queue latency found in Stream-based BLoC implementations.
- 🎯 **Fine-Grained Reactivity**: Leverages Rody Davis's signals v7 primitives for highly performant and precise rebuilds.
- 🧹 **Automatic Lifecycle Management**: Automatically manages and tears down registered effects and listeners on close.
- 🔍 **Global Observation**: Hook in a `BlocSignalObserver` to easily log, trace, and monitor events and transitions globally.
- 🔀 **Automatic De-duplication**: State transitions are automatically de-duplicated using standard `==` equality or custom `equals`.
- 🛠️ **DevTools & VM Service RPC**: Remote action dispatching, trace panels, diff inspectors, and leak detection via `bloc_signals_devtools`.
- 💾 **State Persistence**: Synchronous initial state hydration across app restarts via `bloc_signals_hydrate`.
- ↩️ **Undo & Redo Replay**: Automatic state history tracking, stack limits, and state filtering via `bloc_signals_replay`.
- 📊 **OpenTelemetry Tracing**: Built-in support for distributed tracing with standard OpenTelemetry spans via `bloc_signals_otel`.
- 🌁 **Universal Interoperability**: Seamlessly adapt between BLoC, Riverpod, Provider, and Flutter Listenable primitives.
- 🤖 **Generative UI & A2UI**: Streaming LLM surface rendering with frame-0 form reactivity.

---

## 📖 Background & Architecture References

`BlocSignal` combines two foundational pillars of the Dart & Flutter state management ecosystem:
- **[BLoC Architecture (bloclibrary.dev)](https://bloclibrary.dev)**: Event-driven state machine discipline, state separation, and enterprise observability (`BlocSignalObserver`).
- **[Signals Primitives (signals.dart)](https://pub.dev/packages/signals)**: Fine-grained reactive dependency graphs and zero-latency value holding.

### Key Architectural Differences & Design Choices:
- ⚡ **Synchronous vs. Asynchronous Emission**: Unlike classic `package:bloc` which dispatches state changes on microtask-queue Streams, `BlocSignal` updates propagate **synchronously**. Calling `emit(newState)` triggers downstream calculations and widget rebuilds in the exact same frame.
- 🔑 **Named Constructor Initial State (`initialState:`)**: Constructors require the named parameter `initialState:` (for example, `: super(initialState: 0)`), unlike Felix BLoC's positional `: super(0)`.
- 📊 **Explicit State Value Access (`value`)**: Use `value` (or its permanent backward-compatibility alias `stateValue`) to read raw `StateType` values in methods or event handlers (for example, `emit(value + 1)`), while `state` exposes `ReadonlySignal<StateType>` for reactive signal bindings.
- 🎯 **`context.select<B, R>` 2-Argument Generic Signature**: Unlike Riverpod (3 generic arguments) or classic `flutter_bloc`, `context.select<B, R>` takes **2** generic type parameters (`<Bloc, SelectedType>`) and passes the `bloc` instance directly to the callback: `(bloc) => bloc.value.property`.
- 📦 **Zero `RepositoryProvider` Bloat**: Dependency injection in `BlocSignal` is handled directly via `BlocSignalProvider` (or Riverpod/Jaspr context providers) without forcing a separate `RepositoryProvider` wrapper.
- 🔒 **Streamless Event Concurrency**: Event concurrency transformers (`concurrent`, `droppable`, `sequential`, `restartable`, `debounce`, `throttle`, `Mutex`) run via pure Dart higher-order functions without stream allocations or Rx dependencies.

---

## 📚 Documentation

- **[API Docs (main)](https://randalschwartz.github.io/BlocSignal/)**: Unified Dartdoc API reference hub generated from `main` (alongside per-package documentation on `pub.dev`).
- **[Architectural Decision Matrix](./plugins/bloc-signals/skills/bloc-signals/decision_matrix.md)**: State modeling rubric comparing raw Signals, `CubitSignal`, `BlocSignal`, and mixins.
- **[Generative UI & A2UI Protocol](./plugins/bloc-signals/skills/bloc-signals/genui.md)**: Streaming A2UI state machine, surface views, and Flutter catalog.
- **[Migration Guide](./plugins/bloc-signals/skills/bloc-signals/migration.md)**: Moving from classic `package:bloc` / `package:flutter_bloc` to `BlocSignal`.
- **[Riverpod Interop & Migration](./plugins/bloc-signals/skills/bloc-signals/riverpod_migration.md)**: Converting between Riverpod providers and `BlocSignal`.
- **[Universal Interoperability Guide](./plugins/bloc-signals/skills/bloc-signals/interoperability.md)**: State bridge across BLoC, Riverpod, and Provider.
- **[State Hydration](./plugins/bloc-signals/skills/bloc-signals/hydration.md)**: Persistent state storage and initial hydration semantics.
- **[DevTools Extension](./plugins/bloc-signals/skills/bloc-signals/devtools.md)**: DevTools inspector, timeline trace panel, and memory leak alerts.
- **[Static Analysis & Lints](./plugins/bloc-signals/skills/bloc-signals/lint.md)**: Analyzer rules and IDE diagnostics.
- **[OpenTelemetry Telemetry](./plugins/bloc-signals/skills/bloc-signals/otel.md)**: Distributed tracing spans and observer setup.

---

## 🤖 AI Coding Assistant Skill & Plugin

This repository includes a pre-packaged AI Agent Plugin & Skill bundle (`bloc-signals`) containing architectural best practices, lifecycle contracts, and migration guides for AI coding assistants (such as Claude Code, Antigravity, Gemini, Cursor, or Codex):

- **Skill Bundle**: [`plugins/bloc-signals/skills/bloc-signals/`](./plugins/bloc-signals/skills/bloc-signals/)
- **Marketplace Manifests**: Available via `.claude-plugin` and `.agents/plugins` marketplace definitions.
- **Validation**: Run `dart run tool/validate_agent_plugin.dart` to verify marketplace catalogs and skill bundle integrity.

---

## 📜 Credits & Acknowledgements

`BlocSignal` is heavily inspired by and builds upon the incredible work of:
- **[Felix Angelov](https://github.com/felangel)** and the original **[bloc](https://pub.dev/packages/bloc)** / **[flutter_bloc](https://pub.dev/packages/flutter_bloc)** libraries.
- **[Rody Davis](https://github.com/roddydavis)** and the **[signals](https://pub.dev/packages/signals)** library.
- **[Remi Rousselet](https://github.com/rrousselGit)** and **[Riverpod](https://riverpod.dev)**.
