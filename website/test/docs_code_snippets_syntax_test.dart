import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_genui.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_genui_flutter.dart';
import 'package:blocsignal_website/src/models/docs_registry.dart';
import 'package:jaspr/jaspr.dart';
import 'package:test/test.dart';

void _collectCodeBlocks(Component component, List<DocsCodeBlock> blocks) {
  if (component is DocsCodeBlock) {
    blocks.add(component);
    return;
  }
  if (component is StatelessComponent) {
    final element = component.createElement();
    // Calling build() directly on StatelessComponent in unit test.
    // ignore: invalid_use_of_protected_member
    final built = component.build(element);
    _collectCodeBlocks(built, blocks);
  } else if (component is DomComponent) {
    final children = component.children;
    if (children != null) {
      for (final child in children) {
        _collectCodeBlocks(child, blocks);
      }
    }
  }
}

const _signalsPackageUris = <String>{
  'package:signals_core/signals_core.dart',
  'package:signals_flutter/signals_flutter.dart',
  'package:signals_dart/signals_dart.dart',
  'package:signals/signals.dart',
  'package:preact_signals/preact_signals.dart',
};

const _signalCallPrimitives = <String>{
  'signal',
  'computed',
  'effect',
  'batch',
  'computedFrom',
  'untracked',
};

const _signalTypePrimitives = <String>{
  'ReadonlySignal',
  'Signal',
  'Computed',
  'EffectCleanup',
};

const _signalConstructorPrimitives = <String>{'Signal', 'Computed'};

const _allSignalPrimitives = <String>{
  ..._signalCallPrimitives,
  ..._signalTypePrimitives,
};

class _Scope({final bool isTypeBody = false}) {
  final Set<String> values = <String>{};
  final Set<String> instanceValues = <String>{};
  final Set<String> primaryInitializerValues = <String>{};
  final Set<String> types = <String>{};
}

