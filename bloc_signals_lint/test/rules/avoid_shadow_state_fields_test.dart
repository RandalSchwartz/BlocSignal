import 'package:bloc_signals_lint/src/rules/avoid_shadow_state_fields.dart';
import 'package:test/test.dart';

import '../src/lint_test_harness.dart';

void main() {
  tearDownAll(disposeLintTestHarness);

  group('(Issue #534) AvoidShadowStateFields', () {
    test(
      'flags non-final fields on CubitSignal, BlocSignal, mixins, ReplayCubit, '
      'and HydratedCubitSignal',
      () async {
        const badCode = '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';

class CatalogCubit extends CubitSignal<int> {
  CatalogCubit() : super(initialState: 0);

  String? _selectedCategory;
  int _count = 0;
  late int _x;
}

sealed class CounterEvent {}

class CounterBloc extends BlocSignal<CounterEvent, int> {
  CounterBloc() : super(initialState: 0);

  int _pending = 0;
}

mixin FilterMixin on CubitSignalMixin<int> {
  String? _activeFilter;
}

mixin SearchBlocMixin on BlocSignalMixin<CounterEvent, int> {
  bool _isSearching = false;
}

class HistoryCubit extends ReplayCubit<int> {
  HistoryCubit() : super(initialState: 0);

  int _cached = 0;
}

class PersistedCubit extends HydratedCubitSignal<int> {
  PersistedCubit() : super(initialState: 0);

  String? _draft;

  @override
  int? fromJson(Map<String, dynamic> json) => json['v'] as int?;

  @override
  Map<String, dynamic>? toJson(int state) => {'v': state};
}
''';
        final lints = await runLintRule(AvoidShadowStateFields(), badCode);
        expect(lints, hasLength(8));
        expect(
          lints.map((l) => l.lexeme),
          containsAll([
            '_selectedCategory',
            '_count',
            '_x',
            '_pending',
            '_activeFilter',
            '_isSearching',
            '_cached',
            '_draft',
          ]),
        );
      },
    );

    test('flags final writable Signal fields even when typed as ReadonlySignal '
        'or initialized via helper.computed()', () async {
      const badCode = '''
class _Helper {
  dynamic computed() => null;
}

class ShadowSignalCubit extends CubitSignal<int> {
  ShadowSignalCubit() : super(initialState: 0);

  final count = signal(0);
  final Signal<int> explicitSignal = signal(0);
  final ReadonlySignal<int> disguisedSignal = signal(0);
  final Signal<int> typedShadow = _Helper().computed();
}
''';
      final lints = await runLintRule(AvoidShadowStateFields(), badCode);
      expect(lints, hasLength(4));
      expect(
        lints.map((l) => l.lexeme),
        containsAll([
          'count',
          'explicitSignal',
          'disguisedSignal',
          'typedShadow',
        ]),
      );
    });

    test('flags unresolved signal/Signal initializers when declared type can '
        'hold a Signal', () async {
      const badCode = '''
import 'package:bloc_signals/bloc_signals.dart' show CubitSignal, ReadonlySignal;
import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart' as h;

class UnresolvedSignalCubit extends CubitSignal<int> {
  UnresolvedSignalCubit() : super(initialState: 0);

  final inferred = signal(0);
  final constructed = Signal<int>(0);
  final explicitNew = new Signal<int>(0);
  final Object prefixed = h.signal(0);
  final Object? nullableObjShadow = signal(0);
  final ReadonlySignal<int> readonlyUnresolved = signal(0);
}
''';
      final lints = await runLintRule(AvoidShadowStateFields(), badCode);
      expect(lints, hasLength(6));
      expect(
        lints.map((l) => l.lexeme),
        containsAll([
          'inferred',
          'constructed',
          'explicitNew',
          'prefixed',
          'nullableObjShadow',
          'readonlyUnresolved',
        ]),
      );
    });

    test('flags declaring var and writable Signal primary constructor '
        'parameters', () async {
      const badCode = '''
class BadPrimaryVarCubit(var int _count) extends CubitSignal<int> {
  this : super(initialState: 0);
}

class BadPrimarySignalCubit(final Signal<int> count) extends CubitSignal<int> {
  this : super(initialState: 0);
}

class BadPrimaryDefaultCubit({
  var String? _filter,
  final Signal<int>? count = null,
}) extends CubitSignal<int> {
  this : super(initialState: 0);
}
''';
      final lints = await runLintRule(AvoidShadowStateFields(), badCode);
      expect(lints, hasLength(4));
      expect(
        lints.map((l) => l.lexeme),
        unorderedEquals(['_count', 'count', '_filter', 'count']),
      );
    });

    test('allows computed properties, final dependencies, dynamic/non-signal '
        'initializers, static/const/abstract/external fields, enums, and '
        'mutable fields in plain classes', () async {
      const goodCode = '''
class CatalogRepository {}

class _DynamicApi {
  dynamic signal() => null;
}

abstract class CatalogCubit extends CubitSignal<String?> {
  CatalogCubit(this._repo) : super(initialState: null);

  final CatalogRepository _repo;
  final int _maxRetries = 3;
  final _service = CatalogRepository();
  final _api = _DynamicApi();
  final dynamic status = _DynamicApi().signal();
  final CatalogRepository repo = _DynamicApi().signal();
  final dynamic nonSignalLiteral = 123;
  final dynamic nonCall = unknownVar;
  final dynamic nonSignalCall = unknownFn();
  final dynamic nonSignalNew = new UnknownBox();

  late final hasSelection = computed(() => value != null);
  late final Computed<bool> explicitComputed = computed(() => value != null);
  late final ReadonlySignal<bool> readonlyComputed =
      computed(() => value != null);

  static int _sharedCounter = 0;
  static final sharedSignal = signal(0);
  static const int maxItems = 10;

  abstract int abstractField;
  external int externalField;
}

enum Status {
  active(1);

  const Status(this.code);
  final int code;
}

class PlainModel {
  String? _selectedCategory;
  int _count = 0;
  final count = signal(0);
}

class GoodPrimaryCubit(
  final CatalogRepository _repo,
  int seed,
  this.label, {
  super.initialState = 0,
}) extends CubitSignal<int> {
  final String label;
}
''';
      final lints = await runLintRule(AvoidShadowStateFields(), goodCode);
      expect(lints, isEmpty);
    });
  });
}
