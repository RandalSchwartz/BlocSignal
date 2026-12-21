# Generative UI & A2UI Protocol Integration (`bloc_signals_genui`, `bloc_signals_genui_flutter` & `bloc_signals_genui_jaspr`)

[![pub package](https://img.shields.io/pub/v/bloc_signals_genui.svg)](https://pub.dev/packages/bloc_signals_genui)
[![pub points](https://img.shields.io/pub/points/bloc_signals_genui?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_genui/score)
[![pub package](https://img.shields.io/pub/v/bloc_signals_genui_flutter.svg)](https://pub.dev/packages/bloc_signals_genui_flutter)
[![pub points](https://img.shields.io/pub/points/bloc_signals_genui_flutter?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_genui_flutter/score)
[![pub package](https://img.shields.io/pub/v/bloc_signals_genui_jaspr.svg)](https://pub.dev/packages/bloc_signals_genui_jaspr)
[![pub points](https://img.shields.io/pub/points/bloc_signals_genui_jaspr?color=2E8B57&label=pub%20points)](https://pub.dev/packages/bloc_signals_genui_jaspr/score)

This document defines the architectural patterns, streaming state machine lifecycles, Flutter surface rendering, and production integration guidelines for integrating `BlocSignal` with Google's **A2UI (Agent-to-User Interface)** protocol.

---

## 📦 Installation

For pure-Dart, CLI, server, or web applications:

```bash
dart pub add bloc_signals_genui bloc_signals
```

For Flutter applications:

```bash
flutter pub add bloc_signals_genui_flutter bloc_signals_genui bloc_signals_flutter
```

For Jaspr web applications:

```bash
dart pub add bloc_signals_genui_jaspr bloc_signals_genui bloc_signals_jaspr
```

---

## 🌐 Protocol & Catalog Support (`a2ui_core: ">=0.7.0 <0.12.0"`)

`bloc_signals_genui`, `bloc_signals_genui_flutter`, and `bloc_signals_genui_jaspr` declare `a2ui_core: ">=0.7.0 <0.12.0"` (resolving `a2ui_core` `0.11.0` on Dart `3.13+` while preserving `sdk: ^3.5.0` and Flutter `>=3.24.0` compatibility on Dart `3.5`–`3.12`) and support both **A2UI v0.9** and **A2UI v1.0** wire protocols out of the box:
- **Default Catalogs**: `A2uiSurfaceBloc` registers `[StandardCatalog(), BasicCatalog.v0_9(), BasicCatalog.v1_0()]` by default, enabling seamless ingestion of legacy `minimal_catalog.json` surfaces, `v0.9` basic catalog surfaces, and `v1.0` basic catalog surfaces (including inline `components` and `dataModel` in `CreateSurfaceMessage` and `@path` data bindings).
- **Processor & Surface Model**: `A2uiSurfaceBloc.processor.model` exposes the `SurfaceGroupModel<ComponentApi>`, and `A2uiSurfaceBloc.close()` calls `processor.dispose()` to tear down the `RpcHandler` and all registered surfaces.
- **Bidirectional RPC (`RpcHandler`)**: `A2uiSurfaceBloc` wires `MessageProcessor.rpc` so agents can invoke client catalog functions via `CallRendererFunctionMessage` (emitting `RendererFunctionResponseMessage` over `outboundMessages` and `outboundListener`), and client code can call agent-side functions via `bloc.callAgentFunction(surfaceId, call, options: ...)` (awaiting `AgentFunctionResponseMessage` with timeout, error, and lifecycle cancellation safety).
- **Reactive `NodeResolver` Tree & Template `ChildList` Expansion**: `A2uiSurfaceView` mounts a `NodeResolver<ComponentApi>` over `surfaceReady.surface` when the surface's root component (`surface.rootId`, defaulting to `'root'`) is present. This expands data-driven template `ChildList` definitions (`{"componentId": "...", "path": "/items"}`) into distinct `ComponentNode` subtrees keyed by `node.instanceId` with per-item `DataContext` scoping (`node` and `dataPath` on `A2uiComponentContext`), handles `NodeState.pending`, `NodeState.cyclic`, and `NodeState.unknownType`, and falls back to heuristic root scanning for legacy unrooted surfaces.
- **`ResolvedBinding` & `WritableBinding` Unwrapping**: In `a2ui_core 0.7.0`, `GenericBinder.resolvedProps` wraps dynamic properties in `ResolvedBinding<Object?>` (or `WritableBinding<Object?>` for bound paths). `A2uiSurfaceView` and `safe_prop_parser.dart` (`unwrapBinding`, `asDouble`, `asInt`, `asString`, `asBool`, `extractChildId`, `extractChildIds`) unwrap these bindings automatically before passing property values to catalog widget builders, and `surface.resolveCatalog(component.catalog)` + `catalog.resolvedComponentSchema(component.type)` resolve component schemas per surface.
- **16 Standard `BasicCatalog` Widgets & `CheckRule` Validation UI**: `A2uiFlutterCatalog.standard()` (`registerStandardComponents`) registers 16 Material 3 builders covering `BasicCatalog` v0.9 and v1.0:
  - *Layout & Containers*: `Row` (`justify`/`mainAxisAlignment`, `align`/`crossAxisAlignment`), `Column` (`justify`/`mainAxisAlignment`, `align`/`crossAxisAlignment`), `List` (`direction`/`axis`, `align`, `children`), `Tabs` (`tabs: [{title, child}]`), `Modal` (`trigger`/`entryPointChild`, `content`/`contentChild`), `Card` (`child`, `children`, `elevation`), and `Divider` (`axis`: `horizontal` or `vertical`).
  - *Display*: `Text` (`variant`: `h1`..`h5`, `title`, `caption`, `body`, plus `style` fallback), `Icon` (maps standard A2UI icon names to `Icons.*` / `CupertinoIcons.*` and renders custom `{"svgPath": "..."}` vector paths via zero-dependency `SvgPathParser` + `CustomPaint`, with `help_outline` / `question_circle` fallback), and `Image` (`url`, `description`, `fit`, `variant` sizing, shared `A2uiImageUrlPolicy` from `bloc_signals_genui` defaulting to `https` public hosts while blocking `http://`, loopback, link-local, private/CGNAT/ULA/IPv4-compat/NAT64 networks with `allowPrivateNetworks: false`, and IPv4 SSRF parser differentials, bounded decode `cacheWidth`/`cacheHeight`, and offline `errorBuilder` fallback).
  - *Interactive Inputs & Validation*: `Button` (executes `NodeAction` closures for `functionCall` / `call` / `@call` — and non-`Map`/non-`String` fallback closures — while dispatching `Map` / `String` `event` actions directly through `SubmitAction` for form validation and single `event.context` resolution; disabled when `componentContext.isValid == false` or `enabled == false`), `TextField` (`variant`: `shortText`, `longText`, `number`, `obscured`, plus `CheckRule` `errorText`), `CheckBox` (two-way boolean binding + `CheckRule` error subtitle), `ChoicePicker` (`mutuallyExclusive` and `multipleSelection` variants, `checkbox` and `chips` styles, `filterable: true` search input, two-way binding + `CheckRule` error text), `Slider` (clamped `[min, max]` range, `steps` -> `divisions`, two-way binding + `CheckRule` error text), and `DateTimeInput` (ISO 8601 `enableDate` / `enableTime` pickers, two-way binding + `CheckRule` error text).
  - *Layout & Accessibility*: `Row` and `Column` support `justify`, `align`, and child `weight` (`Flexible(flex: weight.round().clamp(1, 1000))` in Flutter and `flex-grow` clamped to `[0.0001, 1000.0]` in Jaspr via `buildWeightedChildren`); `A2uiSurfaceView` applies the universal `accessibility` envelope (`hidden: true` -> `SizedBox.shrink()`, `label` / `description` -> `Semantics`) and exposes `A2uiComponentContext.metadata`.
  - *Two-Way Binding Helpers*: `A2uiComponentContext` exposes `isValid`, `validationErrors`, `validationResults`, `resolveBoundPath(propKey)`, and `updateBoundValue(propKey, newValue)` so interactive widgets synchronize `v0.9` `path` and `v1.0` `@path` bindings with `A2uiSurfaceBloc` in 0ms.
- **Jaspr Web Component Architecture (`bloc_signals_genui_jaspr`)**: For Jaspr web applications, `A2uiJasprCatalog.standard()` registers all 16 `BasicCatalog` web component builders (`Text`, `Row`, `Column`, `Button`, `TextField`, `Card`, `Divider`, `List`, `Tabs`, `Modal`, `Icon`, `Image`, `CheckBox`, `ChoicePicker`, `Slider`, and `DateTimeInput`) utilizing semantic HTML tags, CSS-in-Dart flexbox styles, A2UI 1.0 conformance (`NodeAction` via `triggerAction()`, child `weight` `flex-grow` via `buildWeightedChildren()`, universal `accessibility` ARIA/hidden envelope, `metadata`), and two-way reactive data binding, renderable via Jaspr's `A2uiSurfaceView` web component.

---

## 🧠 Architectural Overview

In Google's **A2UI / GenUI** streaming protocol, AI models (such as Google Gemini) stream declarative JSON component trees (surfaces, layouts, interactive forms, and buttons) via Server-Sent Events (SSE) or WebSockets.

`BlocSignal` provides the architectural spine for this flow:
1. **At the Edge (`bloc_signals_genui`)**: A pure-Dart state container (`A2uiSurfaceBloc`) buffers streaming chunks, runs concurrency transformers (`restartable()`), and maps JSON into strongly-typed component models.
2. **In the Core**: 0ms reactive form signals (`fieldSignals`) track user inputs in real time without causing parent surface re-renders.
3. **In the View (`bloc_signals_genui_flutter`)**: `A2uiSurfaceView` renders the declarative surface with `A2uiFlutterCatalog` component mappings.
4. **Upstream Action Dispatch**: Submitting forms bundles user inputs into an `A2uiActionResponse` returned to the agent tool execution pipeline.

```
┌──────────────────────────────────────────────┐
│            LLM / Streaming Backend           │
│        (SSE or WebSocket A2UI Stream)        │
└──────────────────────┬───────────────────────┘
                       │ 1. Streaming JSON Chunks
                       ▼
┌──────────────────────────────────────────────┐
│              A2uiSurfaceBloc                 │
│  - Concurrency control via restartable()     │
│  - State: SurfaceInitial -> Streaming        │
│           -> SurfaceReady -> Submitting      │
│  - Reactive activeSurfaceId ReadonlySignal   │
│  - Per-surface _surfaceVersions counters     │
│  - Bounded LRU eviction via maxSurfaces      │
│  - Bounded FIFO history: maxResponseHistory  │
└──────────────────────┬───────────────────────┘
                       │ 2. Synchronous Signals
                       ▼
┌──────────────────────────────────────────────┐
│       A2uiSurfaceView (Flutter Tree)         │
│  - Maps catalog components to widgets        │
│  - Subscribes to activeSurfaceId when null   │
│  - Error boundaries wrap unknown components  │
└──────────────────────────────────────────────┘
```

---

## 📦 Core State Machine: `A2uiSurfaceBloc`

### Surface State Lifecycle

The surface state hierarchy is modeled as a sealed class `A2uiSurfaceState`:
- **`SurfaceInitial`**: Initial blank state before any stream connection or after all surfaces are closed/reset.
- **`SurfaceStreaming`**: Chunks are actively arriving over SSE, or a surface has been created but has not yet received components.
- **`SurfaceReady`**: Surface has populated components and is interactive. Carries a per-surface monotonic `version` counter.
- **`SurfaceSubmitting`**: User triggered a form or action button. Contains the action payload and loading feedback.
- **`SurfaceError`**: Stream parsing error, missing surface target, or network failure, routed through `onError()`.

### Per-Surface Content Revisions & Reactive Navigation Coordinates
Because state updates propagate synchronously in `BlocSignal` and transitions are de-duplicated by default, `A2uiSurfaceBloc` separates **navigation coordinates** from **per-surface content revisions** (`SCAR-GENUI-7`):
- **Navigation Coordinates (`activeSurfaceId`)**: `A2uiSurfaceBloc.activeSurfaceId` exposes a `ReadonlySignal<String?>` (with `activeSurfaceIdValue` for raw `String?` access) that updates synchronously in 0ms whenever a surface is created, selected via `SelectSurface`, closed via `CloseSurface`, deleted via `DeleteSurfaceMessage`, or reset via `ResetSurface`.
- **Per-Surface Content Revisions (`_surfaceVersions`)**: Each surface tracks its own monotonic version counter in `_surfaceVersions[surfaceId]`. Content mutations (`CreateSurfaceMessage`, `UpdateComponentsMessage`, `UpdateDataModelMessage`, `UpdateFormField`, `StreamCompleted`, `CancelSubmission`, `CompleteAction`, or validation failures) increment only the targeted surface's version. Switching active surfaces via `SelectSurface` never increments any surface's version, preventing redundant `_SurfaceTreeRenderer` binder reconciliation in split-pane or tabbed views.

```dart
// SurfaceReady carries the per-surface content version
final ready = surfaceBloc.getSurfaceReady('surf_main');
final activeId = surfaceBloc.activeSurfaceId.value;
```

---

## 🎨 Flutter Rendering with `A2uiSurfaceView`

### Surface View Setup
Inject the `A2uiSurfaceBloc` via `BlocSignalProvider` and display `A2uiSurfaceView`:

```dart
BlocSignalProvider<A2uiSurfaceBloc>(
  create: (context) => A2uiSurfaceBloc(
    maxSurfaces: 10,
    maxResponseHistory: 100,
  )..add(IngestStream(stream)),
  child: Scaffold(
    body: A2uiSurfaceView(
      bloc: surfaceBloc,
      catalog: A2uiFlutterCatalog.standard(
        // Enforces https and blocks loopback, link-local, private networks,
        // and IPv4 SSRF parser differentials by default (#423, #463)
        imagePolicy: const A2uiImageUrlPolicy(),
      ),
    ),
  ),
);
```

All three `A2uiFlutterCatalog` factories (`.standard()`, `.cupertino()`, and `.adaptive()`) and `A2uiJasprCatalog.standard()` accept `imagePolicy:` (`A2uiImageUrlPolicy`, shared from `bloc_signals_genui`) to customize `allowedSchemes`, `allowLoopback`, `allowLinkLocal`, `allowPrivateNetworks`, or add a `customValidator` callback.

### Dedicated Cupertino & Adaptive Catalog Presets

In addition to the Material-styled `A2uiFlutterCatalog.standard()`, `bloc_signals_genui_flutter` provides dedicated **Cupertino** and **Adaptive** catalog presets for Apple ecosystems and cross-platform designs:

1. **Cupertino Preset (`A2uiFlutterCatalog.cupertino`)**:
   Pre-populates dedicated iOS/macOS component builders (for example `CupertinoButton`, `CupertinoTextField`, `CupertinoCard`, `CupertinoCheckbox`, `CupertinoSlidingSegmentedControl`, `CupertinoSlider`, `CupertinoDatePicker`, and hairline dividers) with zero Material dependency. Supports custom styling via `CupertinoCatalogTokens` and `CupertinoThemeData`. Safe inside pure `CupertinoApp` hierarchies.

   ```dart
   final cupertinoCatalog = A2uiFlutterCatalog.cupertino(
     tokens: const CupertinoCatalogTokens(
       primaryColor: CupertinoColors.activeBlue,
       borderRadius: BorderRadius.all(Radius.circular(12)),
     ),
   );

   CupertinoApp(
     home: CupertinoPageScaffold(
       child: A2uiSurfaceView(
         bloc: surfaceBloc,
         catalog: cupertinoCatalog,
       ),
     ),
   );
   ```

2. **Adaptive Preset (`A2uiFlutterCatalog.adaptive`)**:
   Dynamically evaluates the runtime target platform (defensively inspecting `platformOverride`, `Theme.of(context).platform`, and `defaultTargetPlatform`). Automatically renders native Cupertino widgets on iOS and macOS, while rendering standard Material 3 widgets on Android, Windows, and Linux.

   ```dart
   final adaptiveCatalog = A2uiFlutterCatalog.adaptive(
     tokens: const CupertinoCatalogTokens(
       primaryColor: CupertinoColors.activeBlue,
     ),
   );

   A2uiSurfaceView(
     bloc: surfaceBloc,
     catalog: adaptiveCatalog,
   );
   ```

### Granular Form Field Reactivity
Never rebuild the entire surface when a user types into a form input or when a single bound path in `DataModel` updates. `A2uiSurfaceView` wraps each component in a reactive `_BoundComponentWidget` subscribed to its `GenericBinder.resolvedProps` signal, updating only the affected leaf widget in 0ms while preserving ancestor-path circular reference protection.

---

## 🛡️ Defensive Invariants & Verification

1. **Uncaught Stream Errors**: Never allow stream parse exceptions to crash the UI isolate. Route them through `onError()` on `BlocSignalObserver` and transition the surface to `SurfaceError`.
2. **Defensive Property Parsing**: Component properties received from LLMs can be malformed (for example strings where integers are expected). Use defensive type coercers (`SafePropParser`) with fallback defaults.
3. **Unknown Component Graceful Fallback**: When an agent streams an unrecognized component type, render an inline fallback container rather than throwing an exception.
4. **Bounded Action Response Replay (`maxResponseHistory`)**: Buffer submitted `A2uiActionResponse` items so late-mounted listeners on `actionResponses` do not drop responses. Capacity defaults to `maxResponseHistory: 100` with FIFO eviction of the oldest entry when full (or set `maxResponseHistory: 0` to disable replay buffering while preserving live broadcast delivery).
5. **Submission Recovery & Lifecycle Completion**: Action submissions (`SubmitAction`) transition the state to `SurfaceSubmitting`. If an agent action fails, encounters a network timeout, or completes without streaming a new UI tree, the surface must transition back to `SurfaceReady` via `CancelSubmission({String? error, String? surfaceId})` or `CompleteAction({String? error, String? surfaceId})`. This dismisses the `ModalBarrier` overlay, preserves all active form inputs and component models, sets `isValid: false`, and renders error notifications via `validationErrorsBuilder`.
6. **Multi-Surface Navigation, Split-Pane Isolation & Bounded LRU Eviction (`SCAR-GENUI-7`)**: An agent may stream multiple distinct surfaces (for example conversational sidebars, main content panes, or modal sheets) over the same connection. Surfaces register dynamically in `availableSurfaceIds`.
   - Dispatch `SelectSurface({required String surfaceId})` (or call `componentContext.selectSurface(id)` / `adapter.selectSurface(id)`) to switch `bloc.activeSurfaceId` synchronously without incrementing surface content versions.
   - Pass `surfaceId:` to `A2uiSurfaceView(bloc: bloc, surfaceId: '...')` to pin a viewport to a specific surface in split panes or tabs; when `surfaceId` is `null`, `A2uiSurfaceView` automatically subscribes to `bloc.activeSurfaceId`.
   - Dispatch `CloseSurface({required String surfaceId})` (or call `componentContext.closeSurface([id])` / `adapter.closeSurface(id)`) or ingest wire-level `DeleteSurfaceMessage` to evict a surface, prune its `_responseHistory`, `_surfaceVersions`, and LRU entries, and automatically promote the most-recently-accessed surviving surface.
   - Pass `maxSurfaces:` to `A2uiSurfaceBloc(maxSurfaces: k)` to configure LRU eviction of inactive surfaces (defaults to `A2uiSurfaceBloc.defaultMaxSurfaces` = `20`; pass `maxSurfaces: null` to explicitly opt out).
7. **Zero-Chunk Stream Aborts & Dangling Turn Prevention (`SCAR-GENUI-3`)**: In conversational LLM architectures, an optimistic user turn is added to chat history before initiating the streaming request. If the stream fails or disconnects before any chunks arrive (`chunkCount == 0`), the client must transactionally roll back / prune the optimistic user message from chat history. Failing to prune leaves two consecutive user turns in history on retry, which strictly violates the turn-alternation schemas of Google Generative AI and Firebase AI/Genkit, throwing `INVALID_ARGUMENT: Consecutive user turns are not allowed`.
8. **Form Validation Pattern Bounds & ReDoS Protection (`SCAR-GENUI-10`, `Issue #472`)**: `A2uiSurfaceBloc._validateForm` enforces `A2uiSurfaceBloc.maxValidationPatternLength` (`256` characters) and `A2uiSurfaceBloc.maxValidationInputLength` (`2048` characters), rejects nested quantifiers, overlapping quantified alternations, backreferences (`\1`–`\9`, `\k<...>`), quantifiers inside/on lookarounds, and overlapping adjacent unbounded quantifiers (even across unquantified/nullable groups or zero-width assertions) in $O(M)$ time before compiling `RegExp`, and bounds the static regex cache by both entry count (`100`) and total character budget (`16384`). Pass `patternValidator:` to `A2uiSurfaceBloc(...)` to customize or override pattern acceptance per instance.
9. **Render Depth & Node Budget Guards (`Issue #415`)**: Both Flutter and Jaspr `A2uiSurfaceView` enforce per-render `maxDepth` (default `A2uiSurfaceView.defaultMaxDepth` = `32`) and `nodeBudget` (default `A2uiSurfaceView.defaultNodeBudget` = `1000`) alongside `ancestorPath` cycle detection, rendering localized fallback error widgets/components when exceeded to prevent exponential DAG fan-out or stack exhaustion.
10. **Reserved Component Key & Non-Finite Numeric Guards (`Issue #424`, `Issue #472`)**: `A2uiSurfaceBloc._normalizeComponentMap` merges flattened `properties` underneath top-level component fields (`{...props, ...copy}`) so nested `properties` cannot overwrite reserved structural keys (`id`, `type`, `component`, `child`, `children`, `checks`). Furthermore, `_coerceInt` and `safe_prop_parser.dart` (`asDouble`, `asInt`) reject non-finite numbers (`NaN`, `Infinity`, `-Infinity`) and their string representations, falling back to safe defaults, while `parseSliderRange` clamps Material, Cupertino, and Jaspr `Slider` `min`/`max` bounds to `[-1e12, 1e12]` (falling back to `[0.0, 100.0]` on invalid/non-finite spans) and caps `steps`/`divisions` to `[1, 1000]`.
11. **Image URL Policy, Decode Bounds & Jaspr CSS Allowlisting (`Issue #423`, `Issue #425`, `Issue #463`)**: `A2uiImageUrlPolicy` lives in `bloc_signals_genui` (re-exported by both `bloc_signals_genui_flutter` and `bloc_signals_genui_jaspr`) and is enforced by default in Material, Cupertino, and Jaspr `buildA2uiImage` (blocking non-HTTPS schemes, loopback hosts, link-local metadata ranges such as `169.254.0.0/16`, private/CGNAT/ULA/NAT64 ranges unless `allowPrivateNetworks: true`, and IPv4 SSRF parser differentials such as octal, shorthand, hex, and 32-bit integer literals). `bloc_signals_genui_flutter` also caps `Image.network` decode dimensions via DPR-scaled `cacheWidth`/`cacheHeight`, and `bloc_signals_genui_jaspr`'s `buildA2uiButton` allowlists `variant` (`'borderless'` vs `'primary'`) before interpolating into DOM CSS class names.
12. **Ingestion Budgets & Default Graph Validation (`Issue #472`)**: `A2uiSurfaceBloc` defaults `validationConfig` to `ValidationConfig.relaxed` (pass `validationConfig: null` to opt out) and enforces `maxChunkLength` (default `1048576` characters), `maxMessagesPerBatch` (default `256` messages), and `maxComponentsPerSurface` (default `2000` components), transitioning cleanly to `SurfaceError` when exceeded.
13. **Local `functionCall` Operational Telemetry (`Issue #445`, `Issue #514`)**: When `SubmitAction` or a `NodeResolver`-bound `NodeAction` (`A2uiComponentContext.triggerAction`) targets a local `functionCall`, `call`, or `@call` action, `A2uiSurfaceBloc` evaluates or records it via `recordFunctionCallTelemetry` without transitioning to `SurfaceSubmitting` and emits `'function_call_evaluated'` via `emitTelemetry` (guarded by `!isClosed && !_isClosing`) with `surface_id`, `source_component_id`, optional `call` (from `call` or `@call`), `latency_ms`, `status` (`'ok'` or `'error'`), and `error_type` (on failure), omitting `args` and raw error messages.

---

## 🔄 Zero-Chunk LLM Stream Error Handling & History Rollback

### The Dangling User Turn Tripwire

In modern conversational generative UI applications (for example using Google Gemini via `google_generative_ai`, Firebase AI / Genkit, or Anthropic Claude), dialog turns strictly alternate between `user` and `model`/`assistant`. 

To provide instantaneous visual feedback, applications optimistically append the user message to their local chat history state before awaiting the streaming LLM response:

```dart
// 1. Optimistic append
final userMessage = ChatMessage.user(prompt);
emit(state.copyWith(messages: [...state.messages, userMessage]));

// 2. Stream generation
final stream = geminiModel.generateContentStream(prompt);
surfaceBloc.add(IngestStream(stream));
```

### The Failure Mode: Consecutive User Turns

If the network connection drops, API credentials fail, or rate limits trigger **before any chunks arrive** (`chunkCount == 0`), no model/assistant response is ever generated.

If the application fails to prune the unfulfilled user message, the local history state retains a trailing user message. When the user taps a "Retry" button or sends another message, a second user message is appended consecutively:

```
Turn 1: user: "Find flights to Tokyo" (failed before any chunks arrived)
Turn 2: user: "Find flights to Tokyo" (retry)
```

Sending this payload to Google Generative AI or Firebase Genkit triggers an immediate fatal argument rejection:

```text
INVALID_ARGUMENT: Consecutive user turns are not allowed
```

### Transactional Rollback Pattern

While `A2uiSurfaceBloc` deliberately remains decoupled from vendor LLM SDKs and chat history persistence (the spine), the edge/repository layer (the periphery) must guard against zero-chunk failures using a transactional rollback pattern:

```dart
Future<void> sendPrompt(String prompt) async {
  final userMsg = ChatMessage.user(prompt);
  
  // 1. Optimistically append user message
  emit(state.copyWith(
    messages: [...state.messages, userMsg],
    isStreaming: true,
  ));

  var chunkCount = 0;
  try {
    final rawStream = llmService.streamA2ui(prompt);
    
    // 2. Monitor chunk arrival count
    final monitoredStream = rawStream.transform(
      StreamTransformer<Map<String, dynamic>,
          Map<String, dynamic>>.fromHandlers(
        handleData: (chunk, sink) {
          chunkCount++;
          sink.add(chunk);
        },
        handleError: (error, stackTrace, sink) {
          sink.addError(error, stackTrace);
        },
      ),
    );

    final doneCompleter = Completer<A2uiSurfaceState>();
    final disposeSub = surfaceBloc.state.subscribe((s) {
      if ((s is SurfaceReady || s is SurfaceError) &&
          !doneCompleter.isCompleted) {
        doneCompleter.complete(s);
      }
    });

    try {
      surfaceBloc.add(IngestStream(monitoredStream));
      final finalState = await doneCompleter.future;

      // 3. Rollback guard on zero-chunk stream abort
      if (finalState is SurfaceError && chunkCount == 0) {
        emit(state.copyWith(
          messages: List<ChatMessage>.from(state.messages)..remove(userMsg),
          isStreaming: false,
          error: 'Streaming failed before response started. Please retry.',
        ));
        return;
      }

      emit(state.copyWith(isStreaming: false));
    } finally {
      disposeSub();
    }
  } catch (error) {
    if (chunkCount == 0) {
      // Transactionally prune dangling user turn
      emit(state.copyWith(
        messages: List<ChatMessage>.from(state.messages)..remove(userMsg),
        isStreaming: false,
        error: error.toString(),
      ));
    }
  }
}
```

By ensuring the dangling user turn is pruned if zero chunks were delivered, subsequent retries seamlessly append a single user turn, preserving strict turn alternation.
