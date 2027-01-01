# `BlocSignalMixin.add()` Ambient `Zone` Key Consolidation RFC

**Status:** Approved for `2.0.0` — **Option A adopted** via [#646](https://github.com/RandalSchwartz/BlocSignal/issues/646) (Option C steady state preserved in `1.x`)  
**Originating Research Issue:** [#626](https://github.com/RandalSchwartz/BlocSignal/issues/626) (`research(bloc_signals): Consolidate BlocSignalMixin.add() ambient Zone keys into one internal dispatch context`)  
**Related Epic & Blockers:** Blocks `2.0` Stage 4 cleanup ([#636](https://github.com/RandalSchwartz/BlocSignal/issues/636)), part of Epic [#632](https://github.com/RandalSchwartz/BlocSignal/issues/632); finalized in [#646](https://github.com/RandalSchwartz/BlocSignal/issues/646)

---

## 1. Executive Summary

`BlocSignalMixin.add()` (`bloc_signals/lib/src/bloc_signal_mixin.dart:123-136`) currently allocates a **5-entry** `zoneValues` map on every event dispatch (`zoneEventKey`, `zoneBlocKey`, `BlocSignalZoneKeys.ambientZoneDispatchTokenKey`, `zoneDispatchContextKey`, and `ambientZoneCancellationTokenKey`). When multiple `on<E>` handlers match the same event, `onEvent()` (`bloc_signal_mixin.dart:284-298`) wraps each matched handler invocation in a nested `runZoned` overriding only `ambientZoneCancellationTokenKey` with a fresh `CancellationTokenSlot()`.

Interleaved microbenchmarks on Dart `3.14.4` (macOS `arm64`, 100,000 iterations × 9 rounds) show that Zone map size materially affects dispatch overhead:

- Collapsing all 5 keys into a **single unified `DispatchContext` key with a shared mutable liveness box (Option A)** cuts single-handler dispatch latency by **65.4% in JIT** (`563.0` → `194.8 ns/op`, **2.89× faster**) and **67.2% in AOT** (`447.8` → `147.0 ns/op`, **3.05× faster**).
- For 2 matched handlers, Option A remains faster (**-33.2% in JIT**, **-34.6% in AOT**), though its marginal per-inner-handler AOT cost (`~148.7 ns/handler` versus Baseline's `~115.6 ns/handler`) narrows the gap and crosses over around **9 matched handlers** on the same event.
- Merging only `zoneEventKey` into `zoneDispatchContextKey` (**Option B**, 4 keys) cuts single-handler dispatch latency by **38.6% in JIT** (`563.0` → `345.7 ns/op`) and **35.3% in AOT** (`447.8` → `289.8 ns/op`), **but is not cleanly `1.x` SemVer safe** (see Sections 4 and 5).

### Corrections to Issue #626 (Post-`#633` / `#634`)

Since `#626` was filed, Stage 1 ([#633](https://github.com/RandalSchwartz/BlocSignal/issues/633)) and Stage 2 ([#634](https://github.com/RandalSchwartz/BlocSignal/issues/634)) already migrated canonical ownership of the Zone keys off `BlocSignalBase`:

1. There are **6** Zone keys in `bloc_signals` today (the 5 listed in `#626` plus `BlocSignalZoneKeys.ambientZoneBlocKey`, which `CubitSignalMixin.zoneBlocKey` returns at `cubit_signal_mixin.dart:67`).
2. `BlocSignalBase.ambientZoneDispatchTokenKey`, `BlocSignalBase.ambientZoneBlocKey`, `BlocSignalBase.ambientZoneCancellationTokenKey`, `BlocSignalBase.zoneEventKey`, `BlocSignalBase.zoneBlocKey`, and `BlocSignalBase.zoneDispatchContextKey` are already marked `@Deprecated` for removal in `2.0.0` (`bloc_signals_base.dart:368-419`).
3. Canonical owners now live in `EventTransitionHost` and `BlocSignalZoneKeys` (`capability_protocols.dart:139-190`) and zero-import `cancellation_zone_key.dart:4`.

### Finalized Decision (`#646`): **No-Go in `1.x` (Option C Steady State); Adopted for `2.0` (Option A)**

1. **In `1.x` — No-Go on removing `zoneEventKey` or changing Zone dispatch keys (Option C):**
   - `BlocSignalZoneKeys.ambientZoneBlocKey`, `BlocSignalZoneKeys.ambientZoneDispatchTokenKey`, and top-level `ambientZoneCancellationTokenKey` are public API consumed by `bloc_signals_otel`, `bloc_signals_replay`, and `CancellationToken.current`.
   - **Option B is not cleanly `1.x` SemVer safe** for three concrete reasons:
     1. Dropping `zoneEventKey` from `BlocSignalMixin.add()`'s `zoneValues` breaks public `@protected` `EventTransitionHost.zoneEventKey` readers, including the repository's own regression suite (`bloc_signals/test/zone_attribution_test.dart:103-104,430,432,569,571`, which reads `Zone.current[bloc.exposedZoneEventKey]` inside `BlocSignalObserver.onError` and asserts `same(e1)` / `same(e2)`).
     2. `ZoneDispatchContext` (`bloc_signals_base.dart:313-314`) is `@internal` and explicitly hidden by `bloc_signals/lib/bloc_signals.dart:17`. Separate published package `bloc_signals_replay` (`replay_cubit.dart:4`) cannot instantiate or inject `ZoneDispatchContext` without exposing new public API in `bloc_signals` and bumping `bloc_signals_replay`'s lower bound in `pubspec.yaml`.
     3. Prioritizing `ZoneDispatchContext.event` over `Zone.current[zoneEventKey]` with a `null` fallback silently breaks `_SelfUndoBloc` (`replay_bloc_test.dart:1372,2069`) and `_PostHandlerReplayBloc` (`replay_bloc_test.dart:1464,2090`). In both tests, `ReplayBlocMixin._runReplayEvent` (`replay_bloc.dart:186-208`) runs inside an enclosing `BlocSignalMixin.add()` Zone whose `ZoneDispatchContext` is non-null and overrides only `zoneEventKey` without overriding `zoneDispatchContextKey`, so a `null` fallback never fires. Current code passes solely because `cubit_signal_mixin.dart:189-194` reads `Zone.current[zoneEventKey]` unconditionally and checks `identical(dispatchContext.event, rawEvent) && dispatchContext.isCompleted`.
   - Additionally, removing the per-container `_zoneEventKey` allocation in `1.x` while keeping the getter compatible would require lazy initialization (`Object? _zoneEventKey`) plus a null-guarded fallback check in `emit()`, and the "one fewer hash lookup in `emit()`" benefit would apply only inside `add()` zones (not direct `CubitSignal.emit()` or `ReplayBlocMixin` emits).
2. **In `2.0` (alongside or right after Stage 4 `#636`) — Adopted: Option A (`#646`):**
   Option A delivers **2.89×–3.05× faster** single-handler Zone dispatch than the 5-key baseline (`~368 ns` saved in JIT, `~301 ns` saved in AOT). As finalized in [#646](https://github.com/RandalSchwartz/BlocSignal/issues/646), `2.0.0` adopts Option A (`DispatchContext` + shared `_Liveness` box), retires raw `Zone.current[BlocSignalZoneKeys.*]` lookups as a public contract in favor of typed accessors, and exposes a public scoped-dispatch helper for cross-package writers such as `bloc_signals_replay`.

---

## 2. Complete Inventory of Ambient `Zone` Keys (6 Declarations)

| Key | Canonical Owner | Deprecated `BlocSignalBase` Alias | Per-Instance or Static | Visibility |
| :--- | :--- | :--- | :--- | :--- |
| `zoneEventKey` | `EventTransitionHost.zoneEventKey` (`capability_protocols.dart:147`) | `bloc_signals_base.dart:403` | Per-instance `Object()` (`cubit_signal_mixin.dart:58,63`) | Public protocol getter |
| `zoneBlocKey` | `EventTransitionHost.zoneBlocKey` (`capability_protocols.dart:151`) | `bloc_signals_base.dart:410` | Delegates to `BlocSignalZoneKeys.ambientZoneBlocKey` (`cubit_signal_mixin.dart:67`) | Public protocol getter |
| `ambientZoneBlocKey` | `BlocSignalZoneKeys.ambientZoneBlocKey` (`capability_protocols.dart:184`) | `bloc_signals_base.dart:372-373` | Static final `Object()` | Public static field |
| `ambientZoneDispatchTokenKey` | `BlocSignalZoneKeys.ambientZoneDispatchTokenKey` (`capability_protocols.dart:189`) | `bloc_signals_base.dart:384-385` | Static final `Object()` | Public static field |
| `zoneDispatchContextKey` | `EventTransitionHost.zoneDispatchContextKey` (`capability_protocols.dart:156`) | `bloc_signals_base.dart:419` (default `_defaultZoneDispatchContextKey`) | Per-instance `Object()` (`cubit_signal_mixin.dart:59,71`) | Public protocol getter; value `ZoneDispatchContext` is `@internal` and hidden |
| `ambientZoneCancellationTokenKey` | `cancellation_zone_key.dart:4` (re-exported via `cancellation_token.dart` and `bloc_signals.dart`) | `bloc_signals_base.dart:395-396` | Top-level final `Object()` | Public top-level export |

---

## 3. Cross-Package Production Call-Site Matrix (`git grep -n` Verified)

No references exist in `bloc_signals_devtools/lib`, `bloc_signals_flutter/lib`, `bloc_signals_genui*/lib`, `bloc_signals_hydrate/lib`, `bloc_signals_jaspr/lib`, `bloc_signals_lint/lib`, `bloc_signals_riverpod/lib`, `bloc_signals_bloc/lib`, or `bloc_signals_test/lib` (only an unrelated private `_fakeAsyncZoneKey` exists in `bloc_signals_test/lib/src/bloc_signal_test.dart:12`).

| Zone Key | Writers / Injectors | Readers |
| :--- | :--- | :--- |
| `zoneEventKey` | `bloc_signals/lib/src/bloc_signal_mixin.dart:127`<br>`bloc_signals_replay/lib/src/replay_bloc.dart:204` | `bloc_signals/lib/src/cubit_signal_mixin.dart:189` |
| `zoneBlocKey` / `ambientZoneBlocKey` | `bloc_signals/lib/src/bloc_signal_mixin.dart:130`<br>`bloc_signals_replay/lib/src/replay_bloc.dart:205` | `bloc_signals/lib/src/concurrency/event_transformers.dart:35,257,319`<br>`bloc_signals_otel/lib/src/otel_bloc_signal_observer.dart:152` |
| `ambientZoneDispatchTokenKey` | `bloc_signals/lib/src/bloc_signal_mixin.dart:131`<br>`bloc_signals_replay/lib/src/replay_bloc.dart:206` | `bloc_signals_otel/lib/src/otel_bloc_signal_observer.dart:144` |
| `zoneDispatchContextKey` | `bloc_signals/lib/src/bloc_signal_mixin.dart:134` | `bloc_signals/lib/src/cubit_signal_mixin.dart:190` |
| `ambientZoneCancellationTokenKey` | `bloc_signals/lib/src/bloc_signal_mixin.dart:135,288`<br>`bloc_signals/lib/src/concurrency/event_transformers.dart:487` | `bloc_signals/lib/src/concurrency/cancellation_token.dart:76`<br>`bloc_signals/lib/src/concurrency/event_transformers.dart:449` |

---

## 4. Answers to Research Questions (#626)

### Q1: Can the 5 per-dispatch `Zone` entries be unified into one internal `DispatchContext` key while preserving backward-compatible accessors?

**Not without breaking direct `Zone.current[key]` reads.**
Dart's `Zone.current[key]` is a direct map lookup on the immutable `Zone` values table; it cannot lazily project fields out of a different key. Therefore:

- **Typed helper accessors** (`CancellationToken.current`, internal `CubitSignalMixin.emit()`, internal `event_transformers.dart` helpers) can be migrated transparently to read from a single unified `DispatchContext`.
- **Direct public key reads** (`Zone.current[BlocSignalZoneKeys.ambientZoneBlocKey]`, `Zone.current[BlocSignalZoneKeys.ambientZoneDispatchTokenKey]`, `Zone.current[ambientZoneCancellationTokenKey]`, and `Zone.current[EventTransitionHost.zoneEventKey]`) continue to require those exact keys in `zoneValues` until `2.0`.
- **Nested cross-bloc attribution invariant**: `zoneEventKey` and `zoneDispatchContextKey` are per-instance `Object()` keys specifically so nested dispatch (`blocA.add(e1)` → `blocB.add(e2)` → `blocA.emit(s)`) does not attribute `blocA`'s emission to `e2`. A single static `DispatchContext` key must carry a `parent` link and walk upward until `identical(node.bloc, this)`.

### Q2: Does consolidating the `Zone` map reduce per-`add()` allocation overhead on hot sync and async paths?

**Yes — substantially on single-handler dispatches.** Measured on Dart SDK `3.14.4 (stable)` (`macos_arm64`), 100,000 iterations × 9 **interleaved** rounds (all cases warmed up prior to measurement; Option A includes a shared mutable `_Liveness` box and reads all 5 logical fields inside the zone):

| Topology | JIT Median | JIT p95 | JIT vs Baseline | AOT Median | AOT p95 | AOT vs Baseline |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| **Baseline (5 keys)** | `563.0 ns/op` | `699.7 ns/op` | — | `447.8 ns/op` | `471.8 ns/op` | — |
| **Option B (4 keys, merged `event` + `ctx`)** | `345.7 ns/op` | `378.9 ns/op` | **-38.6%** | `289.8 ns/op` | `298.3 ns/op` | **-35.3%** |
| **Option A (1 key, unified + shared `_Liveness`)** | `194.8 ns/op` | `229.7 ns/op` | **-65.4%** (2.89×) | `147.0 ns/op` | `168.3 ns/op` | **-67.2%** (3.05×) |
| **Baseline multi-handler (2 handlers)** | `854.5 ns/op` | `1012.0 ns/op` | — | `679.0 ns/op` | `724.5 ns/op` | — |
| **Option B multi-handler (2 handlers)** | `644.0 ns/op` | `810.3 ns/op` | **-24.6%** | `537.3 ns/op` | `599.5 ns/op` | **-20.9%** |
| **Option A multi-handler (2 handlers)** | `570.9 ns/op` | `783.9 ns/op` | **-33.2%** | `444.3 ns/op` | `454.2 ns/op` | **-34.6%** |

*Methodology Notes & Caveats:*
- The single-handler fast path (`matched.length == 1`, the overwhelming majority of dispatches) sees the largest gain in Option A (`~368 ns/op` saved in JIT, `~301 ns/op` saved in AOT).
- Marginal per-handler cost in AOT is higher for Option A (`(444.3 - 147.0) / 2 = ~148.7 ns/handler`) than Baseline (`(679.0 - 447.8) / 2 = ~115.6 ns/handler`), crossing over in favor of Baseline around **9 matched handlers** on the same event.
- Option A allocates a `_Liveness` box alongside `_UnifiedDispatchContext` on outer dispatches, and allocates a shallow-copied `_UnifiedDispatchContext` (sharing the same `_Liveness` reference) per inner handler when `matched.length > 1`.
- The benchmark does **not** exercise nested cross-bloc `parent`-chain traversal depth (`parent` is `null` in the microbenchmark) or realistic async microtask/I/O overhead, where `150–368 ns` is small relative to event-loop scheduling.
- Reproduce with `dart run <bench>.dart` and `dart compile exe <bench>.dart -o <out> && <out>` using the interleaved harness described above (kept out of `benchmarks/` to keep `#626` doc-only).

### Q3: Can multi-handler `onEvent` cancellation isolation be represented cleanly without ad-hoc nested `runZoned` indirection?

**Only for synchronous handler execution — not across arbitrary async suspension points.**
Because Dart `async` functions interleave across event-loop turns, any ambient slot read via `CancellationToken.current` after an `await` **must** live in the handler's own `Zone`.

1. **Keep per-handler `runZoned` with a shared mutable liveness box (recommended for Option A):**
   Do **not** store a flat `bool isCompleted` directly on `_DispatchContext` when shallow-copying it inside nested `runZoned`. Mutating `outer.isCompleted = true` on dispatch completion would leave every copied child handler context permanently stuck at `isCompleted == false` (regressing Issue `#556` for timers, stream subscriptions, and effects created inside handlers).
   Instead, store completion liveness inside a **shared mutable reference** (for example `final _DispatchLiveness liveness` with `bool isCompleted = false`) referenced by both the outer `_DispatchContext` and every shallow-copied child context holding a fresh `CancellationTokenSlot`. The exact same shared-liveness rule applies to `restartable()`'s `!canReuseSlot` fallback `runZoned` (`bloc_signals/lib/src/concurrency/event_transformers.dart:481-489`), which must also handle standalone invocation outside `BlocSignalMixin.add()`.
2. **Avoid `Zone` only when passing `CancellationToken` explicitly:** Changing `EventHandler<E, S>` to pass a cancellation token parameter is a larger public API change and is **not** recommended.

---

## 5. API Compatibility & Staging Matrix (`1.x` vs `2.0`)

| Option | `1.x` SemVer Safe? | Public Key Impact | Per-Dispatch Gain (AOT, 1 handler) | Complexity / Risk |
| :--- | :--- | :--- | ---: | :--- |
| **Option C (Status Quo post-`#633/#634`)** | Yes | None | Baseline (`447.8 ns/op`) | None (**recommended for `1.x`**) |
| **Option B (Merge `zoneEventKey` into `zoneDispatchContextKey`)** | **No** (drops `zoneEventKey` from `zoneValues`, breaking `zone_attribution_test.dart`; `replay_bloc.dart` cannot inject `@internal ZoneDispatchContext`) | Breaks direct `Zone.current[zoneEventKey]` readers and requires new public helper for `bloc_signals_replay` | **-35.3%** (`289.8 ns/op`) | Medium (incompatible with `1.x` replay/observer invariants) |
| **Option A (Single internal `DispatchContext` + shared liveness + typed accessors)** | **No** (breaks direct `Zone.current[BlocSignalZoneKeys.*]` readers) | Replaces raw keys with typed accessors and a public scoped-dispatch helper | **-67.2%** (`147.0 ns/op`) | Medium (**recommended candidate for `2.0`**) |

---

## 6. Approved Implementation Scope (For `2.0` / `#636`)

Per the finalized [#646](https://github.com/RandalSchwartz/BlocSignal/issues/646) decision, **Option A** is adopted for `2.0.0` (bundled with or right after Stage 4 `#636`):

1. **Retire raw `Zone.current[BlocSignalZoneKeys.*]` lookups:** Replace the 6 Zone keys with a single internal `DispatchContext` carrying `{bloc, event, dispatchToken, cancellationSlot, liveness, parent}` (where `liveness` is a shared mutable `_Liveness` box) and expose typed read accessors instead of raw Zone keys.
2. **Design typed accessors & cross-package writer helper:**
   - `ReplayBlocMixin._runReplayEvent` (`bloc_signals_replay/lib/src/replay_bloc.dart:186-208`) is a cross-package **writer**, so expose a public scoped-dispatch helper (not just static getters) and bump `bloc_signals_replay/pubspec.yaml`.
   - Specify whether `OtelBlocSignalObserver` (`bloc_signals_otel/lib/src/otel_bloc_signal_observer.dart:144,152`) reads the innermost frame or walks `parent` via a `bloc`-parameterized lookup helper.
   - Ensure `restartable()`'s `!canReuseSlot` fallback (`event_transformers.dart:481-489`) shares the outer `liveness` box when nested and creates a standalone context when invoked outside `BlocSignalMixin.add()`.
3. **Coordinated documentation & website updates:** Update references to the current Zone key symbols in `AGENTS.md`, `plugins/bloc-signals/skills/bloc-signals/*.md`, `website/lib/src/models/pub_api_registry.dart:102-105`, `docs_lifecycle_and_observers.dart:294`, `docs_pkg_replay.dart:184`, and `doc/articles/why-blocadd-isnt-what-you-think-synchronous-event-fast-paths-and-0ms-form-bindings-6o.md:155-156`.
