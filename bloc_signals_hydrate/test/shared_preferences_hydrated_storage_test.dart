import 'dart:async';

import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:bloc_signals_hydrate/shared_preferences.dart';
import 'package:test/test.dart';

class FakeSharedPreferences {
  final Map<String, String> _storage = {};

  String? getString(String key) => _storage[key];

  Set<String> getKeys() => _storage.keys.toSet();

  Future<bool> setString(String key, String value) async {
    _storage[key] = value;
    return true;
  }

  Future<bool> remove(String key) async {
    _storage.remove(key);
    return true;
  }

  Future<bool> clear() async {
    _storage.clear();
    return true;
  }
}

class TestCounterCubit extends HydratedCubitSignal<int> {
  TestCounterCubit({super.storage}) : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}

class TestListCubit extends HydratedCubitSignal<List<String>> {
  TestListCubit({super.storage}) : super(initialState: const []);

  void add(String item) => emit([...stateValue, item]);
}

void main() {
  late FakeSharedPreferences prefs;
  late SharedPreferencesHydratedStorage storage;

  setUp(() {
    prefs = FakeSharedPreferences();
    storage = SharedPreferencesHydratedStorage(prefs);
  });

  group('SharedPreferencesHydratedStorage', () {
    test('reads and writes primitive values with default prefix', () async {
      await storage.write('counter', 42);
      expect(storage.read('counter'), equals(42));
      expect(
        prefs.getString('${kDefaultHydratedStoragePrefix}counter'),
        equals('42'),
      );
    });

    test('supports custom prefix scoping', () async {
      final scopedStorage = SharedPreferencesHydratedStorage(
        prefs,
        prefix: 'scoped_',
      );

      await scopedStorage.write('token', 'abc-123');
      expect(scopedStorage.read('token'), equals('abc-123'));
      expect(prefs.getString('scoped_token'), equals('"abc-123"'));
    });

    test('reads and writes collections (lists & maps)', () async {
      await storage.write('items', ['apple', 'banana']);
      expect(storage.read('items'), equals(['apple', 'banana']));

      await storage.write('scores', {'Alice': 100});
      expect(storage.read('scores'), equals({'Alice': 100}));
    });

    test('deletes values correctly', () async {
      await storage.write('key', 'value');
      expect(storage.read('key'), equals('value'));

      await storage.delete('key');
      expect(storage.read('key'), isNull);
      expect(prefs.getString('key'), isNull);
    });

    test('clears only scoped keys when prefix is configured', () async {
      final scopedStorage = SharedPreferencesHydratedStorage(
        prefs,
        prefix: 'app_',
      );

      // Seed unrelated host app preference
      await prefs.setString('user_theme_preference', 'dark');

      await scopedStorage.write('k1', 'v1');
      await scopedStorage.write('k2', 'v2');

      await scopedStorage.clear();
      expect(scopedStorage.read('k1'), isNull);
      expect(scopedStorage.read('k2'), isNull);
      expect(prefs.getString('app_k1'), isNull);
      expect(prefs.getString('app_k2'), isNull);

      // Unrelated preference is preserved!
      expect(prefs.getString('user_theme_preference'), equals('dark'));
    });

    test('propagates jsonDecode exception on corrupt storage string in read()',
        () async {
      await prefs.setString(
        '${kDefaultHydratedStoragePrefix}corrupt_key',
        '{invalid_json',
      );
      expect(
        () => storage.read('corrupt_key'),
        throwsA(isA<FormatException>()),
      );
    });

    test('integrates seamlessly with HydratedCubitSignal', () async {
      await prefs.setString(
        '${kDefaultHydratedStoragePrefix}TestCounterCubit',
        '10',
      );

      final cubit = TestCounterCubit(storage: storage);
      expect(cubit.stateValue, equals(10));

      cubit.increment();
      expect(cubit.stateValue, equals(11));
      expect(
        prefs.getString('${kDefaultHydratedStoragePrefix}TestCounterCubit'),
        equals('11'),
      );
    });

    test(
        '(Issue #417: clear() with default prefix deletes only '
        'bloc_signals_hydrate_* keys)', () async {
      await prefs.setString('foreign_app_setting', 'dark');

      expect(storage.prefix, equals('bloc_signals_hydrate_'));
      await storage.write('k1', 'v1');
      await storage.write('k2', 'v2');
      expect(prefs.getString('bloc_signals_hydrate_k1'), equals('"v1"'));

      await storage.clear();

      expect(storage.read('k1'), isNull);
      expect(storage.read('k2'), isNull);
      expect(prefs.getString('bloc_signals_hydrate_k1'), isNull);
      expect(prefs.getString('bloc_signals_hydrate_k2'), isNull);
      expect(prefs.getString('foreign_app_setting'), equals('dark'));
    });

    test(
        '(Issue #417: default prefix ignores unprefixed/foreign keys on read '
        'and preserves them on delete and clear)', () async {
      await prefs.setString('foreign_counter', '42');
      await storage.write('counter', 7);

      expect(storage.read('foreign_counter'), isNull);
      expect(storage.read('counter'), equals(7));

      await storage.delete('foreign_counter');
      expect(prefs.getString('foreign_counter'), equals('42'));

      await storage.delete('counter');
      expect(storage.read('counter'), isNull);
      expect(
        prefs.getString('bloc_signals_hydrate_counter'),
        isNull,
      );

      await storage.clear();
      expect(prefs.getString('foreign_counter'), equals('42'));
    });

    test(
        '(Issue #469: read() throws sanitized FormatException with '
        'source == null and no secret substring)', () async {
      const secretPayload = 'super-secret-jwt-token-xyz-not-json';
      await prefs.setString(
        '${kDefaultHydratedStoragePrefix}secret_key',
        secretPayload,
      );

      Object? caught;
      try {
        storage.read('secret_key');
      } on FormatException catch (e) {
        caught = e;
      }

      expect(caught, isA<FormatException>());
      final formatException = caught! as FormatException;
      expect(formatException.source, isNull);
      expect(formatException.toString(), isNot(contains(secretPayload)));
    });

    test(
        '(Issue #558: SharedPreferencesAsync-like Future returns are rejected '
        'with UnsupportedError and discarded futures are ignored)', () async {
      final asyncPrefs = _FakeSharedPreferencesAsync();
      final asyncStorage = SharedPreferencesHydratedStorage(asyncPrefs);
      final uncaught = <Object>[];
      Object? readError;
      Object? writeError;
      Object? deleteError;
      Object? clearError;

      await runZonedGuarded(
        () async {
          try {
            asyncStorage.read('k');
          } on Object catch (e) {
            readError = e;
          }
          try {
            await asyncStorage.write('k', 'v');
          } on Object catch (e) {
            writeError = e;
          }
          try {
            await asyncStorage.delete('k');
          } on Object catch (e) {
            deleteError = e;
          }
          try {
            await asyncStorage.clear();
          } on Object catch (e) {
            clearError = e;
          }
          await pumpEventQueue();
        },
        (error, _) => uncaught.add(error),
      );

      expect(readError, isA<UnsupportedError>());
      expect(writeError, isA<UnsupportedError>());
      expect(deleteError, isA<UnsupportedError>());
      expect(clearError, isA<UnsupportedError>());
      expect(asyncPrefs.setStringCalls, equals(0));
      expect(asyncPrefs.removeCalls, equals(0));
      expect(uncaught, isEmpty);
    });

    test(
        '(Issue #558: fresh SharedPreferencesAsync client rejected on clear() '
        'and non-Expando-eligible _prefs falls back to instance mutex)',
        () async {
      final freshAsyncStorage =
          SharedPreferencesHydratedStorage(_FakeSharedPreferencesAsync());
      await expectLater(freshAsyncStorage.clear, throwsUnsupportedError);

      const nonExpandoStorage =
          SharedPreferencesHydratedStorage('const_supported');
      await expectLater(
        () => nonExpandoStorage.write('k', 'v'),
        throwsNoSuchMethodError,
      );
    });

    test(
        '(Issue #558: minimal SharedPreferences mock without keys/getKeys '
        'supports read, write, and delete)', () async {
      final minimalPrefs = _MinimalSharedPreferences();
      final minimalStorage = SharedPreferencesHydratedStorage(minimalPrefs);

      expect(minimalStorage.read('k'), isNull);
      await minimalStorage.write('k', 'value');
      expect(minimalStorage.read('k'), equals('value'));
      await minimalStorage.delete('k');
      expect(minimalStorage.read('k'), isNull);
    });

    test(
        '(Issue #558: SharedPreferencesWithCache-like client with keys getter '
        'works in clear())', () async {
      final cachePrefs = _FakeSharedPreferencesWithCache();
      final cacheStorage = SharedPreferencesHydratedStorage(cachePrefs);

      cachePrefs.backing['other_app_key'] = '"keep"';
      await cacheStorage.write('a', 1);
      await cacheStorage.write('b', 2);

      await cacheStorage.clear();

      expect(cacheStorage.read('a'), isNull);
      expect(cacheStorage.read('b'), isNull);
      expect(cachePrefs.backing['other_app_key'], equals('"keep"'));
    });

    test(
        '(Issue #558: two SharedPreferencesHydratedStorage wrappers sharing '
        'the same prefs instance serialize writes through the same Mutex)',
        () async {
      final gatedPrefs = _GatedSharedPreferences();
      final storageA = SharedPreferencesHydratedStorage(gatedPrefs);
      final storageB = SharedPreferencesHydratedStorage(gatedPrefs);

      final gate1 = Completer<void>();
      final started1 = Completer<void>();
      gatedPrefs
        ..nextGate = gate1
        ..nextStarted = started1;

      final write1 = Future<void>.sync(() => storageA.write('key', 'first'));
      await started1.future;

      final write2 = Future<void>.sync(() => storageB.write('key', 'second'));
      await Future<void>.microtask(() {});

      // write2 must not have started while write1 is still gated.
      expect(
        gatedPrefs.log,
        equals(<String>['setString:bloc_signals_hydrate_key:"first":start']),
      );

      gate1.complete();
      await Future.wait([write1, write2]);

      expect(
        gatedPrefs.log,
        equals(<String>[
          'setString:bloc_signals_hydrate_key:"first":start',
          'setString:bloc_signals_hydrate_key:"first":end',
          'setString:bloc_signals_hydrate_key:"second":start',
          'setString:bloc_signals_hydrate_key:"second":end',
        ]),
      );
      expect(storageA.read('key'), equals('second'));
    });

    test(
        '(Issue #558: clear() completes safely without calling remove when '
        'getKeys() returns a non-Iterable non-Future value)', () async {
      final nullKeysPrefs = _NullKeysSharedPreferences();
      final nullKeysStorage = SharedPreferencesHydratedStorage(nullKeysPrefs);

      await nullKeysStorage.clear();

      expect(nullKeysPrefs.removeCalls, equals(0));
    });

    test(
        '(Issue #558: client whose keys getter returns a Future is rejected '
        'with UnsupportedError and discarded future is ignored)', () async {
      final asyncKeysPrefs = _FakeAsyncKeysGetterPreferences();
      final asyncKeysStorage = SharedPreferencesHydratedStorage(asyncKeysPrefs);
      final uncaught = <Object>[];
      Object? clearError;

      await runZonedGuarded(
        () async {
          try {
            await asyncKeysStorage.clear();
          } on Object catch (e) {
            clearError = e;
          }
          await pumpEventQueue();
        },
        (error, _) => uncaught.add(error),
      );

      expect(clearError, isA<UnsupportedError>());
      expect(asyncKeysPrefs.removeCalls, equals(0));
      expect(uncaught, isEmpty);
    });

    test(
        '(Issue #558: second SharedPreferencesHydratedStorage wrapper inherits '
        '_asyncClients memoization and rejects without calling client)',
        () async {
      final asyncPrefs = _FakeSharedPreferencesAsync();
      final firstWrapper = SharedPreferencesHydratedStorage(asyncPrefs);
      final secondWrapper = SharedPreferencesHydratedStorage(asyncPrefs);

      final uncaught = <Object>[];
      await runZonedGuarded(
        () async {
          expect(() => firstWrapper.read('k'), throwsUnsupportedError);
          await pumpEventQueue();
        },
        (error, _) => uncaught.add(error),
      );
      expect(uncaught, isEmpty);
      expect(asyncPrefs.getStringCalls, equals(1));

      expect(() => secondWrapper.read('k'), throwsUnsupportedError);
      await expectLater(
        () => secondWrapper.write('k', 'v'),
        throwsUnsupportedError,
      );
      await expectLater(
        () => secondWrapper.delete('k'),
        throwsUnsupportedError,
      );
      await expectLater(secondWrapper.clear, throwsUnsupportedError);

      expect(asyncPrefs.getStringCalls, equals(1));
      expect(asyncPrefs.setStringCalls, equals(0));
      expect(asyncPrefs.removeCalls, equals(0));
      expect(asyncPrefs.getKeysCalls, equals(0));
    });

    test(
        '(Issue #558: HydratedCubitSignal with SharedPreferencesAsync client '
        'forwards UnsupportedError from initHydratedState to onError)',
        () async {
      final asyncPrefs = _FakeSharedPreferencesAsync();
      final asyncStorage = SharedPreferencesHydratedStorage(asyncPrefs);
      final uncaught = <Object>[];
      late final _ErrorCapturingCounterCubit cubit;

      await runZonedGuarded(
        () async {
          cubit = _ErrorCapturingCounterCubit(storage: asyncStorage);
          await pumpEventQueue();
        },
        (error, _) => uncaught.add(error),
      );
      addTearDown(cubit.close);

      expect(cubit.stateValue, equals(0));
      expect(cubit.errors, hasLength(1));
      expect(cubit.errors.single, isA<UnsupportedError>());
      expect(uncaught, isEmpty);
    });
  });
}

