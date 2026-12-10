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
          //
          // Asserts are stripped in release mode, so awaits inside an
          // AssertStatement cannot suspend the helper in release builds.
          ignoreAssertAwait: true,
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

    if (stmt is LabeledStatement) {
      final labels = stmt.labels.map((l) => l.name.lexeme).toSet();
      final inner = stmt.statement;
      final afterInner =
          (inner is ForStatement ||
              inner is WhileStatement ||
              inner is DoStatement)
          ? _analyzeLoop(
              inner,
              incomingPaths,
              emittingMethods,
              onViolation,
              labels: labels,
            )
          : _analyzeStatement(
              inner,
              incomingPaths,
              emittingMethods,
              onViolation,
            );
      for (final path in afterInner) {
        if (path.isBroken && labels.contains(path.breakLabel)) {
          path
            ..isBroken = false
            ..isTerminated = false
            ..breakLabel = null;
        }
      }
      return afterInner;
    }

    if (stmt is IfStatement) {
      // Evaluate condition expression and optional pattern `when` guard.
      _evaluateExpression(
        stmt.expression,
        incomingPaths,
        emittingMethods,
        onViolation,
      );

      final active = incomingPaths.where((p) => !p.isTerminated).toList();
      if (active.isEmpty) return incomingPaths;

      final whenExpr = stmt.caseClause?.guardedPattern.whenClause?.expression;
      final List<_PathState> thenInput;
      final List<_PathState> elseBase;
      if (whenExpr != null) {
        final whenPaths = active.map((p) => p.clone()).toList();
        _evaluateExpression(whenExpr, whenPaths, emittingMethods, onViolation);
        thenInput = whenPaths;
        // Pattern match failure bypasses `whenExpr`; `whenExpr` returning
        // false enters `else` / fallthrough with `whenPaths`.
        elseBase = _deduplicatePaths(
          [...active, ...whenPaths].map((p) => p.clone()).toList(),
        );
      } else {
        thenInput = active.map((p) => p.clone()).toList();
        elseBase = active.map((p) => p.clone()).toList();
      }

      final afterThen = _analyzeStatement(
        stmt.thenStatement,
        thenInput,
        emittingMethods,
        onViolation,
      );

      final elseStatement = stmt.elseStatement;
      final List<_PathState> afterElse;
      if (elseStatement != null) {
        afterElse = _analyzeStatement(
          elseStatement,
          elseBase,
          emittingMethods,
          onViolation,
        );
      } else {
        // Condition was false, so execution continues along current state
        afterElse = elseBase;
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
        final terminatedMerged = merged.where((p) => p.isTerminated).toList();
        if (terminatedMerged.isEmpty) {
          merged = _analyzeStatement(
            finallyBlock,
            merged,
            emittingMethods,
            onViolation,
          );
        } else {
          final reportedNodes = <AstNode>{};
          void reportOnce(AstNode node) {
            if (reportedNodes.add(node)) {
              onViolation(node);
            }
          }

          final nextMerged = <_PathState>[];
          final activeMerged = merged.where((p) => !p.isTerminated).toList();
          if (activeMerged.isNotEmpty) {
            nextMerged.addAll(
              _analyzeStatement(
                finallyBlock,
                activeMerged,
                emittingMethods,
                reportOnce,
              ),
            );
          }
          for (final path in terminatedMerged) {
            final clone = path.clone()
              ..isTerminated = false
              ..isBroken = false
              ..isContinued = false
              ..breakLabel = null
              ..continueLabel = null;
            final afterFinally = _analyzeStatement(
              finallyBlock,
              [clone],
              emittingMethods,
              reportOnce,
            );
            for (final out in afterFinally) {
              if (!out.isTerminated) {
                out
                  ..isTerminated = true
                  ..isBroken = path.isBroken
                  ..isContinued = path.isContinued
                  ..breakLabel = path.breakLabel
                  ..continueLabel = path.continueLabel;
              }
              nextMerged.add(out);
            }
          }
          merged = _deduplicatePaths(nextMerged);
        }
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
      var carryOver = <_PathState>[];
      var fallthroughBase = active;
      var hasDefault = false;

      for (final member in stmt.members) {
        if (member is SwitchDefault) {
          hasDefault = true;
        }
        final memberEntry = fallthroughBase.map((p) => p.clone()).toList();
        if (member is SwitchPatternCase) {
          final whenExpr = member.guardedPattern.whenClause?.expression;
          if (whenExpr != null) {
            _evaluateExpression(
              whenExpr,
              memberEntry,
              emittingMethods,
              onViolation,
            );
            fallthroughBase = _deduplicatePaths([
              ...fallthroughBase,
              ...memberEntry.map((p) => p.clone()),
            ]);
          }
        }
        final memberInput = _deduplicatePaths([...memberEntry, ...carryOver]);
        if (member.statements.isEmpty) {
          carryOver = memberInput;
          continue;
        }
        carryOver = <_PathState>[];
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
          if (path.isBroken && path.breakLabel == null) {
            path
              ..isBroken = false
              ..isTerminated = false;
          }
        }
        casePaths.addAll(afterMember);
      }

      if (carryOver.isNotEmpty) {
        casePaths.addAll(carryOver);
      }

      if (!hasDefault) {
        casePaths.addAll(fallthroughBase.map((p) => p.clone()));
      }

      return _deduplicatePaths(casePaths);
    }

    if (stmt is BreakStatement) {
      final labelName = stmt.label?.name.lexeme;
      for (final path in incomingPaths) {
        path
          ..isTerminated = true
          ..isBroken = true
          ..breakLabel = labelName;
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
      return _analyzeLoop(stmt, incomingPaths, emittingMethods, onViolation);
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

    if (stmt is YieldStatement) {
      _evaluateExpression(
        stmt.expression,
        incomingPaths,
        emittingMethods,
        onViolation,
      );
      return incomingPaths;
    }

    if (stmt is AssertStatement) {
      final debugPaths = incomingPaths.map((p) => p.clone()).toList();
      _evaluateExpression(
        stmt.condition,
        debugPaths,
        emittingMethods,
        onViolation,
      );
      final message = stmt.message;
      if (message != null) {
        _evaluateExpression(
          message,
          debugPaths.map((p) => p.clone()).toList(),
          emittingMethods,
          onViolation,
        );
      }
      return _deduplicatePaths([...incomingPaths, ...debugPaths]);
    }

    if (stmt is VariableDeclarationStatement) {
      _evaluateVariableDeclarationList(
        stmt.variables,
        incomingPaths,
        emittingMethods,
        onViolation,
      );
      return incomingPaths;
    }

    if (stmt is PatternVariableDeclarationStatement) {
      _evaluateExpression(
        stmt.declaration.expression,
        incomingPaths,
        emittingMethods,
        onViolation,
      );
      return incomingPaths;
    }

    return incomingPaths;
  }

  static void _evaluateVariableDeclarationList(
    VariableDeclarationList variables,
    List<_PathState> paths,
    Set<String> emittingMethods,
    void Function(AstNode node) onViolation,
  ) {
    for (final variable in variables.variables) {
      final init = variable.initializer;
      if (init != null) {
        _evaluateExpression(init, paths, emittingMethods, onViolation);
      }
    }
  }

  static void _evaluateForPartsInitializer(
    ForParts parts,
    List<_PathState> paths,
    Set<String> emittingMethods,
    void Function(AstNode node) onViolation,
  ) {
    switch (parts) {
      case ForPartsWithDeclarations(:final variables):
        _evaluateVariableDeclarationList(
          variables,
          paths,
          emittingMethods,
          onViolation,
        );
      case ForPartsWithExpression(:final initialization):
        if (initialization != null) {
          _evaluateExpression(
            initialization,
            paths,
            emittingMethods,
            onViolation,
          );
        }
      case ForPartsWithPattern(:final variables):
        _evaluateExpression(
          variables.expression,
          paths,
          emittingMethods,
          onViolation,
        );
    }
  }

  static List<_PathState> _analyzeLoop(
    Statement stmt,
    List<_PathState> incomingPaths,
    Set<String> emittingMethods,
    void Function(AstNode node) onViolation, {
    Set<String> labels = const {},
  }) {
    final isAwaitFor = stmt is ForStatement && stmt.awaitKeyword != null;
    final isDoWhile = stmt is DoStatement;
    final isForEach = stmt is ForStatement && stmt.forLoopParts is ForEachParts;
    final Statement body;
    Expression? condition;
    NodeList<Expression>? updaters;

    if (stmt is ForStatement) {
      final parts = stmt.forLoopParts;
      if (parts is ForEachParts) {
        _evaluateExpression(
          parts.iterable,
          incomingPaths,
          emittingMethods,
          onViolation,
        );
      } else if (parts is ForParts) {
        _evaluateForPartsInitializer(
          parts,
          incomingPaths,
          emittingMethods,
          onViolation,
        );
        condition = parts.condition;
        updaters = parts.updaters;
      }
      body = stmt.body;
    } else if (stmt is WhileStatement) {
      condition = stmt.condition;
      body = stmt.body;
    } else {
      final doStmt = stmt as DoStatement;
      condition = doStmt.condition;
      body = doStmt.body;
    }

    if (!isDoWhile && condition != null) {
      _evaluateExpression(
        condition,
        incomingPaths,
        emittingMethods,
        onViolation,
      );
    }

    final canExitViaCondition =
        isForEach ||
        (condition != null &&
            !(condition is BooleanLiteral && condition.value));
    final canSkipLoop = !isAwaitFor && !isDoWhile && canExitViaCondition;
    final zeroIterationPaths = canSkipLoop
        ? incomingPaths
              .where((p) => !p.isTerminated)
              .map((p) => p.clone())
              .toList()
        : const <_PathState>[];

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
      if (path.isContinued &&
          (path.continueLabel == null || labels.contains(path.continueLabel))) {
        path
          ..isContinued = false
          ..isTerminated = false
          ..continueLabel = null;
      }
    }

    // Only paths that neither terminated (for example return) nor broke
    // (break) will evaluate updaters/condition and execute a second iteration.
    final continuingPaths = _deduplicatePaths(
      afterIter1.where((p) => !p.isTerminated && !p.isBroken).map((p) {
        final clone = p.clone();
        if (isAwaitFor) {
          clone.hasEmitted = false;
        }
        return clone;
      }).toList(),
    );

    var afterIter2 = const <_PathState>[];
    if (continuingPaths.isNotEmpty) {
      if (updaters != null) {
        for (final updater in updaters) {
          _evaluateExpression(
            updater,
            continuingPaths,
            emittingMethods,
            onViolation,
          );
        }
      }
      if (condition != null) {
        _evaluateExpression(
          condition,
          continuingPaths,
          emittingMethods,
          onViolation,
        );
      }
      afterIter2 = _analyzeStatement(
        body,
        _deduplicatePaths(continuingPaths.map((p) => p.clone()).toList()),
        emittingMethods,
        onViolation,
      );
      if (!isAwaitFor) {
        for (final path in afterIter2) {
          if (path.isContinued &&
              (path.continueLabel == null ||
                  labels.contains(path.continueLabel))) {
            path
              ..isContinued = false
              ..isTerminated = false
              ..continueLabel = null;
          }
        }
        final iter2Continuing = _deduplicatePaths(
          afterIter2
              .where((p) => !p.isTerminated && !p.isBroken)
              .map((p) => p.clone())
              .toList(),
        );
        if (iter2Continuing.isNotEmpty) {
          if (updaters != null) {
            for (final updater in updaters) {
              _evaluateExpression(
                updater,
                iter2Continuing,
                emittingMethods,
                onViolation,
              );
            }
          }
          if (isDoWhile && condition != null) {
            _evaluateExpression(
              condition,
              iter2Continuing,
              emittingMethods,
              onViolation,
            );
          }
        }
      }
    }

    final exitPaths = <_PathState>[];
    for (final path in afterIter1) {
      if (path.isBroken &&
          (path.breakLabel == null || labels.contains(path.breakLabel))) {
        path
          ..isBroken = false
          ..isTerminated = false
          ..breakLabel = null;
        exitPaths.add(path);
      } else if (path.isTerminated) {
        exitPaths.add(path);
      } else if (isAwaitFor) {
        // Normal or `continue` loop exit awaits `moveNext()`, clearing
        // prior synchronous emission state.
        path.hasEmitted = false;
        exitPaths.add(path);
      }
    }
    for (final path in afterIter2) {
      if (path.isBroken &&
          (path.breakLabel == null || labels.contains(path.breakLabel))) {
        path
          ..isBroken = false
          ..isTerminated = false
          ..breakLabel = null;
        exitPaths.add(path);
      } else if (path.isTerminated &&
          !(isAwaitFor &&
              path.isContinued &&
              (path.continueLabel == null ||
                  labels.contains(path.continueLabel)))) {
        exitPaths.add(path);
      }
    }
    if (!isAwaitFor) {
      exitPaths.addAll(zeroIterationPaths);
      if (canExitViaCondition) {
        exitPaths.addAll(continuingPaths);
      }
    } else if (hasActiveIncoming) {
      exitPaths.add(_PathState());
    }

    return _deduplicatePaths(exitPaths);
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
    this.breakLabel,
    this.continueLabel,
  });

  bool hasEmitted;
  bool isTerminated;
  bool isBroken;
  bool isContinued;
  String? breakLabel;
  String? continueLabel;

  _PathState clone() => _PathState(
    hasEmitted: hasEmitted,
    isTerminated: isTerminated,
    isBroken: isBroken,
    isContinued: isContinued,
    breakLabel: breakLabel,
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
          breakLabel == other.breakLabel &&
          continueLabel == other.continueLabel;

  @override
  // Used strictly for ephemeral Set<_PathState> snapshots at join points.
  // ignore: avoid_equals_and_hash_code_on_mutable_classes
  int get hashCode => Object.hash(
    hasEmitted,
    isTerminated,
    isBroken,
    isContinued,
    breakLabel,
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
  void visitAssertStatement(AssertStatement node) {
    // Asserts are stripped in release mode and cannot be relied upon as a
    // suspension boundary for surrounding try/catch blocks.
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
    this.ignoreAssertAwait = false,
  });

  final void Function() onAwait;
  final void Function(AstNode node) onEmit;
  final void Function(ConditionalExpression node)? onConditional;
  final void Function(SwitchExpression node)? onSwitchExpression;
  final bool ignoreAssertAwait;
  var _assertDepth = 0;

  @override
  void visitAssertStatement(AssertStatement node) {
    _assertDepth++;
    try {
      super.visitAssertStatement(node);
    } finally {
      _assertDepth--;
    }
  }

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
    if (!ignoreAssertAwait || _assertDepth == 0) {
      onAwait();
    }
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
