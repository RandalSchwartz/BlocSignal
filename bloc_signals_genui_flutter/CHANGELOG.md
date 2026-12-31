# Changelog

All notable changes to `bloc_signals_genui_flutter` will be documented in this file.

## Unreleased

- **Dependencies**: Bump `bloc_signals` constraint from `^1.11.0` to `^1.12.0` (#642).

## 2.2.4

- **Dependencies**: Bump `bloc_signals_genui` to `^2.2.2`.
- **Dependencies**: Widen `a2ui_core` constraint from `^0.7.0` to `">=0.7.0 <0.12.0"` to support `a2ui_core` `0.11.0` on Dart `3.13+` (recovering 10 pub.dev points) while preserving `sdk: ^3.5.0` and Flutter `>=3.24.0` compatibility (#614).
- **Fix (genui_flutter)**: Read `@accessibility` before falling back to bare `accessibility` in `A2uiSurfaceView._applyAccessibilityEnvelope` for compatibility with `a2ui_core` `0.8.0+` v1.0 envelope normalization (#614).

## 2.2.3

- **Dependencies**: Bump `bloc_signals_flutter` to `^1.7.0`.

## 2.2.2

- **Dependencies**: Bump `bloc_signals_flutter` to `^1.6.3`.
- **Dependencies**: Bump `bloc_signals_flutter` constraint to `^1.6.2` (#593).

## 2.2.1
- **Dependencies**: Align intra-workspace `bloc_signals*` dependency constraints to current workspace floors (#561).
- **Fix (genui_flutter)**: Dispatch `_dispatchParsedAction(modelAction)` without also invoking `rawAction()` for non-`functionCall` `NodeAction` `Map` / `String` actions in `A2uiComponentContext.triggerAction`, and reset `_isSelfRebuild` in `_ResolvedNodeWidgetState.didUpdateWidget` so parent surface render passes enforce the shared `nodeBudget` (#559).

## 2.2.0

- **Dependencies**: Bump `bloc_signals_genui` to `^2.2.0`.

- **Feat (genui_flutter)**: Bridge `function_call_evaluated` operational telemetry for `NodeAction`-bound `functionCall`, `call`, and `@call` buttons in `A2uiComponentContext.triggerAction` (#514).
- **Fix (genui_flutter)**: Bound numeric props (`elevation`, `thickness`, `height`, `width`, `size`, `weight`) and `TextField` `maxLength`; enforce `SvgPathParser` length, command-count, and coordinate-range limits; guard `CupertinoChoicePicker` and `CupertinoTabs` against degenerate option/tab counts; isolate modal render budgets via `buildIsolatedChild`; and catch `NodeAction` `Future` `Exception` rejections in `triggerAction` (#478).

## 2.1.2

- **Fix (genui_flutter)**: Re-export shared hardened `A2uiImageUrlPolicy` from `bloc_signals_genui` for SSRF parser-differential and private/CGNAT/ULA/NAT64 range protection (#463).
- **Fix (genui_flutter)**: Clamp Material and Cupertino `Slider` `min`/`max` bounds to `[-1e12, 1e12]` with finite-span fallback `[0.0, 100.0]` and cap `divisions` to `[1, 1000]` via shared `parseSliderRange` helper (#472).
- **Dependencies**: Bump `bloc_signals_genui` to `^2.1.0`.

## 2.1.1

- **Fix (genui_flutter)**: Silence Flutter 3.47+/3.50 `deprecated_member_use` lints on `package:flutter/material.dart` and `package:flutter/cupertino.dart` imports to preserve `sdk: ^3.5.0` and Flutter `>=3.24.0` compatibility while maintaining 160/160 pub points.

## 2.1.0

- **Feat (genui_flutter)**: Enforce `Image.network` URL scheme/host policy via `A2uiImageUrlPolicy` and bound decode `cacheWidth`/`cacheHeight` (#423).
- **Fix (genui_flutter)**: Guard `asDouble` and `asInt` in `safe_prop_parser.dart` against non-finite numeric and string inputs (`NaN`, `Infinity`, `-Infinity`), falling back to `defaultValue` (#424).
- **Dependencies**: Bump `bloc_signals_genui` dependency constraint to `^2.0.2`.

## 2.0.1

- **Fix (genui_flutter)**: Enforce per-render tree depth (`maxDepth`, defaulting to `A2uiSurfaceView.defaultMaxDepth` = `32`) and total node budget (`nodeBudget`, defaulting to `A2uiSurfaceView.defaultNodeBudget` = `1000`) in `A2uiSurfaceView`, rendering localized fallback widgets when exceeded and disambiguating duplicate sibling component keys in DAG payloads (#415).
- **Dependencies**: Bump `bloc_signals_genui` dependency constraint to `^2.0.1`.

## 2.0.0

- **BREAKING (genui_flutter)**: Upgrade `a2ui_core` to `^0.7.0` and `bloc_signals_genui` to `^2.0.0` (#434).
- **Feat (genui_flutter)**: Add A2UI 1.0 conformance across Material and Cupertino catalogs: `Button` `NodeAction` closure execution with `CheckRule` gating, `Row`/`Column` weighted `Flexible` children (`buildWeightedChildren`) and `stretch` alignment, `Slider.steps` (`divisions`), `ChoicePicker.filterable` search filtering, zero-dependency `SvgPathParser` (`{"svgPath": "..."}`) vector `Icon` rendering, `A2uiSurfaceView` universal `accessibility` (`hidden`, `label`, `description`) envelope, `A2uiComponentContext.metadata`, and `asBool` `coerceDynamicBoolean` parity (#435).
- **Dependencies**: Bump `a2ui_core` dependency constraint to `^0.7.0` (#434).
- **Dependencies**: Bump `bloc_signals_genui` dependency constraint to `^2.0.0`.

## 1.1.0

- **Refactor (genui_flutter)**: Simplify platform resolution in isCupertinoPlatform to Theme.of (#396).
- **Feat (genui_flutter)**: Dedicated Cupertino and Adaptive catalog presets for iOS/macOS generative UI surfaces (#260).

## 1.0.0

- **Milestone**: Stable 1.0.0 release of `bloc_signals_genui_flutter`.
- **Dependencies**: Bump `bloc_signals_genui` dependency constraint to `^1.0.0`.
- **Feat (genui_flutter)**: Integrate `a2ui_core` `0.3.0` `NodeResolver<ComponentApi>` into `A2uiSurfaceView` for reactive component tree rendering, data-driven template `ChildList` expansion (`{componentId, path}`), `NodeState` handling (`resolved`, `pending`, `cyclic`, `unknownType`), scoped `ComponentNode` and `dataPath` bindings on `A2uiComponentContext`, and `ComponentNode.instanceId` extraction in `safe_prop_parser.dart` (#370).
- **Feat (genui_flutter)**: Expand `A2uiFlutterCatalog.standard()` (`registerStandardComponents`) to 16 `BasicCatalog` v0.9/v1.0 widgets (`List`, `Tabs`, `Modal`, `Icon`, `Image`, `CheckBox`, `ChoicePicker`, `Slider`, and `DateTimeInput` alongside enhanced `Row`, `Column`, `Text`, `Divider`, `Card`, `TextField`, and `Button`), add dual spec/ergonomic layout and typography properties (`justify`, `align`, `axis`, `variant`), add `asBool` in `safe_prop_parser.dart`, and surface `CheckRule` validation state (`isValid`, `validationErrors`, `validationResults`, `resolveBoundPath`, `updateBoundValue`) on `A2uiComponentContext` (#369).
- **Feat (genui_flutter)**: Upgrade to `a2ui_core: ^0.3.0`, resolve per-component catalogs via `surface.resolveCatalog` and `catalog.resolvedComponentSchema` in `A2uiSurfaceView`, unwrap `ResolvedBinding` and `WritableBinding` values in `A2uiSurfaceView`, `safe_prop_parser.dart`, `A2uiText`, and `A2uiTextField`, and support v1.0 `@path` two-way bindings in `A2uiTextField` (#368).

## 0.1.1

- **Feat (genui_flutter)**: Upgrade to `a2ui_core: ^0.3.0`, resolve per-component catalogs via `surface.resolveCatalog` and `catalog.resolvedComponentSchema` in `A2uiSurfaceView`, unwrap `ResolvedBinding` and `WritableBinding` values in `A2uiSurfaceView`, `safe_prop_parser.dart`, `A2uiText`, and `A2uiTextField`, and support v1.0 `@path` two-way bindings in `A2uiTextField` (#368).
- **Dependencies**: Bump `a2ui_core` dependency constraint to `^0.3.0` (#368).
- **Dependencies**: Align intra-workspace `bloc_signals` dependency constraint to `^1.5.0` (#334).
- **Docs (genui_flutter)**: Document intentional `on Object catch` component isolation boundary in `A2uiSurfaceView` (#340).
- **Fix (genui_flutter)**: Wrapped per-component rendering in `_SurfaceTreeRenderer` inside reactive `_BoundComponentWidget` instances subscribed to `binder.resolvedProps` with ancestor-path circular reference protection, enabling granular leaf component rebuilds when `DataModel` bindings update directly (#321).
- Decoupled active surface viewport observation and added surface closure helpers (#292):
  - Updated `A2uiSurfaceView` (when `surfaceId == null`) to reactively subscribe to `bloc.activeSurfaceId` and rebind cleanly in `didUpdateWidget`, enabling instant tab switching and split-pane isolation without synthetic version bumps or redundant `_SurfaceTreeRenderer` binder reconciliation.
  - Added `closeSurface([String? targetSurfaceId])` on `A2uiComponentContext` to dispatch `CloseSurface` for the current or targeted surface.
  - Added `selectSurface(String surfaceId)` and `closeSurface(String surfaceId)` on `GenUiControllerAdapter`.
- Added multi-surface navigation and concurrent targeted rendering support (#283):
  - Added optional `surfaceId` parameter to `A2uiSurfaceView` enabling targeted rendering of specific surfaces independently of the globally active surface (supporting split views, tabs, and PageViews).
  - Added `selectSurface(String targetSurfaceId)` helper on `A2uiComponentContext` allowing catalog components (for example tab buttons or links) to switch active surfaces.
- Added action submission recovery and error presentation (#284):
  - Added `cancelSubmission({String? error})` and `completeAction({String? error})` convenience methods on `A2uiComponentContext`.
  - Dismissed `ModalBarrier` overlay automatically upon submission cancellation or completion.
  - Added `validationErrorsBuilder` property to `A2uiSurfaceView` with a default Material error banner when validation errors are present.
- Added declarative composition methods to `A2uiFlutterCatalog` (#285):
  - `copyWith(Map<String, A2uiComponentWidgetBuilder> builders)` for extending or overriding component builders with isolated copies.
  - `copyWithout(Iterable<String> typesToRemove)` for pruning unwanted or restricted component types.
  - `registerAll(Map<String, A2uiComponentWidgetBuilder> builders)` for bulk builder registration.
  - `registeredTypes` getter exposing all currently registered component type names.
- Remediated defensive parsing and error boundaries (#269):
  - Added `safe_prop_parser.dart` (`asDouble`, `asInt`, `asString`, `extractChildId`, `extractChildIds`) for robust handling of dynamic LLM JSON properties.
  - Wrapped `A2uiSurfaceView` component rendering in safe error boundary fallback widgets.
  - Upgraded widget models (`A2uiButton`, `A2uiCard`, `A2uiColumn`, `A2uiRow`, `A2uiTextField`, `A2uiDivider`) to tolerate stringified numeric inputs and object-shaped child IDs.

## 0.1.0

- Initial release of `bloc_signals_genui_flutter`.
- Flutter catalog widgets for standard A2UI primitives (`A2uiButton`, `A2uiCard`, `A2uiColumn`, `A2uiDivider`, `A2uiRow`, `A2uiText`, `A2uiTextField`).
- Declarative `A2uiSurfaceView` widget with animated component transitions.
- Synchronous two-way data binding and form state propagation.
