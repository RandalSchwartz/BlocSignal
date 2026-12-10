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

  group('(Issue #580) pattern variable declarations and statement await '
      'propagation', () {
    test('allows exact Issue #580 record destructuring with await', () async {
      const goodCode = '''
sealed class CatalogState {}
class CatalogLoading extends CatalogState {}
class CatalogLoaded extends CatalogState {
  CatalogLoaded(this.items, this.categories);
  final List<String> items;
  final List<String> categories;
}

class CatalogCubit extends CubitSignal<CatalogState> {
  CatalogCubit() : super(initialState: CatalogLoading());

  Future<List<String>> _getItems() async => ['a'];
  Future<List<String>> _getCategories() async => ['b'];

  Future<void> load() async {
    emit(CatalogLoading());
    final (items, categories) = await (_getItems(), _getCategories()).wait;
    emit(CatalogLoaded(items, categories));
  }
}
''';
      final diagnostics = await runLintRule(
        AvoidMultipleSynchronousEmits(),
        goodCode,
      );
      expect(diagnostics, isEmpty);
    });

    test(
      'allows destructuring patterns and pattern assignment with await',
      () async {
        const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<({int a, List<int> b})> _fetchRecord() async => (a: 1, b: [2, 3]);
  Future<(int, int)> _fetchPair() async => (4, 5);

  Future<void> destructure() async {
    emit(1);
    var (:a, b: [c, _]) = await _fetchRecord();
    emit(a + c);
  }

  Future<void> assignPattern() async {
    var a = 0;
    var b = 0;
    emit(1);
    (a, b) = await _fetchPair();
    emit(a + b);
  }
}
''';
        final diagnostics = await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodCode,
        );
        expect(diagnostics, isEmpty);
      },
    );

    test('flags synchronous double-emit across and inside '
        'PatternVariableDeclarationStatement', () async {
      const beforeAndInside = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  int _emitAndReturn() {
    emit(2);
    return 2;
  }

  void run() {
    emit(1);
    final (a, b) = (_emitAndReturn(), 2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), beforeAndInside),
        hasLength(1),
      );

      const insideAndAfter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  int _emitAndReturn() {
    emit(2);
    return 2;
  }

  void run() {
    final (a, b) = (_emitAndReturn(), 2);
    emit(3);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), insideAndAfter),
        hasLength(1),
      );

      const bothInside = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  int _emitA() {
    emit(1);
    return 1;
  }

  int _emitB() {
    emit(2);
    return 2;
  }

  void run() {
    final (a, b) = (_emitA(), _emitB());
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), bothInside),
        hasLength(1),
      );
    });

    test(
      'handles LabeledStatement await and synchronous double-emit',
      () async {
        const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  Future<void> run() async {
    emit(1);
    outer:
    await _pause();
    emit(2);
  }
}
''';
        expect(
          await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
          isEmpty,
        );

        const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run() {
    emit(1);
    outer:
    emit(2);
  }
}
''';
        expect(
          await runLintRule(AvoidMultipleSynchronousEmits(), badCode),
          hasLength(1),
        );
      },
    );

    test(
      'handles WhileStatement and DoStatement condition await and synchronous '
      'double-emit',
      () async {
        const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _hasNext() async => false;

  Future<void> runWhile() async {
    emit(1);
    while (await _hasNext()) {}
    emit(2);
  }

  Future<void> runDo() async {
    do {
      emit(1);
    } while (await _hasNext());
    emit(2);
  }
}
''';
        expect(
          await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
          isEmpty,
        );

        const badWhile = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCond() {
    emit(2);
    return false;
  }

  void run() {
    emit(1);
    while (_emitCond()) {}
  }
}
''';
        expect(
          await runLintRule(AvoidMultipleSynchronousEmits(), badWhile),
          hasLength(1),
        );

        const badDo = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCond() {
    emit(2);
    return false;
  }

  void run() {
    emit(1);
    do {} while (_emitCond());
  }
}
''';
        expect(
          await runLintRule(AvoidMultipleSynchronousEmits(), badDo),
          hasLength(1),
        );
      },
    );

    test('handles ForParts initializer, condition, and updater await and '
        'synchronous double-emit', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<int> _init() async => 0;
  Future<bool> _cond(int i) async => i < 1;
  Future<int> _step(int i) async => i + 1;

  Future<void> runInit() async {
    emit(1);
    for (var i = await _init(); i < 0; i++) {}
    emit(2);
  }

  Future<void> runCond() async {
    emit(1);
    for (var i = 0; await _cond(i); i++) {}
    emit(2);
  }

  Future<void> runUpdater() async {
    for (var i = 0; i < 1; i = await _step(i)) {
      emit(i);
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
        isEmpty,
      );

      const badInit = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  int _emitInit() {
    emit(2);
    return 0;
  }

  void run() {
    emit(1);
    for (var i = _emitInit(); i < 0; i++) {}
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badInit),
        hasLength(1),
      );

      const badCond = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCond() {
    emit(2);
    return false;
  }

  void run() {
    emit(1);
    for (var i = 0; _emitCond(); i++) {}
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badCond),
        hasLength(1),
      );

      const badUpdater = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  int _emitStep(int i) {
    emit(2);
    return i + 1;
  }

  void run() {
    emit(1);
    for (var i = 0; i < 1; i = _emitStep(i)) {}
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badUpdater),
        hasLength(1),
      );
    });

    test('handles IfStatement.caseClause when guard await and synchronous '
        'double-emit', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _check(int v) async => v > 0;

  Future<void> run(Object x) async {
    emit(1);
    if (x case int v when await _check(v)) {
      emit(v);
    }
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
        isEmpty,
      );

      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCheck(int v) {
    emit(2);
    return v > 0;
  }

  void run(Object x) {
    emit(1);
    if (x case int v when _emitCheck(v)) {}
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badCode),
        hasLength(1),
      );
    });

    test(
      'handles SwitchPatternCase when guard await and synchronous double-emit',
      () async {
        const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _check(int v) async => v > 0;

  Future<void> run(Object x) async {
    emit(1);
    switch (x) {
      case int v when await _check(v):
        emit(v);
      default:
        break;
    }
  }
}
''';
        expect(
          await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
          isEmpty,
        );

        const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCheck(int v) {
    emit(2);
    return v > 0;
  }

  void run(Object x) {
    emit(1);
    switch (x) {
      case int v when _emitCheck(v):
        break;
      default:
        break;
    }
  }
}
''';
        expect(
          await runLintRule(AvoidMultipleSynchronousEmits(), badCode),
          hasLength(1),
        );
      },
    );

    test('handles YieldStatement and AssertStatement await and synchronous '
        'double-emit', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<int> _next() async => 1;

  Stream<int> gen() async* {
    emit(1);
    yield await _next();
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
        isEmpty,
      );

      const badAssertAwaitCond = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _ok() async => true;

  Future<void> checkAssertCond() async {
    emit(1);
    assert(await _ok());
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badAssertAwaitCond),
        hasLength(1),
      );

      const badAssertAwaitMsg = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<String> _msg() async => 'ok';

  Future<void> checkAssertMsg() async {
    emit(1);
    assert(true, await _msg());
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badAssertAwaitMsg),
        hasLength(1),
      );

      const badAssertShortCircuitDouble = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitA() {
    emit(1);
    return true;
  }

  bool _emitB() {
    emit(2);
    return true;
  }

  void run() {
    assert(_emitA() && _emitB());
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badAssertShortCircuitDouble,
        ),
        hasLength(1),
      );

      const badAssertTryCatch = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _ok() async => true;

  Future<void> run() async {
    emit(1);
    try {
      assert(await _ok());
    } catch (_) {
      emit(2);
    }
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badAssertTryCatch),
        hasLength(1),
      );

      const badYield = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  int _emitVal() {
    emit(2);
    return 2;
  }

  Stream<int> gen() async* {
    emit(1);
    yield _emitVal();
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badYield),
        hasLength(1),
      );

      const badAssertCond = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCond() {
    emit(2);
    return true;
  }

  void run() {
    emit(1);
    assert(_emitCond());
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badAssertCond),
        hasLength(1),
      );

      const badAssertMsg = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  String _emitMsg() {
    emit(2);
    return 'msg';
  }

  void run() {
    emit(1);
    assert(true, _emitMsg());
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badAssertMsg),
        hasLength(1),
      );
    });

    test('flags IfStatement pattern mismatch fallthrough and else after await '
        'when guard (Issue #580: BLOCKER-1)', () async {
      const badFallthrough = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _check(int v) async => v > 0;

  Future<void> run(Object x) async {
    emit(1);
    if (x case int v when await _check(v)) {
      return;
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badFallthrough),
        hasLength(1),
      );

      const badElse = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _check(int v) async => v > 0;

  Future<void> run(Object x) async {
    emit(1);
    if (x case int v when await _check(v)) {
      emit(v);
    } else {
      emit(2);
    }
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badElse),
        hasLength(1),
      );
    });

    test('tracks breakLabel and continueLabel across LabeledStatement and '
        'nested loops (Issue #580: BLOCKER-2)', () async {
      const badLabeledBreak = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run() {
    done: {
      emit(1);
      break done;
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badLabeledBreak),
        hasLength(1),
      );

      const badNestedBreakOuter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(List<int> items) {
    outer:
    for (final a in items) {
      for (final b in items) {
        emit(a + b);
        break outer;
      }
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badNestedBreakOuter),
        hasLength(1),
      );

      const badNestedContinueOuter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(List<int> items) {
    outer:
    for (final a in items) {
      for (final b in items) {
        emit(a + b);
        continue outer;
      }
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badNestedContinueOuter,
        ),
        hasLength(1),
      );

      const goodNestedContinueOuterWithAwait = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  Future<void> run(List<int> items) async {
    outer:
    for (var i = 0; i < items.length; await _pause(), i++) {
      for (final b in items) {
        emit(b);
        continue outer;
      }
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodNestedContinueOuterWithAwait,
        ),
        isEmpty,
      );
    });

    test('preserves zero-iteration exit path on loops with non-true condition '
        '(Issue #580: BLOCKER-3)', () async {
      const badForZeroIter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<int> _step(int i) async => i + 1;

  Future<void> run(int n) async {
    emit(1);
    for (var i = 0; i < n; i = await _step(i)) {}
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badForZeroIter),
        hasLength(1),
      );

      const badWhileZeroIter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  Future<void> run(bool cond) async {
    emit(1);
    while (cond) {
      await _pause();
      return;
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badWhileZeroIter),
        hasLength(1),
      );
    });

    test('covers ForPartsWithExpression and ForPartsWithPattern '
        '(Issue #580: BLOCKER-5)', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<int> _init() async => 0;
  Future<(int, int)> _initPair() async => (0, 1);

  Future<void> runExpr() async {
    var i = 0;
    emit(1);
    for (i = await _init(); i < 1; i++) {}
    emit(2);
  }

  void runEmptyInit() {
    var i = 0;
    for (; i < 1; i++) {
      break;
    }
    emit(1);
  }

  Future<void> runPattern() async {
    emit(1);
    for (var (a, b) = await _initPair(); a < 1; a++) {}
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodCode),
        isEmpty,
      );

      const badExpr = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  int _emitInit() {
    emit(2);
    return 0;
  }

  void run() {
    var i = 0;
    emit(1);
    for (i = _emitInit(); i < 0; i++) {}
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badExpr),
        hasLength(1),
      );

      const badPattern = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  (int, int) _emitPair() {
    emit(2);
    return (0, 1);
  }

  void run() {
    emit(1);
    for (var (a, b) = _emitPair(); a < 0; a++) {}
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badPattern),
        hasLength(1),
      );
    });

    test('re-evaluates ForParts.updaters and DoStatement.condition across '
        'iteration 2 (Issue #580: BLOCKER-6)', () async {
      const badDoWhileCond = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCond() {
    emit(1);
    return true;
  }

  void run() {
    do {} while (_emitCond());
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badDoWhileCond),
        hasLength(1),
      );

      const badForUpdater = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  int _emitStep(int i) {
    emit(i);
    return i + 1;
  }

  void run() {
    for (var i = 0; i < 2; i = _emitStep(i)) {}
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badForUpdater),
        hasLength(1),
      );
    });

    test('carries over empty SwitchPatternCase when guard state into next case '
        '(Issue #580: BLOCKER-7)', () async {
      const badFallthrough = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitGuard() {
    emit(1);
    return true;
  }

  void run(int x) {
    switch (x) {
      case 1 when _emitGuard():
      case 2:
        emit(2);
    }
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badFallthrough),
        hasLength(1),
      );

      const badTrailingEmptyCase = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitGuard() {
    emit(1);
    return true;
  }

  void run(int x) {
    switch (x) {
      case 1 when _emitGuard():
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badTrailingEmptyCase,
        ),
        hasLength(1),
      );
    });

    test('preserves carryOver fallthrough state across await in next case '
        'when guard (Issue #580)', () async {
      const badPriorEmitFallthrough = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _check() async => true;

  Future<void> run(int x) async {
    emit(1);
    switch (x) {
      case 1:
      case 2 when await _check():
        emit(2);
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badPriorEmitFallthrough,
        ),
        hasLength(1),
      );

      const badGuardEmitFallthrough = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitGuard() {
    emit(1);
    return true;
  }

  Future<bool> _check() async => true;

  Future<void> run(int x) async {
    switch (x) {
      case 1 when _emitGuard():
      case 2 when await _check():
        emit(2);
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badGuardEmitFallthrough,
        ),
        hasLength(1),
      );
    });

    test('ignores await inside AssertStatement when scanning helper bodies '
        '(Issue #580)', () async {
      const badHelperAssertCond = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _ok() async => true;

  Future<void> _helper() async {
    assert(await _ok());
    emit(2);
  }

  void run() {
    emit(1);
    _helper();
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badHelperAssertCond),
        hasLength(1),
      );

      const badHelperAssertMsg = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<String> _msg() async => 'ok';

  Future<void> _helper() async {
    assert(true, await _msg());
    emit(2);
  }

  void run() {
    emit(1);
    _helper();
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badHelperAssertMsg),
        hasLength(1),
      );
    });

    test('handles labeled break outer inside SwitchStatement nested in '
        'labeled loop and labeled block (Issue #580)', () async {
      const goodLoopBreakOuter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(int x) {
    outer:
    for (var i = 0; i < 1; i++) {
      switch (x) {
        case 1:
          emit(1);
          break outer;
        default:
          return;
      }
      emit(2);
    }
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodLoopBreakOuter),
        isEmpty,
      );

      const badLoopBreakOuter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(int x) {
    outer:
    for (var i = 0; i < 1; i++) {
      switch (x) {
        case 1:
          emit(1);
          break outer;
        default:
          break;
      }
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badLoopBreakOuter),
        hasLength(1),
      );

      const goodBlockBreakOuter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(int x) {
    outer:
    {
      switch (x) {
        case 1:
          emit(1);
          break outer;
        default:
          break;
      }
      emit(2);
    }
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), goodBlockBreakOuter),
        isEmpty,
      );

      const badBlockBreakOuter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(int x) {
    outer:
    {
      switch (x) {
        case 1:
          emit(1);
          break outer;
        default:
          break;
      }
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badBlockBreakOuter),
        hasLength(1),
      );
    });

    test('propagates failed SwitchPatternCase when guard state into '
        'subsequent cases and post-switch fallthrough (Issue #580)', () async {
      const badFailedWhenToDefault = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitGuard() {
    emit(1);
    return false;
  }

  void run(Object x) {
    switch (x) {
      case int v when _emitGuard():
        return;
      default:
        emit(2);
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badFailedWhenToDefault,
        ),
        hasLength(1),
      );

      const badFailedWhenNoDefault = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitGuard() {
    emit(1);
    return false;
  }

  void run(Object x) {
    switch (x) {
      case int v when _emitGuard():
        return;
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badFailedWhenNoDefault,
        ),
        hasLength(1),
      );

      const badFailedWhenToNextWhen = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitGuard1() {
    emit(1);
    return false;
  }

  bool _emitGuard2() {
    emit(2);
    return true;
  }

  void run(Object x) {
    switch (x) {
      case int v when _emitGuard1():
      case num n when _emitGuard2():
        return;
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badFailedWhenToNextWhen,
        ),
        hasLength(1),
      );
    });

    test('handles nested LabeledStatement break outer across inner and outer '
        'labeled blocks (Issue #580)', () async {
      const goodNestedLabeledBlocks = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run() {
    outer:
    {
      inner:
      {
        emit(1);
        break outer;
      }
      emit(2);
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodNestedLabeledBlocks,
        ),
        isEmpty,
      );

      const badNestedLabeledBlocks = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run() {
    outer:
    {
      inner:
      {
        emit(1);
        break outer;
      }
      emit(2);
    }
    emit(3);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badNestedLabeledBlocks,
        ),
        hasLength(1),
      );
    });

    test('handles iteration-2 continue into synchronous updaters/condition '
        'and continue outer across await (Issue #580)', () async {
      const badForContinueUpdater = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  int _emitStep(int i) {
    emit(i);
    return i + 1;
  }

  void run(bool cond) {
    for (var i = 0; i < 2; i = _emitStep(i)) {
      if (cond) {
        continue;
      }
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badForContinueUpdater,
        ),
        hasLength(1),
      );

      const badDoWhileContinueCond = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCond() {
    emit(1);
    return true;
  }

  void run(bool cond) {
    do {
      if (cond) {
        continue;
      }
    } while (_emitCond());
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badDoWhileContinueCond,
        ),
        hasLength(1),
      );

      const goodNestedContinueOuter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<int> _outerStep(int i) async => i + 1;
  Future<void> _pause() async {}

  int _emitStep(int j) {
    emit(j);
    return j + 1;
  }

  Future<void> run(bool cond) async {
    outer:
    for (var i = 0; i < 2; i = await _outerStep(i)) {
      for (var j = 0; j < 2; j = _emitStep(j)) {
        if (cond) {
          await _pause();
          continue;
        }
        continue outer;
      }
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodNestedContinueOuter,
        ),
        isEmpty,
      );
    });

    test('handles exhaustive iteration-2 continue into synchronous '
        'updaters/condition (Issue #580)', () async {
      const badForExhaustiveContinueUpdater = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  int _emitStep(int i) {
    emit(i);
    return i + 1;
  }

  void run(bool cond) {
    for (var i = 0; i < 2; i = _emitStep(i)) {
      if (cond) {
        continue;
      } else {
        break;
      }
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badForExhaustiveContinueUpdater,
        ),
        hasLength(1),
      );

      const badDoWhileExhaustiveContinueCond = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCond() {
    emit(1);
    return true;
  }

  void run(bool cond) {
    do {
      if (cond) {
        continue;
      } else {
        break;
      }
    } while (_emitCond());
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badDoWhileExhaustiveContinueCond,
        ),
        hasLength(1),
      );
    });

    test('propagates iteration-2 escaping and terminating jump paths '
        '(Issue #580)', () async {
      const badIter2BreakOuter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  int _emitStep(int i) {
    emit(i);
    return i + 1;
  }

  Future<void> run(bool cond) async {
    outer:
    for (var k = 0; k < 1; k++) {
      for (var i = 0; ; i = _emitStep(i)) {
        if (cond) {
          break outer;
        }
        await _pause();
      }
    }
    emit(99);
  }
}
''';
      expect(
        await runLintRule(AvoidMultipleSynchronousEmits(), badIter2BreakOuter),
        hasLength(1),
      );

      const badIter2ContinueOuter = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  int _emitStep(int i) {
    emit(i);
    return i + 1;
  }

  Future<void> run(bool cond) async {
    outer:
    for (var k = 0; k < 2; k = _emitStep(k)) {
      for (var i = 0; ; i = _emitStep(i)) {
        if (cond) {
          continue outer;
        }
        await _pause();
      }
      await _pause();
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badIter2ContinueOuter,
        ),
        hasLength(1),
      );

      const badIter2TryReturnFinally = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  bool _emitCond() {
    emit(1);
    return true;
  }

  Future<void> run(bool cond) async {
    do {
      if (cond) {
        try {
          return;
        } finally {
          emit(99);
        }
      } else {
        await _pause();
      }
    } while (_emitCond());
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badIter2TryReturnFinally,
        ),
        hasLength(1),
      );

      const badIter2OuterTryReturnFinally = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  int _emitStep(int i) {
    emit(i);
    return i + 1;
  }

  Future<void> run(bool cond) async {
    try {
      for (var i = 0; ; i = _emitStep(i)) {
        if (cond) {
          return;
        }
        await _pause();
      }
    } finally {
      emit(99);
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badIter2OuterTryReturnFinally,
        ),
        hasLength(1),
      );
    });

    test('handles unconditional for-loop exit paths across awaited and '
        'unawaited break (Issue #580)', () async {
      const goodUnconditionalForAwaitedBreak = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  int _emitStep(int i) {
    emit(i);
    return i + 1;
  }

  Future<void> run(bool cond) async {
    for (var i = 0; ; i = _emitStep(i)) {
      await _pause();
      if (cond) {
        break;
      }
    }
    emit(99);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodUnconditionalForAwaitedBreak,
        ),
        isEmpty,
      );

      const badUnconditionalForUnawaitedBreak = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  int _emitStep(int i) {
    emit(i);
    return i + 1;
  }

  Future<void> run(bool cond) async {
    for (var i = 0; ; i = _emitStep(i)) {
      if (cond) {
        break;
      }
      await _pause();
    }
    emit(99);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badUnconditionalForUnawaitedBreak,
        ),
        hasLength(1),
      );
    });

    test('propagates AssertStatement debugPaths for condition and message '
        '(Issue #580)', () async {
      const badAssertCondThenEmit = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCond() {
    emit(1);
    return true;
  }

  void run() {
    assert(_emitCond());
    emit(2);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badAssertCondThenEmit,
        ),
        hasLength(1),
      );

      const badAssertCondAndMessage = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCond() {
    emit(1);
    return true;
  }

  String _emitMsg() {
    emit(2);
    return 'failed';
  }

  void run() {
    assert(_emitCond(), _emitMsg());
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badAssertCondAndMessage,
        ),
        hasLength(1),
      );

      const goodAssertAwaitCondThenMessage = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _cond() async => true;

  String _emitMsg() {
    emit(2);
    return 'failed';
  }

  Future<void> run() async {
    emit(1);
    assert(await _cond(), _emitMsg());
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodAssertAwaitCondThenMessage,
        ),
        isEmpty,
      );

      const goodMixedTryFinallyAndAwaitForContinue = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> run(Stream<int> stream, bool cond) async {
    try {
      if (cond) {
        return;
      }
    } finally {
      emit(1);
    }
    await for (final x in stream) {
      if (x > 0) {
        continue;
      }
      emit(x);
    }
    inner:
    await for (final x in stream) {
      if (x > 0) {
        continue inner;
      }
      emit(x);
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodMixedTryFinallyAndAwaitForContinue,
        ),
        isEmpty,
      );
    });
  });

  group('(Issue #580: SCAR-TEST-24) Round 5 mutation-killing tests', () {
    test('accepts while(true) and for(;true;) with awaited break between emits '
        '(Issue #580: BLOCKER-1)', () async {
      const goodWhileTrueAwaitedBreak = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  Future<void> run(bool cond) async {
    emit(1);
    while (true) {
      if (cond) {
        await _pause();
        break;
      }
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodWhileTrueAwaitedBreak,
        ),
        isEmpty,
      );

      const goodForTrueAwaitedBreak = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  Future<void> run(bool cond) async {
    emit(1);
    for (; true;) {
      if (cond) {
        await _pause();
        break;
      }
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodForTrueAwaitedBreak,
        ),
        isEmpty,
      );
    });

    test('detects emit before for-in returning body and emit after '
        '(Issue #580: BLOCKER-2)', () async {
      const badForInZeroIterationReturn = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(List<int> items) {
    emit(1);
    for (final x in items) {
      return;
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badForInZeroIterationReturn,
        ),
        hasLength(1),
      );
    });

    test('accepts emit before do-while with awaited body and emit after '
        '(Issue #580: BLOCKER-3)', () async {
      const goodDoWhileAwaitedBody = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  Future<void> run(bool cond) async {
    emit(1);
    do {
      await _pause();
    } while (cond);
    emit(2);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodDoWhileAwaitedBody,
        ),
        isEmpty,
      );
    });

    test('handles do-while with awaited condition vs awaited body and emitting '
        'condition (Issue #580: BLOCKER-4)', () async {
      const badDoBodyBeforeAwaitCond = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _hasNext() async => false;

  Future<void> run() async {
    emit(0);
    do {
      emit(1);
    } while (await _hasNext());
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badDoBodyBeforeAwaitCond,
        ),
        hasLength(1),
      );

      const goodAwaitBodyBeforeEmitCond = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> _pause() async {}

  bool _emitCond() {
    emit(2);
    return false;
  }

  Future<void> run() async {
    emit(1);
    do {
      await _pause();
    } while (_emitCond());
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodAwaitBodyBeforeEmitCond,
        ),
        isEmpty,
      );
    });

    test(
      'detects synchronous continue loop in labeled for and labeled do-while '
      '(Issue #580: BLOCKER-5)',
      () async {
        const badLabeledForContinue = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  int _emitStep(int i) {
    emit(i);
    return i + 1;
  }

  void run(bool cond) {
    loop:
    for (var i = 0; i < 2; i = _emitStep(i)) {
      if (cond) {
        continue loop;
      } else {
        break;
      }
    }
  }
}
''';
        expect(
          await runLintRule(
            AvoidMultipleSynchronousEmits(),
            badLabeledForContinue,
          ),
          hasLength(1),
        );

        const badLabeledDoContinue = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCond() {
    emit(1);
    return false;
  }

  void run(bool cond) {
    loop:
    do {
      if (cond) {
        continue loop;
      } else {
        break;
      }
    } while (_emitCond());
  }
}
''';
        expect(
          await runLintRule(
            AvoidMultipleSynchronousEmits(),
            badLabeledDoContinue,
          ),
          hasLength(1),
        );
      },
    );

    test(
      'accepts try with await-for continue and labeled continue into finally '
      'emit (Issue #580: BLOCKER-6)',
      () async {
        const goodTryAwaitForContinueFinally = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> run(Stream<int> stream, bool cond) async {
    try {
      await for (final x in stream) {
        emit(x);
        if (cond) {
          continue;
        }
      }
    } finally {
      emit(99);
    }
  }
}
''';
        expect(
          await runLintRule(
            AvoidMultipleSynchronousEmits(),
            goodTryAwaitForContinueFinally,
          ),
          isEmpty,
        );

        const goodTryLabeledAwaitForContinueFinally = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<void> run(Stream<int> stream, bool cond) async {
    try {
      inner:
      await for (final x in stream) {
        emit(x);
        if (cond) {
          continue inner;
        }
      }
    } finally {
      emit(99);
    }
  }
}
''';
        expect(
          await runLintRule(
            AvoidMultipleSynchronousEmits(),
            goodTryLabeledAwaitForContinueFinally,
          ),
          isEmpty,
        );
      },
    );

    test('detects synchronous double-emit across try-return and finally '
        '(Issue #580: BLOCKER-7)', () async {
      const badTryReturnThenFinallyEmit = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(bool cond) {
    try {
      if (cond) {
        return;
      }
      emit(1);
    } finally {
      emit(2);
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badTryReturnThenFinallyEmit,
        ),
        hasLength(1),
      );

      const badTryReturnWithFinallyEmitThenAfterEmit = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(bool cond) {
    try {
      if (cond) {
        return;
      }
    } finally {
      emit(1);
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badTryReturnWithFinallyEmitThenAfterEmit,
        ),
        hasLength(1),
      );
    });

    test('accepts try break overridden by finally return before post-loop emit '
        '(Issue #580: BLOCKER-8)', () async {
      const goodTryBreakOverriddenByFinallyReturn = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run() {
    for (var i = 0; i < 1; i++) {
      try {
        emit(1);
        break;
      } finally {
        return;
      }
    }
    emit(2);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          goodTryBreakOverriddenByFinallyReturn,
        ),
        isEmpty,
      );
    });

    test(
      'detects if-case when-guard emit falling through to subsequent or else '
      'emit (Issue #580: BLOCKER-9)',
      () async {
        const badIfCaseWhenGuardFallthrough = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCheck(int v) {
    emit(v);
    return true;
  }

  void run(Object x) {
    if (x case int v when _emitCheck(v)) {
      return;
    }
    emit(2);
  }
}
''';
        expect(
          await runLintRule(
            AvoidMultipleSynchronousEmits(),
            badIfCaseWhenGuardFallthrough,
          ),
          hasLength(1),
        );

        const badIfCaseWhenGuardElse = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCheck(int v) {
    emit(v);
    return true;
  }

  void run(Object x) {
    if (x case int v when _emitCheck(v)) {
      return;
    } else {
      emit(2);
    }
  }
}
''';
        expect(
          await runLintRule(
            AvoidMultipleSynchronousEmits(),
            badIfCaseWhenGuardElse,
          ),
          hasLength(1),
        );
      },
    );

    test(
      'detects switch default emit bypassing awaited when guard on prior case '
      '(Issue #580: BLOCKER-10)',
      () async {
        const badSwitchDefaultBypassingAwaitedGuard = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  Future<bool> _check(int v) async => false;

  Future<void> run(Object x) async {
    emit(1);
    switch (x) {
      case int v when await _check(v):
        return;
      default:
        emit(2);
    }
  }
}
''';
        expect(
          await runLintRule(
            AvoidMultipleSynchronousEmits(),
            badSwitchDefaultBypassingAwaitedGuard,
          ),
          hasLength(1),
        );
      },
    );

    test(
      'detects assert condition emit followed by emit when message is awaited '
      '(Issue #580: BLOCKER-11)',
      () async {
        const badAssertCondEmitWithAwaitedMsg = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  bool _emitCond() {
    emit(1);
    return true;
  }

  Future<String> _msg() async => 'failed';

  Future<void> run() async {
    assert(_emitCond(), await _msg());
    emit(2);
  }
}
''';
        expect(
          await runLintRule(
            AvoidMultipleSynchronousEmits(),
            badAssertCondEmitWithAwaitedMsg,
          ),
          hasLength(1),
        );
      },
    );

    test('detects synchronous emissions across outer iterations via continue '
        'outer in while and do-while (Issue #580: BLOCKER-12)', () async {
      const badContinueOuterWhile = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(bool c1, bool c2) {
    outer:
    while (c1) {
      emit(1);
      if (c2) {
        continue outer;
      }
      break;
    }
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badContinueOuterWhile,
        ),
        hasLength(1),
      );

      const badContinueOuterDoWhile = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void run(bool c1, bool c2) {
    outer:
    do {
      emit(1);
      if (c2) {
        continue outer;
      }
      break;
    } while (c1);
  }
}
''';
      expect(
        await runLintRule(
          AvoidMultipleSynchronousEmits(),
          badContinueOuterDoWhile,
        ),
        hasLength(1),
      );
    });
  });
}
