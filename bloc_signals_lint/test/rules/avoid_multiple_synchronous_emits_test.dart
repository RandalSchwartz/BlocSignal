import 'package:bloc_signals_lint/src/rules/avoid_multiple_synchronous_emits.dart';
import 'package:test/test.dart';

import '../src/lint_test_harness.dart';

void main() {
  tearDownAll(disposeLintTestHarness);

  group('AvoidMultipleSynchronousEmits AST Detection', () {
    test('rule metadata is properly configured', () {
      final rule = AvoidMultipleSynchronousEmits();
      expect(
        rule.diagnosticCode.lowerCaseName,
        equals('avoid_multiple_synchronous_emits'),
      );
      expect(
        rule.diagnosticCode.problemMessage,
        equals(
          'Multiple synchronous `emit()` calls detected along the '
          'same execution path.',
        ),
      );
      expect(
        rule.diagnosticCode.correctionMessage,
        equals(
          'Consolidate into a single atomic state transition to prevent '
          'intermediate state leakage.',
        ),
      );
    });

    test(
      'detects multiple direct synchronous emit() calls in a method',
      () async {
        const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void badMethod() {
    emit(1);
    emit(2);
  }
}
''';
        final lints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badCode,
        );
        expect(lints, hasLength(1));
      },
    );

    test(
      'detects emit() followed by synchronous call to emitting helper',
      () async {
        const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void updateCoordinates(int pos) {
    emit(pos);
    _pruneAndEmit();
  }

  void _pruneAndEmit() {
    emit(stateValue + 1);
  }
}
''';
        final lints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badCode,
        );
        expect(lints, hasLength(1));
      },
    );

    test('detects multiple emissions in synchronous for-in loop', () async {
      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void emitAll(List<int> items) {
    for (final item in items) {
      emit(item);
    }
  }
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));
    });

    test('detects emit() in if branch and subsequent emit() '
        'without early return', () async {
      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void checkAndEmit(bool condition) {
    if (condition) {
      emit(1);
    }
    emit(2);
  }
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));
    });

    test('accepts emit() calls separated by await', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> loadData() async {
    emit(1);
    await Future<void>.delayed(Duration.zero);
    emit(2);
  }
}
''';
      final lints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        goodCode,
      );
      expect(lints, isEmpty);
    });

    test(
      'accepts emit() calls in mutually exclusive if-else branches',
      () async {
        const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void handleResult(bool success) {
    if (success) {
      emit(1);
    } else {
      emit(2);
    }
  }
}
''';
        final lints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodCode,
        );
        expect(lints, isEmpty);
      },
    );

    test(
      'accepts emit() in if branch with early return followed by emit()',
      () async {
        const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void checkAndEmit(bool condition) {
    if (condition) {
      emit(1);
      return;
    }
    emit(2);
  }
}
''';
        final lints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodCode,
        );
        expect(lints, isEmpty);
      },
    );

    test('accepts emit() inside nested closure callbacks '
        '(different execution contexts)', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void setup() {
    emit(1);
    Future<void>.delayed(Duration.zero, () {
      emit(2);
    });
  }
}
''';
      final lints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        goodCode,
      );
      expect(lints, isEmpty);
    });

    test(
      'detects multiple emissions when calling arrow function helper',
      () async {
        const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void update() {
    emit(1);
    _helperAndEmit();
  }

  void _helperAndEmit() => emit(2);
}
''';
        final lints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badCode,
        );
        expect(lints, hasLength(1));
      },
    );

    test('detects emission in variable declaration initializer', () async {
      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void update() {
    emit(1);
    final res = _helperAndEmit();
  }

  int _helperAndEmit() {
    emit(2);
    return 42;
  }
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));
    });

    test('detects multiple emissions in while loops', () async {
      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(bool condition) {
    while (condition) {
      emit(1);
    }
  }
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));
    });

    test('detects multiple emissions across sequential blocks', () async {
      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run() {
    {
      emit(1);
    }
    {
      emit(2);
    }
  }
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));
    });

    test('detects multiple emissions within a switch case', () async {
      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void handleEvent(int event) {
    switch (event) {
      case 1:
        emit(10);
        emit(20);
        break;
      default:
        break;
    }
  }
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));
    });

    test('accepts mutually exclusive emissions across switch cases', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void handleEvent(int event) {
    switch (event) {
      case 1:
        emit(10);
        break;
      case 2:
        emit(20);
        break;
      default:
        emit(0);
        break;
    }
  }
}
''';
      final lints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        goodCode,
      );
      expect(lints, isEmpty);
    });

    test(
      'accepts mutually exclusive emit() in ternary ConditionalExpression',
      () async {
        const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void toggle(bool flag) {
    flag ? emit(1) : emit(2);
  }
}
''';
        final lints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodCode,
        );
        expect(lints, isEmpty);
      },
    );

    test('accepts rethrow in catch block after error handling', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void execute(bool willFail) {
    try {
      if (willFail) throw Exception();
      return;
    } catch (_) {
      emit(1);
      rethrow;
    }
  }
}
''';
      final lints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        goodCode,
      );
      expect(lints, isEmpty);
    });

    test(
      'accepts single-iteration while loop that breaks immediately',
      () async {
        const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void runOnce() {
    while (true) {
      emit(1);
      break;
    }
  }
}
''';
        final lints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodCode,
        );
        expect(lints, isEmpty);
      },
    );

    test('(Issue #329: R15) detects multiple synchronous emit() calls inside '
        'MixinDeclaration via runLintRule', () async {
      const badCode = '''
mixin PricingMixin on CubitSignal<int> {
  void applyDiscount() {
    emit(1);
    _helperEmit();
  }

  void _helperEmit() => emit(2);
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));
    });

    test('(Issue #329: R15) detects cascade emit() calls in '
        'ExpressionFunctionBody arrow method and closure', () async {
      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void badArrow() => this
    ..emit(1)
    ..emit(2);

  void badClosure() {
    final fn = () => this
      ..emit(3)
      ..emit(4);
    fn();
  }

  void safeForeignCascade(CubitSignal<int> other) => other..emit(1)..emit(2);
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(2));
    });

    test(
      '(Issue #329: R15) handles ContinueStatement without false-positive '
      'same-iteration fallthrough while catching multi-iteration emits',
      () async {
        const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void safeLoop(List<int> items, bool cond) {
    for (final x in items) {
      if (cond) {
        emit(x);
        return;
      } else {
        continue;
      }
      emit(0);
    }
  }
}
''';
        final goodLints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodCode,
        );
        expect(goodLints, isEmpty);

        const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void multiIterContinue(List<int> items) {
    do {
      this.emit(1);
      continue;
    } while (items.isNotEmpty);
  }

  void continueCarriesEmitToPostLoop(List<int> items, bool cond, CubitSignal<int> other) {
    for (final x in items) {
      if (cond) {
        emit(x);
        continue;
      }
      break;
    }
    try {
      switch (items.length) {
        case 1:
          other.emit(1);
          break;
      }
    } finally {
      emit(99);
    }
  }

  Future<void> _asyncBlockHelper() async {
    await Future<void>.delayed(Duration.zero);
    emit(1);
  }

  Future<void> _asyncArrowHelper() async =>
      await Future<void>.delayed(Duration.zero);
}
''';
        final badLints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badCode,
        );
        expect(badLints, hasLength(3));
      },
    );

    test(
      '(Issue #329: R15) resolves intra-switch continue caseLabel jumps and '
      'preserves unlabeled continue inside switch for enclosing loops',
      () async {
        const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void safeSwitchContinue(int x) {
    switch (x) {
      case 1:
        continue sharedCase;
      sharedCase:
      case 2:
        emit(1);
        break;
    }
  }

  void safeLoopWithSwitchContinue(List<int> items) {
    for (final x in items) {
      switch (x) {
        case 1:
          emit(1);
          return;
        default:
          continue;
      }
      emit(2);
    }
  }
}
''';
        final goodLints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodCode,
        );
        expect(goodLints, isEmpty);

        const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void emitBeforeSwitchContinue(int x, bool jump) {
    switch (x) {
      case 1:
        emit(1);
        if (jump) {
          continue sharedCase;
        }
        break;
      sharedCase:
      case 2:
        emit(2);
        break;
    }
  }

  void emitAfterSwitchContinue(int x) {
    switch (x) {
      case 1:
        continue sharedCase;
      sharedCase:
      case 2:
        emit(1);
        break;
    }
    emit(2);
  }
}
''';
        final badLints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badCode,
        );
        expect(badLints, hasLength(2));
      },
    );

    test('(Issue #358) accepts compound expressions and arrow helpers where '
        'await precedes sibling emit()', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> compoundStatement() async {
    emit(1);
    final _ = [await Future<void>.delayed(Duration.zero), emit(2)];
  }

  Future<void> callAsyncCompoundHelper() async {
    _helperEmit();
    emit(2);
  }

  Future<void> callAsyncArrowHelper() async {
    _arrowHelperEmit();
    emit(2);
  }

  Future<void> _helperEmit() async {
    final _ = [await Future<void>.delayed(Duration.zero), emit(1)];
  }

  Future<List<void>> _arrowHelperEmit() async =>
      [await Future<void>.delayed(Duration.zero), emit(1)];
}
''';
      final lints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        goodCode,
      );
      expect(lints, isEmpty);
    });

    test(
      '(Issue #358) detects multiple synchronous emit() calls occurring after '
      'an await within the same compound expression',
      () async {
        const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> compoundMultiplePostAwait() async {
    final _ = [await Future<void>.delayed(Duration.zero), emit(1), emit(2)];
  }
}
''';
        final lints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badCode,
        );
        expect(lints, hasLength(1));
        expect(lints.single.lexeme, equals('emit'));
      },
    );
  });

  group('try/catch suspension boundary', () {
    test('accepts the canonical async load pattern', () async {
      const goodCode = '''
class WeatherCubit extends CubitSignal<int> {
  WeatherCubit() : super(initialState: 0);

  Future<int> fetch() async => 42;

  Future<void> load() async {
    emit(1);
    try {
      final value = await fetch();
      emit(value);
    } on Exception {
      emit(-1);
    }
  }
}
''';
      final lints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        goodCode,
      );
      expect(lints, isEmpty);
    });

    test(
      'still flags a synchronous catch without an await in the try',
      () async {
        const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void mightThrow() {}

  void run() {
    emit(1);
    try {
      mightThrow();
    } catch (_) {
      emit(2);
    }
  }
}
''';
        final lints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badCode,
        );
        expect(lints, hasLength(1));
      },
    );

    test(
      'does not treat an await in a nested closure as a suspension',
      () async {
        const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void schedule(Future<void> Function() fn) {}
  Future<void> delayed() async {}

  void run() {
    emit(1);
    try {
      schedule(() async {
        await delayed();
      });
    } catch (_) {
      emit(2);
    }
  }
}
''';
        final lints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badCode,
        );
        expect(lints, hasLength(1));
      },
    );

    test('treats an await-for loop in the try body as a suspension', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> consume(Stream<int> values) async {
    emit(1);
    try {
      await for (final value in values) {
        print(value);
      }
    } catch (_) {
      emit(2);
    }
  }
}
''';
      final lints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        goodCode,
      );
      expect(lints, isEmpty);
    });

    test('does not treat a plain for loop as a suspension', () async {
      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(List<int> values) {
    emit(1);
    try {
      for (final value in values) {
        print(value);
      }
    } catch (_) {
      emit(2);
    }
  }
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));
    });

    test('(Issue #489) handles EmptyClassBody class/mixin and PrimaryConstructorBody initializer closure', () async {
      const emptyClassCode = '''
