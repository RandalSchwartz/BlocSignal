import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:bloc_signals_replay/bloc_signals_replay.dart';
import 'package:signals_core/signals_core.dart';
import 'package:test/test.dart';

import 'cubits/counter_cubit.dart';

class _CloseOverrideCounterCubit extends CounterCubit {
  bool closeOverrideCalled = false;

  @override
  Future<void> close() {
    closeOverrideCalled = true;
    return super.close();
  }
}

void main() {
  group('ReplayCubit', () {
    group('initial state', () {
      test('is correct', () {
        expect(CounterCubit().stateValue, 0);
      });
    });

    group('canUndo', () {
      test('is false when no state changes have occurred', () async {
        final cubit = CounterCubit();
        expect(cubit.canUndo, isFalse);
        await cubit.close();
      });

      test('is true when a single state change has occurred', () async {
        final cubit = CounterCubit()..increment();
        expect(cubit.canUndo, isTrue);
        await cubit.close();
      });

      test('is false when undos have been exhausted', () async {
        final cubit = CounterCubit()
          ..increment()
          ..undo();
        expect(cubit.canUndo, isFalse);
        await cubit.close();
      });
    });

    group('canRedo', () {
      test('is false when no state changes have occurred', () async {
        final cubit = CounterCubit();
        expect(cubit.canRedo, isFalse);
        await cubit.close();
      });

      test('is true when a single undo has occurred', () async {
        final cubit = CounterCubit()
          ..increment()
          ..undo();
        expect(cubit.canRedo, isTrue);
        await cubit.close();
      });

      test('is false when redos have been exhausted', () async {
        final cubit = CounterCubit()
          ..increment()
          ..undo()
          ..redo();
        expect(cubit.canRedo, isFalse);
        await cubit.close();
      });

      test('does not clear redos when equal state is emitted', () async {
        final cubit = CounterCubit()
          ..increment()
          ..undo();
        expect(cubit.canRedo, isTrue);
        cubit.emitSelf();
        expect(cubit.canRedo, isTrue);
        await cubit.close();
      });

      test('does not add undo entry when equal state is emitted', () async {
        final cubit = CounterCubit()..emitSelf();
        expect(cubit.canUndo, isFalse);
        await cubit.close();
      });

      test('does not record history after close', () async {
        final cubit = CounterCubit();
        await cubit.close();
        cubit.increment();
        expect(cubit.canUndo, isFalse);
      });

      test(
        '(Issue #297: F6) does not mutate history or throw when undo or redo '
        'is called after close',
        () async {
          final cubit = CounterCubit()..increment();
          expect(cubit.canUndo, isTrue);
          expect(cubit.canRedo, isFalse);
          await cubit.close();

          expect(cubit.undo, returnsNormally);
          expect(cubit.stateValue, equals(1));
          expect(cubit.canUndo, isFalse);
          expect(cubit.canRedo, isFalse);

          expect(cubit.redo, returnsNormally);
          expect(cubit.stateValue, equals(1));
          expect(cubit.canUndo, isFalse);
          expect(cubit.canRedo, isFalse);
        },
      );
    });

    group('clearHistory', () {
      test('clears history and redos on new cubit', () async {
        final cubit = CounterCubit()
          ..increment()
          ..clearHistory();
        expect(cubit.canRedo, isFalse);
        expect(cubit.canUndo, isFalse);
        await cubit.close();
      });

      test(
        '(Issue #428) clears change stack on close() and resets canUndo and '
        'canRedo',
        () async {
          final cubit = CounterCubit()
            ..increment()
            ..increment()
            ..undo();
          expect(cubit.canUndo, isTrue);
          expect(cubit.canRedo, isTrue);

          await cubit.close();

          expect(cubit.canUndo, isFalse);
          expect(cubit.canRedo, isFalse);
          expect(cubit.undo, returnsNormally);
          expect(cubit.redo, returnsNormally);
          expect(cubit.stateValue, equals(1));
        },
      );

      test(
        '(Issue #428) clears change stack when subclass overrides close() and '
        'calls super.close()',
        () async {
          final cubit = _CloseOverrideCounterCubit()
            ..increment()
            ..increment()
            ..undo();
          expect(cubit.canUndo, isTrue);
          expect(cubit.canRedo, isTrue);

          await cubit.close();

          expect(cubit.closeOverrideCalled, isTrue);
          expect(cubit.canUndo, isFalse);
          expect(cubit.canRedo, isFalse);
        },
      );
    });

    group('undo', () {
      test('does nothing when no state changes have occurred', () async {
        final states = <int>[];
        final cubit = CounterCubit();
        final dispose = cubit.state.subscribe(states.add);
        cubit.undo();
        await cubit.close();
        dispose();
        expect(states, [0]);
      });

      test('does nothing when limit is 0', () async {
        final states = <int>[];
        final cubit = CounterCubit(limit: 0);
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..undo();
        await cubit.close();
        dispose();
        expect(states, [0, 1]);
      });

      test('skips states filtered out by shouldReplay at undo time', () async {
        final states = <int>[];
        final cubit = CounterCubit(shouldReplayCallback: (i) => !i.isEven);
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..increment()
          ..undo()
          ..undo()
          ..undo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 3, 1]);
      });

      test(
          "doesn't skip states that would be filtered out by shouldReplay "
          'at transition time but not at undo time', () async {
        var replayEvens = false;
        final states = <int>[];
        final cubit = CounterCubit(
          shouldReplayCallback: (i) => !i.isEven || replayEvens,
        );
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..increment();
        replayEvens = true;
        cubit
          ..undo()
          ..undo()
          ..undo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 3, 2, 1, 0]);
      });

      test('loses history outside of limit', () async {
        final states = <int>[];
        final cubit = CounterCubit(limit: 1);
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..undo()
          ..undo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 1]);
      });

      test('reverts to initial state', () async {
        final states = <int>[];
        final cubit = CounterCubit();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..undo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 0]);
      });

      test('reverts to previous state with multiple state changes', () async {
        final states = <int>[];
        final cubit = CounterCubit();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..undo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 1]);
      });

      test('preserves undo order under synchronous nested effect emissions',
          () async {
        final cubit = CounterCubit();
        // A reactive effect listening to state 1 synchronously emits state 2.
        final disposeEffect = cubit.attachAutoIncrementEffect(1);

        cubit.increment(); // triggers effect -> emits 2
        expect(cubit.stateValue, 2);

        // Dispose reactive effect so restoring state 1 doesn't re-trigger it.
        disposeEffect();

        // Undo 2 -> 1 -> 0
        cubit.undo();
        expect(cubit.stateValue, 1);
        cubit.undo();
        expect(cubit.stateValue, 0);

        await cubit.close();
      });
    });

    group('redo', () {
      test('does nothing when no state changes have occurred', () async {
        final states = <int>[];
        final cubit = CounterCubit();
        final dispose = cubit.state.subscribe(states.add);
        cubit.redo();
        await cubit.close();
        dispose();
        expect(states, [0]);
      });

      test('does nothing when no undos have occurred', () async {
        final states = <int>[];
        final cubit = CounterCubit();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..redo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2]);
      });

      test('works when one undo has occurred', () async {
        final states = <int>[];
        final cubit = CounterCubit();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..undo()
          ..redo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 1, 2]);
      });

      test('does nothing when undos have been exhausted', () async {
        final states = <int>[];
        final cubit = CounterCubit();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..undo()
          ..redo()
          ..redo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 1, 2]);
      });

      test(
          'does nothing when undos has occurred '
          'followed by a new state change', () async {
        final states = <int>[];
        final cubit = CounterCubit();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..undo()
          ..decrement()
          ..redo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 1, 0]);
      });

      test(
          'redo does not redo states which were'
          ' filtered out by shouldReplay at undo time', () async {
        final states = <int>[];
        final cubit = CounterCubit(shouldReplayCallback: (i) => !i.isEven);
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..increment()
          ..undo()
          ..undo()
          ..undo()
          ..redo()
          ..redo()
          ..redo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 3, 1, 3]);
      });

      test(
          'redo does not redo states which were'
          ' filtered out by shouldReplay at transition time', () async {
        var replayEvens = false;
        final states = <int>[];
        final cubit = CounterCubit(
          shouldReplayCallback: (i) => !i.isEven || replayEvens,
        );
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..increment()
          ..undo()
          ..undo()
          ..undo();
        replayEvens = true;
        cubit
          ..redo()
          ..redo()
          ..redo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 3, 1, 2, 3]);
      });
    });
  });

  group('ReplayCubitMixin', () {
    group('initial state', () {
      test('is correct', () {
        expect(CounterCubitMixin().stateValue, 0);
      });
    });

    group('canUndo', () {
      test('is false when no state changes have occurred', () async {
        final cubit = CounterCubitMixin();
        expect(cubit.canUndo, isFalse);
        await cubit.close();
      });

      test('is true when a single state change has occurred', () async {
        final cubit = CounterCubitMixin()..increment();
        expect(cubit.canUndo, isTrue);
        await cubit.close();
      });

      test('is false when undos have been exhausted', () async {
        final cubit = CounterCubitMixin()
          ..increment()
          ..undo();
        expect(cubit.canUndo, isFalse);
        await cubit.close();
      });
    });

    group('canRedo', () {
      test('is false when no state changes have occurred', () async {
        final cubit = CounterCubitMixin();
        expect(cubit.canRedo, isFalse);
        await cubit.close();
      });

      test('is true when a single undo has occurred', () async {
        final cubit = CounterCubitMixin()
          ..increment()
          ..undo();
        expect(cubit.canRedo, isTrue);
        await cubit.close();
      });

      test('is false when redos have been exhausted', () async {
        final cubit = CounterCubitMixin()
          ..increment()
          ..undo()
          ..redo();
        expect(cubit.canRedo, isFalse);
        await cubit.close();
      });
    });

    group('clearHistory', () {
      test('clears history and redos on new cubit', () async {
        final cubit = CounterCubitMixin()
          ..increment()
          ..clearHistory();
        expect(cubit.canRedo, isFalse);
        expect(cubit.canUndo, isFalse);
        await cubit.close();
      });
    });

    group('undo', () {
      test('does nothing when no state changes have occurred', () async {
        final states = <int>[];
        final cubit = CounterCubitMixin();
        final dispose = cubit.state.subscribe(states.add);
        cubit.undo();
        await cubit.close();
        dispose();
        expect(states, [0]);
      });

      test('does nothing when limit is 0', () async {
        final states = <int>[];
        final cubit = CounterCubitMixin(limit: 0);
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..undo();
        await cubit.close();
        dispose();
        expect(states, [0, 1]);
      });

      test('loses history outside of limit', () async {
        final states = <int>[];
        final cubit = CounterCubitMixin(limit: 1);
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..undo()
          ..undo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 1]);
      });

      test('reverts to initial state', () async {
        final states = <int>[];
        final cubit = CounterCubitMixin();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..undo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 0]);
      });

      test('reverts to previous state with multiple state changes', () async {
        final states = <int>[];
        final cubit = CounterCubitMixin();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..undo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 1]);
      });
    });

    group('redo', () {
      test('does nothing when no state changes have occurred', () async {
        final states = <int>[];
        final cubit = CounterCubitMixin();
        final dispose = cubit.state.subscribe(states.add);
        cubit.redo();
        await cubit.close();
        dispose();
        expect(states, [0]);
      });

      test('does nothing when no undos have occurred', () async {
        final states = <int>[];
        final cubit = CounterCubitMixin();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..redo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2]);
      });

      test('works when one undo has occurred', () async {
        final states = <int>[];
        final cubit = CounterCubitMixin();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..undo()
          ..redo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 1, 2]);
      });

      test('does nothing when undos have been exhausted', () async {
        final states = <int>[];
        final cubit = CounterCubitMixin();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..undo()
          ..redo()
          ..redo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 1, 2]);
      });

      test(
          'does nothing when undos has occurred '
          'followed by a new state change', () async {
        final states = <int>[];
        final cubit = CounterCubitMixin();
        final dispose = cubit.state.subscribe(states.add);
        cubit
          ..increment()
          ..increment()
          ..undo()
          ..decrement()
          ..redo();
        await cubit.close();
        dispose();
        expect(states, [0, 1, 2, 1, 0]);
      });
    });

    group('named constructor & history limits ergonomics', () {
      test(
        'supports named initialState and maxHistoryLength parameter',
        () async {
          final cubit = _NamedCounterCubit(
            initialState: 10,
            maxHistoryLength: 2,
          );
          expect(cubit.stateValue, 10);
          cubit
            ..increment() // 11
            ..increment() // 12
            ..increment(); // 13
          expect(cubit.stateValue, 13);
          cubit.undo();
          expect(cubit.stateValue, 12);
          cubit.undo();
          expect(cubit.stateValue, 11);
          expect(cubit.canUndo, isFalse); // Limited to 2 historical states
          await cubit.close();
        },
      );

      test(
        'supports deprecated positional constructor for backward compatibility',
        () async {
          final cubit = _PositionalCounterCubit(10, limit: 2);
          expect(cubit.stateValue, 10);
          cubit
            ..increment()
            ..increment()
            ..increment();
          expect(cubit.stateValue, 13);
          cubit.undo();
          expect(cubit.stateValue, 12);
          cubit.undo();
          expect(cubit.stateValue, 11);
          expect(cubit.canUndo, isFalse);
          await cubit.close();
        },
      );
    });
  });

  group(
      '(Issue #319: R5) runtime limit trimming & atomic shouldReplay '
      'traversal', () {
    group('ReplayCubit', () {
      test('runtime limit lowering trims existing _history', () async {
        final cubit = CounterCubit();
        addTearDown(cubit.close);
        for (var i = 1; i <= 5; i++) {
          cubit.increment();
        }
        expect(cubit.stateValue, 5);

        cubit.limit = 2;
        expect(cubit.limit, 2);

        cubit
          ..undo()
          ..undo()
          ..undo()
          ..undo()
          ..undo();

        expect(cubit.stateValue, 3);
        expect(cubit.canUndo, isFalse);
      });

      test('runtime limit = 0 clears existing _history and _redos', () async {
        final cubit = CounterCubit();
        addTearDown(cubit.close);
        cubit
          ..increment()
          ..increment()
          ..increment();
        expect(cubit.stateValue, 3);

        cubit.undo();
        expect(cubit.stateValue, 2);
        expect(cubit.canUndo, isTrue);
        expect(cubit.canRedo, isTrue);

        cubit.limit = 0;
        expect(cubit.limit, 0);
        expect(cubit.canUndo, isFalse);
        expect(cubit.canRedo, isFalse);

        cubit.undo();
        expect(cubit.stateValue, 2);
        cubit.redo();
        expect(cubit.stateValue, 2);
      });

      test('runtime limit = null restores unbounded history', () async {
        final cubit = CounterCubit(limit: 1);
        addTearDown(cubit.close);
        cubit
          ..increment()
          ..increment();
        expect(cubit.stateValue, 2);

        cubit.limit = null;
        expect(cubit.limit, isNull);

        cubit
          ..increment()
          ..increment()
          ..increment();
        expect(cubit.stateValue, 5);

        cubit
          ..undo()
          ..undo()
          ..undo()
          ..undo();
        expect(cubit.stateValue, 1);
        expect(cubit.canUndo, isFalse);
      });

      test(
        'lowering limit while entries are in _redos trims _history upon redo()',
        () async {
          final cubit = CounterCubit();
          addTearDown(cubit.close);
          cubit
            ..increment()
            ..increment()
            ..increment()
            ..increment();
          expect(cubit.stateValue, 4);

          cubit
            ..undo()
            ..undo();
          expect(cubit.stateValue, 2);

          cubit.limit = 2;
          expect(cubit.limit, 2);

          cubit
            ..redo()
            ..redo();
          expect(cubit.stateValue, 4);

          cubit
            ..undo()
            ..undo()
            ..undo()
            ..undo();
          expect(cubit.stateValue, 2);
          expect(cubit.canUndo, isFalse);
        },
      );

      test(
        'single-pass shouldReplay evaluation & atomic rollback when no '
        'replayable target exists',
        () async {
          var evaluations = 0;
          final cubitA = CounterCubit(
            shouldReplayCallback: (s) {
              evaluations++;
              return s == 1;
            },
          );
          addTearDown(cubitA.close);

          for (var i = 1; i <= 5; i++) {
            cubitA.increment();
          }
          expect(cubitA.stateValue, 5);
          evaluations = 0;

          cubitA.undo();
          expect(cubitA.stateValue, 1);
          expect(evaluations, 4);

          var allowReplay = false;
          final cubitB = CounterCubit(
            shouldReplayCallback: (s) => allowReplay,
          );
          addTearDown(cubitB.close);

          cubitB
            ..increment()
            ..increment()
            ..increment();
          expect(cubitB.stateValue, 3);

          cubitB.undo();
          expect(cubitB.stateValue, 3);
          expect(cubitB.canRedo, isFalse);

          allowReplay = true;
          expect(cubitB.canUndo, isTrue);
          cubitB.undo();
          expect(cubitB.stateValue, 2);

          allowReplay = false;
          cubitB.redo();
          expect(cubitB.stateValue, 2);

          allowReplay = true;
          expect(cubitB.canRedo, isTrue);
          cubitB.redo();
          expect(cubitB.stateValue, 3);

          final cubitC = CounterCubit(
            shouldReplayCallback: (s) => s.isOdd,
          );
          addTearDown(cubitC.close);

          cubitC
            ..increment()
            ..increment()
            ..increment();
          expect(cubitC.stateValue, 3);

          cubitC.undo();
          expect(cubitC.stateValue, 1);
          expect(cubitC.canUndo, isFalse);

          cubitC.redo();
          expect(cubitC.stateValue, 3);
          expect(cubitC.canRedo, isFalse);

          cubitC.undo();
          expect(cubitC.stateValue, 1);
          cubitC.redo();
          expect(cubitC.stateValue, 3);
        },
      );
    });

    group('ReplayCubitMixin', () {
      test('runtime limit lowering trims existing _history', () async {
        final cubit = CounterCubitMixin();
        addTearDown(cubit.close);
        for (var i = 1; i <= 5; i++) {
          cubit.increment();
        }
        expect(cubit.stateValue, 5);

        cubit.limit = 2;
        expect(cubit.limit, 2);

        cubit
          ..undo()
          ..undo()
          ..undo()
          ..undo()
          ..undo();

        expect(cubit.stateValue, 3);
        expect(cubit.canUndo, isFalse);
      });

      test('runtime limit = 0 clears existing _history and _redos', () async {
        final cubit = CounterCubitMixin();
        addTearDown(cubit.close);
        cubit
          ..increment()
          ..increment()
          ..increment();
        expect(cubit.stateValue, 3);

        cubit.undo();
        expect(cubit.stateValue, 2);
        expect(cubit.canUndo, isTrue);
        expect(cubit.canRedo, isTrue);

        cubit.limit = 0;
        expect(cubit.limit, 0);
        expect(cubit.canUndo, isFalse);
        expect(cubit.canRedo, isFalse);

        cubit.undo();
        expect(cubit.stateValue, 2);
        cubit.redo();
        expect(cubit.stateValue, 2);
      });

      test('runtime limit = null restores unbounded history', () async {
        final cubit = CounterCubitMixin(limit: 1);
        addTearDown(cubit.close);
        cubit
          ..increment()
          ..increment();
        expect(cubit.stateValue, 2);

        cubit.limit = null;
        expect(cubit.limit, isNull);

        cubit
          ..increment()
          ..increment()
          ..increment();
        expect(cubit.stateValue, 5);

        cubit
          ..undo()
          ..undo()
          ..undo()
          ..undo();
        expect(cubit.stateValue, 1);
        expect(cubit.canUndo, isFalse);
      });

      test(
        'lowering limit while entries are in _redos trims _history upon redo()',
        () async {
          final cubit = CounterCubitMixin();
          addTearDown(cubit.close);
          cubit
            ..increment()
            ..increment()
            ..increment()
            ..increment();
          expect(cubit.stateValue, 4);

          cubit
            ..undo()
            ..undo();
          expect(cubit.stateValue, 2);

          cubit.limit = 2;
          expect(cubit.limit, 2);

          cubit
            ..redo()
            ..redo();
          expect(cubit.stateValue, 4);

          cubit
            ..undo()
            ..undo()
            ..undo()
            ..undo();
          expect(cubit.stateValue, 2);
          expect(cubit.canUndo, isFalse);
        },
      );

      test(
        'single-pass shouldReplay evaluation & atomic rollback when no '
        'replayable target exists',
        () async {
          var evaluations = 0;
          final cubitA = CounterCubitMixin(
            shouldReplayCallback: (s) {
              evaluations++;
              return s == 1;
            },
          );
          addTearDown(cubitA.close);

          for (var i = 1; i <= 5; i++) {
            cubitA.increment();
          }
          expect(cubitA.stateValue, 5);
          evaluations = 0;

          cubitA.undo();
          expect(cubitA.stateValue, 1);
          expect(evaluations, 4);

          var allowReplay = false;
          final cubitB = CounterCubitMixin(
            shouldReplayCallback: (s) => allowReplay,
          );
          addTearDown(cubitB.close);

          cubitB
            ..increment()
            ..increment()
            ..increment();
          expect(cubitB.stateValue, 3);

          cubitB.undo();
          expect(cubitB.stateValue, 3);
          expect(cubitB.canRedo, isFalse);

          allowReplay = true;
          expect(cubitB.canUndo, isTrue);
          cubitB.undo();
          expect(cubitB.stateValue, 2);

          allowReplay = false;
          cubitB.redo();
          expect(cubitB.stateValue, 2);

          allowReplay = true;
          expect(cubitB.canRedo, isTrue);
          cubitB.redo();
          expect(cubitB.stateValue, 3);

          final cubitC = CounterCubitMixin(
            shouldReplayCallback: (s) => s.isOdd,
          );
          addTearDown(cubitC.close);

          cubitC
            ..increment()
            ..increment()
            ..increment();
          expect(cubitC.stateValue, 3);

          cubitC.undo();
          expect(cubitC.stateValue, 1);
          expect(cubitC.canUndo, isFalse);

          cubitC.redo();
          expect(cubitC.stateValue, 3);
          expect(cubitC.canRedo, isFalse);

          cubitC.undo();
          expect(cubitC.stateValue, 1);
          cubitC.redo();
          expect(cubitC.stateValue, 3);
        },
      );
    });
  });

  group('(Issue #333: R19) ReplayMixin unified base mixin', () {
    test(
      'ReplayCubit and ReplayCubitMixin are instances of ReplayMixin',
      () async {
        final cubit = CounterCubit();
        final mixinCubit = CounterCubitMixin();
        addTearDown(cubit.close);
        addTearDown(mixinCubit.close);

        expect(cubit, isA<ReplayMixin<int>>());
        expect(mixinCubit, isA<ReplayMixin<int>>());
      },
    );

    test(
      'standalone CubitSignal with ReplayMixin supports undo, redo, limit, '
      'clearHistory, and shouldReplay',
      () async {
        final cubit = _StandaloneReplayMixinCubit()
          ..limit = 2
          ..increment()
          ..increment()
          ..increment();
        addTearDown(cubit.close);

        expect(cubit.limit, equals(2));
        expect(cubit.stateValue, equals(3));
        expect(cubit.canUndo, isTrue);

        cubit.undo();
        expect(cubit.stateValue, equals(2));
        expect(cubit.canRedo, isTrue);

        cubit.redo();
        expect(cubit.stateValue, equals(3));

        cubit.clearHistory();
        expect(cubit.canUndo, isFalse);
        expect(cubit.canRedo, isFalse);
      },
    );

    test(
      'invokes downstream emit overrides (such as HydratedMixin) on undo and '
      'redo regardless of mixin composition order',
      () async {
        final prePersisted = <int>[];
        final postPersisted = <int>[];
        final preCubit = _PrePersistedReplayCubit(prePersisted.add);
        final postCubit = _PostPersistedReplayCubit(postPersisted.add);
        addTearDown(preCubit.close);
        addTearDown(postCubit.close);

        preCubit
          ..increment()
          ..increment();
        postCubit
          ..increment()
          ..increment();
        expect(prePersisted, equals([1, 2]));
        expect(postPersisted, equals([1, 2]));

        preCubit.undo();
        postCubit.undo();
        expect(preCubit.stateValue, equals(1));
        expect(postCubit.stateValue, equals(1));
        expect(prePersisted, equals([1, 2, 1]));
        expect(postPersisted, equals([1, 2, 1]));

        preCubit.redo();
        postCubit.redo();
        expect(preCubit.stateValue, equals(2));
        expect(postCubit.stateValue, equals(2));
        expect(prePersisted, equals([1, 2, 1, 2]));
        expect(postPersisted, equals([1, 2, 1, 2]));
      },
    );
  });

  group('(Issue #471: HydratedMixin + ReplayMixin composition)', () {
    late MemoryHydratedStorage storage;

    setUp(() {
      storage = MemoryHydratedStorage();
      HydratedStorage.storage = storage;
    });

    tearDown(HydratedStorage.reset);

    test(
      'cold-boot hydration with persisted 42 does not pollute undo history in '
      'either mixin order',
      () async {
        final orderA = _HydratedThenReplayCubit(storage: storage);
        storage.write(orderA.storageToken, 42);
        await orderA.close();

        final orderB = _ReplayThenHydratedCubit(storage: storage);
        storage.write(orderB.storageToken, 42);
        await orderB.close();

        final restoredA = _HydratedThenReplayCubit(storage: storage);
        addTearDown(restoredA.close);
        final restoredB = _ReplayThenHydratedCubit(storage: storage);
        addTearDown(restoredB.close);

        expect(restoredA.stateValue, equals(42));
        expect(restoredA.canUndo, isFalse);
        restoredA.undo();
        expect(restoredA.stateValue, equals(42));
        expect(storage.read(restoredA.storageToken), equals(42));

        expect(restoredB.stateValue, equals(42));
        expect(restoredB.canUndo, isFalse);
        restoredB.undo();
        expect(restoredB.stateValue, equals(42));
        expect(storage.read(restoredB.storageToken), equals(42));
      },
    );

    test(
      'clear() after mutations wipes history and resets to initialState '
      'without re-persisting or allowing undo resurrection in both orders',
      () async {
        final orderA = _HydratedThenReplayCubit(storage: storage);
        final orderB = _ReplayThenHydratedCubit(storage: storage);
        addTearDown(orderA.close);
        addTearDown(orderB.close);

        orderA
          ..increment()
          ..increment();
        orderB
          ..increment()
          ..increment();

        for (final cubit in <ReplayMixin<int>>[orderA, orderB]) {
          final hydrated = cubit as HydratedMixin<int>;
          expect(cubit.stateValue, equals(2));
          expect(cubit.canUndo, isTrue);

          await hydrated.clear();

          expect(cubit.stateValue, equals(0));
          expect(cubit.canUndo, isFalse);
          expect(cubit.canRedo, isFalse);
          expect(storage.read(hydrated.storageToken), isNull);

          cubit.undo();
          expect(cubit.stateValue, equals(0));
          expect(storage.read(hydrated.storageToken), isNull);
        }
      },
    );

    test(
      'clear() after undo() back to initialState clears redo stack so redo() '
      'cannot resurrect sensitive state in both orders',
      () async {
        final orderA = _HydratedThenReplayCubit(storage: storage);
        final orderB = _ReplayThenHydratedCubit(storage: storage);
        addTearDown(orderA.close);
        addTearDown(orderB.close);

        orderA.increment();
        orderB.increment();

        for (final cubit in <ReplayMixin<int>>[orderA, orderB]) {
          final hydrated = cubit as HydratedMixin<int>;
          cubit.undo();
          expect(cubit.stateValue, equals(0));
          expect(cubit.canRedo, isTrue);

          await hydrated.clear();

          expect(cubit.stateValue, equals(0));
          expect(cubit.canUndo, isFalse);
          expect(cubit.canRedo, isFalse);
          expect(storage.read(hydrated.storageToken), isNull);

          cubit.redo();
          expect(cubit.stateValue, equals(0));
          expect(storage.read(hydrated.storageToken), isNull);
        }
      },
    );
  });

  group('(Issue #471: reactive canUndo and canRedo)', () {
    test(
      'canUndo, canRedo, canUndoSignal, and canRedoSignal notify computed and '
      'effect synchronously across emit, undo, redo, clearHistory, limit, and '
      'remain safe to read after close()',
      () async {
        final cubit = CounterCubit();
        final undoStates = <bool>[];
        final redoStates = <bool>[];
        final derived = computed(() => (cubit.canUndo, cubit.canRedo));

        final disposeEffect = effect(() {
          undoStates.add(cubit.canUndo);
          redoStates.add(cubit.canRedo);
        });
        addTearDown(disposeEffect);
        addTearDown(derived.dispose);

        expect(derived.value, equals((false, false)));
        expect(cubit.canUndoSignal.value, isFalse);
        expect(cubit.canRedoSignal.value, isFalse);

        cubit.increment();
        expect(derived.value, equals((true, false)));
        expect(cubit.canUndoSignal.value, isTrue);
        expect(cubit.canRedoSignal.value, isFalse);

        cubit.undo();
        expect(derived.value, equals((false, true)));
        expect(cubit.canUndoSignal.value, isFalse);
        expect(cubit.canRedoSignal.value, isTrue);

        cubit.redo();
        expect(derived.value, equals((true, false)));

        cubit.clearHistory();
        expect(derived.value, equals((false, false)));

        cubit
          ..increment()
          ..increment();
        expect(derived.value, equals((true, false)));

        cubit.limit = 0;
        expect(derived.value, equals((false, false)));

        expect(
          undoStates,
          equals([false, true, false, true, false, true, false]),
        );
        expect(
          redoStates,
          equals([false, false, true, false, false, false, false]),
        );

        await cubit.close();
        expect(cubit.canUndo, isFalse);
        expect(cubit.canRedo, isFalse);
        expect(cubit.canUndoSignal.value, isFalse);
        expect(cubit.canRedoSignal.value, isFalse);
      },
    );
  });

  group('(Issue #557: _isReplaying scoping and refreshReplayability)', () {
    test(
      'records cascading emit() from synchronous effect() during undo() and '
      'redo()',
      () async {
        final cubit = _CascadingCounterCubit();
        addTearDown(cubit.close);

        cubit
          ..increment() // 1
          ..increment(); // 2

        var cascadeEnabled = true;
        final disposeEffect = effect(() {
          final value = cubit.stateValue;
          if (cascadeEnabled && value == 1) {
            cubit.emitValue(10);
          }
        });
        addTearDown(disposeEffect);

        // Undo 2 -> 1 triggers effect -> 10, which must be recorded.
        cubit.undo();
        expect(cubit.stateValue, equals(10));
        expect(cubit.canUndo, isTrue);

        // Undoing the cascading emission returns to 1 (disable cascade first).
        cascadeEnabled = false;
        cubit.undo();
        expect(cubit.stateValue, equals(1));
        expect(cubit.canUndo, isTrue);

        // Redoing from 1 -> 10 with cascade enabled on state 1 -> 10.
        cubit.undo(); // 0
        expect(cubit.stateValue, equals(0));
        cascadeEnabled = true;
        cubit.redo(); // 0 -> 1 triggers effect -> 10
        expect(cubit.stateValue, equals(10));
        expect(cubit.canUndo, isTrue);

        cascadeEnabled = false;
        cubit.undo();
        expect(cubit.stateValue, equals(1));
      },
    );

    test(
      'records cascading emit() from state.subscribe() during undo() and '
      'redo()',
      () async {
        final cubit = _CascadingCounterCubit();
        addTearDown(cubit.close);

        cubit
          ..increment() // 1
          ..increment(); // 2

        var cascadeEnabled = true;
        final unsubscribe = cubit.state.subscribe((value) {
          if (cascadeEnabled && value == 1) {
            cubit.emitValue(20);
          }
        });
        addTearDown(unsubscribe);

        cubit.undo(); // 2 -> 1 -> 20
        expect(cubit.stateValue, equals(20));
        expect(cubit.canUndo, isTrue);

        cascadeEnabled = false;
        cubit.undo();
        expect(cubit.stateValue, equals(1));

        cubit.undo(); // 0
        expect(cubit.stateValue, equals(0));
        cascadeEnabled = true;
        cubit.redo(); // 0 -> 1 -> 20
        expect(cubit.stateValue, equals(20));
        expect(cubit.canUndo, isTrue);

        cascadeEnabled = false;
        cubit.undo();
        expect(cubit.stateValue, equals(1));
      },
    );

    test(
      'persists restored state on undo() and redo() in both mixin orders '
      'without pushing duplicate history',
      () async {
        final storage = MemoryHydratedStorage();
        HydratedStorage.storage = storage;
        addTearDown(HydratedStorage.reset);

        final orderA = _HydratedThenReplayCubit(storage: storage);
        final orderB = _ReplayThenHydratedCubit(storage: storage);
        addTearDown(orderA.close);
        addTearDown(orderB.close);

        Future<void> verifyOrder(
          ReplayMixin<int> cubit,
          void Function() increment,
        ) async {
          increment(); // 1
          increment(); // 2
          final hydrated = cubit as HydratedMixin<int>;
          expect(storage.read(hydrated.storageToken), equals(2));

          cubit.undo();
          expect(cubit.stateValue, equals(1));
          expect(storage.read(hydrated.storageToken), equals(1));
          expect(cubit.canUndo, isTrue);
          expect(cubit.canRedo, isTrue);

          cubit.undo();
          expect(cubit.stateValue, equals(0));
          expect(storage.read(hydrated.storageToken), equals(0));
          expect(cubit.canUndo, isFalse);

          cubit.redo();
          expect(cubit.stateValue, equals(1));
          expect(storage.read(hydrated.storageToken), equals(1));
        }

        await verifyOrder(orderA, orderA.increment);
        await verifyOrder(orderB, orderB.increment);
      },
    );

    test(
      'refreshReplayability() updates canUndo, canRedo, canUndoSignal, and '
      'canRedoSignal when non-signal shouldReplay predicate changes',
      () async {
        final cubit = _NonSignalPredicateReplayCubit()..increment();
        addTearDown(cubit.close);

        final observedUndo = <bool>[];
        final observedRedo = <bool>[];
        final disposeUndoEffect = effect(() => observedUndo.add(cubit.canUndo));
        final disposeRedoEffect = effect(() => observedRedo.add(cubit.canRedo));
        addTearDown(disposeUndoEffect);
        addTearDown(disposeRedoEffect);

        expect(cubit.canUndo, isFalse);
        expect(cubit.canUndoSignal.value, isFalse);
        expect(cubit.canRedo, isFalse);
        expect(cubit.canRedoSignal.value, isFalse);

        cubit
          ..allowReplay = true
          ..triggerRefreshReplayability();

        expect(cubit.canUndo, isTrue);
        expect(cubit.canUndoSignal.value, isTrue);
        expect(observedUndo, equals([false, true]));

        cubit
          ..allowReplay = false
          ..triggerRefreshReplayability();
        expect(cubit.canUndo, isFalse);
        expect(cubit.canUndoSignal.value, isFalse);

        cubit
          ..allowReplay = true
          ..triggerRefreshReplayability()
          ..undo();
        expect(cubit.stateValue, equals(0));
        expect(cubit.canRedo, isTrue);

        cubit
          ..allowReplay = false
          ..triggerRefreshReplayability();
        expect(cubit.canRedo, isFalse);
        expect(cubit.canRedoSignal.value, isFalse);
        expect(observedRedo, equals([false, true, false]));
      },
    );

    test(
      'preserves _isReplaying across reentrant undo() inside onChange',
      () async {
        final cubit = _ReentrantOnChangeReplayCubit();
        addTearDown(cubit.close);

        cubit
          ..increment() // 1
          ..increment() // 2
          ..triggerReentrantUndo = true
          ..undo();

        expect(cubit.stateValue, equals(0));
        expect(cubit.canUndo, isFalse);
        expect(cubit.canRedo, isTrue);

        // Normal emit after reentrant replay must still record in history.
        cubit.increment();
        expect(cubit.stateValue, equals(1));
        expect(cubit.canUndo, isTrue);
      },
    );
  });

  group('(Issue #634) Capability Protocol Migration', () {
    test('ReplayMixin implements ResettableContainer', () {
      final container = _BareHistoryFallbackReplayContainer();
      addTearDown(container.close);

      expect(container, isA<ResettableContainer>());
    });

    test(
      'ReplayMixin falls back to BlocSignalBase.isHistorySuppressed for bare '
      'BlocSignalBase subclasses',
      () async {
        final container = _BareHistoryFallbackReplayContainer();
        addTearDown(container.close);

        container.emit(1);
        expect(container.stateValue, equals(1));
        expect(container.canUndo, isTrue);

        container
          ..suppressHistory = true
          ..emit(2);
        expect(container.stateValue, equals(2));
        expect(container.canUndo, isTrue);

        container.undo();
        expect(container.stateValue, equals(0));
      },
    );
  });
}