class _SignalPrimitiveUsageVisitor({
  required final Set<String> importedPrimitives,
}) extends RecursiveAstVisitor<void> {
  final Set<String> missingPrimitives = <String>{};
  final List<_Scope> _scopes = <_Scope>[];
  bool _inStaticMember = false;
  bool _inPrimaryInitializerScope = false;

  void _withScope(void Function() body, {bool isTypeBody = false}) {
    _scopes.add(_Scope(isTypeBody: isTypeBody));
    try {
      body();
    } finally {
      _scopes.removeLast();
    }
  }

  void _addValue(String name, {bool isInstance = false}) {
    final scope = _scopes.last;
    if (isInstance) {
      scope.instanceValues.add(name);
    } else {
      scope.values.add(name);
    }
  }

  void _addType(String name) {
    _scopes.last.types.add(name);
  }

  void _addTypeParameters(TypeParameterList? typeParameters) {
    if (typeParameters == null) return;
    for (final param in typeParameters.typeParameters) {
      _addType(param.name.lexeme);
    }
  }

  void _addFormalParameters(
    FormalParameterList? parameters, {
    bool isInstance = false,
  }) {
    if (parameters == null) return;
    for (final param in parameters.parameters) {
      final name = param.name?.lexeme;
      if (name != null) {
        _addValue(name, isInstance: isInstance);
      }
    }
  }

  void _preseedTopLevelDeclarations(
    NodeList<CompilationUnitMember> declarations,
  ) {
    for (final declaration in declarations) {
      switch (declaration) {
        case FunctionDeclaration():
          _addValue(declaration.name.lexeme);
        case TopLevelVariableDeclaration():
          for (final variable in declaration.variables.variables) {
            _addValue(variable.name.lexeme);
          }
        case ClassDeclaration():
          _addType(declaration.namePart.typeName.lexeme);
        case MixinDeclaration():
          _addType(declaration.name.lexeme);
        case EnumDeclaration():
          _addType(declaration.namePart.typeName.lexeme);
        case ExtensionDeclaration():
          final name = declaration.name?.lexeme;
          if (name != null) _addType(name);
        case ExtensionTypeDeclaration():
          _addType(declaration.namePart.typeName.lexeme);
        case GenericTypeAlias():
          _addType(declaration.name.lexeme);
        case FunctionTypeAlias():
          _addType(declaration.name.lexeme);
        case ClassTypeAlias():
          _addType(declaration.name.lexeme);
        default:
          break;
      }
    }
  }

  void _preseedMembers(NodeList<ClassMember> members) {
    for (final member in members) {
      switch (member) {
        case MethodDeclaration():
          if (!member.isOperator) {
            _addValue(member.name.lexeme, isInstance: !member.isStatic);
          }
        case FieldDeclaration():
          for (final variable in member.fields.variables) {
            _addValue(variable.name.lexeme, isInstance: !member.isStatic);
          }
        default:
          break;
      }
    }
  }

  void _preseedBlockDeclarations(Block block) {
    for (final statement in block.statements) {
      if (statement is FunctionDeclarationStatement) {
        _addValue(statement.functionDeclaration.name.lexeme);
      } else if (statement is VariableDeclarationStatement) {
        for (final variable in statement.variables.variables) {
          _addValue(variable.name.lexeme);
        }
      }
    }
  }

  void _preseedNamePart(
    ClassNamePart namePart, {
    bool allPrimaryParamsDeclaring = false,
  }) {
    if (namePart is NameWithTypeParameters) {
      _addTypeParameters(namePart.typeParameters);
    } else if (namePart is PrimaryConstructorDeclaration) {
      _addTypeParameters(namePart.typeParameters);
      for (final param in namePart.formalParameters.parameters) {
        final name = param.name?.lexeme;
        if (name == null) continue;
        final isDeclaring =
            allPrimaryParamsDeclaring ||
            param.finalKeyword != null ||
            param.varKeyword != null;
        if (isDeclaring) {
          _scopes.last.instanceValues.add(name);
        } else {
          _scopes.last.primaryInitializerValues.add(name);
        }
      }
    }
  }

  bool _isValueShadowed(String name) {
    for (var i = _scopes.length - 1; i >= 0; i--) {
      final scope = _scopes[i];
      if (scope.values.contains(name)) return true;
      if (scope.isTypeBody && !_inStaticMember) {
        if (scope.instanceValues.contains(name)) return true;
        if (_inPrimaryInitializerScope &&
            scope.primaryInitializerValues.contains(name)) {
          return true;
        }
      }
    }
    return false;
  }

  bool _isTypeShadowed(String name) {
    for (var i = _scopes.length - 1; i >= 0; i--) {
      if (_scopes[i].types.contains(name)) return true;
    }
    return false;
  }

  @override
  void visitCompilationUnit(CompilationUnit node) {
    _withScope(() {
      _preseedTopLevelDeclarations(node.declarations);
      super.visitCompilationUnit(node);
    });
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    _withScope(() {
      _preseedNamePart(node.namePart);
      final body = node.body;
      if (body is BlockClassBody) {
        _preseedMembers(body.members);
      }
      super.visitClassDeclaration(node);
    }, isTypeBody: true);
  }

  @override
  void visitMixinDeclaration(MixinDeclaration node) {
    _withScope(() {
      _addTypeParameters(node.typeParameters);
      final body = node.body;
      _preseedMembers(body.members);
      super.visitMixinDeclaration(node);
    }, isTypeBody: true);
  }

  @override
  void visitEnumDeclaration(EnumDeclaration node) {
    _withScope(() {
      _preseedNamePart(node.namePart);
      final body = node.body;
      for (final constant in body.constants) {
        _addValue(constant.name.lexeme);
      }
      _preseedMembers(body.members);
      super.visitEnumDeclaration(node);
    }, isTypeBody: true);
  }

  @override
  void visitExtensionDeclaration(ExtensionDeclaration node) {
    _withScope(() {
      _addTypeParameters(node.typeParameters);
      final body = node.body;
      _preseedMembers(body.members);
      super.visitExtensionDeclaration(node);
    }, isTypeBody: true);
  }

  @override
  void visitExtensionTypeDeclaration(ExtensionTypeDeclaration node) {
    _withScope(() {
      _preseedNamePart(node.namePart, allPrimaryParamsDeclaring: true);
      final body = node.body;
      if (body is BlockClassBody) {
        _preseedMembers(body.members);
      }
      super.visitExtensionTypeDeclaration(node);
    }, isTypeBody: true);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final prevStatic = _inStaticMember;
    final prevPrimaryInit = _inPrimaryInitializerScope;
    _inStaticMember = node.isStatic;
    _inPrimaryInitializerScope = false;
    try {
      _withScope(() {
        _addTypeParameters(node.typeParameters);
        _addFormalParameters(node.parameters);
        super.visitMethodDeclaration(node);
      });
    } finally {
      _inStaticMember = prevStatic;
      _inPrimaryInitializerScope = prevPrimaryInit;
    }
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final prevStatic = _inStaticMember;
    final prevPrimaryInit = _inPrimaryInitializerScope;
    _inStaticMember = node.factoryKeyword != null;
    _inPrimaryInitializerScope = false;
    try {
      _withScope(() {
        _addFormalParameters(node.parameters);
        super.visitConstructorDeclaration(node);
      });
    } finally {
      _inStaticMember = prevStatic;
      _inPrimaryInitializerScope = prevPrimaryInit;
    }
  }

  @override
  void visitPrimaryConstructorBody(PrimaryConstructorBody node) {
    final prevPrimaryInit = _inPrimaryInitializerScope;
    _inPrimaryInitializerScope = true;
    try {
      _withScope(() {
        super.visitPrimaryConstructorBody(node);
      });
    } finally {
      _inPrimaryInitializerScope = prevPrimaryInit;
    }
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    final prevStatic = _inStaticMember;
    final prevPrimaryInit = _inPrimaryInitializerScope;
    _inStaticMember = node.isStatic;
    _inPrimaryInitializerScope = !node.isStatic && !node.fields.isLate;
    try {
      super.visitFieldDeclaration(node);
    } finally {
      _inStaticMember = prevStatic;
      _inPrimaryInitializerScope = prevPrimaryInit;
    }
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _addValue(node.name.lexeme);
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    _withScope(() {
      _addTypeParameters(node.typeParameters);
      _addFormalParameters(node.parameters);
      super.visitFunctionExpression(node);
    });
  }

  @override
  void visitGenericTypeAlias(GenericTypeAlias node) {
    _withScope(() {
      _addTypeParameters(node.typeParameters);
      super.visitGenericTypeAlias(node);
    });
  }

  @override
  void visitFunctionTypeAlias(FunctionTypeAlias node) {
    _withScope(() {
      _addTypeParameters(node.typeParameters);
      super.visitFunctionTypeAlias(node);
    });
  }

  @override
  void visitClassTypeAlias(ClassTypeAlias node) {
    _withScope(() {
      _addTypeParameters(node.typeParameters);
      super.visitClassTypeAlias(node);
    });
  }

  @override
  void visitGenericFunctionType(GenericFunctionType node) {
    _withScope(() {
      _addTypeParameters(node.typeParameters);
      super.visitGenericFunctionType(node);
    });
  }

  @override
  void visitFunctionTypedFormalParameterSuffix(
    FunctionTypedFormalParameterSuffix node,
  ) {
    _withScope(() {
      _addTypeParameters(node.typeParameters);
      super.visitFunctionTypedFormalParameterSuffix(node);
    });
  }

  @override
  void visitBlock(Block node) {
    _withScope(() {
      _preseedBlockDeclarations(node);
      super.visitBlock(node);
    });
  }

  @override
  void visitVariableDeclarationStatement(VariableDeclarationStatement node) {
    for (final variable in node.variables.variables) {
      _addValue(variable.name.lexeme);
    }
    super.visitVariableDeclarationStatement(node);
  }

  @override
  void visitForStatement(ForStatement node) {
    final parts = node.forLoopParts;
    if (parts is ForEachParts) {
      parts.iterable.accept(this);
      _withScope(() {
        if (parts is ForEachPartsWithDeclaration) {
          _addValue(parts.loopVariable.name.lexeme);
          parts.loopVariable.accept(this);
        } else if (parts is ForEachPartsWithPattern) {
          parts.metadata.accept(this);
          parts.pattern.accept(this);
        } else if (parts is ForEachPartsWithIdentifier) {
          parts.identifier.accept(this);
        }
        node.body.accept(this);
      });
      return;
    }
    _withScope(() {
      if (parts is ForPartsWithDeclarations) {
        for (final variable in parts.variables.variables) {
          _addValue(variable.name.lexeme);
        }
      }
      super.visitForStatement(node);
    });
  }

  @override
  void visitForElement(ForElement node) {
    final parts = node.forLoopParts;
    if (parts is ForEachParts) {
      parts.iterable.accept(this);
      _withScope(() {
        if (parts is ForEachPartsWithDeclaration) {
          _addValue(parts.loopVariable.name.lexeme);
          parts.loopVariable.accept(this);
        } else if (parts is ForEachPartsWithPattern) {
          parts.metadata.accept(this);
          parts.pattern.accept(this);
        } else if (parts is ForEachPartsWithIdentifier) {
          parts.identifier.accept(this);
        }
        node.body.accept(this);
      });
      return;
    }
    _withScope(() {
      if (parts is ForPartsWithDeclarations) {
        for (final variable in parts.variables.variables) {
          _addValue(variable.name.lexeme);
        }
      }
      super.visitForElement(node);
    });
  }

  @override
  void visitCatchClause(CatchClause node) {
    _withScope(() {
      final exception = node.exceptionParameter;
      if (exception != null) _addValue(exception.name.lexeme);
      final stackTrace = node.stackTraceParameter;
      if (stackTrace != null) _addValue(stackTrace.name.lexeme);
      super.visitCatchClause(node);
    });
  }

  @override
  void visitDeclaredVariablePattern(DeclaredVariablePattern node) {
    _addValue(node.name.lexeme);
    super.visitDeclaredVariablePattern(node);
  }

  @override
  void visitSwitchPatternCase(SwitchPatternCase node) {
    _withScope(() {
      super.visitSwitchPatternCase(node);
    });
  }

  @override
  void visitSwitchCase(SwitchCase node) {
    _withScope(() {
      super.visitSwitchCase(node);
    });
  }

  @override
  void visitSwitchDefault(SwitchDefault node) {
    _withScope(() {
      super.visitSwitchDefault(node);
    });
  }

  @override
  void visitSwitchExpressionCase(SwitchExpressionCase node) {
    _withScope(() {
      super.visitSwitchExpressionCase(node);
    });
  }

  @override
  void visitIfStatement(IfStatement node) {
    final caseClause = node.caseClause;
    if (caseClause != null) {
      node.expression.accept(this);
      _withScope(() {
        caseClause.accept(this);
        node.thenStatement.accept(this);
      });
      node.elseStatement?.accept(this);
    } else {
      super.visitIfStatement(node);
    }
  }

  @override
  void visitIfElement(IfElement node) {
    final caseClause = node.caseClause;
    if (caseClause != null) {
      node.expression.accept(this);
      _withScope(() {
        caseClause.accept(this);
        node.thenElement.accept(this);
      });
      node.elseElement?.accept(this);
    } else {
      super.visitIfElement(node);
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.realTarget == null) {
      final name = node.methodName.name;
      if (_signalCallPrimitives.contains(name) &&
          !_isValueShadowed(name) &&
          !importedPrimitives.contains(name)) {
        missingPrimitives.add(name);
      } else if (_signalConstructorPrimitives.contains(name) &&
          !_isTypeShadowed(name) &&
          !_isValueShadowed(name) &&
          !importedPrimitives.contains(name)) {
        missingPrimitives.add(name);
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitNamedType(NamedType node) {
    if (node.importPrefix == null) {
      final raw = node.toSource().split('<').first.trim();
      final name = raw.endsWith('?')
          ? raw.substring(0, raw.length - 1).trim()
          : raw;
      final baseName = name.split('.').last;
      if (_signalTypePrimitives.contains(baseName) &&
          !_isTypeShadowed(baseName) &&
          !importedPrimitives.contains(baseName)) {
        missingPrimitives.add(baseName);
      }
    }
    super.visitNamedType(node);
  }
}

/// Returns signal primitive names referenced unprefixed in [snippet] without
/// a matching unprefixed signals package import when a `package:bloc_signals*`
/// import is present.
List<String> findMissingSignalsImports(String snippet) {
  final parsed = parseString(content: snippet, throwIfDiagnostics: false);
  final unit = parsed.unit;

  var hasBlocSignalsImport = false;
  final importedSignalsPrimitives = <String>{};

  for (final directive in unit.directives.whereType<ImportDirective>()) {
    final uri = directive.uri.stringValue;
    if (uri == null) continue;
    if (uri.startsWith('package:bloc_signals/') ||
        uri.startsWith('package:bloc_signals_')) {
      hasBlocSignalsImport = true;
    }
    if (_signalsPackageUris.contains(uri) && directive.prefix == null) {
      final imported = Set<String>.of(_allSignalPrimitives);
      for (final combinator in directive.combinators) {
        if (combinator is ShowCombinator) {
          imported.retainAll(combinator.shownNames.map((id) => id.name));
        } else if (combinator is HideCombinator) {
          imported.removeAll(combinator.hiddenNames.map((id) => id.name));
        }
      }
      importedSignalsPrimitives.addAll(imported);
    }
  }

  if (!hasBlocSignalsImport) {
    return const <String>[];
  }

  final usage = _SignalPrimitiveUsageVisitor(
    importedPrimitives: importedSignalsPrimitives,
  );
  unit.accept(usage);

  return usage.missingPrimitives.toList()..sort();
}

void main() {
  group('Docs Code Snippets Syntax Verification', () {
    test('no documentation page contains invalid extends SuperClass(...) syntax in snippets', () {
      final blocks = <DocsCodeBlock>[];
      for (final category in DocsRegistry.categories) {
        for (final section in category.sections) {
          final pageComponent = section.builder();
          _collectCodeBlocks(pageComponent, blocks);
        }
      }

      expect(
        blocks,
        isNotEmpty,
        reason: 'Expected to find DocsCodeBlock instances across docs',
      );

      final invalidExtendsRegex = RegExp(
        r'extends\s+[A-Za-z0-9_]+(?:\s*<[^>]+>)?\s*\(',
      );

      final violations = <String>[];

      for (final block in blocks) {
        final title = block.displayTitle ?? 'Untitled';
        for (final (label, snippet) in [
          ('dart313Code', block.dart313Code),
          ('dart35Code', block.dart35Code),
          ('code', block.code),
        ]) {
          if (snippet == null) continue;
          final lines = snippet.split('\n');
          for (var i = 0; i < lines.length; i++) {
            final line = lines[i];
            if (invalidExtendsRegex.hasMatch(line)) {
              violations.add('$title [$label line ${i + 1}]: $line');
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found invalid extends SuperClass(...) constructor invocation in docs snippets:\n'
            '${violations.join('\n')}',
      );
    });

    test('no documentation page contains invalid this() : super(...) syntax in snippets', () {
      final blocks = <DocsCodeBlock>[];
      for (final category in DocsRegistry.categories) {
        for (final section in category.sections) {
          final pageComponent = section.builder();
          _collectCodeBlocks(pageComponent, blocks);
        }
      }

      final invalidThisCtorRegex = RegExp(r'this\(\)\s*:');

      final violations = <String>[];

      for (final block in blocks) {
        final title = block.displayTitle ?? 'Untitled';
        for (final (label, snippet) in [
          ('dart313Code', block.dart313Code),
          ('dart35Code', block.dart35Code),
          ('code', block.code),
        ]) {
          if (snippet == null) continue;
          final lines = snippet.split('\n');
          for (var i = 0; i < lines.length; i++) {
            final line = lines[i];
            if (invalidThisCtorRegex.hasMatch(line)) {
              violations.add('$title [$label line ${i + 1}]: $line');
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found invalid this() : super(...) syntax in docs snippets:\n'
            '${violations.join('\n')}',
      );
    });

    test('no recipe or package documentation page incorrectly uses context.watch to read state/signals in UI views', () {
      final blocks = <DocsCodeBlock>[];
      for (final category in DocsRegistry.categories) {
        for (final section in category.sections) {
          final pageComponent = section.builder();
          _collectCodeBlocks(pageComponent, blocks);
        }
      }

      final invalidWatchUsageRegex = RegExp(
        r'context\.watch<[A-Za-z0-9_]+>\(\)(?:\.value|\.stateValue|\.state|\.canUndo|\.canRedo|\.emailError|\.passwordError|\.isValid)?',
      );

      final violations = <String>[];

      for (final block in blocks) {
        final title = block.displayTitle ?? 'Untitled';
        // Skip docs_flutter_context and docs_migration_bloc which explicitly document context.watch mechanics and comparison
        if (title.contains('context_watch') ||
            title.contains('context.watch') ||
            title.contains('room_view') ||
            title.contains('Migration')) {
          continue;
        }

        for (final (label, snippet) in [
          ('dart313Code', block.dart313Code),
          ('dart35Code', block.dart35Code),
          ('code', block.code),
        ]) {
          if (snippet == null) continue;
          final lines = snippet.split('\n');
          for (var i = 0; i < lines.length; i++) {
            final line = lines[i];
            if (invalidWatchUsageRegex.hasMatch(line) &&
                (title.contains('Recipe') ||
                    title.contains('form') ||
                    title.contains('caching') ||
                    title.contains('toolbar') ||
                    title.contains('view') ||
                    title.contains('Replay'))) {
              violations.add('$title [$label line ${i + 1}]: $line');
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found incorrect context.watch usage in documentation recipe/feature snippets:\n'
            '${violations.join('\n')}',
      );
    });

    test('(Issue #373) GenUI documentation code snippets use real exported bloc_signals_genui APIs', () {
      final genuiBlocks = <DocsCodeBlock>[];
      _collectCodeBlocks(const DocsPkgGenuiPage(), genuiBlocks);

      final genuiFlutterBlocks = <DocsCodeBlock>[];
      _collectCodeBlocks(const DocsPkgGenuiFlutterPage(), genuiFlutterBlocks);

      expect(genuiBlocks, isNotEmpty);
      expect(genuiFlutterBlocks, isNotEmpty);

      final allGenuiSnippets = <String>[
        for (final block in [...genuiBlocks, ...genuiFlutterBlocks]) ...[
          if (block.code != null) block.code!,
          if (block.dart313Code != null) block.dart313Code!,
          if (block.dart35Code != null) block.dart35Code!,
        ],
      ].join('\n');

      expect(allGenuiSnippets, isNot(contains('resolveNode(')));
      expect(allGenuiSnippets, isNot(contains('IngestMessage(')));
      expect(allGenuiSnippets, isNot(contains('returnType:')));

      final genuiDartSnippets = <String>[
        for (final block in genuiBlocks) ...[
          if (block.code != null) block.code!,
          if (block.dart313Code != null) block.dart313Code!,
          if (block.dart35Code != null) block.dart35Code!,
        ],
      ].join('\n');

      expect(genuiDartSnippets, contains('NodeResolver<ComponentApi>'));
      expect(genuiDartSnippets, contains('CallAgentFunctionMessage'));
      expect(genuiDartSnippets, contains('ProcessMessage('));
      expect(genuiDartSnippets, contains('AgentFunctionResponseMessage('));
    });

    test('(Issue #598) docs snippets using signal primitives with bloc_signals* imports also import a signals package', () {
      final blocks = <DocsCodeBlock>[];
      for (final category in DocsRegistry.categories) {
        for (final section in category.sections) {
          final pageComponent = section.builder();
          _collectCodeBlocks(pageComponent, blocks);
        }
      }

      expect(
        blocks,
        isNotEmpty,
        reason: 'Expected to find DocsCodeBlock instances across docs',
      );

      final violations = <String>[];

      for (final block in blocks) {
        if (block.language != 'dart') continue;
        final title = block.displayTitle ?? 'Untitled';
        for (final (label, snippet) in [
          ('dart313Code', block.dart313Code),
          ('dart35Code', block.dart35Code),
          ('code', block.code),
        ]) {
          if (snippet == null) continue;
          final missing = findMissingSignalsImports(snippet);
          if (missing.isNotEmpty) {
            violations.add('$title [$label]: missing ${missing.join(', ')}');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found docs snippets importing package:bloc_signals* and referencing signal primitives without importing a signals package:\n'
            '${violations.join('\n')}',
      );
    });
  });

  group('(Issue #598) findMissingSignalsImports unit tests', () {
    test('flags signal() with bloc_signals_flutter import', () {
      const snippet = '''
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';

void main() {
  final count = signal<int>(0);
}
''';
      expect(findMissingSignalsImports(snippet), equals(['signal']));
    });

    test('flags batch() and effect() with bloc_signals_jaspr import', () {
      const snippet = '''
import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';

void main() {
  effect(() {});
  batch(() {});
}
''';
      expect(findMissingSignalsImports(snippet), equals(['batch', 'effect']));
    });

    test('flags ReadonlySignal<T> type annotation', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

ReadonlySignal<int> getCount() => throw UnimplementedError();
''';
      expect(findMissingSignalsImports(snippet), equals(['ReadonlySignal']));
    });

    test('ignores comments and string literals', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

// computed(() => 1)
/* effect(() {}) */
const doc = 'signal<int>(0) batch(() {}) ReadonlySignal<int>';
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('ignores member calls on receivers', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void run(dynamic obj, dynamic db) {
  obj.signal(1);
  db.batch(() {});
  obj.computed(() => 2);
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('ignores locally shadowed declarations', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

int signal(int x) => x;
class ReadonlySignal<T> {}

void run() {
  signal(1);
  final ReadonlySignal<int> local = ReadonlySignal<int>();
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('respects show combinators', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:signals_core/signals_core.dart' show computed;

void run() {
  final a = computed(() => 1);
  final b = signal(0);
}
''';
      expect(findMissingSignalsImports(snippet), equals(['signal']));
    });

    test('respects hide combinators', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:signals_core/signals_core.dart' hide signal;

void run() {
  final a = computed(() => 1);
  final b = signal(0);
}
''';
      expect(findMissingSignalsImports(snippet), equals(['signal']));
    });

    test('prefixed signals import does not satisfy unprefixed call', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:signals_core/signals_core.dart' as sig;

void run() {
  final a = sig.computed(() => 1);
  final b = signal(0);
}
''';
      expect(findMissingSignalsImports(snippet), equals(['signal']));
    });

    test('skips partial snippets without bloc_signals* import', () {
      const snippet = '''
final count = signal(0);
final doubled = computed(() => count.value * 2);
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('unrelated class method does not suppress unimported signal()', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

class Helper {
  void signal() {}
}

void main() {
  final count = signal(0);
}
''';
      expect(findMissingSignalsImports(snippet), equals(['signal']));
    });

    test('sibling local function does not suppress unimported batch()', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void other() {
  void batch() {}
}

void main() {
  batch(() {});
}
''';
      expect(findMissingSignalsImports(snippet), equals(['batch']));
    });

    test('value method does not suppress unimported ReadonlySignal<int>', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

class Helper {
  void ReadonlySignal() {}
}

ReadonlySignal<int> getCount() => throw UnimplementedError();
''';
      expect(findMissingSignalsImports(snippet), equals(['ReadonlySignal']));
    });

    test('class method shadows calls inside same instance scope', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

class Helper {
  void signal() {}
  void run() {
    signal();
  }
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('flags bare Signal() and Computed() constructor calls', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void main() {
  final a = Signal(0);
  final b = Signal<int>(0);
  final c = Computed(() => 1);
  final d = Computed<int>(() => 1);
}
''';
      expect(
        findMissingSignalsImports(snippet),
        equals(['Computed', 'Signal']),
      );
    });

    test('local class Signal suppresses Signal() within scope', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

class Signal {}

void main() {
  final s = Signal();
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('local variable shadows signal()', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void main() {
  final signal = () {};
  signal();
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('function parameter shadows batch()', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void run(void Function(void Function()) batch) {
  batch(() {});
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('generic type parameter shadows Signal type', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

class Box<Signal> {
  final Signal value;
  Box(this.value);
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('for-in loop variable shadows effect()', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void run(List<void Function()> items) {
  for (final effect in items) {
    effect();
  }
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('switch pattern variable shadows signal()', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void run(Object x) {
  switch (x) {
    case final void Function() signal:
      signal();
  }
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('catch parameters shadow effect() and batch() in catch scope', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void run() {
  try {
    throw Exception();
  } catch (effect, batch) {
    effect();
    batch();
  }
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('ignores cascaded member invocations', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void run(dynamic obj, dynamic db) {
  obj..signal(1);
  db..batch(() {});
  obj?..effect(() {});
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test('declaration inside switch default does not leak past switch', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void run(int x) {
  switch (x) {
    default:
      final signal = () {};
      signal();
  }
  final count = signal(0);
}
''';
      expect(findMissingSignalsImports(snippet), equals(['signal']));
    });

    test('for-in iterable expression is evaluated in outer scope', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void run(List<int> items) {
  for (final batch in batch(() => items)) {}
}
''';
      expect(findMissingSignalsImports(snippet), equals(['batch']));
    });

    test('for-in collection element iterable is evaluated in outer scope', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

List<int> run(List<int> items) {
  return [for (final batch in batch(() => items)) batch];
}
''';
      expect(findMissingSignalsImports(snippet), equals(['batch']));
    });

    test('for-in pattern iterable expression is evaluated in outer scope', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

void run(List<(int, int)> pairs) {
  for (final (batch, _) in batch(() => pairs)) {}
}
''';
      expect(findMissingSignalsImports(snippet), equals(['batch']));
    });

    test(
      'non-declaring primary constructor param does not shadow instance method',
      () {
        const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

class MyCubit(int batch) {
  void run() {
    batch(() {});
  }
}
''';
        expect(findMissingSignalsImports(snippet), equals(['batch']));
      },
    );

    test('non-declaring primary constructor param does not shadow late field initializer', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

class MyCubit(int batch) {
  late final x = batch(() => 1);
}
''';
      expect(findMissingSignalsImports(snippet), equals(['batch']));
    });

    test('non-declaring primary constructor param shadows non-late field initializer', () {
      const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

class MyCubit(int Function(int Function()) batch) {
  final x = batch(() => 1);
}
''';
      expect(findMissingSignalsImports(snippet), isEmpty);
    });

    test(
      'declaring final primary constructor param shadows instance method',
      () {
        const snippet = '''
import 'package:bloc_signals/bloc_signals.dart';

class MyCubit(final int Function() batch) {
  void run() {
    batch();
  }
}
''';
        expect(findMissingSignalsImports(snippet), isEmpty);
      },
    );
  });
}
