import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:bloc_signals_lint/src/utils/bloc_container_utils.dart';

/// A lint rule that flags multiple synchronous `emit()` calls occurring along
/// the same linear control-flow path without an intervening `await`.
///
/// In BlocSignal, state updates propagate synchronously in frame 0. Multiple
/// synchronous emissions leak transient intermediate states.
class AvoidMultipleSynchronousEmits extends AnalysisRule {
  /// Creates an [AvoidMultipleSynchronousEmits] lint rule.
  new()
    : super(
        name: 'avoid_multiple_synchronous_emits',
        description:
            'Flag multiple synchronous emit() calls along the same linear '
            'execution path without an intervening await.',
      );

  /// The diagnostic code reported by this rule.
  static const LintCode code = LintCode(
    'avoid_multiple_synchronous_emits',
    'Multiple synchronous `emit()` calls detected along the same '
        'execution path.',
    correctionMessage:
        'Consolidate into a single atomic state transition to prevent '
        'intermediate state leakage.',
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
      ..addClassDeclaration(this, visitor)
      ..addMixinDeclaration(this, visitor);
  }

  void _reportViolations(List<AstNode> violations) {
    for (final violation in violations) {
      if (violation is MethodInvocation) {
        reportAtNode(violation.methodName);
      } else if (violation is FunctionExpressionInvocation) {
        reportAtNode(violation.function);
      }
    }
  }

  /// Identifies all AST nodes in [classNode] representing a secondary or
  /// subsequent synchronous state emission along the same linear path.
  static List<AstNode> findViolations(ClassDeclaration classNode) {
    return switch (classNode.body) {
      EmptyClassBody() => const [],
      BlockClassBody(:final members) => _findMemberViolations(members),
    };
  }

  /// Identifies all AST nodes in [mixinNode] representing a secondary or
  /// subsequent synchronous state emission along the same linear path.
  static List<AstNode> findMixinViolations(MixinDeclaration mixinNode) {
    return switch (mixinNode.body) {
      EmptyClassBody() => const [],
      BlockClassBody(:final members) => _findMemberViolations(members),
    };
  }

  static List<AstNode> _findMemberViolations(NodeList<ClassMember> members) {
    final emittingMethods = _findSynchronousEmittingMethods(members);
    final violations = <AstNode>[];
    final reported = <AstNode>{};

    void recordViolation(AstNode node) {
      if (reported.add(node)) {
        violations.add(node);
      }
    }

    for (final member in members) {
      if (member is MethodDeclaration) {
        _analyzeFunctionBody(member.body, emittingMethods, recordViolation);
      } else if (member is ConstructorDeclaration) {
        _analyzeFunctionBody(member.body, emittingMethods, recordViolation);
      } else if (member is PrimaryConstructorBody) {
        _analyzeFunctionBody(member.body, emittingMethods, recordViolation);
      }
    }

    // Also analyze any nested closures independently
    final visitor = _ClosureVisitor((closure) {
      _analyzeFunctionBody(closure.body, emittingMethods, recordViolation);
    });
    for (final member in members) {
      member.accept(visitor);
    }

    return violations;
  }

  static Set<String> _findSynchronousEmittingMethods(
    NodeList<ClassMember> members,
  ) {
    final emittingMethods = <String>{};

    var changed = true;
    while (changed) {
      changed = false;
      for (final method in members.whereType<MethodDeclaration>()) {
        final name = method.name.lexeme;
        if (!emittingMethods.contains(name)) {
          if (_doesBodyEmitSynchronously(method.body, emittingMethods)) {
            emittingMethods.add(name);
            changed = true;
          }
        }
      }
    }

    return emittingMethods;
  }

  static bool _doesBodyEmitSynchronously(
    FunctionBody body,
    Set<String> emittingMethods,
  ) {
    if (body is ExpressionFunctionBody) {
      return _expressionEmitsSynchronously(body.expression, emittingMethods);
    }
    if (body is! BlockFunctionBody) return false;

    for (final stmt in body.block.statements) {
      var awaited = false;
      var emitted = false;
      stmt.accept(
        _LinearAstVisitor(
          // onAwait flips awaited = true so subsequent sibling emit() calls
          // visited in the same statement are ignored by the !awaited guard in
          // onEmit.
          onAwait: () => awaited = true,
          onEmit: (node) {
            if (!awaited && _isEmitOrHelper(node, emittingMethods)) {
              emitted = true;
            }
          },
        ),
      );
      if (emitted) return true;
      if (awaited) return false;
    }
    return false;
  }

