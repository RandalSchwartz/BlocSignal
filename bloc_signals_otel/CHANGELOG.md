# Changelog

## 2.2.2

- **Refactor (otel)**: Migrate `OtelBlocSignalObserver` zone lookups from deprecated `BlocSignalBase.ambientZone*` aliases to `BlocSignalZoneKeys.ambientZoneDispatchTokenKey` and `BlocSignalZoneKeys.ambientZoneBlocKey` (#634).
- **Dependencies**: Bump `bloc_signals` to `^1.12.0`.

## 2.2.1
- **Dependencies**: Align intra-workspace `bloc_signals*` dependency constraints to current workspace floors (#561).

## 2.2.0

- **Fix (otel)**: Correlate `OtelBlocSignalObserver` spans by per-invocation `BlocSignalBase.ambientZoneDispatchTokenKey` so `droppable()` drops, `restartable()` preemptions, and `onError` failures close only their targeted span without corrupting sibling or replacement spans, and enforce chronological oldest-first eviction via `maxActiveSpans` (#475).
- **Fix (otel)**: Activate `otel.Context.current.withSpan(span)` across `tracedBloc` / `traced` transformer execution so `otel.Context.current.span` resolves inside sync and async handlers, and tag bypassed or dropped invocations with `bloc.contention = true` (#475).
- **Feat (otel)**: Add optional `stackTraceRedactor` and `maxStackTraceLength` parameters to `OtelBlocSignalObserver`, `traced()`, and `tracedBloc()` (#475).
- **Dependencies**: Bump `bloc_signals` minimum constraint to `^1.9.0`.

## 2.1.0

- **Feat (otel)**: Add `eventRedactor`, `errorRedactor`, `maxAttributeLength`, and `onTelemetry` metadata normalization to `OtelBlocSignalObserver`, and add `errorRedactor` and `maxAttributeLength` to `traced` and `tracedBloc` (#422).

## 2.0.1

- **Fix (otel)**: Upgrade bare `catch` blocks in `traced` and `tracedBloc` span error-recording rethrow boundaries to explicit `on Object catch` (#340).

## 2.0.0

- **BREAKING (otel)**: Pivot from legacy Workiva `opentelemetry` to `dartastic_opentelemetry_api` and `dartastic_opentelemetry` (#352).

## 1.1.2

- Correct `OtelBlocSignalObserver` documentation and README to accurately specify FIFO (oldest-span) eviction instead of LRU (Issue #303).
- Add unit tests verifying strict FIFO eviction order for active spans (Issue #303).

## 1.1.1

- Add `stateRedactor` option to `OtelBlocSignalObserver` for sensitive state value redaction and attribute masking.
- Queue open spans in FIFO order in `OtelBlocSignalObserver` to prevent span matching collisions for repeated `const` events.
- Close open spans on `onEventCompleted` to eliminate span leaks for event handlers emitting zero state transitions.
- Deduplicate exception recording in `tracedBloc` and support deferred transformer execution without premature span completion.
- Bump minimum `bloc_signals` dependency constraint to `^1.5.0` for `onEventCompleted` lifecycle hook support.

## 1.1.0
- Add `traced` transformer decorator wrapping standard `EventTransformer` instances with OpenTelemetry distributed trace span instrumentation.
- Add `tracedBloc` transformer decorator wrapping contextual `BlocEventTransformer` instances with OpenTelemetry distributed trace span instrumentation.
- Automatically record unhandled errors on active spans and set status to `StatusCode.error`.
- Preserve synchronous fast-paths for synchronous handlers to avoid artificial `Future` allocations and microtask deferral.
- Update `bloc_signals` dependency constraint to `^1.3.0`.

## 1.0.0+1

- Maintenance patch release for pub.dev package score re-analysis.

## 1.0.0


- Official 1.0.0 production release.
- Update `bloc_signals` dependency constraint to `^1.0.0`.

## 0.9.0

- Staging release candidate for the 1.0.0 production milestone.
- Update `bloc_signals` dependency constraint to `^0.9.0`.

## 0.2.4

- Initial release as `bloc_signals_otel` (formerly `otel_bloc_signals`).
- Aligned package name with `bloc_signals_*` monorepo package naming convention.
- OpenTelemetry tracing instrumentation for `BlocSignal` and `CubitSignal`.
- Cap active span maps and purge lingering spans on `onClose` disposal to prevent memory leaks during high-frequency error cascades.
- Route error exceptions directly to active event spans via identity hash-matching.
- Update `bloc_signals` dependency to `^0.2.8`.