mixin _PersistenceTrackingMixin<State> on BlocSignalBase<State> {
  void Function(State state) get onPersist;

  @override
  void emit(State newState) {
    if (isClosed) return;
    final previousState = stateValue;
    super.emit(newState);
    if (!isClosed && !this.equals(previousState, stateValue)) {
      onPersist(stateValue);
    }
  }
}

class _PrePersistedReplayCubit extends CubitSignal<int>
    with _PersistenceTrackingMixin<int>, ReplayMixin<int> {
  _PrePersistedReplayCubit(this.onPersist) : super(initialState: 0);

  @override
  final void Function(int state) onPersist;

  void increment() => emit(stateValue + 1);
}

class _PostPersistedReplayCubit extends CubitSignal<int>
    with ReplayMixin<int>, _PersistenceTrackingMixin<int> {
  _PostPersistedReplayCubit(this.onPersist) : super(initialState: 0);

  @override
  final void Function(int state) onPersist;

  void increment() => emit(stateValue + 1);
}

class _StandaloneReplayMixinCubit extends CubitSignal<int>
    with ReplayMixin<int> {
  _StandaloneReplayMixinCubit() : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}

class _NamedCounterCubit extends ReplayCubit<int> {
  _NamedCounterCubit({required super.initialState, super.maxHistoryLength});

