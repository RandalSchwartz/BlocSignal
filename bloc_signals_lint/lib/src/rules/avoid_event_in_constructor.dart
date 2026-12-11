import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';
import 'package:bloc_signals_lint/src/utils/bloc_container_utils.dart';

/// A lint rule that flags dispatching events (`add`), emitting states (`emit`),
/// or calling `Future`-returning async initialization helpers directly inside a
/// `BlocSignal` or `CubitSignal` constructor.
///
/// Constructors should remain pure and synchronous. Dispatching events or
/// starting async work in a constructor can trigger premature side effects or
/// be deferred unexpectedly when `BlocSignalProvider` defaults to `lazy: true`.
///
/// **Bad:**
/// ```dart
/// class UserBloc extends BlocSignal<UserEvent, UserState> {
///   UserBloc() : super(initialState: const UserState.initial()) {
///     on<LoadUser>(_onLoad);
///     add(const LoadUser());
///   }
/// }
/// ```
///
/// **Good:**
/// ```dart
/// class UserBloc extends BlocSignal<UserEvent, UserState> {
///   UserBloc() : super(initialState: const UserState.initial()) {
///     on<LoadUser>(_onLoad);
///   }
/// }
///
/// // Dispatch at the provider or route lifecycle boundary:
/// BlocSignalProvider(
///   lazy: false,
///   create: (_) => UserBloc()..add(const LoadUser()),
///   child: const UserView(),
/// )
/// ```
class AvoidEventInConstructor extends AnalysisRule {
  /// Creates an [AvoidEventInConstructor] lint rule.
  new()
    : super(
        name: 'avoid_event_in_constructor',
        description:
            'Avoid calling add(), emit(), or async initialization helpers '
            'directly inside BlocSignal or CubitSignal constructors.',
      );

  /// The diagnostic code reported by this rule.
  static const LintCode code = LintCode(
    'avoid_event_in_constructor',
    'Avoid dispatching events, emitting state, or calling async helpers '
        'directly in a BlocSignal or CubitSignal constructor.',
    correctionMessage:
        'BlocSignalProvider defaults to lazy: true, which defers constructor '
        'side effects until first read. Remove this call from the constructor '
        'and dispatch at the BlocSignalProvider(lazy: false, create: (_) => '
        'MyBloc()..add(...)) or route/widget lifecycle boundary.',
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addClassDeclaration(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  new(this.rule);

  final AvoidEventInConstructor rule;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if (!BlocContainerUtils.isBlocContainerDeclaration(node)) {
      return;
    }

    final body = node.body;
    if (body is! BlockClassBody) {
      return;
    }

    final isBlocSignalHost = BlocContainerUtils.isBlocSignalHost(node);
    final bodyVisitor = _ConstructorBodyVisitor(
      rule,
      isBlocSignalHost: isBlocSignalHost,
    );
    for (final member in body.members) {
      if (member is ConstructorDeclaration) {
        if (member.factoryKeyword != null) continue;
        if (member.initializers.any(
          (init) => init is RedirectingConstructorInvocation,
        )) {
          continue;
        }
        member.body.accept(bodyVisitor);
      } else if (member is PrimaryConstructorBody) {
        member.body.accept(bodyVisitor);
      }
    }
  }
}

class _ConstructorBodyVisitor extends RecursiveAstVisitor<void> {
  new(this.rule, {required this.isBlocSignalHost});

  final AvoidEventInConstructor rule;
  final bool isBlocSignalHost;

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Do not descend into closures such as `on<E>((e, emit) => ...)` or
    // `effect(() { ... })`.
  }

  @override
  void visitFunctionDeclarationStatement(FunctionDeclarationStatement node) {
    // Do not descend into local helper function declarations.
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _checkMethodInvocation(node);
    super.visitMethodInvocation(node);
  }

  void _checkMethodInvocation(MethodInvocation node) {
    if (!BlocContainerUtils.isSelfOrSuperTarget(node.realTarget)) return;

    final element = node.methodName.element;
    if (element != null) {
      if (element.enclosingElement is! InterfaceElement) return;
    } else if (node.realTarget == null) {
      return;
    }

    final name = node.methodName.name;
    final isEventOrEmit = name == 'emit' || (name == 'add' && isBlocSignalHost);
    final returnType = node.staticType;
    final isAsyncHelper =
        returnType != null &&
        (returnType.isDartAsyncFuture || returnType.isDartAsyncFutureOr);
    if (isEventOrEmit || isAsyncHelper) {
      rule.reportAtNode(node.methodName);
    }
  }
}
