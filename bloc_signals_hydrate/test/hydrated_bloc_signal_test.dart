import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:signals_core/signals_core.dart';
import 'package:test/test.dart';

class PrimitiveCounterCubit extends HydratedCubitSignal<int> {
  PrimitiveCounterCubit({super.id, super.storage}) : super(initialState: 0);

  void increment() => emit(stateValue + 1);

  @override
  int? fromJson(dynamic json) => json as int?;

  @override
  dynamic toJson(int state) => state;
}

class ZeroOverrideCounterCubit extends HydratedCubitSignal<int> {
  ZeroOverrideCounterCubit({super.id, super.storage}) : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}

class ZeroOverrideListCubit extends HydratedCubitSignal<List<String>> {
  ZeroOverrideListCubit({super.id, super.storage})
      : super(initialState: const []);

  void add(String item) => emit([...stateValue, item]);
}

class ZeroOverrideNullableListCubit extends HydratedCubitSignal<List<String?>> {
  ZeroOverrideNullableListCubit({super.storage})
      : super(initialState: const []);
}

class ZeroOverrideMapCubit extends HydratedCubitSignal<Map<String, int>> {
  ZeroOverrideMapCubit({super.id, super.storage})
      : super(initialState: const {});

  void setScore(String name, int score) => emit({...stateValue, name: score});
}

class ListTodoListCubit extends HydratedCubitSignal<List<String>> {
  ListTodoListCubit({super.id, super.storage}) : super(initialState: const []);

  void addTodo(String item) => emit([...stateValue, item]);

  @override
  List<String>? fromJson(dynamic json) =>
      (json as List?)?.map((e) => e.toString()).toList();

  @override
  dynamic toJson(List<String> state) => state;
}

class MapUserProfileCubit extends HydratedCubitSignal<Map<String, dynamic>> {
  MapUserProfileCubit({super.id, super.storage})
      : super(initialState: const {'name': 'Guest'});

  void updateName(String name) => emit({...stateValue, 'name': name});

  @override
  Map<String, dynamic>? fromJson(dynamic json) =>
      (json as Map?)?.cast<String, dynamic>();

  @override
  dynamic toJson(Map<String, dynamic> state) => state;
}

sealed class CounterEvent {}

class IncrementEvent extends CounterEvent {}

class HydratedCounterBloc extends HydratedBlocSignal<CounterEvent, int> {
  HydratedCounterBloc({super.id, super.storage}) : super(initialState: 0) {
    on<IncrementEvent>((event, emit) => emit(stateValue + 1));
  }

  @override
  int? fromJson(dynamic json) => json as int?;

  @override
  dynamic toJson(int state) => state;
}

class ErrorProneCubit extends HydratedCubitSignal<int> {
  ErrorProneCubit({super.storage}) : super(initialState: 0);

  @override
  int? fromJson(dynamic json) {
    throw const FormatException('Invalid JSON payload');
  }

  @override
  dynamic toJson(int state) => state;
}

