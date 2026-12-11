import 'package:bloc_signals_lint/src/rules/avoid_event_in_constructor.dart';
import 'package:test/test.dart';

import '../src/lint_test_harness.dart';

void main() {
  tearDownAll(disposeLintTestHarness);

  group('(Issue #533) AvoidEventInConstructor', () {
    test('flags add(), this..add(), super.add(), emit(), async helper, '
        'mixin host, and PrimaryConstructorBody in constructors', () async {
      const badCode = '''
import 'dart:async';
import 'package:bloc_signals/bloc_signals.dart';

sealed class CounterEvent {}
final class LoadCounter extends CounterEvent {}

class BadBloc extends BlocSignal<CounterEvent, int> {
  BadBloc() : super(initialState: 0) {
    add(LoadCounter());
  }
}

class CascadeBloc extends BlocSignal<CounterEvent, int> {
  CascadeBloc() : super(initialState: 0) {
    this..add(LoadCounter());
  }
}

class SuperBloc extends BlocSignal<CounterEvent, int> {
  SuperBloc() : super(initialState: 0) {
    super.add(LoadCounter());
  }
}

class BadCubit extends CubitSignal<int> {
  BadCubit() : super(initialState: 0) {
    emit(1);
  }
}

class AsyncHelperCubit extends CubitSignal<int> {
  AsyncHelperCubit() : super(initialState: 0) {
    _init();
  }

  Future<void> _init() async {
    emit(1);
  }
}

class FutureOrHelperCubit extends CubitSignal<int> {
  FutureOrHelperCubit() : super(initialState: 0) {
    _load();
  }

  FutureOr<void> _load() {}
}

class MixinBloc extends BlocSignalBase<int>
    with BlocSignalMixin<CounterEvent, int> {
  MixinBloc() : super(initialState: 0) {
    initCubitSignal(initialState: 0);
    add(LoadCounter());
  }
}

class MixinCubit with CubitSignalMixin<int> {
  MixinCubit() {
    initCubitSignal(initialState: 0);
    emit(1);
  }
}

class PrimaryBodyBloc() extends BlocSignal<CounterEvent, int> {
  this : super(initialState: 0) {
    add(LoadCounter());
  }
}
''';
      final lints = await runLintRule(AvoidEventInConstructor(), badCode);
      expect(lints, hasLength(9));
      expect(
        lints.map((l) => l.lexeme),
        containsAll(['add', 'emit', '_init', '_load']),
      );
    });

    test('flags explicit this.add(), this.emit(), super.emit(), and nullable '
        'Future<void>? async helpers in constructors', () async {
      const badCode = '''
import 'package:bloc_signals/bloc_signals.dart';

sealed class CounterEvent {}
final class LoadCounter extends CounterEvent {}

class ExplicitThisBloc extends BlocSignal<CounterEvent, int> {
  ExplicitThisBloc() : super(initialState: 0) {
    this.add(LoadCounter());
  }
}

class ExplicitThisCubit extends CubitSignal<int> {
  ExplicitThisCubit() : super(initialState: 0) {
    this.emit(1);
  }
}

class SuperEmitCubit extends CubitSignal<int> {
  SuperEmitCubit() : super(initialState: 0) {
    super.emit(2);
  }
}

class NullableAsyncCubit extends CubitSignal<int> {
  NullableAsyncCubit() : super(initialState: 0) {
    _initLater();
  }

  Future<void>? _initLater() => null;
}
''';
      final lints = await runLintRule(AvoidEventInConstructor(), badCode);
      expect(lints, hasLength(4));
      expect(
        lints.map((l) => l.lexeme),
        containsAll(['add', 'emit', '_initLater']),
      );
    });

    test(
      'allows closures (on, effect), sync helpers, foreign targets, '
      'factory constructors (including static async helpers), redirecting '
      'constructors, empty-body constructors, non-constructor methods, '
      'top-level/local functions, custom CubitSignal.add, and non-containers',
      () async {
        const goodCode = '''
import 'package:bloc_signals/bloc_signals.dart';

sealed class CounterEvent {}
final class LoadCounter extends CounterEvent {}

int add(int a, int b) => a + b;
void emit(String s) {}
Future<void> topLevelInit() async {}

class OtherBloc extends BlocSignal<CounterEvent, int> {
  OtherBloc() : super(initialState: 0);
}

class GoodBloc extends BlocSignal<CounterEvent, int> {
  GoodBloc(OtherBloc other) : super(initialState: 0) {
    on<LoadCounter>((event, emit) => add(LoadCounter()));
    effect(() {
      emit(1);
    });
    void localHelper() {
      add(LoadCounter());
    }
    void add() {}
    void emit() {}
    add();
    emit();
    _registerHandlers();
    other..add(LoadCounter());
    other.emit(2);
  }

  GoodBloc.emptyBody() : super(initialState: 0);

  GoodBloc.redirecting(OtherBloc other) : this(other);

  factory GoodBloc.fromOther(OtherBloc other) {
    final bloc = GoodBloc(other);
    bloc.add(LoadCounter());
    _staticAsyncInit();
    return bloc;
  }

  static Future<void> _staticAsyncInit() async {}

  void _registerHandlers() {
    on<LoadCounter>((event, emit) => emit(1));
  }

  void triggerLater() {
    add(LoadCounter());
    emit(1);
    _staticAsyncInit();
  }
}

class GoodPrimaryBodyEmpty() extends CubitSignal<int> {
  this : super(initialState: 0);
}

class GoodEmptyBodyPrimary() extends CubitSignal<int>;

class CustomAddCubit extends CubitSignal<int> {
  CustomAddCubit() : super(initialState: 0) {
    add(42);
    topLevelInit();
  }

  void add(int item) {}
}

class TopLevelAddCubit extends CubitSignal<int> {
  TopLevelAddCubit() : super(initialState: 0) {
    add(1, 2);
  }
}

class PlainService {
  PlainService() {
    add(1);
    emit(2);
    _init();
  }

  void add(int x) {}
  void emit(int x) {}
  Future<void> _init() async {}
}
''';
        final lints = await runLintRule(AvoidEventInConstructor(), goodCode);
        expect(lints, isEmpty);
      },
    );

    test(
      'handles unresolved ASTs without package:bloc_signals import: '
      'ignores unqualified calls, flags explicit this/super calls on '
      'BlocSignal/CubitSignal, and ignores this.add on CubitSignal',
      () async {
        const unresolvedCode = '''
import 'package:signals_core/signals_core.dart';

class UnresolvedBloc extends BlocSignal<int, int> {
  UnresolvedBloc() : super(initialState: 0) {
    add(1);
    emit(1);
    this.add(1);
    this.emit(1);
    super.emit(1);
  }
}

class UnresolvedCubit extends CubitSignal<int> {
  UnresolvedCubit() : super(initialState: 0) {
    this.add(1);
  }
}
''';
        final lints = await runLintRule(
          AvoidEventInConstructor(),
          unresolvedCode,
        );
        expect(lints, hasLength(3));
        expect(lints.map((l) => l.lexeme).toList(), ['add', 'emit', 'emit']);
      },
    );
  });
}
