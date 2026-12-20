import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:bloc_signals_lint/src/utils/type_checker.dart';

/// A lint rule that flags non-`const` static widget subtrees constructed
/// inside `BlocSignalBuilder`, `BlocSignalSelector`, or `BlocSignalConsumer`
/// `builder:` callbacks when they do not depend on state or reactive context.
class PreferBuilderChild extends AnalysisRule {
  /// Creates a [PreferBuilderChild] lint rule.
  new()
    : super(
        name: 'prefer_builder_child',
        description:
            'Prefer passing static non-const widget subtrees via child: on '
            '.child or .transitionChild constructors instead of rebuilding '
            'them inside the builder callback.',
      );

  /// The diagnostic code reported by this rule.
  static const LintCode code = LintCode(
    'prefer_builder_child',
    'Static non-const widget subtree inside builder does not depend on state '
        'or reactive context.',
    correctionMessage:
        'Pass the static subtree via "child:" using the ".child" or '
        '".transitionChild" constructor, and keep only state-dependent '
        'widgets inside the builder callback.',
  );

  static const _targetCheckers = <TypeChecker>[
    TypeChecker.fromName(
      'BlocSignalBuilder',
      packageName: 'bloc_signals_flutter',
    ),
    TypeChecker.fromName(
      'BlocSignalSelector',
      packageName: 'bloc_signals_flutter',
    ),
    TypeChecker.fromName(
      'BlocSignalConsumer',
      packageName: 'bloc_signals_flutter',
    ),
  ];

  static const _skippedConstructors = <String>{'child', 'transitionChild'};

  static const _widgetChecker = TypeChecker.fromName(
    'Widget',
    packageName: 'flutter',
  );

  static bool _isWidgetType(DartType? type) =>
      type != null &&
      type is! DynamicType &&
      type is! InvalidType &&
      _widgetChecker.isAssignableFromType(type);

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addInstanceCreationExpression(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  new(this.rule);

  final PreferBuilderChild rule;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type.type;
    if (type == null ||
        type is DynamicType ||
        type is InvalidType ||
        !PreferBuilderChild._targetCheckers.any(
          (checker) => checker.isAssignableFromType(type),
        )) {
      return;
    }

    final constructorName = node.constructorName.name?.name;
    if (constructorName != null &&
        PreferBuilderChild._skippedConstructors.contains(constructorName)) {
      return;
    }

    NamedArgument? builderArg;
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedArgument) {
        final name = arg.name.lexeme;
        if (name == 'child' || name == 'childBuilder') return;
        if (name == 'builder') builderArg = arg;
      }
    }

    final builderExpr = builderArg?.argumentExpression;
    if (builderExpr is! FunctionExpression) return;

    final params = builderExpr.parameters?.parameters;
    if (params == null || params.length < 2) return;

    final contextParam = params[0];
    final stateParam = params[1];

    final localCollector = _LocalBindingsCollector();
    builderExpr.body.accept(localCollector);

    final analyzer = _SubtreeAnalyzer(
      rule: rule,
      contextElement: contextParam.declaredFragment?.element,
      contextName: contextParam.name?.lexeme,
      stateElement: stateParam.declaredFragment?.element,
      stateName: stateParam.name?.lexeme,
      localBindings: localCollector.elements,
    );

    _collectReturnedExpressions(builderExpr.body).forEach(analyzer.inspect);
  }

  static List<Expression> _collectReturnedExpressions(FunctionBody body) {
    if (body is ExpressionFunctionBody) {
      return [body.expression];
    }
    if (body is BlockFunctionBody) {
      final collector = _ReturnCollector();
      body.block.accept(collector);
      return collector.expressions;
    }
    return const [];
  }
}

class _ReturnCollector extends RecursiveAstVisitor<void> {
  final List<Expression> expressions = [];

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Do not collect return statements belonging to nested closures.
  }

  @override
  void visitReturnStatement(ReturnStatement node) {
    final expr = node.expression;
    if (expr != null) {
      expressions.add(expr);
    }
    super.visitReturnStatement(node);
  }
}

Expression _unwrapParens(Expression expression) {
  var current = expression;
  while (current is ParenthesizedExpression) {
    current = current.expression;
  }
  return current;
}

class _LocalBindingsCollector extends RecursiveAstVisitor<void> {
  final Set<Element> elements = {};

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Do not collect bindings declared inside nested closures; those remain
    // local to any hoisted subtree that encloses the closure.
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element is LocalVariableElement) {
      elements.add(element);
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitDeclaredVariablePattern(DeclaredVariablePattern node) {
    final element = node.declaredFragment?.element;
    if (element != null) {
      elements.add(element);
    }
    super.visitDeclaredVariablePattern(node);
  }

  @override
  void visitCatchClauseParameter(CatchClauseParameter node) {
    final element = node.declaredFragment?.element;
    if (element != null) {
      elements.add(element);
    }
    super.visitCatchClauseParameter(node);
  }

  @override
  void visitDeclaredIdentifier(DeclaredIdentifier node) {
    final element = node.declaredFragment?.element;
    if (element != null) {
      elements.add(element);
    }
    super.visitDeclaredIdentifier(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element is LocalFunctionElement) {
      elements.add(element);
    }
  }
}