class C() extends CubitSignal<int>;
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), emptyClassCode),
        isEmpty,
      );

      const emptyMixinCode = '''
mixin M on CubitSignal<int>;
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), emptyMixinCode),
        isEmpty,
      );

      const primaryInitClosureBadCode = '''
class CounterCubit() extends CubitSignal<int> {
  this : assert(() { emit(1); emit(2); return true; }()), super(initialState: 0);
}
''';
      final lints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        primaryInitClosureBadCode,
      );
      expect(lints, hasLength(1));

      const primaryEmptyBodyGoodCode = '''
class CounterCubit() extends CubitSignal<int> {
  this : super(initialState: 0);
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          primaryEmptyBodyGoodCode,
        ),
        isEmpty,
      );

      const primarySingleEmitGoodCode = '''
class CounterCubit() extends CubitSignal<int> {
  this : super(initialState: 0) {
    emit(1);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          primarySingleEmitGoodCode,
        ),
        isEmpty,
      );
    });
  });

  group('(Issue #554) resolved AST & control-flow regressions', () {
    test('detects FunctionExpressionInvocation emit() inside BlocSignal '
        'on<E>((event, emit) { ... })', () async {
      const badCode = '''
class CounterBloc extends BlocSignal<int, int> {
  CounterBloc() : super(initialState: 0) {
    on<int>((event, emit) {
      emit(1);
      emit(2);
    });
  }
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));
      expect(lints.single.lexeme, equals('emit'));
      expect(lints.single.offset, equals(badCode.indexOf('emit(2)')));

      const goodCode = '''
class CounterBloc extends BlocSignal<int, int> {
  CounterBloc() : super(initialState: 0) {
    on<int>((event, emit) async {
      emit(1);
      await Future<void>.delayed(Duration.zero);
      emit(2);
    });
  }
}
''';
      final goodLints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        goodCode,
      );
      expect(goodLints, isEmpty);
    });

    test(
      'handles 35 sequential if statements without exponential blowup',
      () async {
        final branches = List.generate(
          35,
          (i) => '    if (cond) { emit($i); return; }',
        ).join('\n');
        final goodCode =
            '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void manyBranches(bool cond) {
$branches
    emit(99);
  }
}
''';
        final goodLints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodCode,
        );
        expect(goodLints, isEmpty);

        final nonReturningBranches = List.generate(
          35,
          (i) => '    if (cond) { if (i == $i) emit($i); }',
        ).join('\n');
        final badCode =
            '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void manyNonReturningBranches(bool cond, int i) {
$nonReturningBranches
    emit(99);
  }
}
''';
        final badLints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badCode,
        );
        expect(badLints, isNotEmpty);
      },
    );

    test('treats await for as an async suspension boundary while preserving '
        'break-path emit state', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> consume(Stream<int> stream) async {
    emit(0);
    await for (final item in stream) {
      emit(item);
    }
    emit(99);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
        isEmpty,
      );

      const badBreakCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> consumeWithBreak(Stream<int> stream) async {
    await for (final item in stream) {
      emit(item);
      break;
    }
    emit(99);
  }
}
''';
      final badBreakLints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        badBreakCode,
      );
      expect(badBreakLints, hasLength(1));
      expect(badBreakLints.single.lexeme, equals('emit'));

      const goodPreLoopBreakCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> consumeWithPreLoopAndBreak(Stream<int> stream) async {
    emit(0);
    await for (final item in stream) {
      if (item < 0) break;
      emit(item);
    }
    emit(99);
  }
}
''';
      final goodPreLoopLints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        goodPreLoopBreakCode,
      );
      expect(goodPreLoopLints, isEmpty);
    });

    test('handles SwitchExpression arms as mutually exclusive', () async {
      const goodCode = '''
sealed class Event {}
class A extends Event {}
class B extends Event {}

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void handle(Event x) {
    final _ = switch (x) {
      A() => emit(1),
      B() => emit(2),
    };
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
        isEmpty,
      );

      const badArmCode = '''
sealed class Event {}
class A extends Event {}
class B extends Event {}

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void handle(Event x) {
    final _ = switch (x) {
      A() => [emit(1), emit(2)],
      B() => [emit(3)],
    };
  }
}
''';
      final badArmLints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        badArmCode,
      );
      expect(badArmLints, hasLength(1));

      const badBeforeAfterCode = '''
sealed class Event {}
class A extends Event {}
class B extends Event {}

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void handle(Event x) {
    emit(0);
    final _ = switch (x) {
      A() when x.hashCode > 0 => emit(1),
      A() => null,
      B() => null,
    };
    emit(2);
  }
}
''';
      final badBeforeAfterLints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        badBeforeAfterCode,
      );
      expect(badBeforeAfterLints, hasLength(2));
    });

    test('detects arrow helpers using ternary or SwitchExpression', () async {
      const badCode = '''
