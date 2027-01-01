import 'dart:async';
import 'dart:collection';

import 'package:bloc_signals/bloc_signals.dart';
import 'package:meta/meta.dart';
import 'package:signals_core/signals_core.dart';

part 'change_stack.dart';
part 'replay_bloc.dart';

/// {@template replay_cubit}
/// A specialized [CubitSignal] which supports `undo` and `redo` operations.
///
/// [ReplayCubit] accepts an optional `limit` which determines
/// the max size of the history stack.
///
/// ```dart
/// class CounterCubit extends ReplayCubit<int> {
///   CounterCubit() : super(initialState: 0);
///
///   void increment() => emit(stateValue + 1);
/// }
/// ```
///
/// Then the built-in `undo` and `redo` operations can be used:
///
/// ```dart
/// final cubit = CounterCubit();
/// cubit.increment(); // 1
/// cubit.undo();      // 0
/// cubit.redo();      // 1
/// ```
/// {@endtemplate}
abstract class ReplayCubit<State> extends CubitSignal<State>
    with ReplayMixin<State> {
  /// {@macro replay_cubit}
  ReplayCubit({
    required super.initialState,
    int? limit,
    @Deprecated('Use limit instead. Will be removed in 2.0.0.')
    int? maxHistoryLength,
    super.equals,
    super.options,
  }) {
    final effectiveLimit = limit ?? maxHistoryLength;
    if (effectiveLimit != null) {
      this.limit = effectiveLimit;
    }
  }

  /// Creates a [ReplayCubit] with a positional [initialState].
  @Deprecated('Use named parameter initialState: instead')
  ReplayCubit.positional(
    State initialState, {
    int? limit,
    @Deprecated('Use limit instead. Will be removed in 2.0.0.')
    int? maxHistoryLength,
    super.equals,
    super.options,
  }) : super(initialState: initialState) {
    final effectiveLimit = limit ?? maxHistoryLength;
    if (effectiveLimit != null) {
      this.limit = effectiveLimit;
    }
  }
}

