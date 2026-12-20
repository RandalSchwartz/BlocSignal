@TestOn('vm')
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:test/test.dart';

class _GameBlocSnippetExtractor() extends RecursiveAstVisitor<void> {
  String? dart313Code;
  String? dart35Code;
  int matchCount = 0;

  void _inspectDocsCodeBlockArgs(ArgumentList argumentList) {
    String? filename;
    String? d313;
    String? d35;

    for (final arg in argumentList.arguments) {
      if (arg is NamedArgument) {
        final name = arg.name.lexeme;
        final expr = arg.argumentExpression;
        final value = expr is StringLiteral ? expr.stringValue : null;
        if (name == 'filename') {
          filename = value;
        } else if (name == 'dart313Code') {
          d313 = value;
        } else if (name == 'dart35Code') {
          d35 = value;
        }
      }
    }

    if (filename == 'game_bloc.dart') {
      matchCount++;
      dart313Code = d313;
      dart35Code = d35;
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == 'DocsCodeBlock') {
      _inspectDocsCodeBlockArgs(node.argumentList);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'DocsCodeBlock') {
      _inspectDocsCodeBlockArgs(node.argumentList);
    }
    super.visitMethodInvocation(node);
  }
}

void main() {
  group(
    '(Issue #182) DocsStateModelingPage FSM snippets semantic analysis',
    () {
      test('dart313Code and dart35Code pass semantic dart analyze with zero '
          'errors and zero warnings', () {
        final isInsideWebsite = File(
          'lib/src/components/docs/pages/docs_state_modeling.dart',
        ).existsSync();
        final pagePath = isInsideWebsite
            ? 'lib/src/components/docs/pages/docs_state_modeling.dart'
            : 'website/lib/src/components/docs/pages/docs_state_modeling.dart';
        final dotDartToolPath = isInsideWebsite
            ? '.dart_tool'
            : 'website/.dart_tool';

        final parsed = parseFile(
          path: File(pagePath).absolute.path,
          featureSet: FeatureSet.latestLanguageVersion(),
          throwIfDiagnostics: false,
        );
        expect(
          parsed.errors,
          isEmpty,
          reason: 'Failed to parse $pagePath:\n${parsed.errors.join('\n')}',
        );

        final extractor = _GameBlocSnippetExtractor();
        parsed.unit.visitChildren(extractor);

        expect(extractor.matchCount, equals(1));
        expect(extractor.dart313Code, isNotNull);
        expect(extractor.dart35Code, isNotNull);

        // Create temp directory inside the website package so workspace package
        // resolution (package:bloc_signals/bloc_signals.dart) works seamlessly.
        final dartToolDir = Directory(dotDartToolPath)
          ..createSync(recursive: true);
        final workspaceTempDir = dartToolDir.createTempSync(
          'issue_182_snippet_check_',
        );
        addTearDown(() {
          if (workspaceTempDir.existsSync()) {
            workspaceTempDir.deleteSync(recursive: true);
          }
        });

        final dart313File = File('${workspaceTempDir.path}/game_bloc_313.dart')
          ..writeAsStringSync(extractor.dart313Code!);
        final dart35File = File('${workspaceTempDir.path}/game_bloc_35.dart')
          ..writeAsStringSync('// @dart = 3.5\n${extractor.dart35Code!}');

        final result = Process.runSync('dart', [
          'analyze',
          '--fatal-warnings',
          dart313File.path,
          dart35File.path,
        ]);

        expect(
          result.exitCode,
          equals(0),
          reason:
              'Semantic analysis of FSM snippets failed:\n'
              'stdout:\n${result.stdout}\n'
              'stderr:\n${result.stderr}',
        );
      });
    },
  );
}