  static bool _expressionEmitsSynchronously(
    Expression expr,
    Set<String> emittingMethods,
  ) => _analyzeExpressionSyncStatus(expr, emittingMethods).emits;

  static ({bool emits, bool awaited}) _analyzeExpressionSyncStatus(
    Expression expr,
    Set<String> emittingMethods,
  ) {
    var awaited = false;
    var emits = false;
    expr.accept(
      _LinearAstVisitor(
        // onAwait flips awaited = true so subsequent sibling emit() calls
        // visited in the same expression are ignored by the !awaited guard in
        // onEmit.
        onAwait: () => awaited = true,
        onEmit: (node) {
          if (!awaited && _isEmitOrHelper(node, emittingMethods)) {
            emits = true;
          }
        },
        onConditional: (condExpr) {
          if (awaited) return;
          final head = _analyzeExpressionSyncStatus(
            condExpr.condition,
            emittingMethods,
          );
          if (head.emits) {
            emits = true;
          }
          if (head.awaited) {
            awaited = true;
            return;
          }
          final thenStatus = _analyzeExpressionSyncStatus(
            condExpr.thenExpression,
            emittingMethods,
          );
          final elseStatus = _analyzeExpressionSyncStatus(
            condExpr.elseExpression,
            emittingMethods,
          );
          if (thenStatus.emits || elseStatus.emits) {
            emits = true;
          }
          if (thenStatus.awaited && elseStatus.awaited) {
            awaited = true;
          }
        },
        onSwitchExpression: (switchExpr) {
          if (awaited) return;
          final head = _analyzeExpressionSyncStatus(
            switchExpr.expression,
            emittingMethods,
          );
          if (head.emits) {
            emits = true;
          }
          if (head.awaited) {
            awaited = true;
            return;
          }
          var allArmsAwaited = switchExpr.cases.isNotEmpty;
          for (final c in switchExpr.cases) {
            var caseAwaited = false;
            final whenExpr = c.guardedPattern.whenClause?.expression;
            if (whenExpr != null) {
              final whenStatus = _analyzeExpressionSyncStatus(
                whenExpr,
                emittingMethods,
              );
              if (whenStatus.emits) {
                emits = true;
              }
              if (whenStatus.awaited) {
                caseAwaited = true;
              }
            }
            if (!caseAwaited) {
              final caseStatus = _analyzeExpressionSyncStatus(
                c.expression,
                emittingMethods,
              );
              if (caseStatus.emits) {
                emits = true;
              }
              if (caseStatus.awaited) {
                caseAwaited = true;
              }
            }
            if (!caseAwaited) {
              allArmsAwaited = false;
            }
          }
          if (allArmsAwaited) {
            awaited = true;
          }
        },
      ),
    );
    return (emits: emits, awaited: awaited);
  }

  static bool _isEmitOrHelper(AstNode node, Set<String> emittingMethods) {
    if (node is MethodInvocation) {
      final name = node.methodName.name;
      final target = node.realTarget;
      final isThisOrImplicit = target == null || target is ThisExpression;
      if (!isThisOrImplicit) return false;

      return name == 'emit' || emittingMethods.contains(name);
    }
    if (node is FunctionExpressionInvocation) {
      final function = node.function;
      if (function is SimpleIdentifier) {
        final name = function.name;
        return name == 'emit' || emittingMethods.contains(name);
      }
    }
    return false;
  }

  static void _analyzeFunctionBody(
    FunctionBody body,
    Set<String> emittingMethods,
    void Function(AstNode node) onViolation,
  ) {
    if (body is BlockFunctionBody) {
      _analyzeStatements(
        body.block.statements,
        [_PathState()],
        emittingMethods,
        onViolation,
      );
    } else if (body is ExpressionFunctionBody) {
      _evaluateExpression(
        body.expression,
        [_PathState()],
        emittingMethods,
        onViolation,
      );
    }
  }