void main() {
  late MemoryHydratedStorage storage;

  setUp(() {
    storage = MemoryHydratedStorage();
    HydratedStorage.storage = storage;
  });

  tearDown(() {
    HydratedStorage.storage = null;
  });

  group('HydratedCubitSignal & HydratedBlocSignal', () {
    test('hydrates primitive int state directly without map wrapping', () {
      storage.write('PrimitiveCounterCubit', 42);

      final cubit = PrimitiveCounterCubit();
      expect(cubit.stateValue, equals(42));
    });

    test('uses default fromJson and toJson without overriding for primitives',
        () {
      storage.write('ZeroOverrideCounterCubit', 100);

      final cubit = ZeroOverrideCounterCubit();
      expect(cubit.stateValue, equals(100));

      cubit.increment();
      expect(cubit.stateValue, equals(101));
      expect(storage.read('ZeroOverrideCounterCubit'), equals(101));
    });

    test(
        'uses default fromJson and toJson without overriding for '
        'List collections', () {
      storage.write('ZeroOverrideListCubit', <dynamic>['apple', 'banana']);

      final cubit = ZeroOverrideListCubit();
      expect(cubit.stateValue, equals(['apple', 'banana']));

      cubit.add('cherry');
      expect(cubit.stateValue, equals(['apple', 'banana', 'cherry']));
      expect(
        storage.read('ZeroOverrideListCubit'),
        equals(['apple', 'banana', 'cherry']),
      );
    });

    test(
        'uses default fromJson and toJson without overriding for '
        'Map collections', () {
      storage.write('ZeroOverrideMapCubit', <dynamic, dynamic>{'Alice': 95});

      final cubit = ZeroOverrideMapCubit();
      expect(cubit.stateValue, equals({'Alice': 95}));

      cubit.setScore('Bob', 88);
      expect(cubit.stateValue, equals({'Alice': 95, 'Bob': 88}));
      expect(
        storage.read('ZeroOverrideMapCubit'),
        equals({'Alice': 95, 'Bob': 88}),
      );
    });

    test('persists state change automatically on emit', () {
      final cubit = PrimitiveCounterCubit();
      expect(cubit.stateValue, equals(0));

      cubit.increment();
      expect(cubit.stateValue, equals(1));
      expect(storage.read('PrimitiveCounterCubit'), equals(1));
    });

    test('hydrates List collection state directly', () {
      storage.write('ListTodoListCubit', ['Buy milk', 'Walk dog']);

      final cubit = ListTodoListCubit();
      expect(cubit.stateValue, equals(['Buy milk', 'Walk dog']));

      cubit.addTodo('Code Dart');
      expect(
        storage.read('ListTodoListCubit'),
        equals(['Buy milk', 'Walk dog', 'Code Dart']),
      );
    });

    test('hydrates structured json models via fromJson / toJson', () {
      storage.write('MapUserProfileCubit', {'name': 'Alice'});

      final cubit = MapUserProfileCubit();
      expect(cubit.stateValue, equals({'name': 'Alice'}));

      cubit.updateName('Bob');
      expect(storage.read('MapUserProfileCubit'), equals({'name': 'Bob'}));
    });

    test('isolates storage keys by instance id', () {
      storage
        ..write('PrimitiveCounterCubit:user_1', 10)
        ..write('PrimitiveCounterCubit:user_2', 20);

      final cubit1 = PrimitiveCounterCubit(id: 'user_1');
      final cubit2 = PrimitiveCounterCubit(id: 'user_2');

      expect(cubit1.stateValue, equals(10));
      expect(cubit2.stateValue, equals(20));

      cubit1.increment();
      expect(storage.read('PrimitiveCounterCubit:user_1'), equals(11));
      expect(storage.read('PrimitiveCounterCubit:user_2'), equals(20));
    });

    test('supports HydratedBlocSignal event handling and persistence', () {
      storage.write('HydratedCounterBloc', 99);

      final bloc = HydratedCounterBloc();
      expect(bloc.stateValue, equals(99));

      bloc.add(IncrementEvent());
      expect(bloc.stateValue, equals(100));
      expect(storage.read('HydratedCounterBloc'), equals(100));
    });

    test('clears storage and resets state to initialState on clear()',
        () async {
      storage.write('PrimitiveCounterCubit', 50);

      final cubit = PrimitiveCounterCubit();
      expect(cubit.stateValue, equals(50));

      await cubit.clear();
      expect(cubit.stateValue, equals(0));
      expect(storage.read('PrimitiveCounterCubit'), isNull);
    });

    test(
      '(Issue #297: F7) does not throw assertion and deletes storage when '
      'clear() is called after close()',
      () async {
        storage.write('PrimitiveCounterCubit', 50);

        final cubit = PrimitiveCounterCubit();
        expect(cubit.stateValue, equals(50));

        await cubit.close();
        await expectLater(cubit.clear(), completes);
        expect(storage.read('PrimitiveCounterCubit'), isNull);
      },
    );

    test('handles fromJson exception gracefully via onError', () {
      Object? capturedError;
      BlocSignalObserver.observer = _TestObserver(
        onErrorCallback: (bloc, error, stackTrace) {
          capturedError = error;
        },
      );

      storage.write('ErrorProneCubit', 'invalid_payload');

      final cubit = ErrorProneCubit();
      expect(cubit.stateValue, equals(0)); // Falls back to initialState
      expect(capturedError, isA<FormatException>());
    });

    test(
      '(Issue #318: R4) rejects non-String list elements for List<String?> '
      'instead of coercing via toString()',
      () {
        final previousObserver = BlocSignalObserver.observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        final capturedErrors = <Object>[];
        BlocSignalObserver.observer = _TestObserver(
          onErrorCallback: (bloc, error, stackTrace) {
            capturedErrors.add(error);
          },
        );

        storage.write('ZeroOverrideNullableListCubit', <dynamic>[1, 2, 3]);
        final cubit1 = ZeroOverrideNullableListCubit();
        expect(cubit1.stateValue, equals(const <String?>[]));
        expect(capturedErrors, hasLength(1));
        expect(capturedErrors.first, isA<FormatException>());

        storage.write(
          'ZeroOverrideNullableListCubit',
          <dynamic>[
            {'a': 1},
          ],
        );
        final cubit2 = ZeroOverrideNullableListCubit();
        expect(cubit2.stateValue, equals(const <String?>[]));
        expect(capturedErrors, hasLength(2));
        expect(capturedErrors.last, isA<FormatException>());
      },
    );

    test(
      '(Issue #318: R4) hydrates List<String?> when stored elements are '
      'valid Strings or nulls',
      () {
        storage.write(
          'ZeroOverrideNullableListCubit',
          <dynamic>['a', null, 'b'],
        );

        final cubit = ZeroOverrideNullableListCubit();
        expect(cubit.stateValue, equals(<String?>['a', null, 'b']));
      },
    );

    test(
      '(Issue #421: FormatException omits raw stored JSON payload)',
      () {
        final previousObserver = BlocSignalObserver.observer;
        addTearDown(() => BlocSignalObserver.observer = previousObserver);

        Object? capturedError;
        BlocSignalObserver.observer = _TestObserver(
          onErrorCallback: (bloc, error, stackTrace) {
            capturedError = error;
          },
        );

        const payload = <String, dynamic>{
          'secret_token': 'top-secret-jwt-12345',
          'email': 'alice@example.com',
        };
        storage.write('ZeroOverrideCounterCubit', payload);

        final cubit = ZeroOverrideCounterCubit();
        addTearDown(cubit.close);

        expect(cubit.stateValue, equals(0));
        expect(capturedError, isA<FormatException>());
        final message = (capturedError! as FormatException).message;
        expect(message, isNot(contains('top-secret-jwt-12345')));
        expect(message, isNot(contains('secret_token')));
        expect(message, isNot(contains('alice@example.com')));
        expect(message, contains('ZeroOverrideCounterCubit'));
        expect(message, contains('int'));
        expect(
          message,
          contains(
            'payload type: '
            '${storage.read('ZeroOverrideCounterCubit').runtimeType}',
          ),
        );
      },
    );
  });

  group('(Issue #333: R19) HydratedMixin standalone composition', () {
    test(
      'hydrates initial state and persists emissions when mixed directly with '
      'CubitSignalMixin',
      () async {
        storage.write('CustomHydratedMixinCounter:custom_1', 7);

        final counter = CustomHydratedMixinCounter(
          id: 'custom_1',
          storageOverride: storage,
        );
        expect(counter.stateValue, equals(7));

        counter.increment();
        expect(counter.stateValue, equals(8));
        expect(storage.read('CustomHydratedMixinCounter:custom_1'), equals(8));

        // Emitting equal state does not re-persist
        counter.emitSelf();
        expect(counter.stateValue, equals(8));

        await counter.close();
        counter.increment();
        expect(counter.stateValue, equals(8));
        expect(storage.read('CustomHydratedMixinCounter:custom_1'), equals(8));
      },
    );

    test(
      'keeps initialState when no persisted state exists in storage and uses '
      'default id and storageOverride getters',
      () async {
        final counter = _DefaultGettersHydratedMixinCounter();
        addTearDown(counter.close);
        expect(counter.id, isNull);
        expect(counter.storageOverride, isNull);
        expect(counter.stateValue, equals(0));
      },
    );

    test(
      'deserializes Map<String, String> and Map<String, double> and deletes '
      'storage entry when toJson returns null',
      () async {
        storage
          ..write(' _StringMapCubit'.trim(), <dynamic, dynamic>{'k': 'v'})
          ..write('_DoubleMapCubit', <dynamic, dynamic>{'pi': 3.14});

        final stringMapCubit = _StringMapCubit();
        final doubleMapCubit = _DoubleMapCubit();
        final nullableCubit = _NullableToJsonCubit();
        addTearDown(stringMapCubit.close);
        addTearDown(doubleMapCubit.close);
        addTearDown(nullableCubit.close);

        expect(stringMapCubit.stateValue, equals({'k': 'v'}));
        expect(doubleMapCubit.stateValue, equals({'pi': 3.14}));

        nullableCubit.setValue(10);
        expect(storage.read('_NullableToJsonCubit'), equals(10));
        nullableCubit.setValue(null);
        expect(storage.read('_NullableToJsonCubit'), isNull);

        expect(const _ConstStorageSub().read('x'), isNull);
        expect(HydratedStorage.isInitialized, isTrue);
        storage.clear();
        expect(storage.read('_DoubleMapCubit'), isNull);
        HydratedStorage.reset();
        expect(HydratedStorage.isInitialized, isFalse);
      },
    );

    test(
      'isHydrated transitions from false to true on hydrate() and subsequent '
      'hydrate() calls are idempotent no-ops',
      () async {
        storage.write('DeferredHydratedMixinCounter', 10);

        final counter = DeferredHydratedMixinCounter();
        addTearDown(counter.close);

        expect(counter.isHydrated, isFalse);
        expect(counter.stateValue, equals(0));

        counter.hydrate();
        expect(counter.isHydrated, isTrue);
        expect(counter.stateValue, equals(10));

        // Emit a new state and overwrite storage externally; calling hydrate()
        // again must be a safe idempotent no-op.
        counter.increment();
        expect(counter.stateValue, equals(11));
        storage.write('DeferredHydratedMixinCounter', 999);

        counter.hydrate();
        expect(counter.isHydrated, isTrue);
        expect(counter.stateValue, equals(11));
      },
    );

    test(
      '(Issue #427: MemoryHydratedStorage isolates nested Map and List '
      'mutations across write and read)',
      () {
        final storage = MemoryHydratedStorage();
        final inputMap = <String, dynamic>{
          'list': <int>[1, 2],
          'nested': <String, dynamic>{'a': 1},
        };
        storage.write('map_key', inputMap);

        // Mutating the input after write must not affect stored state.
        (inputMap['list'] as List<int>).add(3);
        (inputMap['nested'] as Map<String, dynamic>)['a'] = 99;
        inputMap['extra'] = true;

        final read1 = storage.read('map_key') as Map<String, dynamic>;
        expect(
          read1,
          equals(<String, dynamic>{
            'list': <int>[1, 2],
            'nested': <String, dynamic>{'a': 1},
          }),
        );

        // Mutating the returned value must not affect subsequent reads.
        (read1['list'] as List<dynamic>).add(4);
        (read1['nested'] as Map<String, dynamic>)['a'] = 88;
        read1['injected'] = 'bad';

        final read2 = storage.read('map_key') as Map<String, dynamic>;
        expect(
          read2,
          equals(<String, dynamic>{
            'list': <int>[1, 2],
            'nested': <String, dynamic>{'a': 1},
          }),
        );

        // Top-level List isolation.
        final inputList = <dynamic>[
          <String, dynamic>{'x': 1},
          <int>[2, 3],
        ];
        storage.write('list_key', inputList);
        (inputList[0] as Map<String, dynamic>)['x'] = 42;
        (inputList[1] as List<int>).add(4);

        final readList1 = storage.read('list_key') as List<dynamic>;
        expect(
          readList1,
          equals(<dynamic>[
            <String, dynamic>{'x': 1},
            <int>[2, 3],
          ]),
        );

        (readList1[0] as Map<String, dynamic>)['x'] = 77;
        (readList1[1] as List<dynamic>).add(99);
        final readList2 = storage.read('list_key') as List<dynamic>;
        expect(
          readList2,
          equals(<dynamic>[
            <String, dynamic>{'x': 1},
            <int>[2, 3],
          ]),
        );
      },
    );

    test(
      '(Issue #427: HydratedMixin.storageToken produces collision-free '
      'tokens and preserves unreserved storagePrefix when id is null)',
      () {
        final storage = MemoryHydratedStorage();
        final cubitUnderscoreA = _CustomPrefixTokenCubit(
          prefix: 'a_b',
          id: 'c',
          storage: storage,
        );
        final cubitUnderscoreB = _CustomPrefixTokenCubit(
          prefix: 'a',
          id: 'b_c',
          storage: storage,
        );
        final cubitColonA = _CustomPrefixTokenCubit(
          prefix: 'a:b',
          id: 'c',
          storage: storage,
        );
        final cubitColonB = _CustomPrefixTokenCubit(
          prefix: 'a',
          id: 'b:c',
          storage: storage,
        );
        final cubitNoId = _CustomPrefixTokenCubit(
          prefix: 'my_prefix',
          storage: storage,
        );

        addTearDown(() async {
          await cubitUnderscoreA.close();
          await cubitUnderscoreB.close();
          await cubitColonA.close();
          await cubitColonB.close();
          await cubitNoId.close();
        });

        expect(
          cubitUnderscoreA.storageToken,
          isNot(equals(cubitUnderscoreB.storageToken)),
        );
        expect(
          cubitColonA.storageToken,
          isNot(equals(cubitColonB.storageToken)),
        );
        expect(cubitNoId.storageToken, equals('my_prefix'));
      },
    );

    test(
      '(Issue #558: storageToken encodes storagePrefix even when id is null)',
      () {
        final storage = MemoryHydratedStorage();
        final cubitEncodedNullId = _CustomPrefixTokenCubit(
          prefix: 'User%3A1:profile',
          storage: storage,
        );
        final cubitWithId = _CustomPrefixTokenCubit(
          prefix: 'User:1',
          id: 'profile',
          storage: storage,
        );
        addTearDown(() async {
          await cubitEncodedNullId.close();
          await cubitWithId.close();
        });

        expect(
          cubitEncodedNullId.storageToken,
          equals('User%253A1%3Aprofile'),
        );
        expect(
          cubitEncodedNullId.storageToken,
          isNot(equals(cubitWithId.storageToken)),
        );
      },
    );

    test(
      '(Issue #558: default fromJson rejects non-integer doubles for int '
      'collections and preserves List<num> / List<num?>)',
      () async {
        final storage = MemoryHydratedStorage();
        final errors = <Object>[];

        final intListCubit = _IntListCubit(storage: storage);
        final nullableIntListCubit = _NullableIntListCubit(storage: storage);
        final intMapCubit = _IntMapCubit(storage: storage);
        final nullableIntMapCubit = _NullableIntMapCubit(storage: storage);
        final numListCubit = _NumListCubit(storage: storage);
        final nullableNumListCubit = _NullableNumListCubit(storage: storage);
        addTearDown(() async {
          await intListCubit.close();
          await nullableIntListCubit.close();
          await intMapCubit.close();
          await nullableIntMapCubit.close();
          await numListCubit.close();
          await nullableNumListCubit.close();
        });

        expect(intListCubit.fromJson(<dynamic>[1, 2.0]), equals(<int>[1, 2]));
        expect(intListCubit.fromJson(<dynamic>[1, 1.9]), isNull);
        expect(intListCubit.fromJson(<dynamic>[double.nan]), isNull);
        expect(intListCubit.fromJson(<dynamic>[double.infinity]), isNull);
        expect(intListCubit.fromJson(<dynamic>[1e30]), isNull);
        expect(
          intListCubit.fromJson(<dynamic>[9223372036854775808.0]),
          isNull,
        );
        expect(
          intListCubit.fromJson(<dynamic>[-9223372036854775808.0]),
          equals(<int>[-9223372036854775808]),
        );
        expect(intListCubit.fromJson(<dynamic>[-1e30]), isNull);
        expect(
          intListCubit.fromJson(<dynamic>[-9223372036854777856.0]),
          isNull,
        );
        expect(
          intListCubit.fromJson(<dynamic>[double.negativeInfinity]),
          isNull,
        );

        expect(
          nullableIntListCubit.fromJson(<dynamic>[1, null, 2.0]),
          equals(<int?>[1, null, 2]),
        );
        expect(
          nullableIntListCubit.fromJson(<dynamic>[1, null, 1.9]),
          isNull,
        );

        expect(
          intMapCubit.fromJson(<String, dynamic>{'a': 1, 'b': 2.0}),
          equals(<String, int>{'a': 1, 'b': 2}),
        );
        expect(
          intMapCubit.fromJson(<String, dynamic>{'a': 1.9}),
          isNull,
        );

        expect(
          nullableIntMapCubit.fromJson(<String, dynamic>{'a': 1, 'b': null}),
          equals(<String, int?>{'a': 1, 'b': null}),
        );
        expect(
          nullableIntMapCubit.fromJson(<String, dynamic>{'a': 1.9}),
          isNull,
        );

        expect(
          numListCubit.fromJson(<dynamic>[1, 2.5]),
          equals(<num>[1, 2.5]),
        );
        expect(
          nullableNumListCubit.fromJson(<dynamic>[1, null, 2.5]),
          equals(<num?>[1, null, 2.5]),
        );

        // Verify hydration routes FormatException to onError when stored
        // payload contains non-integer double for List<int>.
        storage.write('IntListForError', <dynamic>[1, 1.9]);
        final observer = _TestObserver(
          onErrorCallback: (_, error, __) => errors.add(error),
        );
        final previousObserver = BlocSignalObserver.observer;
        BlocSignalObserver.observer = observer;
        try {
          final errorCubit = _NamedIntListCubit(
            prefix: 'IntListForError',
            storage: storage,
          );
          addTearDown(errorCubit.close);
          expect(errorCubit.stateValue, isEmpty);
        } finally {
          BlocSignalObserver.observer = previousObserver;
        }
        expect(errors, hasLength(1));
        expect(errors.first, isA<FormatException>());
      },
    );

    test(
      '(Issue #558: default fromJson supports List<bool>, List<bool?>, '
      'Map<String, bool>, and Map<String, bool?>)',
      () async {
        final boolListCubit = _BoolListCubit();
        final nullableBoolListCubit = _NullableBoolListCubit();
        final boolMapCubit = _BoolMapCubit();
        final nullableBoolMapCubit = _NullableBoolMapCubit();
        addTearDown(() async {
          await boolListCubit.close();
          await nullableBoolListCubit.close();
          await boolMapCubit.close();
          await nullableBoolMapCubit.close();
        });

        expect(
          boolListCubit.fromJson(<dynamic>[true, false]),
          equals(<bool>[true, false]),
        );
        expect(
          nullableBoolListCubit.fromJson(<dynamic>[true, null, false]),
          equals(<bool?>[true, null, false]),
        );
        expect(
          boolMapCubit.fromJson(<String, dynamic>{'a': true, 'b': false}),
          equals(<String, bool>{'a': true, 'b': false}),
        );
        expect(
          nullableBoolMapCubit.fromJson(
            <String, dynamic>{'a': true, 'b': null},
          ),
          equals(<String, bool?>{'a': true, 'b': null}),
        );
      },
    );

    test(
      '(Issue #558: nullable List<T?> and Map<String, T?> hydrate with zero '
      'nulls and allow subsequent null insertion)',
      () async {
        final nullableStringListCubit = _NullableStringListCubit();
        final nullableBoolListCubit = _NullableBoolListCubit();
        final nullableNumListCubit = _NullableNumListCubit();
        final nullableIntListCubit = _NullableIntListCubit();
        final nullableDoubleListCubit = _NullableDoubleListCubit();
        final nullableStringMapCubit = _NullableStringMapCubit();
        final nullableBoolMapCubit = _NullableBoolMapCubit();
        final nullableNumMapCubit = _NullableNumMapCubit();
        final nullableIntMapCubit = _NullableIntMapCubit();
        final nullableDoubleMapCubit = _NullableDoubleMapCubit();
        addTearDown(() async {
          await nullableStringListCubit.close();
          await nullableBoolListCubit.close();
          await nullableNumListCubit.close();
          await nullableIntListCubit.close();
          await nullableDoubleListCubit.close();
          await nullableStringMapCubit.close();
          await nullableBoolMapCubit.close();
          await nullableNumMapCubit.close();
          await nullableIntMapCubit.close();
          await nullableDoubleMapCubit.close();
        });

        final sList = nullableStringListCubit.fromJson(<dynamic>['a', 'b'])!
          ..add(null);
        expect(sList, equals(<String?>['a', 'b', null]));

        final bList = nullableBoolListCubit.fromJson(<dynamic>[true, false])!
          ..add(null);
        expect(bList, equals(<bool?>[true, false, null]));

        final nList = nullableNumListCubit.fromJson(<dynamic>[1, 2.5])!
          ..add(null);
        expect(nList, equals(<num?>[1, 2.5, null]));

        final iList = nullableIntListCubit.fromJson(<dynamic>[1, 2])!
          ..add(null);
        expect(iList, equals(<int?>[1, 2, null]));

        final dList = nullableDoubleListCubit.fromJson(<dynamic>[1.5, 2])!
          ..add(null);
        expect(dList, equals(<double?>[1.5, 2, null]));

        final sMap = nullableStringMapCubit.fromJson(
          <String, dynamic>{'a': 'x'},
        )!;
        sMap['b'] = null;
        expect(sMap, equals(<String, String?>{'a': 'x', 'b': null}));

        final bMap = nullableBoolMapCubit.fromJson(
          <String, dynamic>{'a': true},
        )!;
        bMap['b'] = null;
        expect(bMap, equals(<String, bool?>{'a': true, 'b': null}));

        final nMap = nullableNumMapCubit.fromJson(
          <String, dynamic>{'a': 1, 'b': 2.5},
        )!;
        nMap['c'] = null;
        expect(nMap, equals(<String, num?>{'a': 1, 'b': 2.5, 'c': null}));

        final iMap = nullableIntMapCubit.fromJson(
          <String, dynamic>{'a': 1},
        )!;
        iMap['b'] = null;
        expect(iMap, equals(<String, int?>{'a': 1, 'b': null}));

        final dMap = nullableDoubleMapCubit.fromJson(
          <String, dynamic>{'a': 1.5, 'b': 2},
        )!;
        dMap['c'] = null;
        expect(dMap, equals(<String, double?>{'a': 1.5, 'b': 2, 'c': null}));
      },
    );

    test(
      '(Issue #558: default fromJson supports List<double>, List<double?>, '
      'Map<String, num>, Map<String, num?>, and Map<String, double?>)',
      () async {
        final doubleListCubit = _DoubleListCubit();
        final nullableDoubleListCubit = _NullableDoubleListCubit();
        final numMapCubit = _NumMapCubit();
        final nullableNumMapCubit = _NullableNumMapCubit();
        final nullableDoubleMapCubit = _NullableDoubleMapCubit();
        addTearDown(() async {
          await doubleListCubit.close();
          await nullableDoubleListCubit.close();
          await numMapCubit.close();
          await nullableNumMapCubit.close();
          await nullableDoubleMapCubit.close();
        });

        expect(
          doubleListCubit.fromJson(<dynamic>[1, 2.5]),
          equals(<double>[1, 2.5]),
        );
        expect(
          nullableDoubleListCubit.fromJson(<dynamic>[1, null, 2.5]),
          equals(<double?>[1, null, 2.5]),
        );
        expect(
          numMapCubit.fromJson(<String, dynamic>{'a': 1, 'b': 2.5}),
          equals(<String, num>{'a': 1, 'b': 2.5}),
        );
        expect(
          nullableNumMapCubit.fromJson(
            <String, dynamic>{'a': 1, 'b': null, 'c': 2.5},
          ),
          equals(<String, num?>{'a': 1, 'b': null, 'c': 2.5}),
        );
        expect(
          nullableDoubleMapCubit.fromJson(
            <String, dynamic>{'a': 1, 'b': null, 'c': 2.5},
          ),
          equals(<String, double?>{'a': 1, 'b': null, 'c': 2.5}),
        );
      },
    );
  });

  group('(Issue #634) Capability Protocol Migration', () {
    test(
      'HydratedMixin falls back to BlocSignalBase reset and history '
      'suppression hooks for bare BlocSignalBase subclasses',
      () async {
        final storage = MemoryHydratedStorage();
        final container = _BareHydratedFallbackContainer(storage: storage);
        addTearDown(container.close);

        storage.write(container.storageToken, 42);
        container.hydrate();
        expect(container.stateValue, equals(42));
        expect(container.runWithoutHistoryCalls, equals(1));
        expect(container.resetCalls, equals(0));

        await container.clear();
        expect(container.stateValue, equals(0));
        expect(container.resetCalls, equals(1));
        expect(container.runWithoutHistoryCalls, equals(2));
      },
    );
  });
}