class _SubtreeAnalyzer {
  new({
    required this.rule,
    required this.contextElement,
    required this.contextName,
    required this.stateElement,
    required this.stateName,
    required this.localBindings,
  });

  final PreferBuilderChild rule;
  final FormalParameterElement? contextElement;
  final String? contextName;
  final FormalParameterElement? stateElement;
  final String? stateName;
  final Set<Element> localBindings;

  void inspect(Expression expression) {
    final unwrapped = _unwrapParens(expression);
    if (unwrapped is! InstanceCreationExpression) return;
    if (unwrapped.isConst || unwrapped.inConstantContext) return;

    if (_hasComplexityAtLeastTwo(unwrapped) &&
        !_referencesStateOrReactiveContext(unwrapped)) {
      rule.reportAtNode(unwrapped.constructorName.type);
      return;
    }

    for (final arg in unwrapped.argumentList.arguments) {
      if (arg is! NamedArgument) continue;
      final name = arg.name.lexeme;
      if (name == 'child') {
        inspect(arg.argumentExpression);
      } else if (name == 'children') {
        final childrenExpr = _unwrapParens(arg.argumentExpression);
        if (childrenExpr is ListLiteral) {
          for (final element in childrenExpr.elements) {
            if (element is Expression) {
              inspect(element);
            }
          }
        }
      }
    }
  }

  bool _hasComplexityAtLeastTwo(InstanceCreationExpression node) {
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedArgument) {
        final name = arg.name.lexeme;
        if (name == 'child') {
          final childExpr = _unwrapParens(arg.argumentExpression);
          if (childExpr is! NullLiteral &&
              PreferBuilderChild._isWidgetType(childExpr.staticType)) {
            return true;
          }
        } else if (name == 'children') {
          final childrenExpr = _unwrapParens(arg.argumentExpression);
          if (childrenExpr is ListLiteral) {
            for (final element in childrenExpr.elements) {
              if (element is Expression) {
                final unwrapped = _unwrapParens(element);
                if (unwrapped is! NullLiteral &&
                    PreferBuilderChild._isWidgetType(unwrapped.staticType)) {
                  return true;
                }
              }
            }
          }
        }
      }
    }
    final nestedFinder = _NestedInstanceFinder(root: node);
    node.accept(nestedFinder);
    return nestedFinder.found;
  }

  bool _referencesStateOrReactiveContext(AstNode node) {
    final detector = _DependencyDetector(
      contextElement: contextElement,
      contextName: contextName,
      stateElement: stateElement,
      stateName: stateName,
      localBindings: localBindings,
    );
    node.accept(detector);
    return detector.found;
  }
}

class _NestedInstanceFinder extends RecursiveAstVisitor<void> {
  new({required this.root});

  final InstanceCreationExpression root;
  bool found = false;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (found) return;
    if (!identical(node, root) &&
        PreferBuilderChild._isWidgetType(node.constructorName.type.type)) {
      found = true;
      return;
    }
    super.visitInstanceCreationExpression(node);
  }
}

class _DependencyDetector extends RecursiveAstVisitor<void> {
  new({
    required this.contextElement,
    required this.contextName,
    required this.stateElement,
    required this.stateName,
    required this.localBindings,
  });

  final FormalParameterElement? contextElement;
  final String? contextName;
  final FormalParameterElement? stateElement;
  final String? stateName;
  final Set<Element> localBindings;
  bool found = false;

  bool _isFallbackName(String name) => name != '_';

  bool _matchesContext(SimpleIdentifier node) {
    final element = node.element;
    if (element != null && contextElement != null) {
      return element == contextElement;
    }
    return contextName != null &&
        _isFallbackName(contextName!) &&
        node.name == contextName;
  }

  bool _matchesState(SimpleIdentifier node) {
    final element = node.element;
    if (element != null && stateElement != null) {
      return element == stateElement;
    }
    return stateName != null &&
        _isFallbackName(stateName!) &&
        node.name == stateName;
  }

  bool _isDependentElement(Element? element) =>
      element != null &&
      (element == stateElement ||
          element == contextElement ||
          localBindings.contains(element));

  void _recordElement(Element? element) {
    if (_isDependentElement(element)) {
      found = true;
    }
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (found) return;
    final element = node.element;
    if (element != null) {
      if (_isDependentElement(element)) {
        found = true;
        return;
      }
    } else if (_matchesState(node) || _matchesContext(node)) {
      found = true;
      return;
    }
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    if (found) return;
    _recordElement(node.writeElement);
    _recordElement(node.readElement);
    if (found) return;
    super.visitAssignmentExpression(node);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    if (found) return;
    _recordElement(node.writeElement);
    _recordElement(node.readElement);
    if (found) return;
    super.visitPrefixExpression(node);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    if (found) return;
    _recordElement(node.writeElement);
    _recordElement(node.readElement);
    if (found) return;
    super.visitPostfixExpression(node);
  }

  @override
  void visitAssignedVariablePattern(AssignedVariablePattern node) {
    if (found) return;
    _recordElement(node.element);
    if (found) return;
    super.visitAssignedVariablePattern(node);
  }
}