  static List<_PathState> _analyzeStatements(
    List<Statement> statements,
    List<_PathState> incomingPaths,
    Set<String> emittingMethods,
    void Function(AstNode node) onViolation,
  ) {
    var currentPaths = incomingPaths;

    for (final stmt in statements) {
      final active = currentPaths.where((p) => !p.isTerminated).toList();
      if (active.isEmpty) break;

      final terminated = currentPaths.where((p) => p.isTerminated).toList();
      final afterStmt = _analyzeStatement(
        stmt,
        active,
        emittingMethods,
        onViolation,
      );
      currentPaths = _deduplicatePaths([...terminated, ...afterStmt]);
    }

    return currentPaths;
  }

  static List<_PathState> _deduplicatePaths(List<_PathState> paths) {
    if (paths.length <= 1) return paths;
    return paths.toSet().toList();
  }

  static List<_PathState> _analyzeStatement(
    Statement stmt,
    List<_PathState> incomingPaths,
    Set<String> emittingMethods,
    void Function(AstNode node) onViolation,
  ) {
    if (stmt is Block) {
      return _analyzeStatements(
        stmt.statements,
        incomingPaths,
        emittingMethods,
        onViolation,
      );
    }

    if (stmt is IfStatement) {
      // Evaluate condition expression
      _evaluateExpression(
        stmt.expression,
        incomingPaths,
        emittingMethods,
        onViolation,
      );

      final active = incomingPaths.where((p) => !p.isTerminated).toList();
      if (active.isEmpty) return incomingPaths;

      final thenInput = active.map((p) => p.clone()).toList();
      final afterThen = _analyzeStatement(
        stmt.thenStatement,
        thenInput,
        emittingMethods,
        onViolation,
      );

      final elseStatement = stmt.elseStatement;
      List<_PathState> afterElse;
      if (elseStatement != null) {
        final elseInput = active.map((p) => p.clone()).toList();
        afterElse = _analyzeStatement(
          elseStatement,
          elseInput,
          emittingMethods,
          onViolation,
        );
      } else {
        // Condition was false, so execution continues along current state
        afterElse = active.map((p) => p.clone()).toList();
      }

      return _deduplicatePaths([...afterThen, ...afterElse]);
    }

    if (stmt is TryStatement) {
      final active = incomingPaths.where((p) => !p.isTerminated).toList();
      final afterTry = _analyzeStatement(
        stmt.body,
        active.map((p) => p.clone()).toList(),
        emittingMethods,
        onViolation,
      );

      // A `catch` clause is reached either by a synchronous throw before the
      // `try` body's first suspension, or by an `await` that failed. When the
      // body contains an `await`, the clause is treated as coming after a
      // suspension boundary: emissions that happened before the `try` are not
      // on its linear path (the rule's contract is "no intervening await").
      // Bodies without an `await` keep the pre-`try` emission state, so a
      // genuinely synchronous double emission is still reported.
      final catchInputPaths = _catchInputPaths(active, stmt.body);

      final catchPaths = <_PathState>[];
      for (final catchClause in stmt.catchClauses) {
        final afterCatch = _analyzeStatement(
          catchClause.body,
          catchInputPaths.map((p) => p.clone()).toList(),
          emittingMethods,
          onViolation,
        );
        catchPaths.addAll(afterCatch);
      }

      var merged = _deduplicatePaths([...afterTry, ...catchPaths]);
      final finallyBlock = stmt.finallyBlock;
      if (finallyBlock != null) {
        merged = _analyzeStatement(
          finallyBlock,
          merged,
          emittingMethods,
          onViolation,
        );
      }
      return merged;
    }

    if (stmt is SwitchStatement) {
      _evaluateExpression(
        stmt.expression,
        incomingPaths,
        emittingMethods,
        onViolation,
      );

      final active = incomingPaths.where((p) => !p.isTerminated).toList();
      if (active.isEmpty) return incomingPaths;

      final labeledMembers = <String, SwitchMember>{};
      for (final member in stmt.members) {
        for (final label in member.labels) {
          labeledMembers[label.name.lexeme] = member;
        }
      }

      final casePaths = <_PathState>[];
      var hasDefault = false;

      for (final member in stmt.members) {
        if (member is SwitchDefault) {
          hasDefault = true;
        }
        final memberInput = active.map((p) => p.clone()).toList();
        var afterMember = _analyzeStatements(
          member.statements,
          memberInput,
          emittingMethods,
          onViolation,
        );

        var remainingHops = stmt.members.length;
        while (remainingHops > 0 &&
            afterMember.any(
              (p) =>
                  p.isContinued && labeledMembers.containsKey(p.continueLabel),
            )) {
          remainingHops--;
          final nextAfterMember = <_PathState>[];
          for (final path in afterMember) {
            final label = path.continueLabel;
            if (path.isContinued &&
                label != null &&
                labeledMembers.containsKey(label)) {
              final targetMember = labeledMembers[label]!;
              path
                ..isContinued = false
                ..isTerminated = false
                ..continueLabel = null;
              nextAfterMember.addAll(
                _analyzeStatements(
                  targetMember.statements,
                  [path],
                  emittingMethods,
                  onViolation,
                ),
              );
            } else {
              nextAfterMember.add(path);
            }
          }
          afterMember = _deduplicatePaths(nextAfterMember);
        }

        for (final path in afterMember) {
          if (path.isBroken) {
            path
              ..isBroken = false
              ..isTerminated = false;
          }
        }
        casePaths.addAll(afterMember);
      }

      if (!hasDefault) {
        casePaths.addAll(active.map((p) => p.clone()));
      }

      return _deduplicatePaths(casePaths);
    }

    if (stmt is BreakStatement) {
      for (final path in incomingPaths) {
        path
          ..isTerminated = true
          ..isBroken = true;
      }
      return incomingPaths;
    }

    if (stmt is ContinueStatement) {
      final labelName = stmt.label?.name.lexeme;
      for (final path in incomingPaths) {
        path
          ..isTerminated = true
          ..isContinued = true
          ..continueLabel = labelName;
      }
      return incomingPaths;
    }

    if (stmt is ForStatement || stmt is WhileStatement || stmt is DoStatement) {
      final isAwaitFor = stmt is ForStatement && stmt.awaitKeyword != null;
      final Statement body;
      if (stmt is ForStatement) {
        final parts = stmt.forLoopParts;
        if (parts is ForEachParts) {
          _evaluateExpression(
            parts.iterable,
            incomingPaths,
            emittingMethods,
            onViolation,
          );
        }
        body = stmt.body;
      } else if (stmt is WhileStatement) {
        body = stmt.body;
      } else {
        body = (stmt as DoStatement).body;
      }

      // For `await for`, `await stream.moveNext()` suspends before the first
      // iteration, so non-terminated paths enter the body with hasEmitted
      // cleared.
      final hasActiveIncoming = incomingPaths.any((p) => !p.isTerminated);
      final loopEntryPaths = _deduplicatePaths(
        incomingPaths.map((p) {
          final clone = p.clone();
          if (isAwaitFor && !clone.isTerminated) {
            clone.hasEmitted = false;
          }
          return clone;
        }).toList(),
      );

      // Simulate iteration 1
      final afterIter1 = _analyzeStatement(
        body,
        loopEntryPaths,
        emittingMethods,
        onViolation,
      );

      for (final path in afterIter1) {
        if (path.isContinued) {
          path
            ..isContinued = false
            ..isTerminated = false
            ..continueLabel = null;
        }
      }

      // Simulate iteration 2 to catch loops repeating synchronous emits.
      // Only paths that neither terminated (for example return) nor broke
      // (break) will execute a second iteration.
      final activeIter1 = _deduplicatePaths(
        afterIter1.where((p) => !p.isTerminated && !p.isBroken).map((p) {
          final clone = p.clone();
          if (isAwaitFor) {
            clone.hasEmitted = false;
          }
          return clone;
        }).toList(),
      );
      if (activeIter1.isNotEmpty) {
        _analyzeStatement(body, activeIter1, emittingMethods, onViolation);
      }

      for (final path in afterIter1) {
        if (path.isBroken) {
          path
            ..isBroken = false
            ..isTerminated = false;
        } else if (isAwaitFor && !path.isTerminated) {
          // Normal or `continue` loop exit awaits `moveNext()`, clearing
          // prior synchronous emission state.
          path.hasEmitted = false;
        }
      }

      if (isAwaitFor && hasActiveIncoming) {
        afterIter1.add(_PathState());
      }

      return _deduplicatePaths(afterIter1);
    }

    if (stmt is ReturnStatement) {
      final expr = stmt.expression;
      if (expr != null) {
        _evaluateExpression(expr, incomingPaths, emittingMethods, onViolation);
      }
      for (final path in incomingPaths) {
        path.isTerminated = true;
      }
      return incomingPaths;
    }

    if (stmt is ExpressionStatement) {
      final expr = stmt.expression;
      if (expr is ThrowExpression || expr is RethrowExpression) {
        _evaluateExpression(expr, incomingPaths, emittingMethods, onViolation);
        for (final path in incomingPaths) {
          path.isTerminated = true;
        }
        return incomingPaths;
      }
      _evaluateExpression(expr, incomingPaths, emittingMethods, onViolation);
      return incomingPaths;
    }

    if (stmt is VariableDeclarationStatement) {
      for (final variable in stmt.variables.variables) {
        final init = variable.initializer;
        if (init != null) {
          _evaluateExpression(
            init,
            incomingPaths,
            emittingMethods,
            onViolation,
          );
        }
      }
      return incomingPaths;
    }

    return incomingPaths;
  }

