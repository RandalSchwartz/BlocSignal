# Replay & Undo/Redo State Tracking (`bloc_signals_replay`)

The `bloc_signals_replay` package provides automatic undo and redo state tracking for `BlocSignal` and `CubitSignal` containers, mirroring Felix Angelov's `replay_bloc` package design.

---

## ⚡ Key Components

- **`ReplayMixin<State>`**: Shared base mixin on `BlocSignalBase<State>` providing `undo()`, `redo()`, `canUndo`, `canRedo`, `canUndoSignal`, `canRedoSignal`, `clearHistory()`, `limit`, `shouldReplay(state)`, `refreshReplayability()`, `onReset()`, and `emit(newState)` history recording. `canUndo` and `canRedo` are backed by reactive `Computed<bool>` signals (`autoDispose: false`) and all mutations execute inside `batch()` so `context.select`, `Watch`, `computed()`, and `effect()` update atomically with `stateValue`.
- **`ReplayCubit<State>` & `ReplayCubitMixin<State>`**: Extends or mixes into `CubitSignal<State>` (with `ReplayCubitMixin<State>` aliased to `ReplayMixin<State>`) to provide undo/redo history tracking.
- **`ReplayBloc<Event, State>` & `ReplayBlocMixin<Event, State>`**: Extends or mixes into `BlocSignal<Event, State>` alongside `ReplayMixin<State>` to provide undo/redo history tracking. Emits synthetic `_Undo` and `_Redo` events into `@protected onReplay(ReplayEvent)` and `onTransition` so observers track replay actions 1:1.
- **`ReplayEvent`**: Base event class for `ReplayBloc` events.

---

## 🚀 Basic Usage

### `ReplayCubit` Example

```dart
import 'package:bloc_signals_replay/bloc_signals_replay.dart';

class CounterCubit extends ReplayCubit<int> {
  CounterCubit() : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}

void main() {
  final cubit = CounterCubit();

  cubit.increment();    // stateValue is 1
  assert(cubit.canUndo);

  cubit.undo();         // stateValue is 0
  assert(cubit.canRedo);

  cubit.redo();         // stateValue is 1
}
```

### `ReplayBloc` Example

```dart
import 'package:bloc_signals_replay/bloc_signals_replay.dart';

sealed class CounterEvent extends ReplayEvent {
  const CounterEvent();
}

final class Increment extends CounterEvent {
  const Increment();
}

class CounterBloc extends ReplayBloc<CounterEvent, int> {
  CounterBloc() : super(initialState: 0) {
    on<Increment>((event, emit) => emit(stateValue + 1));
  }
}

void main() {
  final bloc = CounterBloc();

  bloc.add(const Increment()); // state is 1
  bloc.undo();                 // state is 0
  bloc.redo();                 // state is 1
}
```

---

## ⚙️ Advanced Configuration

### History Limit (`limit`)

Limit the maximum number of historical states stored in memory:

```dart
class BoundedCubit extends ReplayCubit<int> {
  // Store a maximum of 10 history entries
  BoundedCubit() : super(initialState: 0, limit: 10);
}
```

- **Dynamic Limit Adjustment**: The history bound can be inspected via `limit` getter or modified at runtime via `cubit.limit = newLimit` (or `bloc.limit = newLimit`). Lowering `limit` immediately trims existing history to the new bound, evicting the oldest entries first.
- **Clearing via Zero Limit**: Setting `limit <= 0` immediately clears both history and redo queues, disabling further tracking until a positive limit (or `null`) is set.
- **Unbounded History**: Setting `limit = null` removes bounds and allows unlimited history recording.
- **Redo History Enforcement**: When replaying previously undone states via `redo()`, the history queue is trimmed to `limit` as changes are restored, preventing history size from exceeding the configured bound if `limit` was lowered while entries resided in the redo stack.

### Selective Replaying (`shouldReplay`)

Override `shouldReplay` to filter out intermediate or ephemeral states during undo/redo traversal:

```dart
class SelectiveCubit extends ReplayCubit<MyState> {
  SelectiveCubit() : super(initialState: MyInitialState());

  @override
  bool shouldReplay(MyState state) {
    // Only replay persistent states, skipping transient loading states
    return state is! LoadingState;
  }
}
```

