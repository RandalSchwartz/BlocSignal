# `BlocSignal` v2.0 Deprecation & Compatibility Alias Roadmap

**Status:** Active tracking document (no breaking removals in `1.x`)  
**Originating Issue:** [#629](https://github.com/RandalSchwartz/BlocSignal/issues/629) (`chore(docs,core): Canonicalize dual-name APIs across docs/skills and track v2.0 deprecation roadmap`)  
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

## 2. Pre-Existing `@Deprecated` Inventory (19 Symbols Targeting `2.0.0`)

### 2.1 `BlocSignalBase` (`bloc_signals/lib/src/bloc_signals_base.dart`) — 17 Members

Deprecated in `#634` / `#639` as part of Epic [#632](https://github.com/RandalSchwartz/BlocSignal/issues/632) and tracked in [`bloc_signal_base_contract_rfc.md`](bloc_signal_base_contract_rfc.md).

| # | Symbol | Line | Visibility | Replacement | Removal Target |
| ---: | :--- | ---: | :--- | :--- | :--- |
| 1 | `ambientZoneBlocKey` | 372 | `static final` | `BlocSignalZoneKeys.ambientZoneBlocKey` | `2.0.0` |
| 2 | `ambientZoneDispatchTokenKey` | 384 | `static final` | `BlocSignalZoneKeys.ambientZoneDispatchTokenKey` | `2.0.0` |
| 3 | `ambientZoneCancellationTokenKey` | 395 | `static final` | Top-level `ambientZoneCancellationTokenKey` (`package:bloc_signals/bloc_signals.dart`) | `2.0.0` |
| 4 | `zoneEventKey` | 403 | `@protected` getter | `EventTransitionHost.zoneEventKey` | `2.0.0` |
| 5 | `zoneBlocKey` | 410 | `@protected` getter | `EventTransitionHost.zoneBlocKey` | `2.0.0` |
| 6 | `zoneDispatchContextKey` | 419 | `@protected` getter | `EventTransitionHost.zoneDispatchContextKey` | `2.0.0` |
| 7 | `handleTransition` | 436 | `@protected` method | `EventTransitionHost.handleTransition` | `2.0.0` |
| 8 | `emitTelemetry` | 482 | `@protected` method | `TelemetryEmitter.emitTelemetry` (inside containers) or `emitContainerTelemetry` (externally) | `2.0.0` |
| 9 | `onTelemetry` | 495 | `@protected` method | `TelemetryEmitter.onTelemetry` | `2.0.0` |
| 10 | `createEffect` | 517 | `@protected` method | `ManagedResourceScope.createEffect` | `2.0.0` |
| 11 | `manageResource` | 556 | `@protected` method | `ManagedResourceScope.manageResource` | `2.0.0` |
| 12 | `manageStreamSubscription` | 580 | `@protected` method | `ManagedResourceScope.manageStreamSubscription` | `2.0.0` |
| 13 | `manageTimer` | 606 | `@protected` method | `ManagedResourceScope.manageTimer` | `2.0.0` |
| 14 | `registerCloseCallback` | 617 | `@internal` method | `CloseCallbackRegistry.registerCloseCallback` | `2.0.0` |
| 15 | `onReset` | 630 | `@protected` method | `ResettableContainer.onReset` | `2.0.0` |
| 16 | `isHistorySuppressed` | 639 | `@protected` getter | `HistorySuppressionHost.isHistorySuppressed` | `2.0.0` |
| 17 | `runWithoutHistory` | 651 | `@protected` method | `HistorySuppressionHost.runWithoutHistory` | `2.0.0` |

### 2.2 `bloc_signals_replay` — 2 Constructors

Already canonicalized across docs, skills, website, and examples. Removing these constructors in `2.0.0` also enables retirement/cleanup of the `prefer_named_replay_constructor` lint rule in `bloc_signals_lint/lib/src/rules/prefer_named_replay_constructor.dart`.

| # | Symbol | File & Line | Deprecation Message | Removal Target |
| ---: | :--- | :--- | :--- | :--- |
| 18 | `ReplayCubit.positional` | `bloc_signals_replay/lib/src/replay_cubit.dart:51-52` | `'Use named parameter initialState: instead'` | `2.0.0` |
| 19 | `ReplayBloc.positional` | `bloc_signals_replay/lib/src/replay_bloc.dart:71-72` | `'Use named parameter initialState: instead'` | `2.0.0` |

---

## 3. Un-Deprecated `1.x` Compatibility Aliases

These symbols are **not** currently annotated with `@Deprecated`. Docs, skills, website guides, and examples prefer the canonical column; the checkboxes record the current `2.0.0` disposition.

| Package | Compatibility Alias | Canonical API | Location | `2.0.0` Disposition |
| :--- | :--- | :--- | :--- | :--- |
| `bloc_signals` | `stateValue` | `value` | `bloc_signals/lib/src/bloc_signals_base.dart:358` | [x] Keep Permanent · [ ] Evaluate for 2.0 · [ ] Remove in 2.0 (documented as permanent in `AGENTS.md` and `CONTRIBUTING.md`) |
| `bloc_signals` | `addError` | `emitError` | `bloc_signals/lib/src/bloc_signals_base.dart:462` | [ ] Keep Permanent · [x] Evaluate for 2.0 · [ ] Remove in 2.0 (classic BLoC protocol parity) |
| `bloc_signals` | `MultiBlocSignalObserver` | `CompositeBlocSignalObserver` | `bloc_signals/lib/src/bloc_signals_base.dart:276` | [ ] Keep Permanent · [x] Evaluate for 2.0 · [ ] Remove in 2.0 (also retains `DocSymbol.multiBlocSignalObserver` in `website/lib/src/models/pub_api_registry.dart` for existing links) |
| `bloc_signals_replay` | `maxHistoryLength:` | `limit:` | `bloc_signals_replay/lib/src/replay_cubit.dart:40,44,55,59; replay_bloc.dart:60,64,75,79` | [ ] Keep Permanent · [x] Evaluate for 2.0 · [ ] Remove in 2.0 (constructor fallback `limit ?? maxHistoryLength`) |
| `bloc_signals_replay` | `ReplayCubitMixin<State>` | `ReplayMixin<State>` | `bloc_signals_replay/lib/src/replay_cubit.dart:325` | [ ] Keep Permanent · [x] Evaluate for 2.0 · [ ] Remove in 2.0 (also retains `DocSymbol.replayCubitMixin` in `website/lib/src/models/pub_api_registry.dart:275-279` for existing links) |
| `bloc_signals_genui` | `A2uiMessage` | `AgentToRendererMessage` | `bloc_signals_genui/lib/bloc_signals_genui.dart:86` | [ ] Keep Permanent · [x] Evaluate for 2.0 · [ ] Remove in 2.0 |
| `bloc_signals_genui` | `A2uiClientAction` | `A2uiRendererAction` | `bloc_signals_genui/lib/bloc_signals_genui.dart:99` | [ ] Keep Permanent · [x] Evaluate for 2.0 · [ ] Remove in 2.0 |
| `bloc_signals_genui` | `A2uiClientError` | `A2uiRendererError` | `bloc_signals_genui/lib/bloc_signals_genui.dart:110` | [ ] Keep Permanent · [x] Evaluate for 2.0 · [ ] Remove in 2.0 |
| `bloc_signals_genui` | `MinimalCatalog` | `StandardCatalog` | `bloc_signals_genui/lib/src/standard_catalog.dart:10` | [ ] Keep Permanent · [x] Evaluate for 2.0 · [ ] Remove in 2.0 |
| `bloc_signals_riverpod` | `BlocSignalNotifier.cubit` | `BlocSignalNotifier.bloc` | `bloc_signals_riverpod/lib/src/riverpod_adapter.dart:335` | [ ] Keep Permanent · [x] Evaluate for 2.0 · [ ] Remove in 2.0 |
| `bloc_signals_jaspr` | `BlocSignalListenerSingleChildWidget` | Flutter-parity typedef | `bloc_signals_jaspr/lib/src/bloc_signal_listener.dart:39` | [x] Keep Permanent · [ ] Evaluate for 2.0 · [ ] Remove in 2.0 (intentional Flutter parity alias) |
| `bloc_signals_jaspr` | `BlocSignalProviderSingleChildWidget` | Flutter-parity typedef | `bloc_signals_jaspr/lib/src/bloc_signal_provider.dart:81` | [x] Keep Permanent · [ ] Evaluate for 2.0 · [ ] Remove in 2.0 (intentional Flutter parity alias) |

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

**`2.0.0` Evaluation Item:**
- [ ] Evaluate whether `2.0.0` should unify event transformers behind a single contextual signature (passing `BlocSignalBase` or a context object) or keep the ergonomic 3-arg / 4-arg split.

---

## 5. `2.0.0` Execution Checklist

- [ ] Audit downstream usage and finalize dispositions for all `Evaluate for 2.0` rows in Section 3.
- [ ] Decide on the `transformer:` vs `blocTransformer:` unification question in Section 4.
- [ ] Remove the 17 deprecated `BlocSignalBase` members, update `test/bloc_signals_base_allowlist_test.dart`, and migrate the 7 `BlocSignalBase/*.html` entries in `website/lib/src/models/pub_api_registry.dart:44-95` (`manageResource`, `manageStreamSubscription`, `manageTimer`, `emitTelemetry`, `blocSignalOnReset`, `blocSignalIsHistorySuppressed`, `blocSignalRunWithoutHistory`) to their capability protocol pages (`ManagedResourceScope`, `TelemetryEmitter`, `ResettableContainer`, `HistorySuppressionHost`).
- [ ] Remove `ReplayCubit.positional` and `ReplayBloc.positional` and retire/clean up `prefer_named_replay_constructor` in `bloc_signals_lint`.
- [ ] Update `website/lib/src/models/pub_api_registry.dart` and `website/test/pub_api_registry_test.dart` if `MultiBlocSignalObserver` or `ReplayCubitMixin` is removed.