  /// Computes the path states a `catch` clause starts from.
  ///
  /// A clause is reached either by a synchronous throw before the `try` body's
  /// first suspension, or by an `await` that failed. When [body] contains an
  /// `await` (outside nested closures), the clause is treated as coming after a
  /// suspension boundary, so the emission flag is cleared. A body without an
  /// `await` keeps the pre-`try` state, so a genuinely synchronous double
  /// emission is still reported.
  static List<_PathState> _catchInputPaths(
    List<_PathState> incoming,
    Statement body,
  ) {
    final separatedByAwait = _containsAwait(body);
    return incoming.map((path) {
      final clone = path.clone();
      if (separatedByAwait) {
        clone.hasEmitted = false;
      }
      return clone;
    }).toList();
  }

  static bool _containsAwait(Statement body) {
    var found = false;
    body.accept(_AwaitDetector(() => found = true));
    return found;
  }

  static void _evaluateExpression(
    Expression expr,
    List<_PathState> paths,
    Set<String> emittingMethods,
    void Function(AstNode node) onViolation,
  ) {
    expr.accept(
      _LinearAstVisitor(
        onAwait: () {
          for (final path in paths.where((p) => !p.isTerminated)) {
            path.hasEmitted = false;
          }
        },
        onEmit: (node) {
          if (_isEmitOrHelper(node, emittingMethods)) {
            for (final path in paths.where((p) => !p.isTerminated)) {
              if (path.hasEmitted) {
                onViolation(node);
              } else {
                path.hasEmitted = true;
              }
            }
          }
        },
        onConditional: (condExpr) {
          _evaluateExpression(
            condExpr.condition,
            paths,
            emittingMethods,
            onViolation,
          );
          final active = paths.where((p) => !p.isTerminated).toList();
          if (active.isNotEmpty) {
            final thenInput = active.map((p) => p.clone()).toList();
            _evaluateExpression(
              condExpr.thenExpression,
              thenInput,
              emittingMethods,
              onViolation,
            );
            final elseInput = active.map((p) => p.clone()).toList();
            _evaluateExpression(
              condExpr.elseExpression,
              elseInput,
              emittingMethods,
              onViolation,
            );
            paths
              ..clear()
              ..addAll(_deduplicatePaths([...thenInput, ...elseInput]));
          }
        },
        onSwitchExpression: (switchExpr) {
          _evaluateExpression(
            switchExpr.expression,
            paths,
            emittingMethods,
            onViolation,
          );
          final active = paths.where((p) => !p.isTerminated).toList();
          if (active.isNotEmpty && switchExpr.cases.isNotEmpty) {
            final terminated = paths.where((p) => p.isTerminated).toList();
            final caseOutputs = <_PathState>[];
            for (final switchCase in switchExpr.cases) {
              final casePaths = active.map((p) => p.clone()).toList();
              final whenExpr = switchCase.guardedPattern.whenClause?.expression;
              if (whenExpr != null) {
                _evaluateExpression(
                  whenExpr,
                  casePaths,
                  emittingMethods,
                  onViolation,
                );
              }
              _evaluateExpression(
                switchCase.expression,
                casePaths,
                emittingMethods,
                onViolation,
              );
              caseOutputs.addAll(casePaths);
            }
            paths
              ..clear()
              ..addAll(_deduplicatePaths([...terminated, ...caseOutputs]));
          }
        },
      ),
    );
  }
}