  void increment() => emit(stateValue + 1);
}

class _PositionalCounterCubit extends ReplayCubit<int> {
  _PositionalCounterCubit(super.initialState, {super.limit})
      // Testing backward-compatible positional constructor.
      // ignore: deprecated_member_use_from_same_package
      : super.positional();

  void increment() => emit(stateValue + 1);
}

class _HydratedThenReplayCubit extends HydratedCubitSignal<int>
    with ReplayMixin<int> {
  _HydratedThenReplayCubit({super.storage}) : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}

class _ReplayThenHydratedCubit extends ReplayCubit<int>
    with HydratedMixin<int> {
  _ReplayThenHydratedCubit({HydratedStorage? storage})
      : _storage = storage,
        super(initialState: 0) {
    hydrate();
  }

  final HydratedStorage? _storage;

  @override
  int get initialState => 0;

  @override
  HydratedStorage? get storageOverride => _storage;

  void increment() => emit(stateValue + 1);
}

class _CascadingCounterCubit extends CounterCubit {
  void emitValue(int value) => emit(value);
}

class _NonSignalPredicateReplayCubit extends CounterCubit {
  bool allowReplay = false;

  @override
  bool shouldReplay(int state) => allowReplay;

  void triggerRefreshReplayability() => refreshReplayability();
}

