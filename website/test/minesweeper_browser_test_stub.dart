import 'package:blocsignal_website/src/components/minesweeper/minesweeper_cubit.dart';
import 'package:blocsignal_website/src/cubits/web_storage_bridge_stub.dart';
import 'package:test/test.dart';

/// Registers Dart VM tests for the stub storage bridge and production
/// `MinesweeperCubit()` factory.
void registerPlatformMinesweeperTests() {
  group(
    '(Issue #591) MinesweeperCubit Production Factory & Stub Bridge (VM)',
    () {
      test(
        'production MinesweeperCubit() boots cleanly on VM without package:web',
        () async {
          final cubit = MinesweeperCubit();
          addTearDown(cubit.close);

          expect(cubit.stateValue.difficulty, equals(Difficulty.beginner));
          expect(cubit.stateValue.status, equals(GameStatus.initial));
          expect(
            cubit.stateValue.board.length,
            equals(Difficulty.beginner.rows),
          );

          await cubit.close();
          expect(cubit.isClosed, isTrue);
        },
      );

      test('WebStorageBridge stub methods return safe VM/SSR defaults', () {
        final bridge = WebStorageBridge();
        expect(bridge.readStorage('any'), isNull);
        expect(() => bridge.writeStorage('any', 'val'), returnsNormally);
        expect(() => bridge.removeStorage('any'), returnsNormally);
        expect(bridge.listStorageKeys(), isEmpty);
      });
    },
  );
}
