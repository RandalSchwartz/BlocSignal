# `BlocSignalBase` Contract Audit & Slimming RFC

**Status:** Research complete; staged implementation tracked in Epic [#632](https://github.com/RandalSchwartz/BlocSignal/issues/632)  
**Originating Research Issue:** [#627](https://github.com/RandalSchwartz/BlocSignal/issues/627) (`research(bloc_signals): Slim BlocSignalBase by decoupling satellite-package coordination hooks`)  
**Cross-Monorepo Roadmap:** [`v2_0_deprecation_roadmap.md`](v2_0_deprecation_roadmap.md)

---

## 1. Executive Summary

`BlocSignalBase` (`bloc_signals/lib/src/bloc_signals_base.dart:317-574`) currently declares **30 members** (1 constructor, 4 static fields, and 25 instance members). Over time, it has absorbed responsibilities beyond the core state-container contract: compatibility aliases, ambient zone and dispatch plumbing, managed resource lifecycle helpers, telemetry hooks, and satellite-package coordination hooks (`onReset`, `isHistorySuppressed`, `runWithoutHistory`).

Because Dart's library `hide` combinator filters only **top-level library exports** and not class members, removing any public, `@protected`, or `@internal` instance or static member from `BlocSignalBase` is a **breaking change** for `1.x` SemVer. By contrast, library-private members (underscore-prefixed, such as `_defaultZoneDispatchContextKey`) are excluded from the public API surface and `1.x` SemVer breaking-change constraint, and may be moved or removed internally without deprecation.

This RFC establishes a **staged migration path**:
1. Add segregated capability protocols in `1.x` without removing any existing public, `@protected`, or `@internal` member.
2. Audit remaining workspace packages, migrate satellites to the new protocols, and mark earmarked `BlocSignalBase` members `@Deprecated`.
3. Add repository documentation and an automated allowlist contract test to prevent silent re-expansion.
4. Remove the deprecated members in `2.0`, leaving a lean core contract.

### Correction to Issue #627

- `describeState` is **not** declared on `BlocSignalBase`. It lives on `CubitSignalMixin` (`bloc_signals/lib/src/cubit_signal_mixin.dart:498`, called in `toString()` at line `503`).

---

## 2. Related Top-Level Exports & Declarations

In `bloc_signals/lib/bloc_signals.dart`:

- `export 'src/bloc_signals_base.dart' hide ZoneDispatchContext, reportContainerError;` (lines `16-17`)
- `export 'src/concurrency/cancellation_token.dart' hide CancellationTokenSlot;` (line `20`)

Related top-level declarations in `bloc_signals/lib/src/bloc_signals_base.dart`:

| Declaration | Line | Visibility | Notes |
| :--- | ---: | :--- | :--- |
| `emitContainerTelemetry` | 280 | Public | Calls `bloc.emitTelemetry(...)` at line `286`; used across `event_transformers.dart` (lines `259`, `335`, `424`, `610`, `768`, `794`) |
| `reportContainerError` | 293 | `@internal` | Hidden in `bloc_signals.dart` |
| `ZoneDispatchContext` | 303 | `@internal` | Hidden in `bloc_signals.dart` |

---

## 3. Complete `BlocSignalBase` Inventory (30 Declarations)

Location: `bloc_signals/lib/src/bloc_signals_base.dart:317-574`

| # | Member | Line | Category | Target |
| ---: | :--- | ---: | :--- | :--- |
| 1 | `BlocSignalBase()` (`const`) | 319 | Core Contract | Keep |
| 2 | `isClosed` | 324 | Core Contract | Keep |
| 3 | `state` | 327 | Core Contract | Keep |
| 4 | `value` | 340 | Core Contract | Keep |
| 5 | `equals` | 353 | Core Contract | Keep |
| 6 | `emit` | 391 | Core Contract | Keep |
| 7 | `onChange` | 400 | Core Contract | Keep |
| 8 | `onError` | 408 | Core Contract | Keep |
| 9 | `emitError` | 415 | Core Contract | Keep |
| 10 | `close` | 475 | Core Contract | Keep |
| 11 | `stateValue` | 347 | Compatibility Alias | Keep (permanent alias per `AGENTS.md`) |
| 12 | `addError` | 421 | Compatibility Alias | Keep in `1.x` (classic BLoC parity); evaluate separately for `2.0` |
| 13 | `ambientZoneBlocKey` | 357 | Ambient Zone / Internal Plumbing | Move to `BlocSignalZoneKeys` (deprecate in `1.x`, remove in `2.0`) |
| 14 | `_defaultZoneDispatchContextKey` | 359 | Ambient Zone / Internal Plumbing (library-private) | Excluded from `1.x` SemVer constraint; move or remove internally alongside `zoneDispatchContextKey` |
| 15 | `ambientZoneDispatchTokenKey` | 364 | Ambient Zone / Internal Plumbing | Move to `BlocSignalZoneKeys` (deprecate in `1.x`, remove in `2.0`) |
| 16 | `ambientZoneCancellationTokenKey` | 369 | Ambient Zone / Internal Plumbing | Move canonical ownership to `cancellation_token.dart` (delegate in `1.x`, remove in `2.0`) |
| 17 | `zoneEventKey` | 373 | Ambient Zone / Internal Plumbing | Move to `EventTransitionHost<StateType>` (deprecate in `1.x`, remove in `2.0`) |
| 18 | `zoneBlocKey` | 377 | Ambient Zone / Internal Plumbing | Move to `EventTransitionHost<StateType>` (deprecate in `1.x`, remove in `2.0`) |
| 19 | `zoneDispatchContextKey` | 382 | Ambient Zone / Internal Plumbing | Move to `EventTransitionHost<StateType>` (deprecate in `1.x`, remove in `2.0`) |
| 20 | `handleTransition` | 395 | Ambient Zone / Internal Plumbing | Move to `EventTransitionHost<StateType>` (deprecate in `1.x`, remove in `2.0`) |
| 21 | `createEffect` | 466 | Managed Resource / Lifecycle | Move to `ManagedResourceScope` (deprecate in `1.x`, remove in `2.0`) |
| 22 | `manageResource` | 500 | Managed Resource / Lifecycle | Move to `ManagedResourceScope` (deprecate in `1.x`, remove in `2.0`) |
| 23 | `manageStreamSubscription` | 520 | Managed Resource / Lifecycle | Move to `ManagedResourceScope` (deprecate in `1.x`, remove in `2.0`) |
| 24 | `manageTimer` | 543 | Managed Resource / Lifecycle | Move to `ManagedResourceScope` (deprecate in `1.x`, remove in `2.0`) |
| 25 | `registerCloseCallback` | 550 | Managed Resource / Lifecycle (`@internal`) | Move to `CloseCallbackRegistry` (deprecate in `1.x`, remove in `2.0`) |
| 26 | `onReset` | 560 | Satellite Coordination | Move to `ResettableContainer` (deprecate in `1.x`, remove in `2.0`) |
| 27 | `isHistorySuppressed` | 565 | Satellite Coordination | Move to `HistorySuppressionHost` (deprecate in `1.x`, remove in `2.0`) |
| 28 | `runWithoutHistory` | 573 | Satellite Coordination | Move to `HistorySuppressionHost` (deprecate in `1.x`, remove in `2.0`) |
| 29 | `emitTelemetry` | 437 | Diagnostics / DevTools | Move to `TelemetryEmitter` (deprecate in `1.x`, remove in `2.0`) |
| 30 | `onTelemetry` | 447 | Diagnostics / DevTools | Move to `TelemetryEmitter` (deprecate in `1.x`, remove in `2.0`) |

---

## 4. Cross-Package Call-Site Matrix

Line numbers verified via `git grep -n` against `HEAD`:

| Member | Call Sites & Declarations |
| :--- | :--- |
| `onReset` | `bloc_signals_base.dart:560`, `cubit_signal_mixin.dart:333`, `hydrated_bloc_signal.dart:437`, `replay_cubit.dart:226,228` |
| `isHistorySuppressed` | `bloc_signals_base.dart:565`, `cubit_signal_mixin.dart:337`, `replay_cubit.dart:123` |
| `runWithoutHistory` | `bloc_signals_base.dart:573`, `cubit_signal_mixin.dart:341`, `hydrated_bloc_signal.dart:438,473` |
| `registerCloseCallback` | `bloc_signals_base.dart:550`, `cubit_signal_mixin.dart:352`, `event_transformers.dart:413,592,762` |
| `manageResource` | `bloc_signals_base.dart:500`, `cubit_signal_mixin.dart:362` |
| `manageStreamSubscription` | `bloc_signals_base.dart:520`, `cubit_signal_mixin.dart:376` |
| `manageTimer` | `bloc_signals_base.dart:543`, `cubit_signal_mixin.dart:386` |
| `addError` | `bloc_signals_base.dart:421`, `cubit_signal_mixin.dart:254` |
| `createEffect` | `bloc_signals_base.dart:466`, `cubit_signal_mixin.dart:299`, `signal_adapter.dart:190`, `bloc_signals_bloc/lib/src/bloc_adapter.dart:198,284` |
| `emitTelemetry` / `onTelemetry` | `bloc_signals_base.dart:286,437,447`, `cubit_signal_mixin.dart:259,265,271`, `bloc_signals_genui/lib/src/a2ui_surface_bloc.dart:959` (doc ref at line `64`); `event_transformers.dart` uses top-level `emitContainerTelemetry` (lines `259`, `335`, `424`, `610`, `768`, `794`) |
| `handleTransition` | `bloc_signals_base.dart:395`, `cubit_signal_mixin.dart:190,217`, `bloc_signal_mixin.dart:58`, `replay_bloc.dart:103,105,113` |
| `zoneEventKey` / `zoneBlocKey` / `zoneDispatchContextKey` | `cubit_signal_mixin.dart:55,59,63,181,182`, `bloc_signal_mixin.dart:124,125,127`, `replay_bloc.dart:204,205` |
| `ambientZoneBlocKey` | `cubit_signal_mixin.dart:59`, `event_transformers.dart:35,256,318`, `otel_bloc_signal_observer.dart:151` |
| `ambientZoneDispatchTokenKey` | `bloc_signal_mixin.dart:126`, `replay_bloc.dart:206`, `otel_bloc_signal_observer.dart:144` |
| `ambientZoneCancellationTokenKey` | `bloc_signals/lib/src/concurrency/cancellation_token.dart:73`, `bloc_signal_mixin.dart:128,281`, `event_transformers.dart:447,485` |
| `stateValue` | `cubit_signal_mixin.dart:140,503`, `hydrated_bloc_signal.dart:472,480,482,483`, `replay_cubit.dart:119,121`, `otel_bloc_signal_observer.dart:354` |

### Remaining Workspace Packages (Mandatory Audit Before Stage 2/3 Removals)

Before finalizing Stage 2 migrations or Stage 4 removals, run a repository-wide `git grep` to confirm and migrate all callers across the remaining 10 published workspace packages:

- `bloc_signals_devtools`
- `bloc_signals_flutter`
- `bloc_signals_test`
- `bloc_signals_jaspr`
- `bloc_signals_genui` (already observed: `a2ui_surface_bloc.dart:959` calls `emitTelemetry`)
- `bloc_signals_genui_flutter`
- `bloc_signals_genui_jaspr`
- `bloc_signals_riverpod`
- `bloc_signals_bloc` (already observed: `bloc_adapter.dart:198,284` calls `createEffect`)
- `bloc_signals_lint` (audit analyzer rules and quick-fixes that match removed member names, such as `avoid_raw_signal_effects_in_bloc` and `avoid_pseudo_events_in_telemetry`)

In addition, update non-package references during Stage 2/3:

- `website/lib/src/models/pub_api_registry.dart` (such as `emitTelemetry` API link entry at line `70-72` pointing to `BlocSignalBase/emitTelemetry.html`)
- Plugin skill docs under `plugins/bloc-signals/skills/bloc-signals/` beyond `core.md` wherever moved `BlocSignalBase` members are referenced

---

## 5. Capability Protocol Design & Staged Roadmap

### Why Segregated Capability Protocols

Rather than widening `BlocSignalBase` whenever a satellite package needs coordination (for example hydration clearing replay history, or OpenTelemetry tracking dispatch contention), each concern is expressed as a small, focused interface or mixin protocol:

- **`ResettableContainer` / `HistorySuppressionHost`**: `onReset`, `isHistorySuppressed`, `runWithoutHistory`
  - Note: `ReplayMixin.onReset()` (`bloc_signals_replay/lib/src/replay_cubit.dart:228`) invokes `super.onReset()`, so Stage 1 ([#633](https://github.com/RandalSchwartz/BlocSignal/issues/633)) must define `ResettableContainer` with a concrete default `void onReset() {}` body (for example as a mixin or abstract base class, not an abstract interface method).
- **`ManagedResourceScope`**: `createEffect`, `manageResource`, `manageStreamSubscription`, `manageTimer`
- **`TelemetryEmitter`**: `emitTelemetry`, `onTelemetry`
- **`EventTransitionHost<StateType>`**: `handleTransition`, `zoneEventKey`, `zoneBlocKey`, `zoneDispatchContextKey`
- **`CloseCallbackRegistry`**: `registerCloseCallback`
- **`BlocSignalZoneKeys`**: static ambient zone keys (`ambientZoneBlocKey`, `ambientZoneDispatchTokenKey`)
- **`cancellation_token.dart`**: canonical ownership of `ambientZoneCancellationTokenKey`
  - Note: Stage 1 ([#633](https://github.com/RandalSchwartz/BlocSignal/issues/633)) must explicitly decide whether `ambientZoneCancellationTokenKey` lives as a static field on `CancellationToken`, is hidden in `bloc_signals/lib/bloc_signals.dart:20`, or is intentionally exported at top level.

### Top-Level `emitContainerTelemetry` Contract (`1.x` and `2.0`)

- **In `1.x` (non-breaking):** Keep the signature `void emitContainerTelemetry(BlocSignalBase<dynamic> bloc, String name, {Object? event, Map<String, dynamic>? metadata})`. Check `if (bloc case final TelemetryEmitter emitter)` first and delegate to `emitter.emitTelemetry(...)`; otherwise fall back to calling `bloc.emitTelemetry(...)` directly on `BlocSignalBase` while that member remains present.
- **In `2.0` (chosen contract):** Keep the parameter type as `BlocSignalBase<dynamic>` rather than narrowing to `TelemetryEmitter`. Dispatch via:
  ```dart
  if (bloc case final TelemetryEmitter emitter) {
    emitter.emitTelemetry(name, event: event, metadata: metadata);
  } else {
    try {
      BlocSignalObserver.observer?.onTelemetry(
        bloc,
        name,
        event: event,
        metadata: metadata,
      );
    } on Exception catch (e, stackTrace) {
      reportContainerError(bloc, e, stackTrace);
    }
  }
  ```
  **Trade-off:** Keeping `BlocSignalBase<dynamic>` preserves call-site compatibility for custom concurrency transformers and third-party containers that do not mix in `TelemetryEmitter`, while degrading cleanly to the global observer instead of silently dropping diagnostics or breaking callers. The minor downside is that containers omitting `TelemetryEmitter` bypass per-container `onTelemetry` enrichment hooks.
  - **Visibility note:** If `TelemetryEmitter` is declared in a separate library file from `bloc_signals_base.dart` with `@protected void emitTelemetry(...)`, calling `emitter.emitTelemetry(...)` from `emitContainerTelemetry` triggers `invalid_use_of_protected_member` unless `TelemetryEmitter` is co-located in `bloc_signals_base.dart` or exposes a public or internal dispatch entrypoint.

### `event_transformers.dart` `registerCloseCallback` Contract (`2.0`)

In `bloc_signals/lib/src/concurrency/event_transformers.dart` (lines `413`, `592`, `762`), dispatch `2.0` close-callback registration via:

```dart
if (host case final CloseCallbackRegistry registry) {
  registry.registerCloseCallback(...);
}
```

This preserves today's no-op fallback when running against direct `BlocSignalBase` subclasses that do not implement `CloseCallbackRegistry`.

### `BlocSignalMixin` and `CubitSignalMixin.emit` Access Contract in `2.0`

When Stage 4 removes `handleTransition`, `zoneEventKey`, `zoneBlocKey`, and `zoneDispatchContextKey` from `BlocSignalBase`:

- **Recommended design:** Define `EventTransitionHost<StateType>` to expose `handleTransition`, `zoneEventKey`, `zoneBlocKey`, and `zoneDispatchContextKey`. `CubitSignalMixin<StateType>` implements `EventTransitionHost<StateType>`, `BlocSignalMixin<Event, StateType>` is bounded as `on BlocSignalBase<StateType>, EventTransitionHost<StateType>`, and `CubitSignalMixin.emit` accesses `zoneEventKey`, `zoneDispatchContextKey`, and `handleTransition` directly via `this` with zero runtime `is` check.
- **Why this design is preferred:** Binding `BlocSignalMixin` to `EventTransitionHost<StateType>` enforces the transition-dispatch contract at compile time with zero dynamic casts in `BlocSignalMixin` or `ReplayBlocMixin`, while allowing direct `BlocSignalBase` subclasses that do not need event-driven transitions to omit those 4 members completely. It also preserves `CubitSignalMixin`'s synchronous `emit()` fast path without allocating intermediate wrappers.

### `1.x` Non-Breaking vs. `2.0` Breaking Milestones

| Stage | Version | Breaking? | Tracking Issue | Summary |
| :--- | :--- | :--- | :--- | :--- |
| Stage 1 | `1.x` | No (additive) | [#633](https://github.com/RandalSchwartz/BlocSignal/issues/633) | Define capability protocols, implement on `CubitSignalMixin`, decouple `event_transformers.dart`, move canonical `ambientZoneCancellationTokenKey` ownership to `cancellation_token.dart`. |
| Stage 2 | `1.x` | No (deprecation) | [#634](https://github.com/RandalSchwartz/BlocSignal/issues/634) | Run repo-wide `git grep` audit of all remaining workspace packages (including `bloc_signals_lint`), migrate `bloc_signals_hydrate`, `bloc_signals_replay`, and `bloc_signals_otel` to prefer the protocols (preserving `1.x` `on BlocSignalBase` bounds), update `pub_api_registry.dart` and skill docs, and `@Deprecated` earmarked `BlocSignalBase` members. |
| Stage 3 | `1.x` | No (guardrails) | [#635](https://github.com/RandalSchwartz/BlocSignal/issues/635) | Document the protocol-first contract rule in `AGENTS.md` and `plugins/bloc-signals/skills/bloc-signals/core.md`, and add an automated AST-based `BlocSignalBase` member-allowlist contract test in root `test/`. |
| Stage 4 | `2.0` | **Yes** | [#636](https://github.com/RandalSchwartz/BlocSignal/issues/636) | Remove deprecated coordination, zone-plumbing, telemetry, managed-resource, and `@internal` members from `BlocSignalBase` (narrowing `HydratedMixin`/`ReplayMixin` bounds and applying the `EventTransitionHost` / `emitContainerTelemetry` contracts above), leaving the 10-member core contract (plus `stateValue` and any retained compatibility alias). |

---

## 6. Guardrails Against Future Expansion

Once Stage 3 ([#635](https://github.com/RandalSchwartz/BlocSignal/issues/635)) lands:

1. **Documentation invariant**: `AGENTS.md` and `plugins/bloc-signals/skills/bloc-signals/core.md` require new satellite coordination, diagnostics, or lifecycle hooks to be modeled as segregated capability protocols rather than added to `BlocSignalBase`.
2. **Automated allowlist contract test**: Because `bloc_signals/pubspec.yaml` does not depend on `analyzer` (and `bloc_signals/test/` uses no `dart:io`, `dart:mirrors`, or `analyzer` imports), place the AST-based `BlocSignalBase` allowlist contract test in root `test/` (which already has `analyzer` as a dev dependency and hosts workspace governance tests). It verifies the exact set of declared members on `BlocSignalBase`, and any new member causes CI to fail until the change is reviewed and the allowlist is intentionally updated.

---

## 7. Tracking Issues

- **Originating research:** [#627](https://github.com/RandalSchwartz/BlocSignal/issues/627)
- **Epic:** [#632](https://github.com/RandalSchwartz/BlocSignal/issues/632)
  - Stage 1 (`1.x` additive core): [#633](https://github.com/RandalSchwartz/BlocSignal/issues/633)
  - Stage 2 (`1.x` satellite migration + deprecation): [#634](https://github.com/RandalSchwartz/BlocSignal/issues/634) — blocked by #633
  - Stage 3 (`1.x` guardrails): [#635](https://github.com/RandalSchwartz/BlocSignal/issues/635) — blocked by #633
  - Stage 4 (`2.0` breaking cleanup): [#636](https://github.com/RandalSchwartz/BlocSignal/issues/636) — blocked by #634, #635