class _ReentrantOnChangeReplayCubit extends CounterCubit {
  bool triggerReentrantUndo = false;

  @override
  void onChange(Change<int> change) {
    super.onChange(change);
    if (triggerReentrantUndo && change.nextState == 1) {
      triggerReentrantUndo = false;
      undo();
    }
  }
}

abstract class _BareBlocBase extends BlocSignalBase<int> {
  _BareBlocBase() : _state = signal<int>(0);

  final Signal<int> _state;
  bool _closed = false;
  bool suppressHistory = false;

  @override
  bool get isClosed => _closed;

  @override
  ReadonlySignal<int> get state => _state;

  @override
  int get value => _state.value;

  @override
  int get stateValue => _state.value;

  @override
  bool equals(int previous, int current) => previous == current;

  @override
  Object get zoneEventKey => Object();

  @override
  Object get zoneBlocKey => BlocSignalZoneKeys.ambientZoneBlocKey;

  @override
  void emit(int newState) {
    _state.value = newState;
  }

  @override
  void handleTransition(Object event, int oldState, int newState) {}

  @override
  void onChange(Change<int> change) {}

  @override
  void onError(Object error, StackTrace stackTrace) {}

  @override
  void emitError(Object error, [StackTrace? stackTrace]) {}

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  void emitTelemetry(
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {}

  @override
  void onTelemetry(
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {}

  @override
  void Function() createEffect(
    void Function() callback, {
    EffectOptions? options,
    void Function()? onDispose,
  }) =>
      () {};

  @override
  Future<void> close() async {
    _closed = true;
  }

  @override
  bool get isHistorySuppressed => suppressHistory;

  @override
  void runWithoutHistory(void Function() action) {
    final prev = suppressHistory;
    suppressHistory = true;
    try {
      action();
    } finally {
      suppressHistory = prev;
    }
  }
}

class _BareHistoryFallbackReplayContainer extends _BareBlocBase
    with ReplayMixin<int> {}
