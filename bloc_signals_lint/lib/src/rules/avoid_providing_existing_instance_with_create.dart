import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:bloc_signals_lint/src/utils/bloc_container_utils.dart';

/// A lint rule that flags passing pre-existing variable references to
/// `BlocSignalProvider(create: ...)` instead of
/// `BlocSignalProvider.value(value: ...)`.
class AvoidProvidingExistingInstanceWithCreate extends AnalysisRule {
  /// Creates an [AvoidProvidingExistingInstanceWithCreate] lint rule.
  new()
    : super(
        name: 'avoid_providing_existing_instance_with_create',
        description:
            'Flag passing existing instance references to '
            'BlocSignalProvider(create: ...) instead of '
            'BlocSignalProvider.value(value: ...).',
      );

  /// The diagnostic code reported by this rule.
  static const LintCode code = LintCode(
    'avoid_providing_existing_instance_with_create',
    'Passing an existing instance "{0}" to BlocSignalProvider(create: ...) '
        'will cause it to be automatically closed when unmounted.',
    correctionMessage:
        'Use BlocSignalProvider.value(value: ...) to provide existing '
        'instances without transferring disposal ownership.',
  );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this);
    registry
      ..addInstanceCreationExpression(this, visitor)
      ..addMethodInvocation(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  new(this.rule);

  final AvoidProvidingExistingInstanceWithCreate rule;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final staticType = node.staticType;
    if (staticType != null &&
        staticType is! InvalidType &&
        staticType is! DynamicType) {
      if (!BlocContainerUtils.isBlocSignalProviderType(staticType)) return;
    } else {
      final rawName = node.constructorName.type
          .toSource()
          .split('<')
          .first
          .trim()
          .split('.')
          .last;
      if (rawName != 'BlocSignalProvider') return;
    }

    if (node.constructorName.name?.name == 'value') return;
    _checkArgumentList(node.argumentList);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target != null) return;
    if (node.methodName.name != 'BlocSignalProvider') return;
    _checkArgumentList(node.argumentList);
  }

  void _checkArgumentList(ArgumentList argumentList) {
    for (final arg in argumentList.arguments) {
      if (arg is NamedArgument && arg.name.lexeme == 'create') {
        final expression = arg.argumentExpression;
        if (expression is! FunctionExpression) continue;

        final body = expression.body;
        final returnedExprs = <Expression>[];
        if (body is ExpressionFunctionBody) {
          returnedExprs.add(body.expression);
        } else if (body is BlockFunctionBody) {
          body.block.accept(_ReturnCollector(returnedExprs));
        }

        for (final returnedExpr in returnedExprs) {
          if (!_isFreshExpression(returnedExpr, body, <Element>{})) {
            rule.reportAtNode(
              returnedExpr,
              arguments: [returnedExpr.toSource()],
            );
          }
        }
      }
    }
  }

  static Expression _unwrapExpr(Expression expr) {
    var current = expr;
    while (true) {
      if (current is ParenthesizedExpression) {
        current = current.expression;
      } else if (current is CascadeExpression) {
        current = current.target;
      } else {
        return current;
      }
    }
  }

  bool _isFreshExpression(
    Expression expr,
    FunctionBody closureBody,
    Set<Element> visited,
  ) {
    final unwrapped = _unwrapExpr(expr);
    if (unwrapped is InstanceCreationExpression) return true;
    if (unwrapped is PropertyAccess || unwrapped is PrefixedIdentifier) {
      return false;
    }
    if (unwrapped is SimpleIdentifier) {
      final element = unwrapped.element;
      if (element is! LocalVariableElement) return false;
      if (!visited.add(element)) return false;

      try {
        final tracker = _LocalVarTracker(element);
        closureBody.accept(tracker);
        if (tracker.declaration == null) return false;

        final initializer = tracker.declaration!.initializer;
        if (initializer != null &&
            !_isFreshExpression(initializer, closureBody, visited)) {
          return false;
        }

        for (final assigned in tracker.assignments) {
          if (!_isFreshExpression(assigned, closureBody, visited)) {
            return false;
          }
        }
        return true;
      } finally {
        visited.remove(element);
      }
    }
    return true;
  }
}

class _ReturnCollector extends RecursiveAstVisitor<void> {
  new(this.returns);

  final List<Expression> returns;

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Do not descend into nested closures.
  }

  @override
  void visitReturnStatement(ReturnStatement node) {
    final expr = node.expression;
    if (expr != null) returns.add(expr);
    super.visitReturnStatement(node);
  }
}

class _LocalVarTracker extends RecursiveAstVisitor<void> {
  new(this.target);

  final LocalVariableElement target;
  VariableDeclaration? declaration;
  final List<Expression> assignments = <Expression>[];

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Do not descend into nested closures.
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    if (node.declaredFragment?.element == target) {
      declaration = node;
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final lhs = node.leftHandSide;
    if (lhs is SimpleIdentifier && lhs.element == target) {
      assignments.add(node.rightHandSide);
    }
    super.visitAssignmentExpression(node);
  }
}
