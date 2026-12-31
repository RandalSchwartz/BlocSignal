# Changelog

## Unreleased

- **Dependencies**: Bump `bloc_signals` constraint from `^1.11.0` to `^1.12.0` (#642).

## 2.3.0

- **Feat (lint)**: Add `prefer_builder_child` `INFO` rule flagging non-`const` static widget subtrees inside `BlocSignalBuilder`, `BlocSignalSelector`, and `BlocSignalConsumer` builder callbacks (#504).

## 2.2.0
- **Feat (lint)**: add `avoid_event_in_constructor` rule flagging `add()`, `emit()`, and `Future`/`FutureOr` async helper calls directly inside `BlocSignal` and `CubitSignal` constructors (#533).
- **Feat (lint)**: add `avoid_shadow_state_fields` rule flagging mutable fields and writable `Signal` fields inside `BlocSignal` and `CubitSignal` containers (#534).
- **Fix (lint)**: handle `PatternVariableDeclarationStatement` and sibling statement/guard `await` boundaries in `avoid_multiple_synchronous_emits` (#580).

## 2.1.1
- **Fix (lint)**: Scope `select`, `watch`, and `BlocSignalProvider` rules by package URI, allow fresh local variables in `create:`, and enforce `emit()` receiver ownership (#555).
- **Fix (lint)**: Detect `FunctionExpressionInvocation` (`on<E>((event, emit) { ... })`), deduplicate `_PathState` at control-flow join points, handle `await for` suspension boundaries and `SwitchExpression` arms, use `BlocContainerUtils.isBlocContainerDeclaration`, and migrate `avoid_multiple_synchronous_emits` tests to `runLintRule` (#554).
- **Dependencies**: Align intra-workspace `bloc_signals*` dependency constraints to current workspace floors (#561).

## 2.1.0

- **Feat (lint)**: Add 6 safety rules (`require_child_outside_multi_bloc_signal`, `require_hydrated_storage_prefix`, `require_hydrated_mixin_init`, `avoid_signal_creation_in_build`, `avoid_context_select_outside_build`, `avoid_unmanaged_signal_subscription`) and 9 automated IDE quick-fixes (`AddHydratedStoragePrefixFix`, `AddHydratedMixinInitFix`, `ReplaceContextSelectOutsideBuildFix`, `FixContextSelectGenericsFix`, `InsertToStreamForTransformerFix`, `BindUnusedSelectResultFix`, `RemoveManualCloseOnProvidedBlocFix`, `RemoveDuplicateEventHandlerFix`, `ReplaceContextWatchWithValueFix`), bringing `bloc_signals_lint` to 28 rules and 17 quick-fixes (#482).
- **Feat (lint)**: Add `avoid_bridging_in_build` warning rule and `avoid_emit_or_add_in_computed` error rule (#500).
- **Feat (lint)**: Extend `avoid_bridging_in_build` to all official adapter constructors (`StreamBlocSignal`, `FutureBlocSignal`, `SignalBlocSignal`, `ClassicBlocSignal`, `ClassicCubitSignal`, `BlocSignalToClassicBloc`, `BlocSignalToClassicCubit`, `RiverpodBlocSignal`, `RiverpodNotifierBlocSignal`), `.toClassicBloc()`, `.toClassicCubit()`, and `.toStream()`, and generalize `BlocContainerUtils.isUiComponentOrState` to support `State` / `Component` / `Widget` `MixinDeclaration`s across `avoid_bridging_in_build`, `avoid_signal_creation_in_build`, and `avoid_unmanaged_signal_effects` (#505).
- **Fix (lint)**: Extend `avoid_emit_or_add_in_computed` to support `Computed(...)` constructors, `computedFrom(...)` invocations, `signals_core` imports, and `ExtensionDeclaration` hosts via `BlocContainerUtils.nearestContainerOrExtensionDeclaration` (#506).
- **Fix (lint)**: Handle `ClassBody` (`EmptyClassBody` / `BlockClassBody`) exhaustively in `require_emit_in_helper_name`, `require_emit_in_helper_name_fix`, and `avoid_multiple_synchronous_emits`; align named `PrimaryConstructorDeclaration` + `EmptyClassBody` diagnostic tokens in `require_cubit_signal_mixin_init` and `require_hydrated_mixin_init`; and fix `EmptyFunctionBody` leading spacing (`this {` / `S() {`) in `require_cubit_signal_mixin_init_fix` (#489).

## 2.0.0

- **BREAKING (lint)**: Migrated `bloc_signals_lint` from `custom_lint` / `custom_lint_builder` to Dart's native `analysis_server_plugin` (`^0.3.26`, `analyzer: ^14.7.0`, `analyzer_plugin: ^0.14.20`) and bumped minimum Dart SDK constraint to `^3.13.0` (#439).
- **Fix (lint)**: Support `MixinDeclaration` and `BlocSignalMixin` hosts across `AvoidDuplicateEventHandlers`, `RequireEmitInHelperName` (+ `RequireEmitInHelperNameFix`), `AvoidRawSignalEffectsInBloc`, `RequireSuperOnEvent`, `AvoidPrimitiveEventTypes`, and `AvoidPseudoEventsInTelemetry`; support Jaspr components, `HookWidget`, and direct `build()` `effect()`/`computed()` allocations in `AvoidUnmanagedSignalEffects`; and flag omitted/invalid `context.select` generics and non-`context` `BuildContext` receivers across `AvoidInvalidContextSelectGenerics`, `PreferBlocSignalProviderReadInCallbacks`, and `AvoidUnusedSelectResult` (#477).

## 1.3.5

- **Fix (lint)**: `AvoidMultipleSynchronousEmits` now treats a `catch` clause as starting after a suspension boundary when the `try` body contains an `await` (outside nested closures, including `await for`), so the canonical `Loading` to terminal async pattern is no longer reported while synchronous double emissions still are (#406).

## 1.3.4

- **Fix (lint)**: Fix MixinElement NullCheckError in AvoidDirectSignalMutationOutsideBloc when mixins invoke .emit() and remove test AST workaround (#407).

## 1.3.3

- **Dependencies**: Align intra-workspace `bloc_signals` dependency constraint to `^1.5.0` (#334).
- **Refactor (lint)**: Remove dead `stopOnAwait` parameter and field in `_LinearAstVisitor` inside `AvoidMultipleSynchronousEmits` (#358).
- **Fix (lint)**: Recognize `ReplayMixin`, `HydratedMixin`, `HydratedCubitSignal`, and `HydratedBlocSignal` in AST and semantic container checks across `AvoidPseudoEventsInTelemetry`, `RequireEmitInHelperName`, `AvoidMultipleSynchronousEmits`, `AvoidRawSignalEffectsInBloc`, `AvoidDirectSignalMutationOutsideBloc`, and `AvoidPrimitiveEventTypes` (#333).

## 1.3.2

- **Fix (lint)**: Support `MixinDeclaration` on state containers, `ExpressionFunctionBody` arrow methods/closures, and `ContinueStatement` control flow in `AvoidMultipleSynchronousEmits` (#329).
- **Fix (lint)**: Add enclosing closure guard in `AvoidContextWatchForBlocState` and receiver guards in `AvoidInvalidContextSelectGenerics` and `AvoidManualCloseOnProvidedBloc` (#326).
- **Fix (fixes)**: Respect custom parameter names and convert arrow (`=>`) or empty function bodies into block bodies in `AddSuperOnEventFix` (#322).

## 1.3.1

- Fix `require_cubit_signal_mixin_init`:
  - Correct diagnostic message to suggest `initCubitSignal(initialState: ...)` instead of non-existent `initBlocSignal`.
  - Strictly check for `initCubitSignal` instead of accepting either name.
  - Report diagnostics directly on the constructor identifier token (or return type for unnamed constructors), allowing quick-fixes to target the specific constructor.
  - Skip factory constructors and redirecting generative constructors that cannot declare bodies or invoke instance methods.
- Fix `require_cubit_signal_mixin_init_fix`:
  - Support unnamed constructors (`Foo()`) and synthesize a default constructor when none is present on the class.
- Fix `use_provider_value_fix`:
  - Rewrite constructor invocation to `.value` constructor (preserving generic type arguments, for example `BlocSignalProvider<CounterBloc>.value(...)`).
  - Unwrap closure expressions (`(_) => instance` or `(context) => instance`) into direct values (`value: instance`).
- Fix `avoid_direct_signal_mutation_outside_bloc`:
  - Allow state emissions inside `MixinDeclaration` bodies constrained on `CubitSignal` or `BlocSignal` via `on` clauses.
  - Ensure strict AST scope boundaries so non-container classes cannot inherit emission permissions from ancestor mixins.

## 1.3.0

- Added custom analyzer rule `require_emit_in_helper_name`:
  - Flags private helper methods in state container classes calling `emit()` whose names do not reflect state emission.
- Added automated IDE quick-fix `RequireEmitInHelperNameFix`:
  - Renames private helper methods calling `emit()` and all internal call sites by appending `AndEmit` (for example `_prune` $\to$ `_pruneAndEmit`).
- Added custom analyzer rule `avoid_multiple_synchronous_emits`:
  - Flags multiple synchronous `emit()` calls along the same linear execution path without an intervening `await`, safeguarding single-frame state atomicity and preventing intermediate torn state leakage.
- Expanded rule suite to 18 rules with 8 automated quick-fixes and 100% AST unit test coverage across all rule and fix logic.

## 1.2.1

- Fix `require_cubit_signal_mixin_init` AST parsing to use `type.toSource()` instead of `type.name`.
  - Ensures full compatibility with dependency constraint lower bounds during `dart pub downgrade` analysis across all analyzer versions.

## 1.2.0

- Added custom analyzer rule `prefer_named_replay_constructor`:
  - Flags deprecated `super.positional(...)` constructor invocations in `ReplayCubit` and `ReplayBloc` subclasses, enforcing the framework-wide `super(initialState: ...)` named parameter standard.
- Added automated IDE quick-fix `ReplacePositionalReplayConstructorFix`:
  - Provides a 1-click IDE quick-fix (`Cmd + .` / `Alt + Enter` / `dart fix --apply`) that cleanly rewrites `super.positional(...)` to `super(initialState: ...)`, preserving any trailing named parameters (`limit:`, `maxHistoryLength:`, `equals:`).
- Updated test suite with full coverage across all 16 rules and 7 automated quick-fixes.

## 1.1.0

- Added 4 next-generation analyzer rules and diagnostics:
  - `require_cubit_signal_mixin_init`: Enforces calling `initCubitSignal(initialState: ...)` in constructors of classes mixing in `CubitSignalMixin` or `BlocSignalMixin`.
  - `avoid_context_watch_for_bloc_state`: Protects against repository scars by flagging `context.watch<T>()` in `build()` methods when reading state.
  - `avoid_raw_signal_effects_in_bloc`: Flags unmanaged top-level `effect()` calls in `BlocSignalBase` containers, recommending `createEffect()`.
  - `avoid_unused_select_result`: Flags discarded expressions of `context.select<T, R>(...)`.
- Added automated IDE quick-fixes:
  - `RequireCubitSignalMixinInitFix`: Auto-inserts `initCubitSignal(initialState: ...);`.
  - `ReplaceContextWatchWithReadFix`: Rewrites `context.watch<T>()` to `context.read<T>()`.
  - `AvoidRawSignalEffectsInBlocFix`: Rewrites `effect(` to `createEffect(`.
  - `UseProviderValueFix`: Rewrites `create:` to `value:` in `BlocSignalProvider`.
- Enhanced `avoid_emit_in_build` to properly allow state emissions inside event callback closures.

## 1.0.0+1

- Re-trigger pub.dev Pana static analysis.

## 1.0.0

- Official 1.0.0 production release.
- Update `bloc_signals` dependency constraint to `^1.0.0`.

## 0.9.0

- Staging release candidate for the 1.0.0 production milestone.
- Update `bloc_signals` dependency constraint to `^0.9.0`.

## 0.2.7

- Added 3 footgun prevention lint rules for stateful container lifecycles and disposal (`avoid_top_level_bloc_signal_instances`, `avoid_providing_existing_instance_with_create`, `avoid_manual_close_on_provided_bloc`).
- Add runnable `@example` code blocks to `AddSuperOnEventFix` and `PreferReadInCallbacksFix`.
- Add `test/src/fixes_test.dart` unit test suite for IDE quick fix classes.
- Update `bloc_signals` dependency to `^0.2.8`.

## 0.2.5

- Add comprehensive ecosystem package cross-linking table and motto to README.
- Add quick lint rule descriptions and quick-fix guides.
- Update `bloc_signals` dependency to `^0.2.6`.

## 0.2.4

- Tightened `analyzer` (`>=6.8.0 <15.0.0`) and `custom_lint_builder` (`>=0.8.0 <0.9.0`) dependency constraints to ensure full compatibility with the analyzer Element2 API and pass pub.dev lower-bound downgrade analysis.

## 0.2.2

- Added full runnable BLoC sample code in `example/example.dart` demonstrating custom lint rule invariants.

## 0.2.1

- Added example documentation and pubspec package topics to improve pub.dev score to 160/160.

## 0.2.0

- Added 3 Flutter UI lint rules:
  - `avoid_emit_in_build`: Flags state emissions (`emit`/`add`) directly inside Flutter `Widget.build()` methods.
  - `avoid_unmanaged_signal_effects`: Flags unassigned `effect()` calls created in Flutter `Widget` or `State` scopes.
  - `prefer_bloc_signal_provider_read_in_callbacks`: Warns on `context.watch<T>()` inside callback closures (for example `onPressed`).
- Added automated IDE quick-fixes (`Cmd+.` / `Alt+Enter`):
  - `AddSuperOnEventFix`: Automatically inserts `super.onEvent(event);`.
  - `PreferReadInCallbacksFix`: Automatically replaces `context.watch<T>()` with `context.read<T>()`.

## 0.1.0

- Initial release of `bloc_signals_lint`.
- Custom lint rules and analyzer diagnostics for `bloc_signals`:
  - `avoid_duplicate_event_handlers`: Flags duplicate `on<E>` event handler registrations.
  - `require_super_on_event`: Enforces `super.onEvent(event)` calls inside `onEvent` overrides.
  - `avoid_stream_transformers_on_bloc_signal`: Flags stream transformer method invocations directly on synchronous state containers.
  - `avoid_direct_signal_mutation_outside_bloc`: Prevents external code from calling protected `emit()` methods outside the state container class.