sealed class Event {}
class A extends Event {}
class B extends Event {}

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void callCond(bool flag) {
    emit(0);
    _condHelper(flag);
  }

  void callCondElse(bool flag) {
    emit(0);
    _condElseHelper(flag);
  }

  void callSwitch(Event x) {
    emit(0);
    _switchHelper(x);
  }

  void _condHelper(bool flag) => flag ? emit(1) : null;

  void _condElseHelper(bool flag) => flag ? null : emit(1);

  void _switchHelper(Event x) => switch (x) {
    A() => emit(1),
    B() => emit(2),
  };
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(3));
    });

    test(
      'propagates await in head of ConditionalExpression and SwitchExpression '
      'in arrow helpers (Issue #554: BLOCKER-1)',
      () async {
        const goodCode = '''
sealed class Event {}
class A extends Event {}
class B extends Event {}

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> checkFlag() async => true;
  Future<Event> fetchEvent() async => A();

  Future<void> _condAwaitHead() async =>
      (await checkFlag()) ? emit(1) : emit(2);

  Future<void> _switchAwaitHead() async => switch (await fetchEvent()) {
    A() => emit(1),
    B() => emit(2),
  };

  Future<void> _condAwaitHeadSibling() async => [
    (await checkFlag()) ? 1 : 2,
    emit(1),
  ];

  Future<void> _condAwaitBothArms(bool flag) async => [
    flag ? await checkFlag() : await checkFlag(),
    emit(1),
  ];

  Future<void> _awaitBeforeCond(bool flag) async => [
    await checkFlag(),
    flag ? emit(1) : emit(2),
  ];

  Future<void> _awaitBeforeSwitch(Event x) async => [
    await checkFlag(),
    switch (x) {
      A() => emit(1),
      B() => emit(2),
    },
  ];

  void callHelpers() {
    emit(0);
    _condAwaitHead();
    _switchAwaitHead();
    _condAwaitHeadSibling();
    _condAwaitBothArms(true);
    _awaitBeforeCond(true);
    _awaitBeforeSwitch(A());
  }
}
''';
        expect(
          await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
          isEmpty,
        );

        const badEmitBeforeAwaitCode = r'''
sealed class Event {}
class A extends Event {}
class B extends Event {}

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> checkFlag() async => true;
  Future<Event> fetchEvent() async => A();

  bool _emitAndTrue() {
    emit(1);
    return true;
  }

  Future<void> _condEmitBeforeAwaitHead() async =>
      (_emitAndTrue() && await checkFlag()) ? null : null;

  Future<void> _switchEmitBeforeAwaitHead() async =>
      switch ((_emitAndTrue(), await fetchEvent()).$2) {
        A() => null,
        B() => null,
      };

  void callCond() {
    emit(0);
    _condEmitBeforeAwaitHead();
  }

  void callSwitch() {
    emit(0);
    _switchEmitBeforeAwaitHead();
  }
}
''';
        final badLints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badEmitBeforeAwaitCode,
        );
        expect(badLints, hasLength(2));
      },
    );

    test('evaluates SwitchExpressionCase whenClause in arrow helpers '
        '(Issue #554: BLOCKER-2)', () async {
      const badCode = '''
sealed class Event {}
class A extends Event {}
class B extends Event {}

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitGuard() {
    emit(1);
    return true;
  }

  void callSwitchWithWhen() {
    emit(0);
    _switchWithWhen(A());
  }

  void _switchWithWhen(Event x) => switch (x) {
    A() when _emitGuard() => null,
    A() => null,
    B() => null,
  };
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));

      const goodAsyncGuardCode = '''
sealed class Event {}
class A extends Event {}
class B extends Event {}

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _asyncGuard() async => true;

  void callSwitchWithAsyncWhen() {
    emit(0);
    _switchWithAsyncWhen(A());
  }

  Future<void> _switchWithAsyncWhen(Event x) async => switch (x) {
    A() when await _asyncGuard() => emit(1),
    A() => null,
    B() => null,
  };
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodAsyncGuardCode),
        isEmpty,
      );
    });

    test('preserves zero-iteration exit path after await for even when body '
        'always returns or throws (Issue #554: BLOCKER-3)', () async {
      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> consumeReturning(Stream<int> stream) async {
    emit(0);
    await for (final item in stream) {
      return;
    }
    emit(1);
    emit(2);
  }
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));
      expect(lints.single.offset, equals(badCode.indexOf('emit(2)')));

      const goodSingleAfterCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> consumeReturningOnce(Stream<int> stream) async {
    emit(0);
    await for (final item in stream) {
      return;
    }
    emit(1);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodSingleAfterCode),
        isEmpty,
      );
    });

    test(
      'skips non-container classes/mixins with colliding names and checks '
      'implements CubitSignal / BlocSignalMixin (Issue #554: BLOCKER-4)',
      () async {
        const nonContainers = '''
class BlocSignalHelper {
  void emit(int v) {}
}

class Fake extends BlocSignalHelper {
  void run() {
    emit(1);
    emit(2);
  }
}

class CubitSignalHelper {
  void emit(int v) {}
}

mixin BadMixin on CubitSignalHelper {
  void run() {
    emit(1);
    emit(2);
  }
}
''';
        expect(
          await runLintRule(AvoidMultipleSynchronousEmits(), nonContainers),
          isEmpty,
        );

        const containers = '''
class ImplementedCubit implements CubitSignal<int> {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  void run() {
    emit(1);
    emit(2);
  }
}

mixin CustomBlocMixin on BlocSignal<int, int> {
  void run() {
    emit(1);
    emit(2);
  }
}

class WithBlocMixin with BlocSignalMixin<int, int> {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  void run() {
    emit(1);
    emit(2);
  }
}

mixin OnBlocMixin on BlocSignalMixin<int, int> {
  void run() {
    emit(1);
    emit(2);
  }
}
''';
        final lints = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          containers,
        );
        expect(lints, hasLength(4));
      },
    );

    test('evaluates ForEachParts.iterable synchronously and across await '
        '(Issue #554: BLOCKER-5)', () async {
      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  List<int> _emitItems() {
    emit(1);
    return [1, 2];
  }

  void loopWithEmittingIterable() {
    emit(0);
    for (final item in _emitItems()) {
      final _ = item;
    }
  }
}
''';
      final badLints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        badCode,
      );
      expect(badLints, hasLength(1));

      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<List<int>> _fetchItems() async => [1];

  Future<void> loopWithAwaitedIterable() async {
    emit(0);
    for (final item in await _fetchItems()) {
      emit(item);
      break;
    }
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
        isEmpty,
      );
    });

    test('combined on<E> + helper + await for + SwitchExpression '
        '(Issue #554: NBO-3)', () async {
      const combinedCode = '''
sealed class MyEvent {}
class Load extends MyEvent {}
class Done extends MyEvent {}

class CombinedBloc extends BlocSignal<MyEvent, int> {
  CombinedBloc() : super(initialState: 0) {
    on<Load>((event, emit) async {
      emit(1);
      await for (final _ in Stream<int>.empty()) {
        return;
      }
      final _ = switch (event) {
        Load() => emit(2),
      };
      emit(3);
    });
  }

  void _helper() => emit(4);

  void helperCheck() {
    emit(0);
    _helper();
  }
}
''';
      final lints = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        combinedCode,
      );
      expect(lints, hasLength(2));
      expect(
        lints.map((l) => l.offset).toList(),
        containsAll([
          combinedCode.indexOf('emit(3)'),
          combinedCode.indexOf('_helper();'),
        ]),
      );
    });

    test('preserves paths across empty SwitchExpression '
        '(Issue #554: NBO-1)', () async {
      const code = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void handleEmptySwitch(int x) {
    emit(0);
    final _ = switch (x) {};
    emit(1);
  }
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), code);
      expect(lints, hasLength(1));
      expect(lints.single.offset, equals(code.indexOf('emit(1)')));
    });

    test('propagates await across all SwitchExpression arms before sibling '
        'emit in arrow helpers (Issue #554: BLOCKER-1)', () async {
      const goodCode = '''
sealed class Event {}
class A extends Event {}
class B extends Event {}

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<int> fetchA() async => 1;
  Future<int> fetchB() async => 2;

  Future<void> _h(Event x) async => [
    switch (x) {
      A() => await fetchA(),
      B() => await fetchB(),
    },
    emit(1),
  ];

  void callAllAwaited() {
    emit(0);
    _h(A());
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
        isEmpty,
      );

      const badCode = '''
sealed class Event {}
class A extends Event {}
class B extends Event {}

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<int> fetchA() async => 1;

  Future<void> _hPartial(Event x) async => [
    switch (x) {
      A() => await fetchA(),
      B() => 2,
    },
    emit(1),
  ];

  void callPartialAwaited() {
    emit(0);
    _hPartial(A());
  }
}
''';
      final lints = await runLintRule(AvoidMultipleSynchronousEmits(), badCode);
      expect(lints, hasLength(1));
      expect(lints.single.offset, equals(badCode.indexOf('_hPartial(A())')));
    });
  });
}
