import 'package:analyzer/error/error.dart';
import 'package:bloc_signals_lint/src/rules/prefer_builder_child.dart';
import 'package:test/test.dart';

import '../src/lint_test_harness.dart';

void main() {
  tearDownAll(disposeLintTestHarness);

  group('(Issue #504) PreferBuilderChild', () {
    test('flags non-const static subtree in BlocSignalBuilder, '
        'BlocSignalSelector, and BlocSignalConsumer', () async {
      const badCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildWidgets(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('Static header'),
      ],
    ),
  );
  final b = BlocSignalSelector<CounterCubit, int, int>(
    selector: (s) => s,
    builder: (context, value) => Container(
      child: Text('Static box'),
    ),
  );
  final c = BlocSignalConsumer<CounterCubit, int>(
    listener: (context, state) {},
    builder: (context, state) => Row(
      children: [
        Icon(Icons.star),
        Text('Static row'),
      ],
    ),
  );
  return Column(children: [a, b, c]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), badCode);
      expect(lints, hasLength(3));
      for (final lint in lints) {
        expect(lint.code.lowerCaseName, equals('prefer_builder_child'));
        expect(lint.code.severity, equals(DiagnosticSeverity.INFO));
      }
    });

    test('flags static subtree returned from block body and ignores return '
        'inside nested closure', () async {
      const code = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildBlock(BuildContext context) {
  return BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      final helper = () {
        return Column(
          children: [
            Icon(Icons.star),
            Text('In closure'),
          ],
        );
      };
      return Column(
        children: [
          Icon(Icons.star),
          Text('Returned'),
        ],
      );
    },
  );
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, hasLength(1));
      expect(lints.single.lexeme, equals('Column'));
    });

    test('flags static heavy sibling inside state-dependent parent', () async {
      const code = r'''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildSibling(BuildContext context) {
  return BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Text('Count: $state'),
        Row(
          children: [
            Icon(Icons.star),
            Text('Static footer'),
          ],
        ),
      ],
    ),
  );
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, hasLength(1));
      expect(lints.single.lexeme, equals('Row'));
    });

    test('allows .child and .transitionChild constructors', () async {
      const goodCode = r'''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildGood(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>.child(
    child: Column(
      children: [
        Icon(Icons.star),
        Text('Header'),
      ],
    ),
    builder: (context, state, child) => Column(
      children: [
        if (child != null) child,
        Text('Count: $state'),
      ],
    ),
  );
  final b = BlocSignalConsumer<CounterCubit, int>.transitionChild(
    listener: (context, prev, curr) {},
    child: Row(
      children: [
        Icon(Icons.star),
        Text('Footer'),
      ],
    ),
    builder: (context, state, child) => Column(
      children: [
        if (child != null) child,
        Text('Count: $state'),
      ],
    ),
  );
  final c = BlocSignalSelector<CounterCubit, int, int>.child(
    selector: (s) => s,
    child: Container(child: Text('Static')),
    builder: (context, value, child) => Column(
      children: [
        if (child != null) child,
        Text('Val: $value'),
      ],
    ),
  );
  return Column(children: [a, b, c]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), goodCode);
      expect(lints, isEmpty);
    });

    test('allows const subtrees and trivial single-leaf widgets', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildLeaves(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => const Column(
      children: [
        Icon(Icons.star),
        Text('Const header'),
      ],
    ),
  );
  final b = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Text('Static leaf'),
  );
  final c = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => SizedBox.shrink(),
  );
  return Column(children: [a, b, c]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), goodCode);
      expect(lints, isEmpty);
    });

    test('allows subtrees referencing state directly or inside nested '
        'closures', () async {
      const goodCode = r'''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

void doSomething(int value) {}

Widget buildStateDependent(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('Count: $state'),
      ],
    ),
  );
  final b = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Container(
      child: ElevatedButton(
        onPressed: () => doSomething(state),
        child: Text('Submit'),
      ),
    ),
  );
  return Column(children: [a, b]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), goodCode);
      expect(lints, isEmpty);
    });

    test('allows subtrees referencing context.watch, context.select, or '
        'context.value', () async {
      const goodCode = r'''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildContextDependent(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('${context.watch<CounterCubit>()}'),
      ],
    ),
  );
  final b = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('${context.select<CounterCubit, int>((c) => c.value)}'),
      ],
    ),
  );
  final c = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('${context.value<CounterCubit, int>()}'),
      ],
    ),
  );
  return Column(children: [a, b, c]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), goodCode);
      expect(lints, isEmpty);
    });

    test('skips tear-off builders, short parameter lists, and '
        'non-bloc_signals_flutter widgets', () async {
      const goodCode = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

class CustomBuilder extends Widget {
  const CustomBuilder({
    required Widget Function(BuildContext context, int state) builder,
  });
}

Widget _buildTearOff(BuildContext context, int state) => Column(
  children: [
    Icon(Icons.star),
    Text('Tear-off'),
  ],
);

Widget buildEdgeCases(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(builder: _buildTearOff);
  final b = CustomBuilder(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('Foreign widget'),
      ],
    ),
  );
  return Column(children: [a, b]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), goodCode);
      expect(lints, isEmpty);
    });

    test('flags BlocSignalConsumer.transition and parenthesized returns, '
        'and descends through single child wrappers', () async {
      const code = r'''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildExtraCases(BuildContext context) {
  final a = BlocSignalConsumer<CounterCubit, int>.transition(
    listener: (context, prev, curr) {},
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('Transition static'),
      ],
    ),
  );
  final b = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      return (Row(
        children: [
          Icon(Icons.star),
          Text('Parenthesized'),
        ],
      ));
    },
  );
  final c = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Padding(
      key: ValueKey('wrap-$state'),
      padding: EdgeInsets.all(8),
      child: Column(
        children: [
          Icon(Icons.star),
          Text('Static inside wrapper'),
        ],
      ),
    ),
  );
  return Column(children: [a, b, c]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, hasLength(3));
      expect(lints.map((l) => l.lexeme).toList(), ['Column', 'Row', 'Column']);
    });

    test(
      'skips constructors that already supply child: or childBuilder:',
      () async {
        const code = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

class CustomChildBlocBuilder extends BlocSignalBuilder<CounterCubit, int> {
  const CustomChildBlocBuilder({
    required super.builder,
    Widget? child,
  });
}

class CustomChildBuilderBlocBuilder
    extends BlocSignalBuilder<CounterCubit, int> {
  const CustomChildBuilderBlocBuilder({
    required super.builder,
    Widget Function(BuildContext, int, Widget?)? childBuilder,
  });
}

Widget buildWithChildArgs(BuildContext context) {
  final a = CustomChildBlocBuilder(
    child: Text('Already hoisted'),
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('Inside'),
      ],
    ),
  );
  final b = CustomChildBuilderBlocBuilder(
    childBuilder: (context, state, child) => Text('Custom'),
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('Inside'),
      ],
    ),
  );
  return Column(children: [a, b]);
}
''';
        final lints = await runLintRule(PreferBuilderChild(), code);
        expect(lints, isEmpty);
      },
    );

    test('(Issue #504: BLOCKER-1) ignores non-Widget nested instances such '
        'as TextStyle, Color, and ValueKey', () async {
      const code = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildNonWidgetProps(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Text(
      'Static',
      style: TextStyle(fontSize: 16),
    ),
  );
  final b = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Icon(
      Icons.star,
      color: Color(0xFF000000),
    ),
  );
  final c = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Text(
      'Static',
      key: ValueKey('header'),
    ),
  );
  return Column(children: [a, b, c]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, isEmpty);
    });

    test('(Issue #504: BLOCKER-2) ignores Container(child: null)', () async {
      const code = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildNullChild(BuildContext context) {
  return BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Container(child: null),
  );
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, isEmpty);
    });

    test('(Issue #504: BLOCKER-3) allows subtrees referencing builder-local '
        'variables, pattern variables, and local functions', () async {
      const code = r'''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildLocals(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      final label = 'Count: $state';
      return Column(
        children: [
          Icon(Icons.star),
          Text(label),
        ],
      );
    },
  );
  final b = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      if (state case int n when n > 0) {
        return Column(
          children: [
            Icon(Icons.star),
            Text('$n'),
          ],
        );
      }
      return SizedBox.shrink();
    },
  );
  final c = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      Widget buildLabel() => Text('Local: $state');
      return Column(
        children: [
          Icon(Icons.star),
          buildLabel(),
        ],
      );
    },
  );
  return Column(children: [a, b, c]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, isEmpty);
    });

    test('(Issue #504: BLOCKER-4) allows subtrees referencing builder context '
        'in any expression', () async {
      const code = r'''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}
class OtherCubit extends CubitSignal<String> {
  OtherCubit() : super(initialState: '');
}

Widget buildContextAny(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        ElevatedButton(
          onPressed: () => Scaffold.of(context).showSnackBar('hi'),
          child: Text('Snack'),
        ),
      ],
    ),
  );
  final b = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('${Theme.of(context)}'),
      ],
    ),
  );
  final c = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('${BlocSignalProvider.of<OtherCubit>(context, listen: true)}'),
      ],
    ),
  );
  final d = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('${context.read<OtherCubit>()}'),
      ],
    ),
  );
  return Column(children: [a, b, c, d]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, isEmpty);
    });

    test('(Issue #504: BLOCKER-5) allows parenthesized and cascaded reactive '
        'context calls', () async {
      const code = r'''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildParensAndCascade(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('${(context).watch<CounterCubit>()}'),
      ],
    ),
  );
  final b = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        Text('${context..select<CounterCubit, int>((c) => c.value)}'),
      ],
    ),
  );
  return Column(children: [a, b]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, isEmpty);
    });

    test('(Issue #504: BLOCKER-1) allows subtrees referencing catch clause '
        'parameters', () async {
      const code = r'''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildCatch(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      try {
        return SizedBox.shrink();
      } catch (error) {
        return Column(
          children: [
            Icon(Icons.star),
            Text('$error'),
          ],
        );
      }
    },
  );
  final b = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      try {
        return SizedBox.shrink();
      } on Exception catch (error, stackTrace) {
        return Column(
          children: [
            Icon(Icons.star),
            Text('$stackTrace'),
          ],
        );
      }
    },
  );
  return Column(children: [a, b]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, isEmpty);
    });

    test('(Issue #504: BLOCKER-2) allows subtrees mutating local variables '
        'inside nested callbacks', () async {
      const code = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildMutations(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      var tapped = false;
      return Column(
        children: [
          Icon(Icons.star),
          ElevatedButton(
            onPressed: () {
              tapped = true;
            },
            child: Text('Tap'),
          ),
        ],
      );
    },
  );
  final b = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      var count = 0;
      return Column(
        children: [
          Icon(Icons.star),
          ElevatedButton(
            onPressed: () => count++,
            child: Text('Inc'),
          ),
        ],
      );
    },
  );
  return Column(children: [a, b]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, isEmpty);
    });

    test('(Issue #504: R4-BLOCKER-1) allows subtrees referencing for-in loop '
        'declared identifiers', () async {
      const code = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildForIn(BuildContext context) {
  return BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      for (final label in const ['a', 'b']) {
        return Column(
          children: [
            Icon(Icons.star),
            Text(label),
          ],
        );
      }
      return SizedBox.shrink();
    },
  );
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, isEmpty);
    });

    test('(Issue #504: R4-BLOCKER-2) allows subtrees with pattern assignment '
        'to local variables inside nested callbacks', () async {
      const code = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildPatternAssignment(BuildContext context) {
  return BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      var tapped = false;
      return Column(
        children: [
          Icon(Icons.star),
          ElevatedButton(
            onPressed: () {
              (tapped,) = (true,);
            },
            child: Text('Tap'),
          ),
        ],
      );
    },
  );
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, isEmpty);
    });

    test('(Issue #504: R4-BLOCKER-3) allows subtrees with prefix mutation of '
        'local variables inside nested callbacks', () async {
      const code = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

Widget buildPrefixMutation(BuildContext context) {
  return BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) {
      var count = 0;
      return Column(
        children: [
          Icon(Icons.star),
          ElevatedButton(
            onPressed: () => ++count,
            child: Text('Inc'),
          ),
        ],
      );
    },
  );
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, isEmpty);
    });

    test('(Issue #504) flags static nested Widget in non-child named arg '
        'and traverses non-dependent mutation expressions', () async {
      const code = '''
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);
}

class HeaderBox extends Widget {
  const HeaderBox({required Widget header});
}

var externalFlag = false;
var externalCount = 0;

Widget buildCoverageCases(BuildContext context) {
  final a = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => HeaderBox(
      header: Text('Static header'),
    ),
  );
  final b = BlocSignalBuilder<CounterCubit, int>(
    builder: (context, state) => Column(
      children: [
        Icon(Icons.star),
        ElevatedButton(
          onPressed: () {
            externalFlag = true;
            ++externalCount;
            externalCount++;
            (externalFlag,) = (false,);
          },
          child: Text('Mutate external'),
        ),
      ],
    ),
  );
  return Column(children: [a, b]);
}
''';
      final lints = await runLintRule(PreferBuilderChild(), code);
      expect(lints, hasLength(2));
      expect(lints.map((l) => l.lexeme).toList(), ['HeaderBox', 'Column']);
    });
  });
}