- **Atomic Traversal, Rollback, and Non-Signal Predicates**: `undo()` and `redo()` evaluate `shouldReplay` in a single linear pass ($O(N)$) from the active end of the stack rather than recursive $O(N^2)$ re-scans, preserving queues atomically if no candidate satisfies `shouldReplay` and restoring symmetrically across skipped entries. If `shouldReplay` reads reactive `Signal`s, `canUndo`, `canRedo`, `canUndoSignal`, and `canRedoSignal` update automatically; if it reads plain mutable fields, call `@protected refreshReplayability()` whenever those external conditions change to recompute replayability signals.

### Continuous-Gesture Coalescing (`shouldCoalesce`)

Override `@protected bool shouldCoalesce(State previousState, State currentState, State nextState)` to merge continuous transitions (such as slider drags or rapid text edits) into a single undo/redo step. If coalescing returns `true` and `equals(previousState, nextState)` is `true`, the net no-op entry is dropped from the undo stack automatically.

---

## 🛡️ Replay Execution Protection & Lifecycle Gating

### Duplicate Emission Protection & Mixin Composition Order Independence
Calling `undo()` or `redo()` invokes `@protected onUndo` / `@protected onRedo` hooks on `ReplayMixin` and triggers `this.emit()` inside `_emitDuringReplay(targetState)` with `_isReplaying` scoped strictly around that immediate restoration call (using a saved `wasReplaying` value in `try / finally`) inside the outer `batch()`. Because `_isReplaying` is restored to `false` before the outer `batch()` flushes reactive subscribers, downstream `emit()` overrides such as `HydratedMixin` (`package:bloc_signals_hydrate`) persist restored states regardless of mixin composition order, and cascading `emit()` or `bloc.add()` calls triggered by synchronous `effect()` or `state.subscribe()` listeners are recorded properly in history without being silently dropped.

### Lifecycle Gating
- **Automatic Disposal Cleanup (`close()`)**: `ReplayMixin.close()` (`@mustCallSuper`) automatically calls `clearHistory()`, releasing all retained state references in the undo/redo stack and resetting `canUndo` and `canRedo` to `false`.
- **Bounding Sensitive State History**: Applications holding sensitive state (for example passwords, authentication tokens, or personally identifiable information) should configure a bounded `limit` (or set `limit = 0` during sensitive flows) and call `clearHistory()` at logout or session boundaries so sensitive state instances are not retained in memory.
- **Post-Close Safety**: Once `close()` has been called, subsequent emissions (for example from pending asynchronous tasks) are strictly prevented from mutating or appending to the undo/redo history stack.
- **De-duplication**: When an `emit()` produces a value identical to the current state (`equals(stateValue, newState)`), it is skipped and does not pollute the history stack.
- **Synthetic Event Routing & `onReplay` Hook**: In `ReplayBloc`, internal `_Undo` and `_Redo` events are dispatched to `onReplay(ReplayEvent event)` (and `BlocSignalObserver.observer?.onEvent`), routed through `handleTransition` for observer `onTransition` notifications, and paired 1:1 with `BlocSignalObserver.observer?.onEventCompleted`. Synchronous `onReplay` overrides avoid extra `Future.value` allocations and fire `onEventCompleted` in a `try / finally` block around the replay action; when `onReplay` returns a `Future`, `onEventCompleted` is deferred via `.whenComplete(...)` inside the active `runZoned` context until both the replay action and the `Future` settle. Because `ReplayBlocMixin` does not override `onEvent` or `onTransition` with `covariant` supertypes, user subclasses can safely override `@override FutureOr<void> onEvent(MyEvent event)` and `@override void onTransition(Transition<MyEvent, State> transition)` with their concrete `Event` type without runtime `TypeError`s.
- **Zone Dispatch Token Isolation (`#475`)**: `ReplayBlocMixin._runReplayEvent` mints a per-invocation `BlocSignalZoneKeys.ambientZoneDispatchTokenKey` inside `runZoned` around `_notifyReplayEvent`, `action`, and `_notifyReplayEventCompleted` so nested `undo()` / `redo()` calls isolate their telemetry and OpenTelemetry spans from enclosing `add()` handlers.
- **Observer & Hook Exception Isolation (`SCAR-CORE-12`)**: During `undo()` and `redo()`, any `Exception` thrown by `BlocSignalObserver.onEvent`, `onTransition`, `onChange`, `onEventCompleted`, or a custom `onReplay` override (whether synchronous or asynchronous) is caught and routed to `onError()` without aborting state restoration.

