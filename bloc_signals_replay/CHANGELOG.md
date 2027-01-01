## Unreleased

- **Deprecate (replay)**: Deprecate `ReplayCubitMixin` (use `ReplayMixin`; `ReplayCubit` now mixes in `ReplayMixin` directly) and the `maxHistoryLength:` constructor parameter on `ReplayCubit`, `ReplayCubit.positional`, `ReplayBloc`, and `ReplayBloc.positional` (use `limit:`), targeting removal in `2.0.0` (#646).
- **Dependencies**: Bump `bloc_signals_hydrate` constraint from `^1.2.1` to `^1.2.2` (#642).

## 1.6.1

- **Refactor (replay)**: Implement `ResettableContainer` on `ReplayMixin`, prefer `HistorySuppressionHost` for `isHistorySuppressed` with a `1.x` fallback for bare `BlocSignalBase` subclasses, and migrate `ReplayBlocMixin` zone dispatch tokens to `BlocSignalZoneKeys.ambientZoneDispatchTokenKey` (#634).
- **Dependencies**: Bump `bloc_signals` to `^1.12.0`.

## 1.6.0

- **Fix (replay)**: Scope `_isReplaying` strictly around `this.emit(targetState)` inside `_emitDuringReplay` so synchronous `effect()` and `state.subscribe()` listeners triggered by `undo()` / `redo()` record cascading transitions on the undo stack while preserving `HydratedMixin` persistence in any mixin composition order (#557).
- **Feat (replay)**: Add `@protected void refreshReplayability()` on `ReplayMixin` to recompute `canUndo`, `canRedo`, `canUndoSignal`, and `canRedoSignal` when `shouldReplay` depends on non-signal fields (#557).
- **Fix (replay)**: Avoid `Future.value` allocation on synchronous `onReplay` overrides and defer `BlocSignalObserver.onEventCompleted` until both the replay action and any returned `Future` settle (#557).
- **Dependencies**: Align intra-workspace `bloc_signals*` dependency constraints to current workspace floors (#561).

## 1.5.0

- **Feat (replay)**: Add `@protected bool shouldCoalesce(previousState, currentState, nextState)` on `ReplayMixin` to merge continuous transitions into a single undo/redo step and drop net no-op entries (#479).

## 1.4.1

- **Fix (replay)**: Mint a per-invocation `BlocSignalBase.ambientZoneDispatchTokenKey` in `ReplayBlocMixin._runReplayEvent` and wrap `_notifyReplayEvent`, `action`, and `_notifyReplayEventCompleted` inside `runZoned` so nested `undo()`/`redo()` calls isolate their telemetry and OpenTelemetry spans from enclosing `add()` handlers (#475).
- **Dependencies**: Bump `bloc_signals` to `^1.9.0`.

## 1.4.0

- **Feat (replay)**: Back `canUndo` and `canRedo` with reactive `Computed<bool>` signals (`canUndoSignal` and `canRedoSignal`) and wrap `emit()`, `undo()`, `redo()`, and `clearHistory()` in `batch()` so `context.select`, `Watch`, `computed()`, and `effect()` track history availability atomically (#471).
- **Fix (replay)**: Override `onReset()` in `ReplayMixin` to clear history on container reset and skip history recording when `isHistorySuppressed` is active (#471).
- **Dependencies**: Bump `bloc_signals` to `^1.8.0`.

## 1.3.2

- **Fix (replay)**: Clear change stack on `close()` to release retained states and reset `canUndo`/`canRedo` (#428).
- **Docs (replay)**: Document bounding sensitive state history with `limit`, `clearHistory()`, and disposal cleanup (#428).

## 1.3.1

- **Fix (replay)**: Prevent ReplayBlocMixin.emit from silently dropping nested synchronous transitions during reactive effect callbacks (#409).
- **Fix (replay)**: Remove unsound `covariant` `onEvent`/`onTransition` overrides from `ReplayBlocMixin`, introduce `onReplay` hook, and pair `BlocSignalObserver.onEvent` with `onEventCompleted` on undo/redo (#408).

## 1.3.0

- **Dependencies**: Align intra-workspace `bloc_signals` dependency constraint to `^1.5.0` (#334).
- **Feat (replay)**: Extract shared undo/redo state and methods (`limit`, `undo()`, `redo()`, `canUndo`, `canRedo`, `clearHistory()`, `shouldReplay()`) into `ReplayMixin` base mixin shared by `ReplayCubitMixin` and `ReplayBlocMixin`, and route `undo()` / `redo()` restorations through `emit()` so downstream mixins (such as `HydratedMixin`) persist restored states regardless of mixin composition order (#333).

## 1.2.0

- **Fix (replay)**: Trim existing history when lowering `limit` at runtime, clear history and redos when `limit <= 0`, enforce history limits during `redo()`, and implement atomic single-pass traversal for `shouldReplay` evaluation in `undo()` and `redo()` (#319).
- **Fix (replay)**: Isolate observer exceptions in `ReplayBlocMixin` (`onTransition`, `onEvent`, and `_notifyReplayEvent`) using `on Exception catch` and filtered `catchError(..., test: (e) => e is Exception)`, routing recoverable exceptions to `onError` without aborting `undo()` / `redo()` state transitions while allowing fatal Dart `Error`s to fail fast (#317).

## 1.1.2

- **Fix (replay)**: Guard `undo()` and `redo()` with `if (isClosed) return;` in `ReplayCubitMixin` and `ReplayBlocMixin`, preventing `AssertionError` and corrupted history availability flags when invoked after container disposal (#297).

## 1.1.1

- **Fix (replay)**: Gate history recording against core emission rejection (`isClosed` and `equals(stateValue, newState)`) so unchanged states or emissions after closure do not add undo entries or wipe active redo stacks (#268).
- **Fix (replay)**: Guard undo and redo executions with `_isReplaying` flag to prevent state replay from pushing redundant history entries (#268).
- **Fix (replay)**: Eliminate duplicate `onTransition` notifications on `ReplayBloc` undo/redo by routing synthetic replay events through `handleTransition` (#268).

## 1.1.0

- **Constructor Alignment**: Support named parameter `required State initialState` on `ReplayCubit` and `ReplayBloc` constructors to align with framework-wide conventions (#224).
- **Migration Path**: Existing subclasses calling positional `super(initialState)` can update to named `super(initialState: initialState)` or invoke the backward-compatible `@Deprecated` constructor `super.positional(initialState)`.
- Add `maxHistoryLength` parameter as a named alias for `limit`.

## 1.0.0+1

- Re-trigger pub.dev Pana static analysis.

## 1.0.0

- Official 1.0.0 production release.
- Update `bloc_signals` dependency constraint to `^1.0.0`.

## 0.9.0

- Staging release candidate for the 1.0.0 production milestone.
- Update `bloc_signals` dependency constraint to `^0.9.0`.

## 0.1.1

- Add top-level `example/example.dart` for 100% pub.dev score checklist compliance.
- Update `bloc_signals` dependency to `^0.2.9` for explicit default constructor doc comments.

## 0.1.0

- Initial release of `bloc_signals_replay`.
- Add `ReplayCubit` and `ReplayCubitMixin` for method-driven `CubitSignal` containers.
- Add `ReplayBloc` and `ReplayBlocMixin` for event-driven `BlocSignal` containers with synthetic `_Undo` and `_Redo` transition tracing.
- Add `_ChangeStack` supporting configurable history limits (`limit`) and state filtering (`shouldReplay`).