class _CustomPrefixTokenCubit extends HydratedCubitSignal<int> {
  _CustomPrefixTokenCubit({
    required String prefix,
    super.id,
    super.storage,
  })  : _prefix = prefix,
        super(initialState: 0);

  final String _prefix;

  @override
  String get storagePrefix => _prefix;
}

class DeferredHydratedMixinCounter
    with CubitSignalMixin<int>, HydratedMixin<int> {
  DeferredHydratedMixinCounter() {
    initCubitSignal(initialState: initialState);
  }

  @override
  int get initialState => 0;

  void increment() => emit(stateValue + 1);
}

class _ConstStorageSub extends HydratedStorage {
  const _ConstStorageSub();

  @override
  dynamic read(String key) => null;

  @override
  void write(String key, dynamic value) {}

  @override
  void delete(String key) {}

  @override
  void clear() {}
}

class _StringMapCubit extends HydratedCubitSignal<Map<String, String>> {
  _StringMapCubit() : super(initialState: const {});
}

class _DoubleMapCubit extends HydratedCubitSignal<Map<String, double>> {
  _DoubleMapCubit() : super(initialState: const {});
}

class _NullableToJsonCubit extends HydratedCubitSignal<int?> {
  _NullableToJsonCubit() : super(initialState: 0);

