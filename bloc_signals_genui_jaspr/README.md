<table border="0">
  <tr>
    <td width="230" align="center" valign="middle">
      <img src="https://raw.githubusercontent.com/RandalSchwartz/BlocSignal/main/assets/logo.png" width="210" alt="bloc_signals_genui_jaspr" />
    </td>
    <td valign="middle">
      <h1>⚡ bloc_signals_genui_jaspr</h1>
      <p><strong><em>"With the rigor of BLoC and the flex and speed of Signals"</em></strong></p>
      <p>
        Jaspr web component bindings, HTML DOM catalog adapters, and 0ms reactive two-way data bindings
        for <a href="https://pub.dev/packages/bloc_signals_genui">bloc_signals_genui</a> and Google's
        <strong>A2UI (Agent-to-User Interface)</strong> protocol.
      </p>
    </td>
  </tr>
</table>

<p align="center">
  <a href="https://pub.dev/packages/bloc_signals_genui_jaspr/score"><img src="https://img.shields.io/pub/points/bloc_signals_genui_jaspr?color=2E8B57&label=pub%20points" alt="pub points" /></a>
  <a href="https://pub.dev/packages/bloc_signals_genui_jaspr"><img src="https://img.shields.io/pub/v/bloc_signals_genui_jaspr.svg" alt="pub package" /></a>
  <a href="https://github.com/RandalSchwartz/BlocSignal/blob/main/LICENSE"><img src="https://img.shields.io/github/license/RandalSchwartz/BlocSignal.svg" alt="license" /></a>
</p>

`bloc_signals_genui_jaspr` connects the pure-Dart `A2uiSurfaceBloc` state machine to Jaspr's web component hierarchy via `A2uiSurfaceView`, `A2uiJasprCatalog`, `A2uiComponentContext`, and standard DOM catalog components.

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

- 🎨 **`A2uiSurfaceView`**: Reactive Jaspr web component handling the complete `A2uiSurfaceState` lifecycle (`SurfaceInitial`, `SurfaceStreaming`, `SurfaceReady`, `SurfaceSubmitting`, and `SurfaceError`) with customizable builders, per-component error boundaries, and bounded per-render `maxDepth` (default `32`) / `nodeBudget` (default `1000`) guards against exponential DAG payloads.
- 🧱 **`A2uiJasprCatalog`**: Extensible component registry pre-populated with all 16 `BasicCatalog` DOM components (`Text`, `Row`, `Column`, `Card`, `Divider`, `Button`, `TextField`, `List`, `Tabs`, `Modal`, `Icon`, `Image`, `CheckBox`, `ChoicePicker`, `Slider`, and `DateTimeInput`) alongside immutable composition helpers (`copyWith`, `copyWithout`, `registerAll`). `A2uiJasprCatalog.standard(imagePolicy: ...)` enforces the shared `A2uiImageUrlPolicy` (re-exported from `bloc_signals_genui`), blocking `http://`, loopback, link-local, private/CGNAT/ULA/IPv4-compat/NAT64 networks (`allowPrivateNetworks: false`), and IPv4 SSRF parser differentials (octal, hex, shorthand, and 32-bit integer hosts) by default.
- ♿ **A2UI 1.0 Conformance (`NodeAction`, `weight`, `accessibility`, `metadata`)**: Supports `NodeAction` `functionCall` execution via `A2uiComponentContext.triggerAction()`, positive finite child `weight` (`flex-grow`) via `buildWeightedChildren`, universal `accessibility` envelopes (`hidden`, `aria-label`, `aria-description`), and component `metadata` access.
- ✅ **Reactive `CheckRule` Validation UI**: Automatically surfaces `GenericBinder` validation state (`isValid`, `validationErrors`, `validationResults`) across form inputs and disables button submissions when validation rules fail.
- ⚡ **Granular Signal Bindings & Two-Way Sync**: Each rendered component subscribes to its own resolved properties and writes two-way input mutations via `A2uiComponentContext.updateBoundValue`, updating leaf DOM elements and `A2uiSurfaceBloc` form data in 0ms on data changes without tearing down parent containers.
- 🧭 **Multi-Surface & Split-Pane Support**: Pin `A2uiSurfaceView(bloc: bloc, surfaceId: '...')` to a specific surface or omit `surfaceId` to follow `bloc.activeSurfaceId` reactively across tabs and split views.
- 🛡️ **Defensive LLM Property Coercion**: Built-in `safe_prop_parser.dart` utilities (`unwrapBinding`, `asString`, `asInt`, `asDouble`, `asBool`, `extractChildId`, `extractChildIds`, `parseSliderRange`) protect the DOM tree from malformed or stringified LLM JSON properties.