class _FakeSharedPreferencesAsync {
  int getStringCalls = 0;
  int setStringCalls = 0;
  int removeCalls = 0;
  int getKeysCalls = 0;

  Future<String?> getString(String key) {
    getStringCalls++;
    return Future<String?>.error(StateError('async read boom'));
  }

  Future<void> setString(String key, String value) {
    setStringCalls++;
    return Future<void>.error(StateError('async write boom'));
  }

  Future<void> remove(String key) {
    removeCalls++;
    return Future<void>.error(StateError('async remove boom'));
  }

  Future<Set<String>> getKeys() {
    getKeysCalls++;
    return Future<Set<String>>.error(StateError('async keys boom'));
  }
}

class _NullKeysSharedPreferences {
  int removeCalls = 0;

  dynamic getKeys() => null;

  Future<bool> remove(String key) async {
    removeCalls++;
    return true;
  }
}

class _FakeAsyncKeysGetterPreferences {
  int removeCalls = 0;

  Future<Set<String>> get keys =>
      Future<Set<String>>.error(StateError('async keys getter boom'));

  Future<void> remove(String key) {
    removeCalls++;
    return Future<void>.value();
  }
}

class _ErrorCapturingCounterCubit extends HydratedCubitSignal<int> {
  _ErrorCapturingCounterCubit({super.storage}) : super(initialState: 0);