  void setValue(int? v) => emit(v);
}

class _DefaultGettersHydratedMixinCounter
    with CubitSignalMixin<int>, HydratedMixin<int> {
  _DefaultGettersHydratedMixinCounter() {
    initCubitSignal(initialState: initialState);
    hydrate();
  }

  @override
  int get initialState => 0;
}

class CustomHydratedMixinCounter
    with CubitSignalMixin<int>, HydratedMixin<int> {
  CustomHydratedMixinCounter({
    this.id,
    this.storageOverride,
  }) {
    initCubitSignal(initialState: initialState);
    hydrate();
  }

  @override
  int get initialState => 0;

  @override
  final String? id;

  @override
  final HydratedStorage? storageOverride;

  void increment() => emit(stateValue + 1);
  void emitSelf() => emit(stateValue);
}

class _TestObserver extends BlocSignalObserver {
  _TestObserver({this.onErrorCallback});

  final void Function(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  )? onErrorCallback;

  @override
  void onError(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(bloc, error, stackTrace);
    onErrorCallback?.call(bloc, error, stackTrace);
  }
}

class _IntListCubit extends HydratedCubitSignal<List<int>> {
  _IntListCubit({super.storage}) : super(initialState: const []);
}

class _NamedIntListCubit extends HydratedCubitSignal<List<int>> {
  _NamedIntListCubit({required String prefix, super.storage})
      : _prefix = prefix,
        super(initialState: const []);

