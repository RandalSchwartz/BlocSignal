import 'dart:convert';

import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:blocsignal_website/src/components/minesweeper/minesweeper_cubit.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

class _RecordingObserver() extends BlocSignalObserver {
  final List<Object> errors = <Object>[];

  @override
  void onError(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  ) {
    errors.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

/// Registers Chrome browser integration tests exercising real
/// `window.localStorage` persistence, reload, legacy migration, and corrupt
/// JSON degradation for `MinesweeperCubit`.
void registerPlatformMinesweeperTests() {
  group('(Issue #591) MinesweeperCubit Real Browser Integration (Chrome)', () {
    const hydratedKey = '${kDefaultHydratedStoragePrefix}MinesweeperCubit';
    const legacyKey = 'blocsignal_minesweeper_state';

    setUp(() {
      web.window.localStorage.removeItem(hydratedKey);
      web.window.localStorage.removeItem(legacyKey);
    });

    tearDown(() {
      web.window.localStorage.removeItem(hydratedKey);
      web.window.localStorage.removeItem(legacyKey);
    });

    test(
      'production MinesweeperCubit() persists moves and restores across reload',
      () async {
        final cubit1 = MinesweeperCubit();
        addTearDown(cubit1.close);

        cubit1.toggleFlag(0, 0);
        await Future<void>.microtask(() {});
        expect(web.window.localStorage.getItem(hydratedKey), isNotNull);
        final savedState = cubit1.stateValue;
        await cubit1.close();

        final cubit2 = MinesweeperCubit();
        addTearDown(cubit2.close);
        expect(cubit2.stateValue, equals(savedState));
      },
    );

    test(
      'production MinesweeperCubit() migrates legacy localStorage key on boot',
      () async {
        final temp = MinesweeperCubit();
        addTearDown(temp.close);
        temp.toggleFlag(1, 1);
        final legacyState = temp.stateValue;
        await temp.close();

        web.window.localStorage.removeItem(hydratedKey);
        web.window.localStorage.setItem(
          legacyKey,
          jsonEncode(legacyState.toJson()),
        );

        final migrated = MinesweeperCubit();
        addTearDown(migrated.close);
        expect(migrated.stateValue, equals(legacyState));
        expect(web.window.localStorage.getItem(legacyKey), isNull);
        expect(web.window.localStorage.getItem(hydratedKey), isNotNull);
      },
    );

    test('production MinesweeperCubit() degrades gracefully on corrupt localStorage JSON', () {
      final observer = _RecordingObserver();
      final previousObserver = BlocSignalObserver.observer;
      BlocSignalObserver.observer = observer;
      try {
        web.window.localStorage.setItem(hydratedKey, '{corrupt-json');
        final cubit = MinesweeperCubit();
        addTearDown(cubit.close);

        expect(cubit.stateValue.difficulty, equals(Difficulty.beginner));
        expect(cubit.stateValue.status, equals(GameStatus.initial));
      } finally {
        BlocSignalObserver.observer = previousObserver;
      }
      expect(observer.errors, anyElement(isA<FormatException>()));
    });
  });
}