---

## 📦 Installation

Add `bloc_signals_genui_jaspr` to your Jaspr project:

```bash
dart pub add bloc_signals_genui_jaspr
```

Or declare it in your `pubspec.yaml`:

```yaml
dependencies:
  jaspr: ^0.23.1
  bloc_signals: ^1.11.0
  bloc_signals_jaspr: ^1.4.3
  bloc_signals_genui: ^2.2.2
  bloc_signals_genui_jaspr: ^2.2.3
  a2ui_core: ">=0.7.0 <0.12.0"
```

---

## 🚀 Quick Start

### Rendering an Interactive A2UI Surface

```dart
import 'package:bloc_signals_genui/bloc_signals_genui.dart';
import 'package:bloc_signals_genui_jaspr/bloc_signals_genui_jaspr.dart';
import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

// Dart 3.5+ (Standard)
class AgentSurfacePage extends StatelessComponent {
  const AgentSurfacePage({
    required this.surfaceBloc,
    super.key,
  });

  final A2uiSurfaceBloc surfaceBloc;

  @override
  Component build(BuildContext context) {
    return section(classes: 'agent-surface-page', [
      const h1([Component.text('Generative UI Surface')]),
      A2uiSurfaceView(
        bloc: surfaceBloc,
        // Enforces A2uiImageUrlPolicy (shared from bloc_signals_genui) by default.
        catalog: A2uiJasprCatalog.standard(
          imagePolicy: const A2uiImageUrlPolicy(),
        ),
      ),
    ]);
  }
}

// Dart 3.13+ (Modern Primary Constructor)
class const ModernAgentSurfacePage({
  required this.surfaceBloc,
  super.key,
}) extends StatelessComponent {
  final A2uiSurfaceBloc surfaceBloc;

  @override
  Component build(BuildContext context) {
    return section(classes: 'agent-surface-page', [
      const h1([Component.text('Generative UI Surface')]),
      A2uiSurfaceView(
        bloc: surfaceBloc,
        // Enforces A2uiImageUrlPolicy (shared from bloc_signals_genui) by default.
        catalog: A2uiJasprCatalog.standard(
          imagePolicy: const A2uiImageUrlPolicy(),
        ),
      ),
    ]);
  }
}
```

### Registering Custom Catalog Components

Extend `A2uiJasprCatalog.standard()` using `copyWith` (or `register`) to bind domain-specific A2UI components to custom Jaspr web components while reading and mutating form signals through `A2uiComponentContext`:

```dart
final customCatalog = A2uiJasprCatalog.standard().copyWith({
  'MetricBadge': (context, A2uiComponentContext componentContext) {
    final label = componentContext.props['label'] as String? ?? 'Metric';
    final value = componentContext.props['value']?.toString() ?? '0';

    return button(
      classes: 'metric-badge-btn',
      onClick: () => componentContext.dispatchAction('inspect_metric'),
      [Component.text('$label: $value')],
    );
  },
});
```

---

## 🛡️ License

MIT License. See [LICENSE](https://github.com/RandalSchwartz/BlocSignal/blob/main/LICENSE) for details.
