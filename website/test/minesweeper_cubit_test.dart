@TestOn('vm || chrome')
library;

import 'dart:convert';

import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:blocsignal_website/src/components/minesweeper/minesweeper_cubit.dart';
import 'package:blocsignal_website/src/cubits/web_local_storage_hydrated_storage.dart';
import 'package:blocsignal_website/src/cubits/web_storage_bridge_stub.dart'
    if (dart.library.js_interop) 'package:blocsignal_website/src/cubits/web_storage_bridge_web.dart';
import 'package:test/test.dart';

import 'minesweeper_browser_test_stub.dart'
    if (dart.library.js_interop) 'minesweeper_browser_test_web.dart';

const String _legacyKey = 'blocsignal_minesweeper_state';
const String _hydratedStorageKey = 'MinesweeperCubit';
const String _prefixedHydratedKey =
    '${kDefaultHydratedStoragePrefix}MinesweeperCubit';

class _FakeWebStorageBridge() implements WebStorageBridge {
  final Map<String, String> storage = <String, String>{};
  int writeCount = 0;
  int removeCount = 0;
  bool throwOnRead = false;
  bool throwOnRemove = false;
  void Function()? onRead;
  void Function()? onRemove;

  @override
  String? readStorage(String key) {
    onRead?.call();
    if (throwOnRead) throw Exception('bridge read failed');
    return storage[key];
  }

  @override
  void writeStorage(String key, String value) {
    writeCount++;
    storage[key] = value;
  }

  @override
  void removeStorage(String key) {
    onRemove?.call();
    if (throwOnRemove) throw Exception('bridge remove failed');
    removeCount++;
    storage.remove(key);
  }

  @override
  List<String> listStorageKeys() => List<String>.unmodifiable(storage.keys);
}

class _CountingHydratedStorage() extends MemoryHydratedStorage {
  int readCount = 0;
  int writeCount = 0;
  int deleteCount = 0;

  @override
  dynamic read(String key) {
    readCount++;
    return super.read(key);
  }

  @override
  void write(String key, dynamic value) {
    writeCount++;
    super.write(key, value);
  }

  @override
  void delete(String key) {
    deleteCount++;
    super.delete(key);
  }
}

// Super parameter `_browser` is private in WebLocalStorageHydratedStorage.
// ignore: use_super_parameters
class _SilentDropHydratedStorage(WebStorageBridge browser)
    extends WebLocalStorageHydratedStorage {
  this : super(browser);

  @override
  void write(String key, dynamic value) {
    // Intentionally drops writes without throwing to simulate silent failure.
  }
}

// Super parameter `_browser` is private in WebLocalStorageHydratedStorage.
// ignore: use_super_parameters
class _CountingWebStorageHydratedStorage(WebStorageBridge browser)
    extends WebLocalStorageHydratedStorage {
  this : super(browser);

  int readCount = 0;

  @override
  dynamic read(String key) {
    readCount++;
    return super.read(key);
  }
}

// Super parameter `_browser` is private in WebLocalStorageHydratedStorage.
// ignore: use_super_parameters
class _ThrowingWebStorageHydratedStorage(
  WebStorageBridge browser, {
  final void Function()? onRead,
  final void Function()? onWrite,
}) extends WebLocalStorageHydratedStorage {
  this : super(browser);

  @override
  dynamic read(String key) {
    onRead?.call();
    return super.read(key);
  }

  @override
  void write(String key, dynamic value) {
    onWrite?.call();
    super.write(key, value);
  }
}

class const _ThrowingHydratedStorage() extends HydratedStorage {
  @override
  dynamic read(String key) => throw Exception('storage read failed');

  @override
  void write(String key, dynamic value) =>
      throw Exception('storage write failed');

  @override
  void delete(String key) => throw Exception('storage delete failed');

  @override
  void clear() => throw Exception('storage clear failed');
}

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

(int row, int col) _findFirstCell(
  MinesweeperState state,
  bool Function(MinesweeperCell cell) predicate,
) {
  for (var r = 0; r < state.difficulty.rows; r++) {
    for (var c = 0; c < state.difficulty.cols; c++) {
      if (predicate(state.board[r][c])) return (r, c);
    }
  }
  throw StateError('No matching cell found on board');
}