class _PathState {
  new({
    this.hasEmitted = false,
    this.isTerminated = false,
    this.isBroken = false,
    this.isContinued = false,
    this.continueLabel,
  });

  bool hasEmitted;
  bool isTerminated;
  bool isBroken;
  bool isContinued;
  String? continueLabel;

  _PathState clone() => _PathState(
    hasEmitted: hasEmitted,
    isTerminated: isTerminated,
    isBroken: isBroken,
    isContinued: isContinued,
    continueLabel: continueLabel,
  );

  @override
  // Used strictly for ephemeral Set<_PathState> snapshots at join points.
  // ignore: avoid_equals_and_hash_code_on_mutable_classes
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _PathState &&
          hasEmitted == other.hasEmitted &&
          isTerminated == other.isTerminated &&
          isBroken == other.isBroken &&
          isContinued == other.isContinued &&
          continueLabel == other.continueLabel;

  @override
  // Used strictly for ephemeral Set<_PathState> snapshots at join points.
  // ignore: avoid_equals_and_hash_code_on_mutable_classes
  int get hashCode => Object.hash(
    hasEmitted,
    isTerminated,
    isBroken,
    isContinued,
    continueLabel,
  );
}

/// Detects an `await` on the enclosing execution path, ignoring nested
/// closures (their awaits do not suspend the path being analysed).
class _AwaitDetector extends RecursiveAstVisitor<void> {
  new(this.onAwait);

