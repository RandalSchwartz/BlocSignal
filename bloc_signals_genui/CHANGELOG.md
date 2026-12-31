# Changelog

All notable changes to `bloc_signals_genui` will be documented in this file.

## Unreleased

- **Refactor (genui)**: Extract internal `A2uiFormValidator`, `A2uiMessageParser`, and `A2uiSurfaceEngine` collaborators out of `A2uiSurfaceBloc` (#630).
- **Dependencies**: Bump `bloc_signals` constraint from `^1.11.0` to `^1.12.0` (#642).

## 2.2.2

- **Dependencies**: Widen `a2ui_core` constraint from `^0.7.0` to `">=0.7.0 <0.12.0"` to support `a2ui_core` `0.11.0` on Dart `3.13+` (recovering 10 pub.dev points) while preserving `sdk: ^3.5.0` compatibility. On Dart `3.13+`, consumers resolve `a2ui_core` `0.11.0` (including upstream `0.8.0`–`0.11.0` behavioral changes such as `@`-prefixed v1.0 schema serialization, RFC 3986 URI format validation, UAX #31 expression identifiers, `unevaluatedProperties: false` on pre-v1.0 object function schemas, updated v1.0 `BasicCatalog` email validation message, and dropping `theme` from v1.0 `createSurface` under `ValidationConfig.relaxed`) (#614).

## 2.2.1
- **Dependencies**: Align intra-workspace `bloc_signals*` dependency constraints to current workspace floors (#561).
- **Fix (genui)**: Fail closed in `_validateForm` when a non-empty `pattern` / `validationRegexp` is rejected by `_resolveValidationRegExp`, and make `_onIngestStream` `onData` synchronous while nullifying `_activeStreamSubscription` before `_safeCancel` in `onData` `catch` and `onError` so buffered chunks cannot overwrite `SurfaceError` (#559).

## 2.2.0

- **Feat (genui)**: Add `A2uiSurfaceBloc.recordFunctionCallTelemetry` and shared `_emitFunctionCallTelemetry` helper to bridge `function_call_evaluated` operational telemetry for `NodeAction`-bound UI buttons (#514).
- **Feat (genui)**: emit `function_call_evaluated` operational telemetry event with invocation latency and outcome for local `functionCall` actions (#445).
- **Fix (genui)**: Verify surface identity after async `resolveActionAsync` in `_onSubmitAction` before dispatching responses, and cancel pending surface RPC calls via `cancelSurfaceCalls` on eviction, recreation, reset, and close (#478).

## 2.1.0

- **Feat (genui)**: Move and export shared `A2uiImageUrlPolicy` in `bloc_signals_genui` with nullable `isAllowed(String? rawUrl)`, `allowPrivateNetworks` (default `false`), strict 4-octet decimal IPv4 parsing, SSRF parser-differential host rejection (octal, shorthand, hex, 32-bit int), private/CGNAT/ULA/NAT64 range screening, and strict embedded IPv4 validation in IPv6 literals (#463).
- **Fix (genui)**: Harden `_isSafeValidationPattern` against adjacent unbounded quantifiers, backreferences (`\1`–`\9`, `\k<...>`), and quantifiers inside lookarounds; enforce `maxChunkLength` (`1048576`), `maxMessagesPerBatch` (`256`), and `maxComponentsPerSurface` (`2000`) ingestion budgets on `A2uiSurfaceBloc`; and default `validationConfig` to `ValidationConfig.relaxed` (#472).

## 2.0.2

- **Fix (genui)**: Prevent nested `properties` entries from overwriting top-level component keys in `_normalizeComponentMap` and guard `_coerceInt` against non-finite `num` values (`NaN`, `Infinity`) (#424).

## 2.0.1

- **Fix (genui)**: Default `A2uiSurfaceBloc.maxSurfaces` to `A2uiSurfaceBloc.defaultMaxSurfaces` (`20`) to bound surface memory growth by default while preserving `maxSurfaces: null` opt-out (#415).
- **Fix (genui)**: Mitigate UI-thread ReDoS from untrusted validation patterns in `A2uiSurfaceBloc` by enforcing `maxValidationPatternLength` (256), `maxValidationInputLength` (2048), a linear-time nested-quantifier/overlapping-alternation check (`patternValidator` overrideable), and character-budgeted (`16384`) LRU cache eviction (#414).
- **Fix (genui)**: Handle untrusted JSON type mismatches (`TypeError`, `ArgumentError`) as `SurfaceError` instead of uncaught `Error` crashes during stream and message ingestion, and safely coerce string numeric validation properties in `_validateForm` (#413).

## 2.0.0

- **BREAKING (genui)**: Upgrade publicly re-exported `a2ui_core` from `^0.3.0` to `^0.7.0` (including upstream removal of `Catalog.withPeerCatalogs` and `Catalog.peerCatalogs` in favor of `Catalog.derive`, unmodifiable `MessageProcessor.catalogs`, `A2uiProtocolVersion.v1_0.jsonValue` unified on `'1.0'`, required `value` binding on `BasicCatalog.v1_0` `TextField`, and local evaluation of `functionCall` actions on `SubmitAction` without transitioning to `SurfaceSubmitting`) (#434).
- **Feat (genui)**: Normalize legacy `'v1.0'` wire versions to `'1.0'`, resolve dynamic `@path`/`@call` expressions in `SubmitAction.context`, forward `validationConfig`, `reportErrorsOnly`, `unifiedOutbound`, and `maxAgentCallCacheEntries` to `MessageProcessor`, and re-export `a2ui_core` 0.7.0 symbols including `ValidationConfig`, `ActionDispatchOptions`, `ActionMessage`, `ErrorMessage`, `MessageErrorMapper`, `NodeAction`, `A2uiErrorDetail`, `A2uiMetadata`, `AgentFunction`, `AgentFunctionContext`, `AgentFunctionHandler`, and `coerceDynamicBoolean` (#434).
- **Dependencies**: Bump `a2ui_core` dependency constraint to `^0.7.0` (#434).

## 1.0.0+1

- **Docs (genui)**: Re-publish `1.0.0+1` to refresh pub.dev Pana package analysis after a transient `pub get` sandbox worker timeout on initial `1.0.0` upload.

## 1.0.0

- **Milestone**: Stable 1.0.0 release of `bloc_signals_genui`.
- **Feat (genui)**: Integrate `a2ui_core` `0.3.0` bidirectional `RpcHandler` into `A2uiSurfaceBloc` (`outboundListener`, `defaultRpcTimeout`, `rpc`, `outboundMessages`, `outboundMessageHistory`, and `callAgentFunction`), and re-export `CallOptions`, `FunctionCall`, `A2uiFunctionResponse`, `AllowedCallers`, `A2uiRpcError`, `RpcErrorCode`, `NodeState`, `NodeProps`, and `OutboundMessageListener` (#370).
- **Feat (genui)**: Upgrade `a2ui_core` to `^0.3.0`, register `[StandardCatalog(), BasicCatalog.v0_9(), BasicCatalog.v1_0()]` by default in `A2uiSurfaceBloc`, support v1.0 inline `CreateSurfaceMessage` components and `@path` form validation bindings, call `_processor.dispose()` on `close()`, and re-export `a2ui_core` 0.3.0 types alongside backward-compatible `A2uiMessage`, `A2uiClientAction`, `A2uiClientError`, and `MinimalCatalog` typedefs (#368).

## 0.1.2

- **Feat (genui)**: Upgrade `a2ui_core` to `^0.3.0`, register `[StandardCatalog(), BasicCatalog.v0_9(), BasicCatalog.v1_0()]` by default in `A2uiSurfaceBloc`, support v1.0 inline `CreateSurfaceMessage` components and `@path` form validation bindings, call `_processor.dispose()` on `close()`, and re-export `a2ui_core` 0.3.0 types alongside backward-compatible `A2uiMessage`, `A2uiClientAction`, `A2uiClientError`, and `MinimalCatalog` typedefs (#368).
- **Dependencies**: Bump `a2ui_core` dependency constraint to `^0.3.0` and remove workspace git dependency override (#368).
- **Dependencies**: Align intra-workspace `bloc_signals` dependency constraint to `^1.5.0` (#334).
- **Fix (genui)**: Narrow `A2uiSurfaceBloc._safeCancel` from bare `catch` to `on Exception catch` so programming defects in subscription cancellation surface immediately, and upgrade bare `catch` blocks at stream/JSON boundaries to explicit `on Object catch` (#340).
- **Fix (genui)**: Add `maxResponseHistory` parameter (defaulting to 100) to `A2uiSurfaceBloc` to bound `_responseHistory` with FIFO eviction (#332).
- **Fix (genui)**: Replaced shallow map/list equality and collection-length hash codes on `A2uiActionResponse`, `SurfaceReady`, and `SurfaceSubmitting` with recursive `deepEquals` and `deepHashCode` helpers (`deep_collection_equality.dart`), and added a bounded 100-entry validation regular expression cache in `A2uiSurfaceBloc._validateForm` that caches malformed patterns as `null` on `FormatException` (#321).
- Decoupled active surface navigation coordinates from per-surface content revisions and added bounded surface lifecycle management (#292):
  - Promoted `A2uiSurfaceBloc.activeSurfaceId` to a reactive `ReadonlySignal<String?>` alongside `String? get activeSurfaceIdValue` for 0ms synchronous access.
  - Replaced global `_surfaceVersion` counter with per-surface `_surfaceVersions` (`Map<String, int>`), ensuring `SelectSurface` switches and sibling surface mutations never artificially increment unrelated surface versions.
  - Added `CloseSurface({required String surfaceId})` event and wire-level `DeleteSurfaceMessage` metadata cleanup to evict surfaces, prune action response history, and promote the most-recently-accessed surviving surface.
  - Added optional `maxSurfaces` parameter to `A2uiSurfaceBloc(maxSurfaces: k)` enforcing bounded Least-Recently-Used (LRU) eviction of non-active surfaces.
- Added multi-surface navigation, discovery, and targeted rendering support (#283):
  - Added `SelectSurface({required String surfaceId})` event to switch active surface and trigger immediate state transitions.
  - Added `availableSurfaceIds` getter on `A2uiSurfaceBloc` and `SurfaceReady` returning an unmodifiable list of registered surfaces.
  - Added `getSurfaceReady(String surfaceId)` on `A2uiSurfaceBloc` to query state for any existing surface without mutating the active surface.
  - Added defensive validation routing missing surface errors to `onError()` and emitting `SurfaceError`.
- Added action submission recovery and completion lifecycle events (#284):
  - Added `CancelSubmission({String? error, String? surfaceId})` event to safely abort in-flight submissions and return state to `SurfaceReady`.
  - Added `CompleteAction({String? error, String? surfaceId})` event to conclude successful or erroneous action processing.
  - Form state, inputs, and components are preserved across submission cancellation and completion.
  - Automatically appends error messages to `validationErrors` and marks `isValid: false` when an error is provided.
- Remediated runtime error handling and validation findings (#269):
  - Fixed error observability by notifying `onError()` and rethrowing fatal `Error` instances.
  - Added form validation contract enforcement (`_validateForm()`) before dispatching `A2uiActionResponse`.
  - Added polymorphic `surfaceId` on `A2uiSurfaceState` hierarchy and included `payload` in `SurfaceSubmitting.==`.
  - Replaced unbuffered action responses broadcast stream with race-free buffered replay stream.
  - Added `StandardCatalog` declaring `Card` and `Divider` schemas, and dynamic child/action normalization.
  - Selectively re-exported curated `a2ui_core` public types in `bloc_signals_genui.dart`.

## 0.1.1

- Added `A2uiActionResponse.getFormValue<T>(String path)` for ergonomic retrieval of form data supporting flat keys, leading-slash paths, and nested dot-notation access.

## 0.1.0

- Initial release of `bloc_signals_genui`.
- Pure-Dart `A2uiSurfaceBloc` state container bridging Google's A2UI protocol with `BlocSignal`.
- Sealed presentation state machine: `SurfaceInitial`, `SurfaceStreaming`, `SurfaceReady`, `SurfaceSubmitting`, `SurfaceError`.
- Polymorphic event envelopes: `IngestStream`, `ProcessMessage`, `ProcessJsonMessage`, `ProcessMessages`, `UpdateFormField`, `SubmitAction`, `ResetSurface`.
- Built-in `restartable()` concurrency protection for streaming chunk ingestion.
- Zero-latency synchronous form mutations on `DataModel`.
- Formatted `A2uiActionResponse` agent tool calling callbacks.