  final List<Object> errors = <Object>[];

  @override
  void onError(Object error, StackTrace stackTrace) {
    errors.add(error);
    super.onError(error, stackTrace);
  }
}

class _MinimalSharedPreferences {
  final Map<String, String> backing = {};

  String? getString(String key) => backing[key];

  Future<bool> setString(String key, String value) async {
    backing[key] = value;
    return true;
  }

  Future<bool> remove(String key) async {
    backing.remove(key);
    return true;
  }
}

class _FakeSharedPreferencesWithCache {
  final Map<String, String> backing = {};

  Set<String> get keys => backing.keys.toSet();

  String? getString(String key) => backing[key];

  Future<void> setString(String key, String value) async {
    backing[key] = value;
  }

  Future<void> remove(String key) async {
    backing.remove(key);
  }
}

class _GatedSharedPreferences {
  final Map<String, String> backing = {};
  final List<String> log = [];
  Completer<void>? nextGate;
  Completer<void>? nextStarted;

  String? getString(String key) => backing[key];

  Set<String> getKeys() => backing.keys.toSet();

  Future<bool> setString(String key, String value) async {
    log.add('setString:$key:$value:start');
    nextStarted?.complete();
    nextStarted = null;
    final gate = nextGate;
    nextGate = null;
    if (gate != null) {
      await gate.future;
    }
    backing[key] = value;
    log.add('setString:$key:$value:end');
    return true;
  }

  Future<bool> remove(String key) async {
    backing.remove(key);
    return true;
  }
}
