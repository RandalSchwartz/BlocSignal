# `BlocSignal` v2.0 Deprecation & Compatibility Alias Roadmap

**Status:** Finalized for `2.0.0` (all `1.x` pre-2.0 dispositions locked via [#646](https://github.com/RandalSchwartz/BlocSignal/issues/646); no breaking removals in `1.x`)  
**Originating Issues:** [#629](https://github.com/RandalSchwartz/BlocSignal/issues/629) (`chore(docs,core): Canonicalize dual-name APIs across docs/skills and track v2.0 deprecation roadmap`), [#646](https://github.com/RandalSchwartz/BlocSignal/issues/646) (`chore(release): Pre-2.0 final 1.x readiness & alias deprecation checklist`)  
**Related RFCs:**
- [`bloc_signal_base_contract_rfc.md`](bloc_signal_base_contract_rfc.md) — `BlocSignalBase` contract audit, capability protocols, and Stage 4 removal plan (Epic [#632](https://github.com/RandalSchwartz/BlocSignal/issues/632))
- [`bloc_signal_zone_dispatch_rfc.md`](bloc_signal_zone_dispatch_rfc.md) — Zone dispatch context and ambient cancellation token ownership
- [`store_string_hydrate_rfc.md`](store_string_hydrate_rfc.md) — Hydration storage serialization and persistence contract

---

## 1. Purpose & SemVer Policy

`BlocSignal` follows strict semantic versioning across the `1.x` series:
- Removing any public, `@protected`, or `@internal` member, typedef, or constructor parameter is a breaking change reserved for `2.0.0`.
- Docs, skills, READMEs, website guides, and examples standardize on **one canonical spelling** for each dual-name API pair so new users encounter a single idiomatic surface.
- Compatibility aliases remain functional throughout `1.x` and are tracked below for an explicit `2.0.0` decision (`Keep Permanent`, `Evaluate for 2.0`, or `Remove in 2.0`).

---

## 2. `@Deprecated` Inventory Targeting `2.0.0`

### 2.1 `bloc_signals` (`bloc_signals/lib/src/bloc_signals_base.dart` & `cubit_signal_mixin.dart`) — 18 `BlocSignalBase` Members + `CubitSignalMixin.addError` + `MultiBlocSignalObserver`

Items 1–17 were deprecated in `#634` / `#639` as part of Epic [#632](https://github.com/RandalSchwartz/BlocSignal/issues/632) and tracked in [`bloc_signal_base_contract_rfc.md`](bloc_signal_base_contract_rfc.md). Items 18–20 were deprecated in `#646`.

| # | Symbol | Visibility | Replacement | Removal Target |
| ---: | :--- | :--- | :--- | :--- |
| 1 | `BlocSignalBase.ambientZoneBlocKey` | `static final` | `BlocSignalZoneKeys.ambientZoneBlocKey` | `2.0.0` |
| 2 | `BlocSignalBase.ambientZoneDispatchTokenKey` | `static final` | `BlocSignalZoneKeys.ambientZoneDispatchTokenKey` | `2.0.0` |
| 3 | `BlocSignalBase.ambientZoneCancellationTokenKey` | `static final` | Top-level `ambientZoneCancellationTokenKey` (`package:bloc_signals/bloc_signals.dart`) | `2.0.0` |
| 4 | `BlocSignalBase.zoneEventKey` | `@protected` getter | `EventTransitionHost.zoneEventKey` | `2.0.0` |
| 5 | `BlocSignalBase.zoneBlocKey` | `@protected` getter | `EventTransitionHost.zoneBlocKey` | `2.0.0` |
| 6 | `BlocSignalBase.zoneDispatchContextKey` | `@protected` getter | `EventTransitionHost.zoneDispatchContextKey` | `2.0.0` |
| 7 | `BlocSignalBase.handleTransition` | `@protected` method | `EventTransitionHost.handleTransition` | `2.0.0` |
| 8 | `BlocSignalBase.emitTelemetry` | `@protected` method | `TelemetryEmitter.emitTelemetry` (inside containers) or `emitContainerTelemetry` (externally) | `2.0.0` |
| 9 | `BlocSignalBase.onTelemetry` | `@protected` method | `TelemetryEmitter.onTelemetry` | `2.0.0` |
| 10 | `BlocSignalBase.createEffect` | `@protected` method | `ManagedResourceScope.createEffect` | `2.0.0` |
| 11 | `BlocSignalBase.manageResource` | `@protected` method | `ManagedResourceScope.manageResource` | `2.0.0` |
| 12 | `BlocSignalBase.manageStreamSubscription` | `@protected` method | `ManagedResourceScope.manageStreamSubscription` | `2.0.0` |
| 13 | `BlocSignalBase.manageTimer` | `@protected` method | `ManagedResourceScope.manageTimer` | `2.0.0` |
| 14 | `BlocSignalBase.registerCloseCallback` | `@internal` method | `CloseCallbackRegistry.registerCloseCallback` | `2.0.0` |
| 15 | `BlocSignalBase.onReset` | `@protected` method | `ResettableContainer.onReset` | `2.0.0` |
| 16 | `BlocSignalBase.isHistorySuppressed` | `@protected` getter | `HistorySuppressionHost.isHistorySuppressed` | `2.0.0` |
| 17 | `BlocSignalBase.runWithoutHistory` | `@protected` method | `HistorySuppressionHost.runWithoutHistory` | `2.0.0` |
| 18 | `BlocSignalBase.addError` | `@protected` method | `BlocSignalBase.emitError` (deprecated in `#646`) | `2.0.0` |
| 19 | `CubitSignalMixin.addError` | `@protected` method | `CubitSignalMixin.emitError` (deprecated in `#646`) | `2.0.0` |
| 20 | `MultiBlocSignalObserver` | `typedef` | `CompositeBlocSignalObserver` (deprecated in `#646`) | `2.0.0` |

### 2.2 `bloc_signals_replay` — 2 Constructors, 1 Typedef, and `maxHistoryLength:` Parameters

Already canonicalized across docs, skills, website, and examples. Removing the positional constructors in `2.0.0` also enables retirement/cleanup of the `prefer_named_replay_constructor` lint rule in `bloc_signals_lint/lib/src/rules/prefer_named_replay_constructor.dart`. `ReplayCubitMixin` and `maxHistoryLength:` were deprecated in `#646`, and `ReplayCubit` now mixes in `ReplayMixin` directly.

| # | Symbol | File | Deprecation Message | Removal Target |
| ---: | :--- | :--- | :--- | :--- |
| 21 | `ReplayCubit.positional` | `bloc_signals_replay/lib/src/replay_cubit.dart` | `'Use named parameter initialState: instead'` | `2.0.0` |
| 22 | `ReplayBloc.positional` | `bloc_signals_replay/lib/src/replay_bloc.dart` | `'Use named parameter initialState: instead'` | `2.0.0` |
| 23 | `ReplayCubitMixin<State>` | `bloc_signals_replay/lib/src/replay_cubit.dart` | `'Use ReplayMixin instead. Will be removed in 2.0.0.'` | `2.0.0` |
| 24 | `maxHistoryLength:` parameter (`ReplayCubit`, `ReplayCubit.positional`, `ReplayBloc`, `ReplayBloc.positional`) | `bloc_signals_replay/lib/src/replay_cubit.dart`, `replay_bloc.dart` | `'Use limit instead. Will be removed in 2.0.0.'` | `2.0.0` |

---

## 3. `1.x` Compatibility Aliases — Finalized `2.0.0` Dispositions (`#646`)

Docs, skills, website guides, and examples prefer the canonical column; the checkboxes record the finalized `2.0.0` disposition approved in [#646](https://github.com/RandalSchwartz/BlocSignal/issues/646).

| Package | Compatibility Alias | Canonical API | Location | `2.0.0` Disposition |
| :--- | :--- | :--- | :--- | :--- |
| `bloc_signals` | `stateValue` | `value` | `bloc_signals/lib/src/bloc_signals_base.dart` | [x] Keep Permanent · [ ] Evaluate for 2.0 · [ ] Remove in 2.0 (documented as permanent in `AGENTS.md` and `CONTRIBUTING.md`) |
| `bloc_signals` | `addError` | `emitError` | `bloc_signals/lib/src/bloc_signals_base.dart`, `cubit_signal_mixin.dart` | [ ] Keep Permanent · [ ] Evaluate for 2.0 · [x] Remove in 2.0 (`@Deprecated` in `1.x` via `#646`) |
| `bloc_signals` | `MultiBlocSignalObserver` | `CompositeBlocSignalObserver` | `bloc_signals/lib/src/bloc_signals_base.dart` | [ ] Keep Permanent · [ ] Evaluate for 2.0 · [x] Remove in 2.0 (`@Deprecated` in `1.x` via `#646`; remove `DocSymbol.multiBlocSignalObserver` in `website/lib/src/models/pub_api_registry.dart` in `2.0.0`) |
| `bloc_signals_replay` | `maxHistoryLength:` | `limit:` | `bloc_signals_replay/lib/src/replay_cubit.dart`, `replay_bloc.dart` | [ ] Keep Permanent · [ ] Evaluate for 2.0 · [x] Remove in 2.0 (`@Deprecated` in `1.x` via `#646`) |
| `bloc_signals_replay` | `ReplayCubitMixin<State>` | `ReplayMixin<State>` | `bloc_signals_replay/lib/src/replay_cubit.dart` | [ ] Keep Permanent · [ ] Evaluate for 2.0 · [x] Remove in 2.0 (`@Deprecated` in `1.x` via `#646`; remove `DocSymbol.replayCubitMixin` in `website/lib/src/models/pub_api_registry.dart` in `2.0.0`) |
| `bloc_signals_genui` | `A2uiMessage` | `AgentToRendererMessage` | `bloc_signals_genui/lib/bloc_signals_genui.dart` | [x] Keep Permanent · [ ] Evaluate for 2.0 · [ ] Remove in 2.0 (finalized in `#646`) |
| `bloc_signals_genui` | `A2uiClientAction` | `A2uiRendererAction` | `bloc_signals_genui/lib/bloc_signals_genui.dart` | [x] Keep Permanent · [ ] Evaluate for 2.0 · [ ] Remove in 2.0 (finalized in `#646`) |
| `bloc_signals_genui` | `A2uiClientError` | `A2uiRendererError` | `bloc_signals_genui/lib/bloc_signals_genui.dart` | [x] Keep Permanent · [ ] Evaluate for 2.0 · [ ] Remove in 2.0 (finalized in `#646`) |
| `bloc_signals_genui` | `MinimalCatalog` | `StandardCatalog` | `bloc_signals_genui/lib/src/standard_catalog.dart` | [x] Keep Permanent · [ ] Evaluate for 2.0 · [ ] Remove in 2.0 (finalized in `#646`) |
| `bloc_signals_riverpod` | `BlocSignalNotifier.cubit` | `BlocSignalNotifier.bloc` | `bloc_signals_riverpod/lib/src/riverpod_adapter.dart` | [x] Keep Permanent · [ ] Evaluate for 2.0 · [ ] Remove in 2.0 (finalized in `#646`) |
| `bloc_signals_jaspr` | `BlocSignalListenerSingleChildWidget` | Flutter-parity typedef | `bloc_signals_jaspr/lib/src/bloc_signal_listener.dart` | [x] Keep Permanent · [ ] Evaluate for 2.0 · [ ] Remove in 2.0 (intentional Flutter parity alias) |
| `bloc_signals_jaspr` | `BlocSignalProviderSingleChildWidget` | Flutter-parity typedef | `bloc_signals_jaspr/lib/src/bloc_signal_provider.dart` | [x] Keep Permanent · [ ] Evaluate for 2.0 · [ ] Remove in 2.0 (intentional Flutter parity alias) |

> **Note:** `dart:async` `sink.addError` / `controller.addError` calls in `bloc_signals_genui` docs and `examples/genui_flight_booking/` are standard Dart stream APIs, not `BlocSignalBase.addError`.

---

## 4. Transformer Surface Evaluation (`transformer:` vs `blocTransformer:`)

Unlike the redundant aliases above, `transformer:` and `blocTransformer:` accept **distinct parameter types** (`bloc_signals/lib/src/bloc_signal_mixin.dart:206-207,258` and `bloc_signals/lib/src/concurrency/event_transformers.dart:153,201-225`):

- `transformer:` accepts a 3-argument `EventTransformer<E, StateType>` (`(event, handler, emit)`).
- `blocTransformer:` accepts a 4-argument `BlocEventTransformer<E, StateType>` (`(bloc, event, handler, emit)`), where the first parameter is `BlocSignalBase<StateType> bloc`. Contextual transformers such as `bloc_signals_otel`'s `traced()` and `tracedBloc()` return `BlocEventTransformer`.
- Interop adapters:
  - `withBloc()` binds a host bloc instance to a 4-argument `BlocEventTransformer` so it can be passed to `transformer:`.
  - `.toBlocTransformer()` lifts a 3-argument `EventTransformer` into a 4-argument `BlocEventTransformer` (ignoring the host bloc argument) so it can be passed to `blocTransformer:`.

**Plan A decision for `1.x`:** Keep both parameters distinct and documented as separate surfaces (with `withBloc()` and `.toBlocTransformer()` documented once as interop adapters).

**Finalized `2.0.0` Decision (`#646`):**
- [x] Keep the ergonomic 3-arg (`transformer:`) / 4-arg (`blocTransformer:`) split in `2.0.0` rather than unifying them behind a single contextual signature.

---

## 5. Additional Pre-2.0 Release & Architecture Decisions (`#646`)

- **`bloc_signals_genui` (`## Unreleased` `#630`):** Deferred to the `2.0.0` release wave. Do not cut an intermediate `1.x` release bump for `bloc_signals_genui` ahead of `2.0.0`.
- **RFC `#626` Zone Dispatch Consolidation ([`bloc_signal_zone_dispatch_rfc.md`](bloc_signal_zone_dispatch_rfc.md)):** Adopted **Option A** for `2.0.0` — consolidate per-dispatch `Zone` keys into a single internal `DispatchContext` with a shared mutable `_Liveness` box, retire raw `Zone.current[BlocSignalZoneKeys.*]` lookups as a public contract, and expose a public scoped-dispatch helper for cross-package writers such as `bloc_signals_replay`.

---

## 6. `2.0.0` Execution Checklist

- [x] Audit downstream usage and finalize dispositions for all `Evaluate for 2.0` rows in Section 3 (`#646`).
- [x] Decide on the `transformer:` vs `blocTransformer:` unification question in Section 4 — keep the 3-arg / 4-arg split (`#646`).
- [x] Decide on RFC `#626` Zone dispatch consolidation — adopt Option A in `2.0.0` (`#646`).
- [x] Decide on `bloc_signals_genui` (`## Unreleased` `#630`) release timing — defer to the `2.0.0` release wave (`#646`).
- [ ] Remove the 18 deprecated `BlocSignalBase` members (17 capability/zone members + `addError`), `CubitSignalMixin.addError`, and `MultiBlocSignalObserver`; update `test/bloc_signals_base_allowlist_test.dart`; and migrate the 7 `BlocSignalBase/*.html` entries in `website/lib/src/models/pub_api_registry.dart` (`manageResource`, `manageStreamSubscription`, `manageTimer`, `emitTelemetry`, `blocSignalOnReset`, `blocSignalIsHistorySuppressed`, `blocSignalRunWithoutHistory`) to their capability protocol pages (`ManagedResourceScope`, `TelemetryEmitter`, `ResettableContainer`, `HistorySuppressionHost`).
- [ ] Remove `ReplayCubit.positional`, `ReplayBloc.positional`, `ReplayCubitMixin`, and `maxHistoryLength:` parameters in `bloc_signals_replay`, and retire/clean up `prefer_named_replay_constructor` (plus `ReplayCubitMixin` lint matchers) in `bloc_signals_lint`.
- [ ] Implement RFC `#626` Option A (`DispatchContext` + shared `_Liveness` box, typed accessors, and scoped-dispatch helper for `bloc_signals_replay`).
- [ ] Remove `DocSymbol.multiBlocSignalObserver` and `DocSymbol.replayCubitMixin` from `website/lib/src/models/pub_api_registry.dart` and `website/test/pub_api_registry_test.dart`.
- [ ] Include `bloc_signals_genui` `## Unreleased` (`#630`) in the `2.0.0` release wave.