  final void Function() onAwait;

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Awaits inside a nested closure do not suspend the enclosing path.
    return;
  }

  @override
  void visitAwaitExpression(AwaitExpression node) {
    onAwait();
  }

  @override
  void visitForStatement(ForStatement node) {
    if (node.awaitKeyword != null) {
      onAwait();
      return;
    }
    super.visitForStatement(node);
  }
}

class _ClosureVisitor extends RecursiveAstVisitor<void> {
  new(this.onClosure);

  final void Function(FunctionExpression closure) onClosure;

  @override
  void visitFunctionExpression(FunctionExpression node) {
    onClosure(node);
    super.visitFunctionExpression(node);
  }
}

class _LinearAstVisitor extends RecursiveAstVisitor<void> {
  new({
    required this.onAwait,
    required this.onEmit,
    this.onConditional,
    this.onSwitchExpression,
  });

  final void Function() onAwait;
  final void Function(AstNode node) onEmit;
  final void Function(ConditionalExpression node)? onConditional;
  final void Function(SwitchExpression node)? onSwitchExpression;

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Never descend into nested closures during linear synchronous path
    // traversal.
    return;
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    if (onConditional != null) {
      onConditional!(node);
    } else {
      super.visitConditionalExpression(node);
    }
  }

  @override
  void visitSwitchExpression(SwitchExpression node) {
    if (onSwitchExpression != null) {
      onSwitchExpression!(node);
    } else {
      super.visitSwitchExpression(node);
    }
  }

  @override
  void visitAwaitExpression(AwaitExpression node) {
    node.expression.accept(this);
    onAwait();
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    node.target?.accept(this);
    node.argumentList.accept(this);
    onEmit(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    node.function.accept(this);
    node.argumentList.accept(this);
    onEmit(node);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  new(this.rule);

  final AvoidMultipleSynchronousEmits rule;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if (!BlocContainerUtils.isBlocContainerDeclaration(node)) return;
    rule._reportViolations(AvoidMultipleSynchronousEmits.findViolations(node));
  }

  @override
  void visitMixinDeclaration(MixinDeclaration node) {
    if (!BlocContainerUtils.isBlocContainerDeclaration(node)) return;
    rule._reportViolations(
      AvoidMultipleSynchronousEmits.findMixinViolations(node),
    );
  }
}
