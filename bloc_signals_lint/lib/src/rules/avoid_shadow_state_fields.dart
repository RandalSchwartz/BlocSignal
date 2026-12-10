import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:bloc_signals_lint/src/utils/bloc_container_utils.dart';
import 'package:bloc_signals_lint/src/utils/type_checker.dart';

/// A lint rule that flags mutable or writable `Signal` fields declared
/// directly inside `BlocSignal` or `CubitSignal` containers and mixins.
///
/// Storing canonical state in mutable fields or writable `Signal`s outside
/// `StateType` creates shadow state that bypasses `emit()`, `onChange()`,
/// replay history, hydration, and observers.
///
/// **Bad:**
/// ```dart
/// class CatalogCubit extends CubitSignal<CatalogState> {
///   CatalogCubit() : super(initialState: const CatalogState());
///
///   String? _selectedCategory;
///   final count = signal(0);
/// }
/// ```
///
/// **Good:**
/// ```dart
/// class CatalogCubit extends CubitSignal<CatalogState> {
///   CatalogCubit(this._repo) : super(initialState: const CatalogState());
///
///   final CatalogRepository _repo;
///   late final hasSelection = computed(() => value.selectedCategory != null);
/// }
/// ```
class AvoidShadowStateFields extends AnalysisRule {
  /// Creates an [AvoidShadowStateFields] lint rule.
  new()
    : super(
        name: 'avoid_shadow_state_fields',
        description:
            'Disallow mutable fields and writable Signal fields inside '
            'BlocSignal or CubitSignal containers.',
      );

  /// The diagnostic code reported by this rule.
  static const LintCode code = LintCode(
    'avoid_shadow_state_fields',
    'Avoid declaring shadow state field "{0}" inside a BlocSignal or '
        'CubitSignal container.',
    correctionMessage:
        'Move canonical state into the container StateType via emit(), or '
        'derive slices using "late final ... = computed(...)".',
  );

  static const _signalCheckers = [
    TypeChecker.fromName('Signal', packageName: 'preact_signals'),
    TypeChecker.fromName('Signal', packageName: 'signals_core'),
    TypeChecker.fromName('Signal', packageName: 'signals'),
    TypeChecker.fromName('Signal', packageName: 'signals_flutter'),
    TypeChecker.fromName('Signal', packageName: 'bloc_signals'),
  ];

  static const _readonlySignalCheckers = [
    TypeChecker.fromName('ReadonlySignal', packageName: 'preact_signals'),
    TypeChecker.fromName('ReadonlySignal', packageName: 'signals_core'),
    TypeChecker.fromName('ReadonlySignal', packageName: 'signals'),
    TypeChecker.fromName('ReadonlySignal', packageName: 'signals_flutter'),
    TypeChecker.fromName('ReadonlySignal', packageName: 'bloc_signals'),
  ];

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this);
    registry
      ..addClassDeclaration(this, visitor)
      ..addFieldDeclaration(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  new(this.rule);

  final AvoidShadowStateFields rule;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if (!BlocContainerUtils.isBlocContainerDeclaration(node)) {
      return;
    }

    final namePart = node.namePart;
    if (namePart is! PrimaryConstructorDeclaration) {
      return;
    }

    for (final param in namePart.formalParameters.parameters) {
      if (param is! RegularFormalParameter) continue;
      if (param.varKeyword == null && !param.isFinal) continue;

      if (param.name case final nameToken?) {
        if (param.varKeyword != null ||
            _isWritableSignal(
              declaredType: param.declaredFragment?.element.type,
              initializer: param.defaultClause?.value,
            )) {
          rule.reportAtToken(nameToken, arguments: [nameToken.lexeme]);
        }
      }
    }
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (node.isStatic ||
        node.fields.isConst ||
        node.abstractKeyword != null ||
        node.externalKeyword != null) {
      return;
    }

    final container = BlocContainerUtils.nearestContainerDeclaration(node);
    if (container == null ||
        !BlocContainerUtils.isBlocContainerDeclaration(container)) {
      return;
    }

    if (!node.fields.isFinal) {
      for (final variable in node.fields.variables) {
        rule.reportAtToken(variable.name, arguments: [variable.name.lexeme]);
      }
      return;
    }

    for (final variable in node.fields.variables) {
      if (_isWritableSignal(
        declaredType: variable.declaredFragment?.element.type,
        initializer: variable.initializer,
      )) {
        rule.reportAtToken(variable.name, arguments: [variable.name.lexeme]);
      }
    }
  }

  bool _isWritableSignal({
    required DartType? declaredType,
    required Expression? initializer,
  }) {
    final initializerType = initializer?.staticType;

    if (_isSignalType(declaredType) || _isSignalType(initializerType)) {
      return true;
    }

    if (initializer == null || !_isUnresolved(initializerType)) {
      return false;
    }

    if (!_canHoldSignal(declaredType)) {
      return false;
    }

    return _isSignalInitializerFallback(initializer);
  }

  bool _isSignalType(DartType? type) {
    if (_isUnresolved(type)) return false;
    return AvoidShadowStateFields._signalCheckers.any(
      (checker) => checker.isAssignableFromType(type!),
    );
  }

  bool _canHoldSignal(DartType? declaredType) {
    if (declaredType == null || _isUnresolved(declaredType)) return true;
    if (declaredType is InterfaceType) {
      final element = declaredType.element;
      if (element is ClassElement && element.isDartCoreObject) {
        return true;
      }
    }
    return AvoidShadowStateFields._readonlySignalCheckers.any(
      (checker) => checker.isExactlyType(declaredType),
    );
  }

  bool _isUnresolved(DartType? type) {
    return type == null || type is DynamicType || type is InvalidType;
  }

  bool _isSignalInitializerFallback(Expression initializer) {
    if (initializer is MethodInvocation) {
      final target = initializer.target;
      if (target != null &&
          (target is! SimpleIdentifier || target.element is! PrefixElement)) {
        return false;
      }
      final name = initializer.methodName.name;
      return name == 'signal' || name == 'Signal';
    }
    if (initializer is InstanceCreationExpression) {
      final name = initializer.constructorName.type
          .toSource()
          .split('<')
          .first
          .trim()
          .split('.')
          .last;
      return name == 'Signal';
    }
    return false;
  }
}