/// A base mixin which enables `undo` and `redo` operations for
/// [BlocSignalBase] classes.
///
/// ```dart
/// class CounterCubit extends CubitSignal<int> with ReplayMixin<int> {
///   CounterCubit() : super(initialState: 0);
///
///   void increment() => emit(stateValue + 1);
/// }
/// ```
///
/// ## Memory Management and Sensitive State
///
/// Because [ReplayMixin] retains historical state instances in memory,
/// applications holding sensitive state (for example passwords, authentication
/// tokens, or personally identifiable information) should configure a bounded
/// [limit] (or set `limit = 0` during sensitive flows) and call [clearHistory]
/// at logout or session boundaries. Calling [close] automatically invokes
/// [clearHistory] to release retained state references and reset [canUndo]
/// and [canRedo].
mixin ReplayMixin<State> on BlocSignalBase<State>
    implements ResettableContainer {
  late final _changeStack = _ChangeStack<State>(shouldReplay: shouldReplay);

  /// The internal `undo`/`redo` size limit.
  ///
  /// If `null`, there is no limit. For containers holding sensitive state (for
  /// example passwords, authentication tokens, or personally identifiable
  /// information), configure a bounded [limit] or set `limit = 0` during
  /// sensitive flows to prevent unbounded retention in memory.
  int? get limit => _changeStack.limit;

  /// Sets the internal `undo`/`redo` size limit.
  ///
  /// By default there is no limit. Setting `limit` to `0` or less immediately
  /// clears existing history and disables further recording until a positive
  /// limit (or `null`) is configured.
  set limit(int? limit) => _changeStack.limit = limit;

  bool _isReplaying = false;

  late final Computed<bool> _canUndo = computed<bool>(() {
    _changeStack.revision;
    return _changeStack.canUndo;
  });

  late final Computed<bool> _canRedo = computed<bool>(() {
    _changeStack.revision;
    return _changeStack.canRedo;
  });

  @override
  void emit(State newState) {
    if (isClosed) return;
    if (equals(stateValue, newState)) return;

    final oldState = stateValue;
    batch(() {
      if (!_isReplaying && !_isHostHistorySuppressed) {
        final last = _changeStack.lastChange;
        if (last != null &&
            shouldCoalesce(last._oldValue, oldState, newState)) {
          if (equals(last._oldValue, newState)) {
            _changeStack.dropLast();
          } else {
            final coalescedOld = last._oldValue;
            _changeStack.replaceLast(
              _Change<State>(
                coalescedOld,
                newState,
                () => onRedo(() => _emitDuringReplay(newState)),
                (val) => onUndo(() => _emitDuringReplay(val)),
              ),
            );
          }
        } else {
          _changeStack.add(
            _Change<State>(
              oldState,
              newState,
              () => onRedo(() => _emitDuringReplay(newState)),
              (val) => onUndo(() => _emitDuringReplay(val)),
            ),
          );
        }
      }
      super.emit(newState);
    });
  }

  void _emitDuringReplay(State targetState) {
    final wasReplaying = _isReplaying;
    _isReplaying = true;
    try {
      emit(targetState);
    } finally {
      _isReplaying = wasReplaying;
    }
  }

  /// Executes a redo restoration [action].
  ///
  /// Subclasses or mixins can override this to wrap restoration with event
  /// notifications or zone values.
  @protected
  void onRedo(void Function() action) => action();

  /// Executes an undo restoration [action].
  ///
  /// Subclasses or mixins can override this to wrap restoration with event
  /// notifications or zone values.
  @protected
  void onUndo(void Function() action) => action();

  /// Undo the last change.
  void undo() {
    if (isClosed) return;
    batch(_changeStack.undo);
  }

  /// Redo the previous change.
  void redo() {
    if (isClosed) return;
    batch(_changeStack.redo);
  }

  /// A reactive signal tracking whether [undo] can currently be performed.
  ///
  /// Useful for passing directly to signal builders or combining with other
  /// `computed` signals without wrapping in a getter.
  ReadonlySignal<bool> get canUndoSignal => _canUndo;

  /// A reactive signal tracking whether [redo] can currently be performed.
  ///
  /// Useful for passing directly to signal builders or combining with other
  /// `computed` signals without wrapping in a getter.
  ReadonlySignal<bool> get canRedoSignal => _canRedo;

  /// Checks whether the undo/redo stack can perform an undo operation.
  ///
  /// Reading [canUndo] inside a `computed`, `effect`, `Watch`, or
  /// `context.select` automatically subscribes to history changes.
  bool get canUndo => _canUndo.value;

  /// Checks whether the undo/redo stack can perform a redo operation.
  ///
  /// Reading [canRedo] inside a `computed`, `effect`, `Watch`, or
  /// `context.select` automatically subscribes to history changes.
  bool get canRedo => _canRedo.value;

  /// Clears internal undo/redo history.
  ///
  /// Call [clearHistory] at logout or session boundaries when a container
  /// holds sensitive state (for example passwords, authentication tokens, or
  /// personally identifiable information) to release retained state
  /// references immediately.
  void clearHistory() => batch(_changeStack.clear);

  bool get _isHostHistorySuppressed {
    final Object self = this;
    if (self is HistorySuppressionHost) {
      // Accessing protocol hook on host container.
      // ignore: invalid_use_of_protected_member
      return self.isHistorySuppressed;
    }
    // 1.x fallback for bare BlocSignalBase subclasses without
    // HistorySuppressionHost.
    // ignore: deprecated_member_use
    return isHistorySuppressed;
  }

  @override
  @protected
  @mustCallSuper
  void onReset() {
    clearHistory();
    // 1.x super chaining retained until Stage 4 (2.0.0) switches bound to
    // ResettableContainer.
    // ignore: deprecated_member_use
    super.onReset();
  }

  /// Closes the container and clears the internal undo/redo history.
  ///
  /// Automatically invokes [clearHistory] to release retained state references
  /// and reset [canUndo] and [canRedo] to `false`.
  @override
  @mustCallSuper
  Future<void> close() {
    clearHistory();
    return super.close();
  }

  /// Checks whether the given state should be replayed from the undo/redo
  /// stack.
  ///
  /// This is called at the time the state is being restored and when evaluating
  /// [canUndo] and [canRedo]. By default [shouldReplay] always returns `true`.
  ///
  /// If your override reads reactive `Signal`s, [canUndo], [canRedo],
  /// [canUndoSignal], and [canRedoSignal] track those dependencies
  /// automatically. If it reads plain non-signal fields, call
  /// [refreshReplayability] whenever those external conditions change so
  /// reactive subscribers recompute.
  bool shouldReplay(State state) => true;

  /// Invalidates [canUndo], [canRedo], [canUndoSignal], and [canRedoSignal] so
  /// [shouldReplay] is re-evaluated for non-signal predicates.
  ///
  /// Call this from subclasses whose [shouldReplay] override depends on plain
  /// mutable fields rather than reactive `Signal`s.
  ///
  /// ```dart
  /// class GuardedCounterCubit extends ReplayCubit<int> {
  ///   GuardedCounterCubit() : super(initialState: 0);
  ///
  ///   bool _isLocked = false;
  ///
  ///   void setLocked(bool locked) {
  ///     _isLocked = locked;
  ///     refreshReplayability();
  ///   }
  ///
  ///   @override
  ///   bool shouldReplay(int state) => !_isLocked;
  /// }
  /// ```
  @protected
  void refreshReplayability() => batch(_changeStack._bumpRevision);

  /// Determines whether an incoming transition from [currentState] to
  /// [nextState] should be coalesced into the previous undo entry whose
  /// starting state was [previousState].
  ///
  /// Override this hook to merge continuous gestures (such as slider drags,
  /// freehand drawing strokes, or rapid text edits) into a single undoable
  /// step. When this returns `true` and `equals(previousState, nextState)` is
  /// also `true`, the no-op undo entry is dropped automatically.
  ///
  /// Defaults to `false`.
  @protected
  bool shouldCoalesce(
    State previousState,
    State currentState,
    State nextState,
  ) =>
      false;
}

/// A mixin which enables `undo` and `redo` operations for [BlocSignalBase] and
/// [CubitSignal] classes.
///
/// Deprecated in favor of [ReplayMixin].
///
/// ```dart
/// class CounterCubit extends CubitSignal<int> with ReplayMixin<int> {
///   CounterCubit() : super(initialState: 0);
///
///   void increment() => emit(stateValue + 1);
/// }
/// ```
@Deprecated('Use ReplayMixin instead. Will be removed in 2.0.0.')
typedef ReplayCubitMixin<State> = ReplayMixin<State>;