  final String _prefix;

  @override
  String get storagePrefix => _prefix;
}

class _NullableIntListCubit extends HydratedCubitSignal<List<int?>> {
  _NullableIntListCubit({super.storage}) : super(initialState: const []);
}

class _IntMapCubit extends HydratedCubitSignal<Map<String, int>> {
  _IntMapCubit({super.storage}) : super(initialState: const {});
}

class _NullableIntMapCubit extends HydratedCubitSignal<Map<String, int?>> {
  _NullableIntMapCubit({super.storage}) : super(initialState: const {});
}

class _NumListCubit extends HydratedCubitSignal<List<num>> {
  _NumListCubit({super.storage}) : super(initialState: const []);
}

class _NullableNumListCubit extends HydratedCubitSignal<List<num?>> {
  _NullableNumListCubit({super.storage}) : super(initialState: const []);
}

class _BoolListCubit extends HydratedCubitSignal<List<bool>> {
  _BoolListCubit() : super(initialState: const []);
}

class _NullableBoolListCubit extends HydratedCubitSignal<List<bool?>> {
  _NullableBoolListCubit() : super(initialState: const []);
}

class _BoolMapCubit extends HydratedCubitSignal<Map<String, bool>> {
  _BoolMapCubit() : super(initialState: const {});
}