MinesweeperState _createSampleSavedState({
  Difficulty difficulty = Difficulty.beginner,
  int seed = 42,
}) {
  final temp = MinesweeperCubit.withDependencies(
    storage: MemoryHydratedStorage(),
    difficulty: difficulty,
    seed: seed,
  );
  addTearDown(temp.close);
  final safe = _findFirstCell(temp.stateValue, (c) => !c.hasMine);
  temp.revealCell(safe.$1, safe.$2);
  final flagTarget = _findFirstCell(
    temp.stateValue,
    (c) => !c.isRevealed && !c.isFlagged,
  );
  temp.toggleFlag(flagTarget.$1, flagTarget.$2);
  return temp.stateValue;
}

void main() {
  group('(Issue #591) MinesweeperCubit Boot & Synchronous Hydration', () {
    test('boots with fresh initial board when storage is empty', () {
      final storage = MemoryHydratedStorage();
      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        seed: 7,
      );
      addTearDown(cubit.close);

      expect(cubit.storagePrefix, equals(_hydratedStorageKey));
      expect(cubit.stateValue.difficulty, equals(Difficulty.beginner));
      expect(cubit.stateValue.status, equals(GameStatus.initial));
      expect(
        cubit.stateValue.minesRemaining,
        equals(Difficulty.beginner.mines),
      );
      expect(cubit.stateValue.seed, equals(7));
      expect(cubit.stateValue.board.length, equals(Difficulty.beginner.rows));
      expect(
        cubit.stateValue.board.first.length,
        equals(Difficulty.beginner.cols),
      );
    });

    test('restores saved board synchronously on Frame 1 from MemoryHydratedStorage', () {
      final saved = _createSampleSavedState(seed: 123);
      final storage = _CountingHydratedStorage()
        ..write(_hydratedStorageKey, saved.toJson());
      final writesBeforeBoot = storage.writeCount;

      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        seed: 999,
      );
      addTearDown(cubit.close);

      expect(cubit.stateValue, equals(saved));
      expect(storage.writeCount, equals(writesBeforeBoot));
    });
  });

  group('(Issue #591) MinesweeperCubit Auto-Persistence & Deduplication', () {
    test(
      'auto-persists on revealCell, toggleFlag, resetGame, and loadPasscode',
      () async {
        final storage = _CountingHydratedStorage();
        final cubit = MinesweeperCubit.withDependencies(
          storage: storage,
          seed: 42,
        );
        addTearDown(cubit.close);

        final safe = _findFirstCell(cubit.stateValue, (c) => !c.hasMine);
        cubit.revealCell(safe.$1, safe.$2);
        await Future<void>.microtask(() {});
        expect(
          storage.read(_hydratedStorageKey),
          equals(cubit.stateValue.toJson()),
        );
        final writesAfterReveal = storage.writeCount;
        expect(writesAfterReveal, equals(1));

        // Re-revealing an already revealed 0-adjacent or non-chordable cell is a no-op.
        cubit.revealCell(safe.$1, safe.$2);
        await Future<void>.microtask(() {});
        expect(storage.writeCount, equals(writesAfterReveal));

        final flagTarget = _findFirstCell(
          cubit.stateValue,
          (c) => !c.isRevealed && !c.isFlagged,
        );
        cubit.toggleFlag(flagTarget.$1, flagTarget.$2);
        await Future<void>.microtask(() {});
        expect(
          storage.read(_hydratedStorageKey),
          equals(cubit.stateValue.toJson()),
        );
        expect(storage.writeCount, equals(writesAfterReveal + 1));

        // Trying to flag a revealed cell is a no-op.
        final writesAfterFlag = storage.writeCount;
        cubit.toggleFlag(safe.$1, safe.$2);
        await Future<void>.microtask(() {});
        expect(storage.writeCount, equals(writesAfterFlag));

        // resetGame persists the new board.
        cubit.resetGame(difficulty: Difficulty.intermediate, seed: 77);
        await Future<void>.microtask(() {});
        expect(cubit.stateValue.difficulty, equals(Difficulty.intermediate));
        expect(cubit.stateValue.seed, equals(77));
        expect(
          storage.read(_hydratedStorageKey),
          equals(cubit.stateValue.toJson()),
        );
        final writesAfterReset = storage.writeCount;
        expect(writesAfterReset, equals(writesAfterFlag + 1));

        // loadPasscode persists the loaded board.
        final code = base64Url.encode(utf8.encode('Beginner:555'));
        expect(cubit.loadPasscode(code), isTrue);
        await Future<void>.microtask(() {});
        expect(cubit.stateValue.difficulty, equals(Difficulty.beginner));
        expect(cubit.stateValue.seed, equals(555));
        expect(
          storage.read(_hydratedStorageKey),
          equals(cubit.stateValue.toJson()),
        );
        expect(storage.writeCount, equals(writesAfterReset + 1));
      },
    );

    test('skips redundant write on emit of equal state (resetGame with same difficulty and seed)', () async {
      final storage = _CountingHydratedStorage();
      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        seed: 42,
      );
      addTearDown(cubit.close);

      cubit.resetGame(difficulty: Difficulty.beginner, seed: 42);
      await Future<void>.microtask(() {});
      expect(storage.writeCount, equals(0));

      cubit.resetGame(difficulty: Difficulty.beginner, seed: 99);
      await Future<void>.microtask(() {});
      expect(storage.writeCount, equals(1));

      cubit.resetGame(difficulty: Difficulty.beginner, seed: 99);
      await Future<void>.microtask(() {});
      expect(storage.writeCount, equals(1));
    });

    test('clear() deletes MinesweeperCubit key and resets to initialState without re-persisting', () async {
      final storage = _CountingHydratedStorage();
      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        seed: 42,
      );
      addTearDown(cubit.close);
      final initial = cubit.stateValue;

      final safe = _findFirstCell(cubit.stateValue, (c) => !c.hasMine);
      cubit.revealCell(safe.$1, safe.$2);
      await Future<void>.microtask(() {});
      expect(storage.read(_hydratedStorageKey), isNotNull);
      final writesBeforeClear = storage.writeCount;

      await cubit.clear();
      expect(storage.read(_hydratedStorageKey), isNull);
      expect(storage.deleteCount, equals(1));
      expect(storage.writeCount, equals(writesBeforeClear));
      expect(cubit.stateValue, equals(initial));
    });
  });

  group('(Issue #591) MinesweeperCubit Legacy Migration', () {
    test('migrates legacy blocsignal_minesweeper_state to hydrated key and removes legacy key', () {
      final saved = _createSampleSavedState(seed: 314);
      final bridge = _FakeWebStorageBridge()
        ..storage[_legacyKey] = jsonEncode(saved.toJson());
      final storage = WebLocalStorageHydratedStorage(bridge);

      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        bridge: bridge,
        seed: 1,
      );
      addTearDown(cubit.close);

      expect(cubit.stateValue, equals(saved));
      expect(bridge.storage.containsKey(_legacyKey), isFalse);
      expect(bridge.storage.containsKey(_prefixedHydratedKey), isTrue);
      expect(
        jsonDecode(bridge.storage[_prefixedHydratedKey]!),
        equals(saved.toJson()),
      );
    });

    test('does not overwrite existing hydrated key when legacy key is also present', () {
      final legacyState = _createSampleSavedState(seed: 111);
      final currentState = _createSampleSavedState(seed: 222);
      final bridge = _FakeWebStorageBridge()
        ..storage[_legacyKey] = jsonEncode(legacyState.toJson())
        ..storage[_prefixedHydratedKey] = jsonEncode(currentState.toJson());
      final storage = WebLocalStorageHydratedStorage(bridge);

      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        bridge: bridge,
        seed: 333,
      );
      addTearDown(cubit.close);

      expect(cubit.stateValue, equals(currentState));
      expect(
        jsonDecode(bridge.storage[_prefixedHydratedKey]!),
        equals(currentState.toJson()),
      );
    });

    test('degrades gracefully on corrupt legacy JSON without crashing', () {
      final bridge = _FakeWebStorageBridge()
        ..storage[_legacyKey] = '{not-valid-json';
      final storage = WebLocalStorageHydratedStorage(bridge);

      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        bridge: bridge,
        seed: 99,
      );
      addTearDown(cubit.close);

      expect(cubit.stateValue.status, equals(GameStatus.initial));
      expect(cubit.stateValue.seed, equals(99));
      expect(bridge.storage.containsKey(_prefixedHydratedKey), isFalse);
    });

    test('retains legacy key when storage.write silently fails to persist', () {
      final saved = _createSampleSavedState(seed: 314);
      final bridge = _FakeWebStorageBridge()
        ..storage[_legacyKey] = jsonEncode(saved.toJson());
      final storage = _SilentDropHydratedStorage(bridge);

      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        bridge: bridge,
        seed: 1,
      );
      addTearDown(cubit.close);

      expect(bridge.storage.containsKey(_legacyKey), isTrue);
      expect(bridge.removeCount, equals(0));
    });

    test('skips migration and avoids extra storage.read when legacy key is missing or empty', () {
      final bridge = _FakeWebStorageBridge();
      final storage = _CountingWebStorageHydratedStorage(bridge);

      final cubitMissing = MinesweeperCubit.withDependencies(
        storage: storage,
        bridge: bridge,
        seed: 11,
      );
      addTearDown(cubitMissing.close);
      // Only HydratedMixin.initHydratedState should call storage.read.
      expect(storage.readCount, equals(1));

      bridge.storage[_legacyKey] = '';
      final storageEmpty = _CountingWebStorageHydratedStorage(bridge);
      final cubitEmpty = MinesweeperCubit.withDependencies(
        storage: storageEmpty,
        bridge: bridge,
        seed: 12,
      );
      addTearDown(cubitEmpty.close);
      expect(storageEmpty.readCount, equals(1));
      expect(bridge.storage.containsKey(_legacyKey), isTrue);
      expect(bridge.removeCount, equals(0));
    });

    test('ignores valid JSON legacy payload with invalid schema', () {
      final bridge = _FakeWebStorageBridge()
        ..storage[_legacyKey] = jsonEncode({'difficulty': 'Unknown'});
      final storage = WebLocalStorageHydratedStorage(bridge);

      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        bridge: bridge,
        seed: 44,
      );
      addTearDown(cubit.close);

      expect(cubit.stateValue.status, equals(GameStatus.initial));
      expect(cubit.stateValue.seed, equals(44));
      expect(bridge.storage.containsKey(_prefixedHydratedKey), isFalse);
      expect(bridge.storage.containsKey(_legacyKey), isTrue);
    });

    test(
      'handles throwing bridge.readStorage and bridge.removeStorage gracefully',
      () {
        final readFailBridge = _FakeWebStorageBridge()..throwOnRead = true;
        final readFailStorage = WebLocalStorageHydratedStorage(readFailBridge);
        final cubitReadFail = MinesweeperCubit.withDependencies(
          storage: readFailStorage,
          bridge: readFailBridge,
          seed: 71,
        );
        addTearDown(cubitReadFail.close);
        expect(cubitReadFail.stateValue.seed, equals(71));

        final saved = _createSampleSavedState(seed: 72);
        final removeFailBridge = _FakeWebStorageBridge()
          ..storage[_legacyKey] = jsonEncode(saved.toJson())
          ..throwOnRemove = true;
        final removeFailStorage = WebLocalStorageHydratedStorage(
          removeFailBridge,
        );
        final cubitRemoveFail = MinesweeperCubit.withDependencies(
          storage: removeFailStorage,
          bridge: removeFailBridge,
          seed: 1,
        );
        addTearDown(cubitRemoveFail.close);
        expect(cubitRemoveFail.stateValue, equals(saved));
        expect(
          removeFailBridge.storage.containsKey(_prefixedHydratedKey),
          isTrue,
        );
        expect(removeFailBridge.storage.containsKey(_legacyKey), isTrue);
      },
    );

    test('rethrows Dart Error subtypes from bridge and storage during legacy migration', () {
      final saved = _createSampleSavedState(seed: 73);
      final legacyJson = jsonEncode(saved.toJson());

      // 1. bridge.readStorage throws Error.
      final readBridge = _FakeWebStorageBridge()
        ..onRead = () => throw StateError('bridge read error');
      expect(
        () => MinesweeperCubit.withDependencies(
          storage: WebLocalStorageHydratedStorage(readBridge),
          bridge: readBridge,
          seed: 1,
        ),
        throwsStateError,
      );

      // 2. storage.read throws Error.
      final storageReadBridge = _FakeWebStorageBridge()
        ..storage[_legacyKey] = legacyJson;
      expect(
        () => MinesweeperCubit.withDependencies(
          storage: _ThrowingWebStorageHydratedStorage(
            storageReadBridge,
            onRead: () => throw StateError('storage read error'),
          ),
          bridge: storageReadBridge,
          seed: 1,
        ),
        throwsStateError,
      );

      // 3. storage.write throws Error.
      final storageWriteBridge = _FakeWebStorageBridge()
        ..storage[_legacyKey] = legacyJson;
      expect(
        () => MinesweeperCubit.withDependencies(
          storage: _ThrowingWebStorageHydratedStorage(
            storageWriteBridge,
            onWrite: () => throw StateError('storage write error'),
          ),
          bridge: storageWriteBridge,
          seed: 1,
        ),
        throwsStateError,
      );

      // 4. bridge.removeStorage throws Error.
      final removeBridge = _FakeWebStorageBridge()
        ..storage[_legacyKey] = legacyJson
        ..onRemove = () => throw StateError('bridge remove error');
      expect(
        () => MinesweeperCubit.withDependencies(
          storage: WebLocalStorageHydratedStorage(removeBridge),
          bridge: removeBridge,
          seed: 1,
        ),
        throwsStateError,
      );
    });
  });

  group('(Issue #591) MinesweeperCubit Error Resilience & Validation', () {
    test('routes corrupt hydrated JSON error to BlocSignalObserver.onError and falls back to initialState', () {
      final observer = _RecordingObserver();
      final previousObserver = BlocSignalObserver.observer;
      BlocSignalObserver.observer = observer;
      try {
        final bridge = _FakeWebStorageBridge()
          ..storage[_prefixedHydratedKey] = '{corrupt-json';
        final storage = WebLocalStorageHydratedStorage(bridge);

        final cubit = MinesweeperCubit.withDependencies(
          storage: storage,
          bridge: bridge,
          seed: 12,
        );
        addTearDown(cubit.close);

        expect(cubit.stateValue.status, equals(GameStatus.initial));
        expect(cubit.stateValue.seed, equals(12));
      } finally {
        BlocSignalObserver.observer = previousObserver;
      }
      expect(observer.errors, anyElement(isA<FormatException>()));
    });

    test('does not mask corrupt new-key JSON with legacy migration', () {
      final observer = _RecordingObserver();
      final previousObserver = BlocSignalObserver.observer;
      BlocSignalObserver.observer = observer;
      try {
        final legacyState = _createSampleSavedState(seed: 111);
        final bridge = _FakeWebStorageBridge()
          ..storage[_legacyKey] = jsonEncode(legacyState.toJson())
          ..storage[_prefixedHydratedKey] = '{corrupt-json';
        final storage = WebLocalStorageHydratedStorage(bridge);

        final cubit = MinesweeperCubit.withDependencies(
          storage: storage,
          bridge: bridge,
          seed: 12,
        );
        addTearDown(cubit.close);

        expect(cubit.stateValue.status, equals(GameStatus.initial));
        expect(cubit.stateValue.seed, equals(12));
      } finally {
        BlocSignalObserver.observer = previousObserver;
      }
      expect(observer.errors, anyElement(isA<FormatException>()));
    });

    test('routes throwing HydratedStorage errors to BlocSignalObserver.onError and falls back', () async {
      final observer = _RecordingObserver();
      final previousObserver = BlocSignalObserver.observer;
      BlocSignalObserver.observer = observer;
      try {
        final cubit = MinesweeperCubit.withDependencies(
          storage: const _ThrowingHydratedStorage(),
          seed: 5,
        );
        addTearDown(cubit.close);

        expect(cubit.stateValue.status, equals(GameStatus.initial));
        expect(cubit.stateValue.seed, equals(5));
        expect(
          observer.errors.map((e) => e.toString()),
          contains(contains('storage read failed')),
        );

        final errorsAfterRead = observer.errors.length;
        final safe = _findFirstCell(cubit.stateValue, (c) => !c.hasMine);
        cubit.revealCell(safe.$1, safe.$2);
        await Future<void>.microtask(() {});
        expect(cubit.stateValue.status, isNot(equals(GameStatus.initial)));
        expect(observer.errors.length, greaterThan(errorsAfterRead));
        expect(
          observer.errors.sublist(errorsAfterRead).map((e) => e.toString()),
          contains(contains('storage write failed')),
        );

        final errorsBeforeClear = observer.errors.length;
        await cubit.clear();
        expect(cubit.stateValue.status, equals(GameStatus.initial));
        expect(observer.errors.length, greaterThan(errorsBeforeClear));
        expect(
          observer.errors.sublist(errorsBeforeClear).map((e) => e.toString()),
          contains(contains('storage delete failed')),
        );
      } finally {
        BlocSignalObserver.observer = previousObserver;
      }
    });

    test('routes throwing storage.read error with non-null bridge to onError without deleting legacy key', () {
      final observer = _RecordingObserver();
      final previousObserver = BlocSignalObserver.observer;
      BlocSignalObserver.observer = observer;
      try {
        final saved = _createSampleSavedState(seed: 101);
        final bridge = _FakeWebStorageBridge()
          ..storage[_legacyKey] = jsonEncode(saved.toJson());
        final cubit = MinesweeperCubit.withDependencies(
          storage: _ThrowingWebStorageHydratedStorage(
            bridge,
            onRead: () => throw Exception('storage read failed'),
          ),
          bridge: bridge,
          seed: 6,
        );
        addTearDown(cubit.close);

        expect(cubit.stateValue.status, equals(GameStatus.initial));
        expect(cubit.stateValue.seed, equals(6));
        expect(bridge.storage.containsKey(_legacyKey), isTrue);
        expect(bridge.removeCount, equals(0));
        expect(
          observer.errors.map((e) => e.toString()),
          contains(contains('storage read failed')),
        );
      } finally {
        BlocSignalObserver.observer = previousObserver;
      }
    });

    test('falls back to initialState when hydrated storage returns valid JSON with invalid schema', () {
      final observer = _RecordingObserver();
      final previousObserver = BlocSignalObserver.observer;
      BlocSignalObserver.observer = observer;
      try {
        final storage = MemoryHydratedStorage()
          ..write(_hydratedStorageKey, {'difficulty': 'Beginner', 'bad': true});
        final cubit = MinesweeperCubit.withDependencies(
          storage: storage,
          seed: 33,
        );
        addTearDown(cubit.close);

        expect(cubit.stateValue.status, equals(GameStatus.initial));
        expect(cubit.stateValue.seed, equals(33));
      } finally {
        BlocSignalObserver.observer = previousObserver;
      }
      expect(observer.errors, anyElement(isA<FormatException>()));
    });

    test(
      'tryFromJson rejects invalid shapes and mismatched board dimensions',
      () {
        final valid = _createSampleSavedState().toJson();
        Map<String, dynamic> cloneJson() =>
            jsonDecode(jsonEncode(valid)) as Map<String, dynamic>;

        expect(MinesweeperState.tryFromJson('not-a-map'), isNull);
        expect(MinesweeperState.tryFromJson(<String, dynamic>{}), isNull);

        // Wrong row count (capitalized 'Beginner' matching Difficulty.name).
        expect(
          MinesweeperState.tryFromJson({
            'difficulty': 'Beginner',
            'board': <dynamic>[],
            'status': 'initial',
            'minesRemaining': 10,
            'timerSeconds': 0,
            'seed': 1,
          }),
          isNull,
        );

        // Wrong column count.
        final wrongCols = cloneJson();
        (wrongCols['board'] as List<dynamic>)[0] = <dynamic>[];
        expect(MinesweeperState.tryFromJson(wrongCols), isNull);

        // Invalid difficulty.
        final badDiff = cloneJson()..['difficulty'] = 'Impossible';
        expect(MinesweeperState.tryFromJson(badDiff), isNull);

        // Invalid status.
        final badStatus = cloneJson()..['status'] = 'paused';
        expect(MinesweeperState.tryFromJson(badStatus), isNull);

        // Malformed cell JSON.
        final badCell = cloneJson();
        ((badCell['board'] as List<dynamic>)[0] as List<dynamic>)[0] = 'bad';
        expect(MinesweeperState.tryFromJson(badCell), isNull);

        // Mismatched cell.row.
        final badRow = cloneJson();
        (((badRow['board'] as List<dynamic>)[0] as List<dynamic>)[0]
                as Map<String, dynamic>)['row'] =
            1;
        expect(MinesweeperState.tryFromJson(badRow), isNull);

        // Mismatched cell.col.
        final badCol = cloneJson();
        (((badCol['board'] as List<dynamic>)[0] as List<dynamic>)[0]
                as Map<String, dynamic>)['col'] =
            1;
        expect(MinesweeperState.tryFromJson(badCol), isNull);

        // Out-of-range adjacentMines (-1 and 9).
        final negAdj = cloneJson();
        (((negAdj['board'] as List<dynamic>)[0] as List<dynamic>)[0]
                as Map<String, dynamic>)['adjacentMines'] =
            -1;
        expect(MinesweeperState.tryFromJson(negAdj), isNull);

        final highAdj = cloneJson();
        (((highAdj['board'] as List<dynamic>)[0] as List<dynamic>)[0]
                as Map<String, dynamic>)['adjacentMines'] =
            9;
        expect(MinesweeperState.tryFromJson(highAdj), isNull);

        // fromJson throws FormatException on invalid payloads.
        expect(
          () => MinesweeperCell.fromJson(const {'row': 'bad'}),
          throwsFormatException,
        );
        expect(
          () => MinesweeperState.fromJson(const {'difficulty': 'Invalid'}),
          throwsFormatException,
        );
      },
    );
  });

  group('(Issue #591) MinesweeperCubit Lifecycle & Value Equality', () {
    test('post-close mutations are safe no-ops', () async {
      final storage = _CountingHydratedStorage();
      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        seed: 42,
      );
      final stateAtClose = cubit.stateValue;
      final writesAtClose = storage.writeCount;

      await cubit.close();
      expect(cubit.isClosed, isTrue);
      // Repeat close() is idempotent.
      await expectLater(cubit.close(), completes);

      final safe = _findFirstCell(stateAtClose, (c) => !c.hasMine);
      expect(() => cubit.revealCell(safe.$1, safe.$2), returnsNormally);
      expect(() => cubit.toggleFlag(safe.$1, safe.$2), returnsNormally);
      expect(
        () => cubit.resetGame(difficulty: Difficulty.expert, seed: 99),
        returnsNormally,
      );
      final code = base64Url.encode(utf8.encode('expert:88'));
      expect(cubit.loadPasscode(code), isFalse);

      await Future<void>.microtask(() {});
      expect(cubit.stateValue, equals(stateAtClose));
      expect(storage.writeCount, equals(writesAtClose));
    });

    test('MinesweeperCell and MinesweeperState implement deep value equality and hashCode', () {
      const cellA = MinesweeperCell(
        row: 1,
        col: 2,
        hasMine: true,
        adjacentMines: 3,
      );
      const cellB = MinesweeperCell(
        row: 1,
        col: 2,
        hasMine: true,
        adjacentMines: 3,
      );
      const cellC = MinesweeperCell(row: 1, col: 2, isFlagged: true);

      expect(cellA, equals(cellB));
      expect(cellA.hashCode, equals(cellB.hashCode));
      expect(cellA, isNot(equals(cellC)));

      final stateA = _createSampleSavedState(seed: 55);
      final stateB = MinesweeperState.fromJson(stateA.toJson());
      final stateC = stateA.copyWith(timerSeconds: stateA.timerSeconds + 1);
      final singleCellBoard = stateA.board.map((row) => row.toList()).toList();
      final cellToFlip = singleCellBoard[0][0];
      singleCellBoard[0][0] = cellToFlip.copyWith(
        isFlagged: !cellToFlip.isFlagged,
      );
      final stateD = stateA.copyWith(board: singleCellBoard);

      expect(stateA, equals(stateB));
      expect(stateA.hashCode, equals(stateB.hashCode));
      expect(stateA, isNot(equals(stateC)));
      expect(stateA, isNot(equals(stateD)));
      expect(stateA.hashCode, isNot(equals(stateD.hashCode)));
    });

    test('board and rows are unmodifiable across construction and state transitions', () {
      final storage = MemoryHydratedStorage();
      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        seed: 42,
      );
      addTearDown(cubit.close);

      void expectUnmodifiable(MinesweeperState state) {
        expect(
          () => state.board.add(const <MinesweeperCell>[]),
          throwsUnsupportedError,
        );
        expect(
          () => state.board[0][0] = const MinesweeperCell(row: 0, col: 0),
          throwsUnsupportedError,
        );
      }

      // _generateNewGame
      expectUnmodifiable(cubit.stateValue);

      // MinesweeperState.tryFromJson
      final hydrated = MinesweeperState.tryFromJson(cubit.stateValue.toJson())!;
      expectUnmodifiable(hydrated);

      // revealCell
      final safe = _findFirstCell(cubit.stateValue, (c) => !c.hasMine);
      cubit.revealCell(safe.$1, safe.$2);
      expectUnmodifiable(cubit.stateValue);

      // toggleFlag
      final flagTarget = _findFirstCell(
        cubit.stateValue,
        (c) => !c.isRevealed && !c.isFlagged,
      );
      cubit.toggleFlag(flagTarget.$1, flagTarget.$2);
      expectUnmodifiable(cubit.stateValue);

      // copyWith freezes caller-supplied mutable board and rows.
      final mutableBoard = cubit.stateValue.board
          .map((row) => row.toList())
          .toList();
      final copied = cubit.stateValue.copyWith(board: mutableBoard);
      expectUnmodifiable(copied);
    });
  });

  group('(Issue #591) MinesweeperCubit Game Mechanics', () {
    test('reveal, flag, chord, reset, and invalid passcode handling', () {
      final storage = MemoryHydratedStorage();
      final cubit = MinesweeperCubit.withDependencies(
        storage: storage,
        seed: 42,
      );
      addTearDown(cubit.close);

      // Reveal a numbered cell next to a mine, flag its adjacent mines, then chord.
      final numbered = _findFirstCell(
        cubit.stateValue,
        (c) => !c.hasMine && c.adjacentMines > 0,
      );
      cubit.revealCell(numbered.$1, numbered.$2);
      expect(
        cubit.stateValue.board[numbered.$1][numbered.$2].isRevealed,
        isTrue,
      );
      expect(cubit.stateValue.status, equals(GameStatus.playing));

      final initialMinesRemaining = cubit.stateValue.minesRemaining;
      var flaggedNeighbors = 0;
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          if (dr == 0 && dc == 0) continue;
          final nr = numbered.$1 + dr;
          final nc = numbered.$2 + dc;
          if (nr >= 0 &&
              nr < Difficulty.beginner.rows &&
              nc >= 0 &&
              nc < Difficulty.beginner.cols &&
              cubit.stateValue.board[nr][nc].hasMine) {
            cubit.toggleFlag(nr, nc);
            flaggedNeighbors++;
          }
        }
      }
      expect(
        cubit.stateValue.minesRemaining,
        equals(initialMinesRemaining - flaggedNeighbors),
      );

      // Chording reveals all unflagged neighbors safely.
      cubit.revealCell(numbered.$1, numbered.$2);
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          if (dr == 0 && dc == 0) continue;
          final nr = numbered.$1 + dr;
          final nc = numbered.$2 + dc;
          if (nr >= 0 &&
              nr < Difficulty.beginner.rows &&
              nc >= 0 &&
              nc < Difficulty.beginner.cols &&
              !cubit.stateValue.board[nr][nc].hasMine) {
            expect(cubit.stateValue.board[nr][nc].isRevealed, isTrue);
          }
        }
      }

      // Passcode round-trip and invalid passcode handling.
      final code = cubit.generatePasscode();
      cubit.resetGame(difficulty: Difficulty.expert, seed: 999);
      expect(cubit.loadPasscode('!!!invalid!!!'), isFalse);
      expect(cubit.loadPasscode(base64Url.encode(utf8.encode('bad'))), isFalse);
      expect(cubit.loadPasscode(code), isTrue);
      expect(cubit.stateValue.difficulty, equals(Difficulty.beginner));
      expect(cubit.stateValue.seed, equals(42));
    });
  });

  registerPlatformMinesweeperTests();
}
