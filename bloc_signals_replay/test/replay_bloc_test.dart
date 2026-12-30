import 'dart:async';

import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:bloc_signals_replay/bloc_signals_replay.dart';
import 'package:signals_core/signals_core.dart';
import 'package:test/test.dart';

import 'blocs/counter_bloc.dart';

class TestBlocObserver extends BlocSignalObserver {
  final events = <Object?>[];
  final transitions = <Transition<dynamic, dynamic>>[];

  @override
  void onEvent(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    events.add(event);
  }

  @override
  void onTransition(
    BlocSignalBase<dynamic> bloc,
    Object? event,
    Object? state,
  ) {
    super.onTransition(bloc, event, state);
    transitions.add(
      Transition<dynamic, dynamic>(
        currentState: bloc.stateValue,
        event: event,
        nextState: state,
      ),
    );
  }
}

void main() {
  group('ReplayBloc', () {
    group('initial state', () {
      test('is correct', () {
        expect(CounterBloc().stateValue, 0);
      });
    });

    group('canUndo', () {
      test('is false when no state changes have occurred', () async {
        final bloc = CounterBloc();
        expect(bloc.canUndo, isFalse);
        await bloc.close();
      });

      test('is true when a single state change has occurred', () async {
        final bloc = CounterBloc()..add(const CounterIncrementPressed());
        expect(bloc.canUndo, isTrue);
        await bloc.close();
      });

      test('is false when undos have been exhausted', () async {
        final bloc = CounterBloc()
          ..add(const CounterIncrementPressed())
          ..undo();
        expect(bloc.canUndo, isFalse);
        await bloc.close();
      });
    });

    group('canRedo', () {
      test('is false when no state changes have occurred', () async {
        final bloc = CounterBloc();
        expect(bloc.canRedo, isFalse);
        await bloc.close();
      });

      test('is true when a single undo has occurred', () async {
        final bloc = CounterBloc()
          ..add(const CounterIncrementPressed())
          ..undo();
        expect(bloc.canRedo, isTrue);
        await bloc.close();
      });

      test('is false when redos have been exhausted', () async {
        final bloc = CounterBloc()
          ..add(const CounterIncrementPressed())
          ..undo()
          ..redo();
        expect(bloc.canRedo, isFalse);
        await bloc.close();
      });

      test('does not clear redos when equal state is emitted', () async {
        final bloc = CounterBloc()
          ..add(const CounterIncrementPressed())
          ..undo();
        expect(bloc.canRedo, isTrue);
        bloc.add(const CounterNoOpPressed());
        expect(bloc.canRedo, isTrue);
        await bloc.close();
      });

      test('does not add undo entry when equal state is emitted', () async {
        final bloc = CounterBloc()..add(const CounterNoOpPressed());
        expect(bloc.canUndo, isFalse);
        await bloc.close();
      });

      test('does not record history after close', () async {
        final bloc = CounterBloc();
        await bloc.close();
        bloc.add(const CounterIncrementPressed());
        expect(bloc.canUndo, isFalse);
      });

      test(
        '(Issue #297: F6) does not mutate history or throw when undo or redo '
        'is called after close',
        () async {
          final bloc = CounterBloc()..add(const CounterIncrementPressed());
          expect(bloc.canUndo, isTrue);
          expect(bloc.canRedo, isFalse);
          await bloc.close();

          expect(bloc.undo, returnsNormally);
          expect(bloc.stateValue, equals(1));
          expect(bloc.canUndo, isFalse);
          expect(bloc.canRedo, isFalse);

          expect(bloc.redo, returnsNormally);
          expect(bloc.stateValue, equals(1));
          expect(bloc.canUndo, isFalse);
          expect(bloc.canRedo, isFalse);
        },
      );
    });

    group('clearHistory', () {
      test('clears history and redos on new bloc', () async {
        final bloc = CounterBloc()
          ..add(const CounterIncrementPressed())
          ..clearHistory();
        expect(bloc.canRedo, isFalse);
        expect(bloc.canUndo, isFalse);
        await bloc.close();
      });

      test(
        '(Issue #428) clears change stack on close() and resets canUndo and '
        'canRedo',
        () async {
          final bloc = CounterBloc()
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed())
            ..undo();
          expect(bloc.canUndo, isTrue);
          expect(bloc.canRedo, isTrue);

          await bloc.close();

          expect(bloc.canUndo, isFalse);
          expect(bloc.canRedo, isFalse);
        },
      );
    });

    group('undo', () {
      test('does nothing when no state changes have occurred', () async {
        final states = <int>[];
        final bloc = CounterBloc();
        final dispose = bloc.state.subscribe(states.add);
        bloc.undo();
        await bloc.close();
        dispose();
        expect(states, [0]);
      });

      test('does nothing when limit is 0', () async {
        final states = <int>[];
        final bloc = CounterBloc(limit: 0);
        final dispose = bloc.state.subscribe(states.add);
        bloc
          ..add(const CounterIncrementPressed())
          ..undo();
        await bloc.close();
        dispose();
        expect(states, [0, 1]);
      });

      test('skips states filtered out by shouldReplay at undo time', () async {
        final states = <int>[];
        final bloc = CounterBloc(shouldReplayCallback: (i) => !i.isEven);
        final dispose = bloc.state.subscribe(states.add);
        bloc
          ..add(const CounterIncrementPressed())
          ..add(const CounterIncrementPressed())
          ..add(const CounterIncrementPressed())
          ..undo()
          ..undo()
          ..undo();
        await bloc.close();
        dispose();
        expect(states, [0, 1, 2, 3, 1]);
      });

      test('reverts to initial state', () async {
        final states = <int>[];
        final observer = TestBlocObserver();
        BlocSignalObserver.observer = observer;
        final bloc = CounterBloc();
        final dispose = bloc.state.subscribe(states.add);
        bloc
          ..add(const CounterIncrementPressed())
          ..undo();
        await bloc.close();
        dispose();
        expect(states, [0, 1, 0]);
        expect(
          observer.events.map((e) => e.toString()),
          ['CounterIncrementPressed', 'Undo'],
        );
      });

      test('reverts to previous state with multiple state changes', () async {
        final states = <int>[];
        final bloc = CounterBloc();
        final dispose = bloc.state.subscribe(states.add);
        bloc
          ..add(const CounterIncrementPressed())
          ..add(const CounterIncrementPressed())
          ..undo();
        await bloc.close();
        dispose();
        expect(states, [0, 1, 2, 1]);
      });
    });

    group('redo', () {
      test('does nothing when no state changes have occurred', () async {
        final states = <int>[];
        final bloc = CounterBloc();
        final dispose = bloc.state.subscribe(states.add);
        bloc.redo();
        await bloc.close();
        dispose();
        expect(states, [0]);
      });

      test('does nothing when no undos have occurred', () async {
        final states = <int>[];
        final bloc = CounterBloc();
        final dispose = bloc.state.subscribe(states.add);
        bloc
          ..add(const CounterIncrementPressed())
          ..add(const CounterIncrementPressed())
          ..redo();
        await bloc.close();
        dispose();
        expect(states, [0, 1, 2]);
      });

      test('works when one undo has occurred', () async {
        final states = <int>[];
        final observer = TestBlocObserver();
        BlocSignalObserver.observer = observer;
        final bloc = CounterBloc();
        final dispose = bloc.state.subscribe(states.add);
        bloc
          ..add(const CounterIncrementPressed())
          ..add(const CounterIncrementPressed())
          ..undo()
          ..redo();
        await bloc.close();
        dispose();
        expect(states, [0, 1, 2, 1, 2]);
        expect(observer.events.map((e) => e.toString()), [
          'CounterIncrementPressed',
          'CounterIncrementPressed',
          'Undo',
          'Redo',
        ]);
        expect(observer.transitions.length, 4);
      });

      test('does nothing when undos have been exhausted', () async {
        final states = <int>[];
        final bloc = CounterBloc();
        final dispose = bloc.state.subscribe(states.add);
        bloc
          ..add(const CounterIncrementPressed())
          ..add(const CounterIncrementPressed())
          ..undo()
          ..redo()
          ..redo();
        await bloc.close();
        dispose();
        expect(states, [0, 1, 2, 1, 2]);
      });
    });
  });

  group('CounterBlocMixin', () {
    test('works as expected', () async {
      final states = <int>[];
      final bloc = CounterBlocMixin();
      final dispose = bloc.state.subscribe(states.add);
      bloc
        ..add(const CounterIncrementPressed())
        ..add(const CounterIncrementPressed())
        ..undo()
        ..redo();
      await bloc.close();
      dispose();
      expect(states, [0, 1, 2, 1, 2]);
    });

    group('named constructor & history limits ergonomics', () {
      test(
        'supports named initialState and maxHistoryLength parameter',
        () async {
          final bloc = _NamedCounterBloc(
            initialState: 10,
            maxHistoryLength: 2,
          );
          expect(bloc.stateValue, 10);
          bloc
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed());
          expect(bloc.stateValue, 13);
          bloc.undo();
          expect(bloc.stateValue, 12);
          bloc.undo();
          expect(bloc.stateValue, 11);
          expect(bloc.canUndo, isFalse);
          await bloc.close();
        },
      );

      test(
        'supports deprecated positional constructor for backward compatibility',
        () async {
          final bloc = _PositionalCounterBloc(10, limit: 2);
          expect(bloc.stateValue, 10);
          bloc
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed());
          expect(bloc.stateValue, 13);
          bloc.undo();
          expect(bloc.stateValue, 12);
          bloc.undo();
          expect(bloc.stateValue, 11);
          expect(bloc.canUndo, isFalse);
          await bloc.close();
        },
      );
    });
  });

  group('(Issue #317: R3) observer and onEvent exception isolation', () {
    test(
      'isolates BlocSignalObserver exceptions in onEvent, onTransition, and '
      'onChange during undo and redo without aborting state restoration',
      () async {
        addTearDown(() => BlocSignalObserver.observer = null);
        BlocSignalObserver.observer = _ThrowingReplayObserver();

        final errors = <Object>[];
        final bloc = _ErrorRecordingCounterBloc(onErrorCallback: errors.add);
        addTearDown(bloc.close);

        bloc.add(const CounterIncrementPressed());
        expect(bloc.stateValue, equals(1));
        expect(bloc.canUndo, isTrue);
        expect(bloc.canRedo, isFalse);
        errors.clear();

        expect(bloc.undo, returnsNormally);
        expect(bloc.stateValue, equals(0));
        expect(bloc.canUndo, isFalse);
        expect(bloc.canRedo, isTrue);
        expect(
          errors.map((e) => e.toString()),
          containsAll([
            'Exception: observer onEvent failure',
            'Exception: observer onTransition failure',
            'Exception: observer onChange failure',
          ]),
        );

        errors.clear();
        expect(bloc.redo, returnsNormally);
        expect(bloc.stateValue, equals(1));
        expect(bloc.canUndo, isTrue);
        expect(bloc.canRedo, isFalse);
        expect(
          errors.map((e) => e.toString()),
          containsAll([
            'Exception: observer onEvent failure',
            'Exception: observer onTransition failure',
            'Exception: observer onChange failure',
          ]),
        );
      },
    );

    test(
      'isolates BlocSignalObserver.onTransition exception when '
      'handleTransition is invoked directly with a ReplayEvent',
      () async {
        addTearDown(() => BlocSignalObserver.observer = null);
        BlocSignalObserver.observer = _ThrowingReplayObserver();

        final errors = <Object>[];
        final bloc = _ErrorRecordingCounterBloc(onErrorCallback: errors.add);
        addTearDown(bloc.close);

        expect(
          // Exercising protected handleTransition directly for ReplayEvent.
          // ignore: invalid_use_of_protected_member
          () => bloc.handleTransition(const _CustomReplayEvent(), 0, 1),
          returnsNormally,
        );
        expect(
          errors.map((e) => e.toString()),
          equals(['Exception: observer onTransition failure']),
        );
      },
    );

    test(
      'isolates synchronous Exception in subclass onEvent override during undo '
      'and redo',
      () async {
        final errors = <Object>[];
        final bloc = _SyncThrowingOnEventBloc(onErrorCallback: errors.add);
        addTearDown(bloc.close);

        bloc.add(const CounterIncrementPressed());
        expect(bloc.stateValue, equals(1));
        errors.clear();

        expect(bloc.undo, returnsNormally);
        expect(bloc.stateValue, equals(0));
        expect(bloc.canUndo, isFalse);
        expect(bloc.canRedo, isTrue);
        expect(
          errors.map((e) => e.toString()),
          equals(['Exception: sync onEvent failure on Undo']),
        );

        errors.clear();
        expect(bloc.redo, returnsNormally);
        expect(bloc.stateValue, equals(1));
        expect(bloc.canUndo, isTrue);
        expect(bloc.canRedo, isFalse);
        expect(
          errors.map((e) => e.toString()),
          equals(['Exception: sync onEvent failure on Redo']),
        );
      },
    );

    test(
      'isolates asynchronous Exception rejection in subclass onEvent override '
      'during undo and redo',
      () async {
        final errors = <Object>[];
        final bloc = _AsyncThrowingOnEventBloc(onErrorCallback: errors.add);
        addTearDown(bloc.close);

        bloc.add(const CounterIncrementPressed());
        expect(bloc.stateValue, equals(1));
        errors.clear();

        expect(bloc.undo, returnsNormally);
        expect(bloc.stateValue, equals(0));
        expect(bloc.canUndo, isFalse);
        expect(bloc.canRedo, isTrue);
        await Future<void>.microtask(() {});
        expect(
          errors.map((e) => e.toString()),
          equals(['Exception: async onEvent failure on Undo']),
        );

        errors.clear();
        expect(bloc.redo, returnsNormally);
        expect(bloc.stateValue, equals(1));
        expect(bloc.canUndo, isTrue);
        expect(bloc.canRedo, isFalse);
        await Future<void>.microtask(() {});
        expect(
          errors.map((e) => e.toString()),
          equals(['Exception: async onEvent failure on Redo']),
        );
      },
    );

    test(
      'delegates non-ReplayEvent handleTransition calls to super',
      () async {
        final bloc = CounterBloc();
        addTearDown(bloc.close);

        expect(
          // Exercising protected handleTransition fallback for non-ReplayEvent.
          // ignore: invalid_use_of_protected_member
          () => bloc.handleTransition(Object(), 0, 1),
          throwsA(isA<TypeError>()),
        );
      },
    );

    group(
        '(Issue #319: R5) runtime limit trimming & atomic shouldReplay '
        'traversal', () {
      group('ReplayBloc', () {
        test('runtime limit lowering trims existing _history', () async {
          final bloc = CounterBloc();
          addTearDown(bloc.close);
          for (var i = 1; i <= 5; i++) {
            bloc.add(const CounterIncrementPressed());
          }
          expect(bloc.stateValue, 5);

          bloc.limit = 2;
          expect(bloc.limit, 2);

          bloc
            ..undo()
            ..undo()
            ..undo()
            ..undo()
            ..undo();

          expect(bloc.stateValue, 3);
          expect(bloc.canUndo, isFalse);
        });

        test('runtime limit = 0 clears existing _history and _redos', () async {
          final bloc = CounterBloc();
          addTearDown(bloc.close);
          bloc
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed());
          expect(bloc.stateValue, 3);

          bloc.undo();
          expect(bloc.stateValue, 2);
          expect(bloc.canUndo, isTrue);
          expect(bloc.canRedo, isTrue);

          bloc.limit = 0;
          expect(bloc.limit, 0);
          expect(bloc.canUndo, isFalse);
          expect(bloc.canRedo, isFalse);

          bloc.undo();
          expect(bloc.stateValue, 2);
          bloc.redo();
          expect(bloc.stateValue, 2);
        });

        test('runtime limit = null restores unbounded history', () async {
          final bloc = CounterBloc(limit: 1);
          addTearDown(bloc.close);
          bloc
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed());
          expect(bloc.stateValue, 2);

          bloc.limit = null;
          expect(bloc.limit, isNull);

          bloc
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed());
          expect(bloc.stateValue, 5);

          bloc
            ..undo()
            ..undo()
            ..undo()
            ..undo();
          expect(bloc.stateValue, 1);
          expect(bloc.canUndo, isFalse);
        });

        test(
          'lowering limit while entries are in _redos trims _history upon '
          'redo()',
          () async {
            final bloc = CounterBloc();
            addTearDown(bloc.close);
            bloc
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed());
            expect(bloc.stateValue, 4);

            bloc
              ..undo()
              ..undo();
            expect(bloc.stateValue, 2);

            bloc.limit = 2;
            expect(bloc.limit, 2);

            bloc
              ..redo()
              ..redo();
            expect(bloc.stateValue, 4);

            bloc
              ..undo()
              ..undo()
              ..undo()
              ..undo();
            expect(bloc.stateValue, 2);
            expect(bloc.canUndo, isFalse);
          },
        );

        test(
          'single-pass shouldReplay evaluation & atomic rollback when no '
          'replayable target exists',
          () async {
            var evaluations = 0;
            final blocA = CounterBloc(
              shouldReplayCallback: (s) {
                evaluations++;
                return s == 1;
              },
            );
            addTearDown(blocA.close);

            for (var i = 1; i <= 5; i++) {
              blocA.add(const CounterIncrementPressed());
            }
            expect(blocA.stateValue, 5);
            evaluations = 0;

            blocA.undo();
            expect(blocA.stateValue, 1);
            expect(evaluations, 4);

            var allowReplay = false;
            final blocB = CounterBloc(
              shouldReplayCallback: (s) => allowReplay,
            );
            addTearDown(blocB.close);

            blocB
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed());
            expect(blocB.stateValue, 3);

            blocB.undo();
            expect(blocB.stateValue, 3);
            expect(blocB.canRedo, isFalse);

            allowReplay = true;
            expect(blocB.canUndo, isTrue);
            blocB.undo();
            expect(blocB.stateValue, 2);

            allowReplay = false;
            blocB.redo();
            expect(blocB.stateValue, 2);

            allowReplay = true;
            expect(blocB.canRedo, isTrue);
            blocB.redo();
            expect(blocB.stateValue, 3);

            final blocC = CounterBloc(
              shouldReplayCallback: (s) => s.isOdd,
            );
            addTearDown(blocC.close);

            blocC
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed());
            expect(blocC.stateValue, 3);

            blocC.undo();
            expect(blocC.stateValue, 1);
            expect(blocC.canUndo, isFalse);

            blocC.redo();
            expect(blocC.stateValue, 3);
            expect(blocC.canRedo, isFalse);

            blocC.undo();
            expect(blocC.stateValue, 1);
            blocC.redo();
            expect(blocC.stateValue, 3);
          },
        );
      });

      group('ReplayBlocMixin', () {
        test('runtime limit lowering trims existing _history', () async {
          final bloc = CounterBlocMixin();
          addTearDown(bloc.close);
          for (var i = 1; i <= 5; i++) {
            bloc.add(const CounterIncrementPressed());
          }
          expect(bloc.stateValue, 5);

          bloc.limit = 2;
          expect(bloc.limit, 2);

          bloc
            ..undo()
            ..undo()
            ..undo()
            ..undo()
            ..undo();

          expect(bloc.stateValue, 3);
          expect(bloc.canUndo, isFalse);
        });

        test('runtime limit = 0 clears existing _history and _redos', () async {
          final bloc = CounterBlocMixin();
          addTearDown(bloc.close);
          bloc
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed());
          expect(bloc.stateValue, 3);

          bloc.undo();
          expect(bloc.stateValue, 2);
          expect(bloc.canUndo, isTrue);
          expect(bloc.canRedo, isTrue);

          bloc.limit = 0;
          expect(bloc.limit, 0);
          expect(bloc.canUndo, isFalse);
          expect(bloc.canRedo, isFalse);

          bloc.undo();
          expect(bloc.stateValue, 2);
          bloc.redo();
          expect(bloc.stateValue, 2);
        });

        test('runtime limit = null restores unbounded history', () async {
          final bloc = CounterBlocMixin(limit: 1);
          addTearDown(bloc.close);
          bloc
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed());
          expect(bloc.stateValue, 2);

          bloc.limit = null;
          expect(bloc.limit, isNull);

          bloc
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed());
          expect(bloc.stateValue, 5);

          bloc
            ..undo()
            ..undo()
            ..undo()
            ..undo();
          expect(bloc.stateValue, 1);
          expect(bloc.canUndo, isFalse);
        });

        test(
          'lowering limit while entries are in _redos trims _history upon '
          'redo()',
          () async {
            final bloc = CounterBlocMixin();
            addTearDown(bloc.close);
            bloc
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed());
            expect(bloc.stateValue, 4);

            bloc
              ..undo()
              ..undo();
            expect(bloc.stateValue, 2);

            bloc.limit = 2;
            expect(bloc.limit, 2);

            bloc
              ..redo()
              ..redo();
            expect(bloc.stateValue, 4);

            bloc
              ..undo()
              ..undo()
              ..undo()
              ..undo();
            expect(bloc.stateValue, 2);
            expect(bloc.canUndo, isFalse);
          },
        );

        test(
          'single-pass shouldReplay evaluation & atomic rollback when no '
          'replayable target exists',
          () async {
            var evaluations = 0;
            final blocA = CounterBlocMixin(
              shouldReplayCallback: (s) {
                evaluations++;
                return s == 1;
              },
            );
            addTearDown(blocA.close);

            for (var i = 1; i <= 5; i++) {
              blocA.add(const CounterIncrementPressed());
            }
            expect(blocA.stateValue, 5);
            evaluations = 0;

            blocA.undo();
            expect(blocA.stateValue, 1);
            expect(evaluations, 4);

            var allowReplay = false;
            final blocB = CounterBlocMixin(
              shouldReplayCallback: (s) => allowReplay,
            );
            addTearDown(blocB.close);

            blocB
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed());
            expect(blocB.stateValue, 3);

            blocB.undo();
            expect(blocB.stateValue, 3);
            expect(blocB.canRedo, isFalse);

            allowReplay = true;
            expect(blocB.canUndo, isTrue);
            blocB.undo();
            expect(blocB.stateValue, 2);

            allowReplay = false;
            blocB.redo();
            expect(blocB.stateValue, 2);

            allowReplay = true;
            expect(blocB.canRedo, isTrue);
            blocB.redo();
            expect(blocB.stateValue, 3);

            final blocC = CounterBlocMixin(
              shouldReplayCallback: (s) => s.isOdd,
            );
            addTearDown(blocC.close);

            blocC
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed())
              ..add(const CounterIncrementPressed());
            expect(blocC.stateValue, 3);

            blocC.undo();
            expect(blocC.stateValue, 1);
            expect(blocC.canUndo, isFalse);

            blocC.redo();
            expect(blocC.stateValue, 3);
            expect(blocC.canRedo, isFalse);

            blocC.undo();
            expect(blocC.stateValue, 1);
            blocC.redo();
            expect(blocC.stateValue, 3);
          },
        );
      });
    });

    group('(Issue #333: R19) ReplayMixin unified base mixin', () {
      test(
        'ReplayBloc and ReplayBlocMixin are instances of ReplayMixin',
        () async {
          final bloc = CounterBloc();
          final mixinBloc = CounterBlocMixin();
          addTearDown(bloc.close);
          addTearDown(mixinBloc.close);

          expect(bloc, isA<ReplayMixin<int>>());
          expect(mixinBloc, isA<ReplayMixin<int>>());
        },
      );

      test(
        'invokes downstream emit overrides (such as HydratedMixin) on undo and '
        'redo regardless of mixin composition order',
        () async {
          final prePersisted = <int>[];
          final postPersisted = <int>[];
          final preBloc = _PrePersistedReplayBloc(prePersisted.add);
          final postBloc = _PostPersistedReplayBloc(postPersisted.add);
          addTearDown(preBloc.close);
          addTearDown(postBloc.close);

          preBloc
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed());
          postBloc
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed());
          expect(prePersisted, equals([1, 2]));
          expect(postPersisted, equals([1, 2]));

          preBloc.undo();
          postBloc.undo();
          expect(preBloc.stateValue, equals(1));
          expect(postBloc.stateValue, equals(1));
          expect(prePersisted, equals([1, 2, 1]));
          expect(postPersisted, equals([1, 2, 1]));

          preBloc.redo();
          postBloc.redo();
          expect(preBloc.stateValue, equals(2));
          expect(postBloc.stateValue, equals(2));
          expect(prePersisted, equals([1, 2, 1, 2]));
          expect(postPersisted, equals([1, 2, 1, 2]));
        },
      );
    });
  });

  group(
    '(Issue #408: F01) ReplayBloc covariant override safety and observer '
    'span pairing',
    () {
      test(
        'allows subclass overriding onEvent and onTransition with concrete '
        'Event type without TypeError on undo and redo',
        () async {
          final bloc = _TypedOverrideCounterBloc();
          addTearDown(bloc.close);

          expect(bloc.stateValue, equals(0));
          bloc.add(const CounterIncrementPressed());
          expect(bloc.stateValue, equals(1));
          expect(
            bloc.recordedEvents,
            equals([const CounterIncrementPressed()]),
          );
          expect(bloc.recordedTransitions.length, equals(1));

          expect(bloc.undo, returnsNormally);
          expect(bloc.stateValue, equals(0));

          expect(bloc.redo, returnsNormally);
          expect(bloc.stateValue, equals(1));
        },
      );

      test(
        'pairs onEvent, onTransition, and onEventCompleted 1:1 in order '
        'with zero leaked open spans on undo and redo',
        () async {
          addTearDown(() => BlocSignalObserver.observer = null);
          final observer = _SpanPairingObserver();
          BlocSignalObserver.observer = observer;

          final bloc = CounterBloc();
          addTearDown(bloc.close);

          bloc.add(const CounterIncrementPressed());
          expect(observer.openSpans, isEmpty);
          observer.log.clear();

          bloc.undo();
          expect(bloc.stateValue, equals(0));
          expect(
            observer.log,
            equals([
              'onEvent:Undo',
              'onTransition:Undo:0',
              'onEventCompleted:Undo',
            ]),
          );
          expect(observer.openSpans, isEmpty);

          observer.log.clear();
          bloc.redo();
          expect(bloc.stateValue, equals(1));
          expect(
            observer.log,
            equals([
              'onEvent:Redo',
              'onTransition:Redo:1',
              'onEventCompleted:Redo',
            ]),
          );
          expect(observer.openSpans, isEmpty);
        },
      );

      test(
        'isolates Exception thrown by BlocSignalObserver.onEventCompleted '
        'and routes it to onError without aborting undo or redo',
        () async {
          addTearDown(() => BlocSignalObserver.observer = null);
          BlocSignalObserver.observer = _ThrowingOnEventCompletedObserver();

          final errors = <Object>[];
          final bloc = _ErrorRecordingCounterBloc(onErrorCallback: errors.add);
          addTearDown(bloc.close);

          bloc.add(const CounterIncrementPressed());
          expect(bloc.stateValue, equals(1));
          errors.clear();

          expect(bloc.undo, returnsNormally);
          expect(bloc.stateValue, equals(0));
          expect(
            errors.map((e) => e.toString()),
            equals(['Exception: observer onEventCompleted failure']),
          );

          errors.clear();
          expect(bloc.redo, returnsNormally);
          expect(bloc.stateValue, equals(1));
          expect(
            errors.map((e) => e.toString()),
            equals(['Exception: observer onEventCompleted failure']),
          );
        },
      );
    },
  );

  group('(Issue #409: F01) nested synchronous reactive transitions', () {
    test(
      'effect() calling bloc.add() synchronously records all transitions for '
      'undo and redo',
      () async {
        final bloc = CounterBloc();
        addTearDown(bloc.close);

        var triggerEnabled = true;
        final disposeEffect = effect(() {
          if (triggerEnabled && bloc.state.value == 1) {
            bloc.add(const CounterIncrementPressed());
          }
        });
        addTearDown(disposeEffect);

        bloc.add(const CounterIncrementPressed());
        expect(bloc.stateValue, equals(2));

        triggerEnabled = false;
        disposeEffect();

        bloc.undo();
        expect(bloc.stateValue, equals(1));
        bloc.undo();
        expect(bloc.stateValue, equals(0));
        expect(bloc.canUndo, isFalse);

        bloc.redo();
        expect(bloc.stateValue, equals(1));
        bloc.redo();
        expect(bloc.stateValue, equals(2));
        expect(bloc.canRedo, isFalse);
      },
    );

    test(
      'createEffect() calling emit() synchronously records all transitions for '
      'undo and redo',
      () async {
        final bloc = _DirectEmitCounterBloc();
        addTearDown(bloc.close);

        var triggerEnabled = true;
        final disposeEffect = bloc.registerEffect(() {
          if (triggerEnabled && bloc.state.value == 1) {
            bloc.emitDirect(2);
          }
        });
        addTearDown(disposeEffect);

        bloc.add(const CounterIncrementPressed());
        expect(bloc.stateValue, equals(2));

        triggerEnabled = false;
        disposeEffect();

        bloc.undo();
        expect(bloc.stateValue, equals(1));
        bloc.undo();
        expect(bloc.stateValue, equals(0));
        expect(bloc.canUndo, isFalse);

        bloc.redo();
        expect(bloc.stateValue, equals(1));
        bloc.redo();
        expect(bloc.stateValue, equals(2));
        expect(bloc.canRedo, isFalse);
      },
    );

    test(
      'BlocSignalObserver receives _Undo and _Redo zone event notifications '
      'after nested synchronous transitions',
      () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _SpanPairingObserver();
        addTearDown(() => BlocSignalObserver.observer = previousObserver);
        BlocSignalObserver.observer = observer;

        final bloc = CounterBloc();
        addTearDown(bloc.close);

        var triggerEnabled = true;
        final disposeEffect = effect(() {
          if (triggerEnabled && bloc.state.value == 1) {
            bloc.add(const CounterIncrementPressed());
          }
        });
        addTearDown(disposeEffect);

        bloc.add(const CounterIncrementPressed());
        expect(bloc.stateValue, equals(2));

        triggerEnabled = false;
        disposeEffect();
        observer.log.clear();

        bloc.undo();
        expect(bloc.stateValue, equals(1));
        bloc.undo();
        expect(bloc.stateValue, equals(0));

        bloc.redo();
        expect(bloc.stateValue, equals(1));
        bloc.redo();
        expect(bloc.stateValue, equals(2));

        expect(observer.openSpans, isEmpty);
        expect(
          observer.log,
          equals([
            'onEvent:Undo',
            'onTransition:Undo:1',
            'onEventCompleted:Undo',
            'onEvent:Undo',
            'onTransition:Undo:0',
            'onEventCompleted:Undo',
            'onEvent:Redo',
            'onTransition:Redo:1',
            'onEventCompleted:Redo',
            'onEvent:Redo',
            'onTransition:Redo:2',
            'onEventCompleted:Redo',
          ]),
        );
      },
    );
  });

  group('(Issue #471: HydratedMixin + ReplayBlocMixin composition)', () {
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
        final orderA = _HydratedThenReplayBloc(storage: storage);
        storage.write(orderA.storageToken, 42);
        await orderA.close();

        final orderB = _ReplayThenHydratedBloc(storage: storage);
        storage.write(orderB.storageToken, 42);
        await orderB.close();

        final restoredA = _HydratedThenReplayBloc(storage: storage);
        addTearDown(restoredA.close);
        final restoredB = _ReplayThenHydratedBloc(storage: storage);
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
        final orderA = _HydratedThenReplayBloc(storage: storage);
        final orderB = _ReplayThenHydratedBloc(storage: storage);
        addTearDown(orderA.close);
        addTearDown(orderB.close);

        for (final bloc in <BlocSignal<CounterEvent, int>>[orderA, orderB]) {
          final replay = bloc as ReplayMixin<int>;
          final hydrated = bloc as HydratedMixin<int>;
          bloc
            ..add(const CounterIncrementPressed())
            ..add(const CounterIncrementPressed());
          expect(bloc.stateValue, equals(2));
          expect(replay.canUndo, isTrue);

          await hydrated.clear();

          expect(bloc.stateValue, equals(0));
          expect(replay.canUndo, isFalse);
          expect(replay.canRedo, isFalse);
          expect(storage.read(hydrated.storageToken), isNull);

          replay.undo();
          expect(bloc.stateValue, equals(0));
          expect(storage.read(hydrated.storageToken), isNull);
        }
      },
    );

    test(
      'clear() after undo() back to initialState clears redo stack so redo() '
      'cannot resurrect sensitive state in both orders',
      () async {
        final orderA = _HydratedThenReplayBloc(storage: storage);
        final orderB = _ReplayThenHydratedBloc(storage: storage);
        addTearDown(orderA.close);
        addTearDown(orderB.close);

        for (final bloc in <BlocSignal<CounterEvent, int>>[orderA, orderB]) {
          final replay = bloc as ReplayMixin<int>;
          final hydrated = bloc as HydratedMixin<int>;
          bloc.add(const CounterIncrementPressed());
          replay.undo();
          expect(bloc.stateValue, equals(0));
          expect(replay.canRedo, isTrue);

          await hydrated.clear();

          expect(bloc.stateValue, equals(0));
          expect(replay.canUndo, isFalse);
          expect(replay.canRedo, isFalse);
          expect(storage.read(hydrated.storageToken), isNull);

          replay.redo();
          expect(bloc.stateValue, equals(0));
          expect(storage.read(hydrated.storageToken), isNull);
        }
      },
    );
  });

  group('(Issue #475) Replay Dispatch Token Isolation', () {
    tearDown(() {
      BlocSignalObserver.observer = null;
    });

    test(
      '(Issue #475) calling replayBloc.undo() inside an outer bloc.add() '
      'handler isolates both dispatch tokens and lifecycle hooks',
      () async {
        final records = <({
          String hook,
          BlocSignalBase<dynamic> bloc,
          Object? event,
          Object? state,
          Object? token,
          Object? ambientBloc,
        })>[];
        final observer = _TokenTraceObserver(records);
        BlocSignalObserver.observer = observer;

        final replayBloc = CounterBloc()..add(const CounterIncrementPressed());
        await Future<void>.microtask(() {});
        records.clear();

        final outerBloc = _OuterTriggeringBloc(
          onHandle: (emit) {
            replayBloc.undo();
            emit(10);
          },
        )..add(const CounterIncrementPressed());
        await Future<void>.microtask(() {});
        await outerBloc.close();
        await replayBloc.close();

        final outerEvents =
            records.where((r) => identical(r.bloc, outerBloc)).toList();
        final replayEvents =
            records.where((r) => identical(r.bloc, replayBloc)).toList();

        expect(outerEvents.map((r) => r.hook), [
          'onEvent',
          'onTransition',
          'onEventCompleted',
        ]);
        expect(replayEvents.map((r) => r.hook), [
          'onEvent',
          'onTransition',
          'onEventCompleted',
        ]);

        final outerToken = outerEvents.first.token;
        final replayToken = replayEvents.first.token;
        expect(outerToken, isNotNull);
        expect(replayToken, isNotNull);
        expect(identical(outerToken, replayToken), isFalse);

        for (final r in outerEvents) {
          expect(identical(r.token, outerToken), isTrue);
          expect(identical(r.ambientBloc, outerBloc), isTrue);
        }
        for (final r in replayEvents) {
          expect(identical(r.token, replayToken), isTrue);
          expect(identical(r.ambientBloc, replayBloc), isTrue);
        }
        expect(replayEvents[1].state, equals(0));
        expect(outerEvents[1].state, equals(10));
      },
    );

    test(
      '(Issue #475) calling this.undo() inside replayBloc.add() isolates the '
      'undo token from the enclosing add() token',
      () async {
        final records = <({
          String hook,
          BlocSignalBase<dynamic> bloc,
          Object? event,
          Object? state,
          Object? token,
          Object? ambientBloc,
        })>[];
        final observer = _TokenTraceObserver(records);
        BlocSignalObserver.observer = observer;

        final bloc = _SelfUndoBloc()..add(const CounterIncrementPressed());
        await Future<void>.microtask(() {});
        expect(bloc.stateValue, equals(1));
        records.clear();

        bloc.add(const CounterDecrementPressed());
        await Future<void>.microtask(() {});
        await bloc.close();

        final onEventRecords =
            records.where((r) => r.hook == 'onEvent').toList();
        expect(onEventRecords, hasLength(2));
        final addToken = onEventRecords[0].token;
        final undoToken = onEventRecords[1].token;
        expect(addToken, isNotNull);
        expect(undoToken, isNotNull);
        expect(identical(addToken, undoToken), isFalse);

        final addHooks =
            records.where((r) => identical(r.token, addToken)).toList();
        final undoHooks =
            records.where((r) => identical(r.token, undoToken)).toList();
        expect(addHooks.map((r) => r.hook), ['onEvent', 'onEventCompleted']);
        expect(
          undoHooks.map((r) => r.hook),
          ['onEvent', 'onTransition', 'onEventCompleted'],
        );
        expect(undoHooks[1].state, equals(0));
      },
    );

    test(
      '(Issue #556) undo and redo inside post-handler Timer and createEffect '
      'preserve Undo/Redo transition attribution',
      () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = TestBlocObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() {
          BlocSignalObserver.observer = previousObserver;
        });

        final bloc = _DirectEmitCounterBloc();
        addTearDown(bloc.close);

        final external = signal<int>(0);
        final timerDone = Completer<void>();

        // Register a Timer and createEffect inside an add() Zone.
        // We use a helper bloc that registers them during its handler.
        final outer = _OuterTriggeringBloc(
          onHandle: (_) {
            bloc.add(const CounterIncrementPressed());
            var initial = true;
            bloc.registerEffect(() {
              final v = external.value;
              if (initial) {
                initial = false;
                return;
              }
              if (v == 1) {
                bloc.undo();
              }
            });
            bloc.trackTimer(
              Timer(const Duration(milliseconds: 5), () {
                bloc.redo();
                timerDone.complete();
              }),
            );
          },
        );
        addTearDown(outer.close);

        outer.add(const CounterIncrementPressed());

        // Wait for bloc's effect and timer first.
        external.value = 1;
        await timerDone.future;

        expect(bloc.stateValue, equals(1));
        expect(
          observer.transitions.map((t) => '${t.event}:${t.nextState}').toList(),
          equals([
            'CounterIncrementPressed:1',
            'Undo:0',
            'Redo:1',
          ]),
        );

        // Also test directly inside bloc2's own completed add() Zone:
        observer.transitions.clear();
        final bloc2 = _PostHandlerReplayBloc();
        addTearDown(bloc2.close);
        final trigger = signal<int>(0);
        final timer2Done = Completer<void>();
        final setupEvent = _SetupPostHandlerReplayEvent(
          trigger: trigger,
          onTimerRedo: timer2Done.complete,
        );
        bloc2.add(setupEvent);

        trigger.value = 1;
        await timer2Done.future;

        expect(bloc2.stateValue, equals(1));
        expect(
          observer.transitions.map((t) => '${t.event}:${t.nextState}').toList(),
          equals([
            '$setupEvent:1',
            'Undo:0',
            'Redo:1',
          ]),
        );
      },
    );
  });

  group('(Issue #557: _isReplaying scoping and onReplay completion)', () {
    test(
      'records cascading bloc.add() from synchronous effect() during undo() '
      'and redo()',
      () async {
        final bloc = CounterBloc();
        addTearDown(bloc.close);

        bloc
          ..add(const CounterIncrementPressed()) // 1
          ..add(const CounterIncrementPressed()); // 2

        var cascadeEnabled = true;
        final disposeEffect = effect(() {
          final value = bloc.stateValue;
          if (cascadeEnabled && value == 1) {
            bloc.add(const CounterDecrementPressed());
          }
        });
        addTearDown(disposeEffect);

        // Undo 2 -> 1 triggers effect -> CounterDecrementPressed -> 0.
        bloc.undo();
        expect(bloc.stateValue, equals(0));
        expect(bloc.canUndo, isTrue);

        cascadeEnabled = false;
        bloc.undo(); // Undo cascading 1 -> 0 back to 1.
        expect(bloc.stateValue, equals(1));
        expect(bloc.canUndo, isTrue);

        bloc.undo(); // Undo 1 -> 0.
        expect(bloc.stateValue, equals(0));

        cascadeEnabled = true;
        bloc.redo(); // Redo 0 -> 1 triggers effect -> 0.
        expect(bloc.stateValue, equals(0));
        expect(bloc.canUndo, isTrue);

        cascadeEnabled = false;
        bloc.undo(); // Undo cascading 1 -> 0 back to 1.
        expect(bloc.stateValue, equals(1));
      },
    );

    test(
      'persists restored state on undo() and redo() in both mixin orders '
      'without pushing duplicate history',
      () async {
        final storage = MemoryHydratedStorage();
        HydratedStorage.storage = storage;
        addTearDown(HydratedStorage.reset);

        final orderA = _HydratedThenReplayBloc(storage: storage);
        final orderB = _ReplayThenHydratedBloc(storage: storage);
        addTearDown(orderA.close);
        addTearDown(orderB.close);

        for (final bloc in <ReplayBlocMixin<CounterEvent, int>>[
          orderA,
          orderB,
        ]) {
          bloc
            ..add(const CounterIncrementPressed()) // 1
            ..add(const CounterIncrementPressed()); // 2
          final hydrated = bloc as HydratedMixin<int>;
          expect(storage.read(hydrated.storageToken), equals(2));

          bloc.undo();
          expect(bloc.stateValue, equals(1));
          expect(storage.read(hydrated.storageToken), equals(1));
          expect(bloc.canUndo, isTrue);
          expect(bloc.canRedo, isTrue);

          bloc.undo();
          expect(bloc.stateValue, equals(0));
          expect(storage.read(hydrated.storageToken), equals(0));
          expect(bloc.canUndo, isFalse);

          bloc.redo();
          expect(bloc.stateValue, equals(1));
          expect(storage.read(hydrated.storageToken), equals(1));
        }
      },
    );

    test(
      'pairs onEvent and onEventCompleted synchronously for sync onReplay and '
      'defers onEventCompleted until async onReplay Future settles',
      () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _SpanPairingObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final syncBloc = _SyncOnReplayBloc()
          ..add(const CounterIncrementPressed());
        addTearDown(syncBloc.close);
        observer.log.clear();

        syncBloc.undo();
        expect(
          observer.log,
          equals([
            'onEvent:Undo',
            'onTransition:Undo:0',
            'onEventCompleted:Undo',
          ]),
        );

        final completer = Completer<void>();
        final asyncBloc = _AsyncCompleterOnReplayBloc(
          onReplayFuture: () => completer.future,
        )..add(const CounterIncrementPressed());
        addTearDown(asyncBloc.close);
        observer.log.clear();

        asyncBloc.undo();
        expect(asyncBloc.stateValue, equals(0));
        expect(
          observer.log,
          equals([
            'onEvent:Undo',
            'onTransition:Undo:0',
          ]),
        );
        expect(observer.openSpans, isNotEmpty);

        completer.complete();
        await Future<void>.microtask(() {});
        expect(
          observer.log,
          equals([
            'onEvent:Undo',
            'onTransition:Undo:0',
            'onEventCompleted:Undo',
          ]),
        );
        expect(observer.openSpans, isEmpty);
      },
    );

    test(
      'isolates async onReplay Exception to onError and still pairs '
      'onEventCompleted after Future settles',
      () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _SpanPairingObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final errors = <Object>[];
        final completer = Completer<void>();
        final bloc = _AsyncCompleterErrorOnReplayBloc(
          onReplayFuture: () => completer.future,
          onErrorCallback: errors.add,
        )..add(const CounterIncrementPressed());
        addTearDown(bloc.close);
        observer.log.clear();

        bloc.undo();
        expect(bloc.stateValue, equals(0));
        expect(
          observer.log,
          equals([
            'onEvent:Undo',
            'onTransition:Undo:0',
          ]),
        );

        completer.completeError(Exception('async completer failure'));
        await Future<void>.microtask(() {});

        expect(errors.map((e) => e.toString()), [
          'Exception: async completer failure',
        ]);
        expect(
          observer.log,
          equals([
            'onEvent:Undo',
            'onTransition:Undo:0',
            'onEventCompleted:Undo',
          ]),
        );
      },
    );

    test(
      'handles Future<int> onReplay override on both success and Exception '
      'rejection',
      () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _SpanPairingObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final errors = <Object>[];
        late Completer<int> completer;
        final bloc = _AsyncIntOnReplayBloc(
          onReplayFuture: () => completer.future,
          onErrorCallback: errors.add,
        )
          ..add(const CounterIncrementPressed())
          ..add(const CounterIncrementPressed());
        addTearDown(bloc.close);

        // Success path returning Future<int>.
        observer.log.clear();
        completer = Completer<int>();
        bloc.undo();
        expect(bloc.stateValue, equals(1));
        expect(
          observer.log,
          equals([
            'onEvent:Undo',
            'onTransition:Undo:1',
          ]),
        );

        completer.complete(42);
        await Future<void>.microtask(() {});

        expect(errors, isEmpty);
        expect(
          observer.log,
          equals([
            'onEvent:Undo',
            'onTransition:Undo:1',
            'onEventCompleted:Undo',
          ]),
        );

        // Exception rejection path returning Future<int>.
        observer.log.clear();
        completer = Completer<int>();
        bloc.undo();
        expect(bloc.stateValue, equals(0));

        completer.completeError(Exception('int future failure'));
        await Future<void>.microtask(() {});

        expect(errors.map((e) => e.toString()), [
          'Exception: int future failure',
        ]);
        expect(
          observer.log,
          equals([
            'onEvent:Undo',
            'onTransition:Undo:0',
            'onEventCompleted:Undo',
          ]),
        );
      },
    );

    test(
      'propagates StateError from async onReplay while still triggering '
      'onEventCompleted',
      () async {
        final previousObserver = BlocSignalObserver.observer;
        final observer = _SpanPairingObserver();
        BlocSignalObserver.observer = observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final errors = <Object>[];
        final uncaughtErrors = <Object>[];
        late final Completer<void> completer;
        final bloc = _AsyncCompleterErrorOnReplayBloc(
          onReplayFuture: () => completer.future,
          onErrorCallback: errors.add,
        )..add(const CounterIncrementPressed());
        addTearDown(bloc.close);
        observer.log.clear();

        await runZonedGuarded(() async {
          completer = Completer<void>();
          bloc.undo();
          expect(bloc.stateValue, equals(0));
          expect(
            observer.log,
            equals([
              'onEvent:Undo',
              'onTransition:Undo:0',
            ]),
          );

          await Future<void>.microtask(() {});
          completer.completeError(StateError('fatal replay error'));
          await pumpEventQueue();
        }, (error, _) {
          uncaughtErrors.add(error);
        });

        expect(errors, isEmpty);
        expect(uncaughtErrors, [isStateError]);
        expect(
          observer.log,
          equals([
            'onEvent:Undo',
            'onTransition:Undo:0',
            'onEventCompleted:Undo',
          ]),
        );
      },
    );
  });
}