class _NullableBoolMapCubit extends HydratedCubitSignal<Map<String, bool?>> {
  _NullableBoolMapCubit() : super(initialState: const {});
}

class _NullableStringListCubit extends HydratedCubitSignal<List<String?>> {
  _NullableStringListCubit() : super(initialState: const []);
}

class _NullableStringMapCubit
    extends HydratedCubitSignal<Map<String, String?>> {
  _NullableStringMapCubit() : super(initialState: const {});
}

class _DoubleListCubit extends HydratedCubitSignal<List<double>> {
  _DoubleListCubit() : super(initialState: const []);
}

class _NullableDoubleListCubit extends HydratedCubitSignal<List<double?>> {
  _NullableDoubleListCubit() : super(initialState: const []);
}

class _NumMapCubit extends HydratedCubitSignal<Map<String, num>> {
  _NumMapCubit() : super(initialState: const {});
}

class _NullableNumMapCubit extends HydratedCubitSignal<Map<String, num?>> {
  _NullableNumMapCubit() : super(initialState: const {});
}

class _NullableDoubleMapCubit
    extends HydratedCubitSignal<Map<String, double?>> {
  _NullableDoubleMapCubit() : super(initialState: const {});
}

abstract class _BareHydratedBlocBase extends BlocSignalBase<int> {
  _BareHydratedBlocBase() : _state = signal<int>(0);

  final Signal<int> _state;
  bool _closed = false;
  bool _historySuppressed = false;
  int resetCalls = 0;
  int runWithoutHistoryCalls = 0;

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
  void onReset() {
    resetCalls++;
    // Exercising 1.x default onReset on bare BlocSignalBase.
    // ignore: deprecated_member_use
    super.onReset();
  }

  @override
  bool get isHistorySuppressed => _historySuppressed;

  @override
  void runWithoutHistory(void Function() action) {
    runWithoutHistoryCalls++;
    final prev = _historySuppressed;
    _historySuppressed = true;
    try {
      action();
    } finally {
      _historySuppressed = prev;
    }
  }
}

class _BareHydratedFallbackContainer extends _BareHydratedBlocBase
    with HydratedMixin<int> {
  _BareHydratedFallbackContainer({HydratedStorage? storage})
      : _storage = storage;

  final HydratedStorage? _storage;

  @override
  int get initialState => 0;

  @override
  HydratedStorage? get storageOverride => _storage;
}