mixin _BlocPersistenceTrackingMixin<State> on BlocSignalBase<State> {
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

class _PrePersistedReplayBloc extends BlocSignal<CounterEvent, int>
    with
        _BlocPersistenceTrackingMixin<int>,
        ReplayMixin<int>,
        ReplayBlocMixin<CounterEvent, int> {
  _PrePersistedReplayBloc(this.onPersist) : super(initialState: 0) {
    on<CounterIncrementPressed>((event, emit) => emit(stateValue + 1));
  }

  @override
  final void Function(int state) onPersist;
}

class _PostPersistedReplayBloc extends BlocSignal<CounterEvent, int>
    with
        ReplayMixin<int>,
        ReplayBlocMixin<CounterEvent, int>,
        _BlocPersistenceTrackingMixin<int> {
  _PostPersistedReplayBloc(this.onPersist) : super(initialState: 0) {
    on<CounterIncrementPressed>((event, emit) => emit(stateValue + 1));
  }

  @override
  final void Function(int state) onPersist;
}

class _CustomReplayEvent extends ReplayEvent {
  const _CustomReplayEvent();
}

class _ThrowingReplayObserver extends BlocSignalObserver {
  @override
  void onEvent(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    throw Exception('observer onEvent failure');
  }

  @override
  void onTransition(
    BlocSignalBase<dynamic> bloc,
    Object? event,
    Object? state,
  ) {
    super.onTransition(bloc, event, state);
    throw Exception('observer onTransition failure');
  }

  @override
  void onChange(BlocSignalBase<dynamic> bloc, Change<dynamic> change) {
    super.onChange(bloc, change);
    throw Exception('observer onChange failure');
  }
}

class _ErrorRecordingCounterBloc extends ReplayBloc<CounterEvent, int> {
  _ErrorRecordingCounterBloc({required this.onErrorCallback})
      : super(initialState: 0) {
    on<CounterIncrementPressed>((event, emit) => emit(stateValue + 1));
  }

  final void Function(Object error) onErrorCallback;

  @override
  void onError(Object error, StackTrace stackTrace) {
    onErrorCallback(error);
    super.onError(error, stackTrace);
  }
}

class _SyncThrowingOnEventBloc extends _ErrorRecordingCounterBloc {
  _SyncThrowingOnEventBloc({required super.onErrorCallback});

  @override
  void onReplay(ReplayEvent event) {
    unawaited(Future.value(super.onReplay(event)));
    throw Exception('sync onEvent failure on $event');
  }
}

class _AsyncThrowingOnEventBloc extends _ErrorRecordingCounterBloc {
  _AsyncThrowingOnEventBloc({required super.onErrorCallback});

  @override
  Future<void> onReplay(ReplayEvent event) async {
    await super.onReplay(event);
    throw Exception('async onEvent failure on $event');
  }
}

class _NamedCounterBloc extends ReplayBloc<CounterEvent, int> {
  _NamedCounterBloc({required super.initialState, super.maxHistoryLength}) {
    on<CounterIncrementPressed>((event, emit) => emit(stateValue + 1));
  }
}

class _PositionalCounterBloc extends ReplayBloc<CounterEvent, int> {
  _PositionalCounterBloc(super.initialState, {super.limit})
      // Testing backward-compatible positional constructor.
      // ignore: deprecated_member_use_from_same_package
      : super.positional() {
    on<CounterIncrementPressed>((event, emit) => emit(stateValue + 1));
  }
}

class _TypedOverrideCounterBloc extends ReplayBloc<CounterEvent, int> {
  _TypedOverrideCounterBloc() : super(initialState: 0) {
    on<CounterIncrementPressed>((event, emit) => emit(stateValue + 1));
  }

  final recordedEvents = <CounterEvent>[];
  final recordedTransitions = <Transition<CounterEvent, int>>[];

  @override
  FutureOr<void> onEvent(CounterEvent event) {
    unawaited(Future.value(super.onEvent(event)));
    recordedEvents.add(event);
  }

  @override
  void onTransition(Transition<CounterEvent, int> transition) {
    super.onTransition(transition);
    recordedTransitions.add(transition);
  }
}

class _SpanPairingObserver extends BlocSignalObserver {
  final log = <String>[];
  final openSpans = <Object?>[];

  @override
  void onEvent(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    openSpans.add(event);
    log.add('onEvent:$event');
  }

  @override
  void onTransition(
    BlocSignalBase<dynamic> bloc,
    Object? event,
    Object? state,
  ) {
    super.onTransition(bloc, event, state);
    log.add('onTransition:$event:$state');
  }

  @override
  void onEventCompleted(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEventCompleted(bloc, event);
    openSpans.remove(event);
    log.add('onEventCompleted:$event');
  }
}

class _ThrowingOnEventCompletedObserver extends BlocSignalObserver {
  @override
  void onEventCompleted(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEventCompleted(bloc, event);
    throw Exception('observer onEventCompleted failure');
  }
}

class _DirectEmitCounterBloc extends CounterBloc {
  void emitDirect(int value) => emit(value);

  void Function() registerEffect(void Function() fn) => createEffect(fn);

  Timer trackTimer(Timer timer) => manageTimer(timer);
}

class _HydratedThenReplayBloc extends HydratedBlocSignal<CounterEvent, int>
    with ReplayMixin<int>, ReplayBlocMixin<CounterEvent, int> {
  _HydratedThenReplayBloc({super.storage}) : super(initialState: 0) {
    on<CounterIncrementPressed>((event, emit) => emit(stateValue + 1));
  }
}

class _ReplayThenHydratedBloc extends ReplayBloc<CounterEvent, int>
    with HydratedMixin<int> {
  _ReplayThenHydratedBloc({HydratedStorage? storage})
      : _storage = storage,
        super(initialState: 0) {
    on<CounterIncrementPressed>((event, emit) => emit(stateValue + 1));
    hydrate();
  }

  final HydratedStorage? _storage;

  @override
  int get initialState => 0;

  @override
  HydratedStorage? get storageOverride => _storage;
}

class _TokenTraceObserver extends BlocSignalObserver {
  _TokenTraceObserver(this.records);

  final List<
      ({
        String hook,
        BlocSignalBase<dynamic> bloc,
        Object? event,
        Object? state,
        Object? token,
        Object? ambientBloc,
      })> records;

  void _record(
    String hook,
    BlocSignalBase<dynamic> bloc,
    Object? event, [
    Object? state,
  ]) {
    records.add(
      (
        hook: hook,
        bloc: bloc,
        event: event,
        state: state,
        token: Zone.current[BlocSignalZoneKeys.ambientZoneDispatchTokenKey],
        ambientBloc: Zone.current[BlocSignalZoneKeys.ambientZoneBlocKey],
      ),
    );
  }

  @override
  void onEvent(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    _record('onEvent', bloc, event);
  }

  @override
  void onTransition(
    BlocSignalBase<dynamic> bloc,
    Object? event,
    Object? state,
  ) {
    super.onTransition(bloc, event, state);
    _record('onTransition', bloc, event, state);
  }

  @override
  void onEventCompleted(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEventCompleted(bloc, event);
    _record('onEventCompleted', bloc, event);
  }
}

class _OuterTriggeringBloc extends BlocSignal<CounterEvent, int> {
  _OuterTriggeringBloc({
    required void Function(void Function(int value) emit) onHandle,
  }) : super(initialState: 0) {
    on<CounterIncrementPressed>((event, emit) => onHandle(emit));
  }
}

class _SelfUndoBloc extends ReplayBloc<CounterEvent, int> {
  _SelfUndoBloc() : super(initialState: 0) {
    on<CounterIncrementPressed>((event, emit) => emit(stateValue + 1));
    on<CounterDecrementPressed>((event, emit) => undo());
  }
}

sealed class _PostHandlerReplayEvent extends ReplayEvent {
  const _PostHandlerReplayEvent();
}

final class _SetupPostHandlerReplayEvent extends _PostHandlerReplayEvent {
  const _SetupPostHandlerReplayEvent({
    required this.trigger,
    required this.onTimerRedo,
  });

  final Signal<int> trigger;
  final void Function() onTimerRedo;
}

class _PostHandlerReplayBloc extends ReplayBloc<_PostHandlerReplayEvent, int> {
  _PostHandlerReplayBloc() : super(initialState: 0) {
    on<_SetupPostHandlerReplayEvent>((event, emit) {
      emit(1);
      var initial = true;
      createEffect(() {
        final v = event.trigger.value;
        if (initial) {
          initial = false;
          return;
        }
        if (v == 1) {
          undo();
        }
      });
      manageTimer(
        Timer(const Duration(milliseconds: 5), () {
          redo();
          event.onTimerRedo();
        }),
      );
    });
  }
}

class _SyncOnReplayBloc extends CounterBloc {
  @override
  void onReplay(ReplayEvent event) {
    unawaited(Future.value(super.onReplay(event)));
  }
}

class _AsyncCompleterOnReplayBloc extends CounterBloc {
  _AsyncCompleterOnReplayBloc({required this.onReplayFuture});

  final Future<void> Function() onReplayFuture;

  @override
  Future<void> onReplay(ReplayEvent event) async {
    await super.onReplay(event);
    await onReplayFuture();
  }
}

class _AsyncCompleterErrorOnReplayBloc extends _ErrorRecordingCounterBloc {
  _AsyncCompleterErrorOnReplayBloc({
    required this.onReplayFuture,
    required super.onErrorCallback,
  });

  final Future<void> Function() onReplayFuture;

  @override
  Future<void> onReplay(ReplayEvent event) async {
    await super.onReplay(event);
    await onReplayFuture();
  }
}

class _AsyncIntOnReplayBloc extends _ErrorRecordingCounterBloc {
  _AsyncIntOnReplayBloc({
    required this.onReplayFuture,
    required super.onErrorCallback,
  });

  final Future<int> Function() onReplayFuture;

  @override
  Future<int> onReplay(ReplayEvent event) async {
    await super.onReplay(event);
    return await onReplayFuture();
  }
}
