import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/docs_section_link.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_migration_bloc.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_bloc.dart';
import 'package:blocsignal_website/src/models/docs_registry.dart';
import 'package:blocsignal_website/src/models/pub_api_registry.dart';
import 'package:jaspr/jaspr.dart';
import 'package:test/test.dart';

void _walkTree(
  Component component, {
  void Function(Component)? onComponent,
  void Function(DomComponent)? onDom,
}) {
  onComponent?.call(component);
  if (component is StatelessComponent) {
    final element = component.createElement();
    // Calling build() directly on StatelessComponent in unit test.
    // ignore: invalid_use_of_protected_member
    final built = component.build(element);
    _walkTree(built, onComponent: onComponent, onDom: onDom);
  } else if (component is DomComponent) {
    onDom?.call(component);
    final children = component.children;
    if (children != null) {
      for (final child in children) {
        _walkTree(child, onComponent: onComponent, onDom: onDom);
      }
    }
  }
}

String _collectFullPageContent(Component page) {
  final buffer = StringBuffer();
  _walkTree(
    page,
    onComponent: (c) {
      if (c is Text) {
        buffer.writeln(c.text);
      } else if (c is DocsCodeBlock) {
        if (c.code != null) buffer.writeln(c.code);
        if (c.dart313Code != null) buffer.writeln(c.dart313Code);
        if (c.dart35Code != null) buffer.writeln(c.dart35Code);
      }
    },
  );
  return buffer.toString();
}

List<String> _collectCodeBlocks(Component page) {
  final blocks = <String>[];
  _walkTree(
    page,
    onComponent: (c) {
      if (c is DocsCodeBlock) {
        if (c.code != null) blocks.add(c.code!);
        if (c.dart313Code != null) blocks.add(c.dart313Code!);
        if (c.dart35Code != null) blocks.add(c.dart35Code!);
      }
    },
  );
  return blocks;
}

List<String> _extractBuildMethodBodies(String code) {
  final bodies = <String>[];
  final blockPattern = RegExp(r'\bbuild\s*\([^)]*\)\s*\{');
  for (final match in blockPattern.allMatches(code)) {
    final start = match.end - 1;
    var depth = 0;
    var end = start;
    for (var i = start; i < code.length; i++) {
      final char = code[i];
      if (char == '{') {
        depth++;
      } else if (char == '}') {
        depth--;
        if (depth == 0) {
          end = i + 1;
          break;
        }
      }
    }
    if (end > start) {
      bodies.add(code.substring(start, end));
    }
  }

  final arrowPattern = RegExp(r'\bbuild\s*\([^)]*\)\s*=>');
  for (final match in arrowPattern.allMatches(code)) {
    final start = match.end;
    var parenDepth = 0;
    var braceDepth = 0;
    var bracketDepth = 0;
    var end = code.length;
    for (var i = start; i < code.length; i++) {
      final char = code[i];
      if (char == '(') {
        parenDepth++;
      } else if (char == ')') {
        parenDepth--;
      } else if (char == '{') {
        braceDepth++;
      } else if (char == '}') {
        braceDepth--;
      } else if (char == '[') {
        bracketDepth++;
      } else if (char == ']') {
        bracketDepth--;
      } else if (char == ';' &&
          parenDepth == 0 &&
          braceDepth == 0 &&
          bracketDepth == 0) {
        end = i + 1;
        break;
      }
    }
    if (end > start) {
      bodies.add(code.substring(start, end));
    }
  }
  return bodies;
}

List<String> _collectAnchorHrefs(Component page) {
  final hrefs = <String>[];
  _walkTree(
    page,
    onDom: (dom) {
      if (dom.tag == 'a') {
        final href = dom.attributes?['href'];
        if (href != null) {
          hrefs.add(href);
        }
      }
    },
  );
  return hrefs;
}

void main() {
  group('(Issue #540) DocsMigrationBlocPage', () {
    test('defines expected TOC headings and matching anchor IDs', () {
      const page = DocsMigrationBlocPage();
      expect(DocsMigrationBlocPage.headings, isNotEmpty);

      final anchors = DocsMigrationBlocPage.headings
          .map((h) => h.anchor)
          .toList();
      expect(
        anchors,
        containsAll([
          'overview-differences',
          'coexistence-strangler-fig',
          'translation-matrix',
          'cubit-migration',
          'bloc-migration',
          'repository-provider-migration',
          'observer-migration',
          'ui-migration',
          'build-when-listen-when',
          'testing-migration',
        ]),
      );

      final renderedIds = <String>{};
      _walkTree(
        page,
        onDom: (dom) {
          final id = dom.id;
          if (id != null && id.isNotEmpty) {
            renderedIds.add(id);
          }
        },
      );

      for (final heading in DocsMigrationBlocPage.headings) {
        expect(
          renderedIds,
          contains(heading.anchor),
          reason:
              'TOC heading "${heading.title}" references anchor '
              '"${heading.anchor}" which must exist in the rendered DOM.',
        );
      }
    });

    test('is registered in DocsRegistry with matching headings', () {
      final section = DocsRegistry.resolveSection('migration-bloc');
      expect(section.id, equals('migration-bloc'));
      expect(section.path, equals('/docs/migration-bloc'));
      expect(section.headings, equals(DocsMigrationBlocPage.headings));
      expect(section.builder(), isA<DocsMigrationBlocPage>());
    });

    test('renders required coexistence, repository, observer, and buildWhen/listenWhen content', () {
      final content = _collectFullPageContent(const DocsMigrationBlocPage());

      // Side-by-side coexistence
      for (final token in [
        'bloc_signals_bloc',
        'toBlocSignal',
        'toClassicBloc',
        'toClassicCubit',
        'autoClose',
        'BlocSignalProvider.value',
        'toStream',
      ]) {
        expect(
          content,
          contains(token),
          reason: 'Expected coexistence section to document $token',
        );
      }

      // RepositoryProvider migration
      for (final token in [
        'RepositoryProvider',
        'MultiRepositoryProvider',
        'BlocSignalBase',
        'package:provider',
        'get_it',
        'InheritedWidget',
      ]) {
        expect(
          content,
          contains(token),
          reason: 'Expected RepositoryProvider section to document $token',
        );
      }

      // BlocObserver -> BlocSignalObserver migration & coexistence
      for (final token in [
        'BlocObserver',
        'BlocSignalObserver',
        'Bloc.observer',
        'addObserver',
        'removeObserver',
        'CompositeBlocSignalObserver',
        'onEventCompleted',
        'onTelemetry',
      ]) {
        expect(
          content,
          contains(token),
          reason: 'Expected Observer section to document $token',
        );
      }

      // buildWhen / listenWhen mapping
      for (final token in [
        'buildWhen',
        'listenWhen',
        'BlocSignalBuilder',
        'BlocSignalSelector',
        'context.select',
        'BlocSignalListener',
        'BlocSignalConsumer',
        'take:',
        'takeWhile:',
        '.transition',
        'debounce:',
        'throttle:',
        'MultiBlocSignalListener',
      ]) {
        expect(
          content,
          contains(token),
          reason: 'Expected buildWhen/listenWhen section to document $token',
        );
      }
    });

    test('uses DocsSectionLink for internal docs cross-links with zero raw /docs/ anchors', () {
      final sectionLinks = <String>[];
      final rawDocsAnchors = <String>[];

      _walkTree(
        const DocsMigrationBlocPage(),
        onComponent: (c) {
          if (c is DocsSectionLink) {
            sectionLinks.add(c.sectionId);
            expect(
              DocsRegistry.maybeResolveSection(c.sectionId),
              isNotNull,
              reason:
                  'DocsSectionLink targets unregistered section '
                  '"${c.sectionId}"',
            );
          }
        },
        onDom: (dom) {
          if (dom.tag == 'a') {
            final href = dom.attributes?['href'];
            if (href != null && href.startsWith('/docs/')) {
              rawDocsAnchors.add(href);
            }
          }
        },
      );

      expect(
        sectionLinks,
        containsAll([
          'pkg-bloc',
          'pkg-hydrate',
          'pkg-replay',
          'lifecycle-and-observers',
          'flutter-widgets',
          'flutter-providers',
        ]),
      );
      expect(
        rawDocsAnchors,
        isEmpty,
        reason:
            'DocsMigrationBlocPage must use DocsSectionLink instead of raw '
            '<a href="/docs/..."> links.',
      );
    });

    test('prose and code blocks avoid prohibited Latin abbreviations and nested links in headings', () {
      final anchorsInHeadings = <String>[];

      _walkTree(
        const DocsMigrationBlocPage(),
        onDom: (dom) {
          if (dom.tag == 'h2' || dom.tag == 'h3') {
            final children = dom.children;
            if (children != null) {
              for (final child in children) {
                _walkTree(
                  child,
                  onDom: (nested) {
                    if (nested.tag == 'a') {
                      anchorsInHeadings.add(
                        nested.attributes?['href'] ?? '<a without href>',
                      );
                    }
                  },
                );
              }
            }
          }
        },
      );

      final fullContent = _collectFullPageContent(
        const DocsMigrationBlocPage(),
      );
      expect(fullContent, isNotEmpty);
      expect(
        fullContent,
        isNot(matches(RegExp(r'\be\.g\.', caseSensitive: false))),
      );
      expect(
        fullContent,
        isNot(matches(RegExp(r'\bi\.e\.', caseSensitive: false))),
      );
      expect(anchorsInHeadings, isEmpty);
    });

    test('onTelemetry snippet uses named event and metadata parameters rather than positional attributes', () {
      final codeBlocks = _collectCodeBlocks(const DocsMigrationBlocPage());
      final telemetryBlocks = codeBlocks
          .where((block) => block.contains('onTelemetry'))
          .toList();

      expect(telemetryBlocks, isNotEmpty);
      for (final block in telemetryBlocks) {
        expect(
          block,
          matches(
            RegExp(
              r'void\s+onTelemetry\s*\([^)]*\{\s*Object\?\s+event,\s*Map<String,\s*dynamic>\?\s+metadata,?\s*\}\s*\)',
              dotAll: true,
            ),
          ),
          reason:
              'onTelemetry override must match live BlocSignalObserver '
              'signature with named {Object? event, Map<String, dynamic>? metadata}.',
        );
        expect(
          block,
          contains(
            'super.onTelemetry(bloc, name, event: event, metadata: metadata)',
          ),
        );
        expect(block, isNot(contains('Map<String, Object?> attributes')));
      }
    });

    test('takeWhile snippet uses a single-parameter state predicate rather than (previous, current)', () {
      final codeBlocks = _collectCodeBlocks(const DocsMigrationBlocPage());
      final takeWhileBlocks = codeBlocks
          .where((block) => block.contains('takeWhile:'))
          .toList();

      expect(takeWhileBlocks, isNotEmpty);
      for (final block in takeWhileBlocks) {
        expect(
          block,
          isNot(matches(RegExp(r'takeWhile:\s*\(\s*\w+\s*,\s*\w+\s*\)'))),
          reason:
              'takeWhile accepts a single-parameter predicate (S state), '
              'never (previous, current).',
        );
        expect(
          block,
          matches(RegExp(r'takeWhile:\s*\(\s*(current|state)\s*\)\s*=>')),
        );
      }
    });

    test('Step 1 coexistence prose resolves repositories via fb.RepositoryProvider.of rather than context.read', () {
      final proseBuffer = StringBuffer();
      _walkTree(
        const DocsMigrationBlocPage(),
        onComponent: (c) {
          if (c is Text) {
            proseBuffer.writeln(c.text);
          }
        },
      );
      final prose = proseBuffer.toString();

      expect(
        prose,
        contains('fb.RepositoryProvider.of<OrdersRepository>(context)'),
        reason:
            'Coexistence prose must direct readers to '
            'fb.RepositoryProvider.of<OrdersRepository>(context).',
      );
      expect(
        prose,
        isNot(contains('context.read<OrdersRepository>()')),
        reason:
            'Coexistence prose must not tell readers to call '
            'context.read<OrdersRepository>() which collides with '
            'BlocSignalProviderExtension.read.',
      );
    });

    test('never invokes adapter extensions inline inside a build() method', () {
      final codeBlocks = _collectCodeBlocks(const DocsMigrationBlocPage());
      final forbiddenAdapterCall = RegExp(
        r'\.(toClassicBloc|toClassicCubit|toBlocSignal|toStream)\s*\(',
      );

      expect(
        _extractBuildMethodBodies(
          'Widget build(BuildContext context) => Foo(b: bloc.toClassicBloc());',
        ),
        hasLength(1),
        reason: 'Helper must extract expression-bodied build() methods.',
      );

      for (final block in codeBlocks) {
        for (final body in _extractBuildMethodBodies(block)) {
          expect(
            body,
            isNot(matches(forbiddenAdapterCall)),
            reason:
                'DocsMigrationBlocPage code samples must not call adapter '
                'extensions inline inside build().',
          );
        }
      }
    });

    test('resolves CubitSignalToClassicCubitX API link without 404 BlocSignalToClassicCubitX href', () {
      expect(
        DocSymbol.cubitSignalToClassicCubitX.htmlFile,
        equals('CubitSignalToClassicCubitX.html'),
      );
      expect(
        DocSymbol.cubitSignalToClassicCubitX.url,
        endsWith('/bloc_signals_bloc/CubitSignalToClassicCubitX.html'),
      );

      final hrefs = _collectAnchorHrefs(const DocsMigrationBlocPage());
      expect(
        hrefs,
        contains(DocSymbol.cubitSignalToClassicCubitX.url),
        reason: 'DocsMigrationBlocPage must link to CubitSignalToClassicCubitX.html.',
      );
      expect(
        hrefs.where((href) => href.contains('BlocSignalToClassicCubitX.html')),
        isEmpty,
        reason:
            'DocsMigrationBlocPage must not emit a broken '
            'BlocSignalToClassicCubitX.html link.',
      );
    });
  });

  group('(Issue #540) DocsPkgBlocPage autoClose accuracy', () {
    test('documents that autoClose defaults to false rather than true', () {
      final content = _collectFullPageContent(const DocsPkgBlocPage());

      expect(
        content,
        isNot(contains('By default, adapting a classic Bloc with')),
      );
      expect(content, contains('autoClose'));
      expect(
        content,
        matches(RegExp(r'autoClose.*defaults?\s+to\s+false', dotAll: true)),
      );
    });

    test('never invokes adapter extensions inline inside a build() method', () {
      final codeBlocks = _collectCodeBlocks(const DocsPkgBlocPage());
      final forbiddenAdapterCall = RegExp(
        r'\.(toClassicBloc|toClassicCubit|toBlocSignal|toStream)\s*\(',
      );

      expect(codeBlocks, isNotEmpty);
      for (final block in codeBlocks) {
        for (final body in _extractBuildMethodBodies(block)) {
          expect(
            body,
            isNot(matches(forbiddenAdapterCall)),
            reason:
                'DocsPkgBlocPage code samples must not call adapter '
                'extensions inline inside build().',
          );
        }
      }
    });

    test('uses DocsSectionLink for internal docs cross-links with zero raw /docs/ anchors', () {
      final sectionLinks = <String>[];
      final rawDocsAnchors = <String>[];

      _walkTree(
        const DocsPkgBlocPage(),
        onComponent: (c) {
          if (c is DocsSectionLink) {
            sectionLinks.add(c.sectionId);
            expect(
              DocsRegistry.maybeResolveSection(c.sectionId),
              isNotNull,
              reason:
                  'DocsSectionLink targets unregistered section '
                  '"${c.sectionId}"',
            );
          }
        },
        onDom: (dom) {
          if (dom.tag == 'a') {
            final href = dom.attributes?['href'];
            if (href != null && href.startsWith('/docs/')) {
              rawDocsAnchors.add(href);
            }
          }
        },
      );

      expect(sectionLinks, contains('migration-bloc'));
      expect(
        rawDocsAnchors,
        isEmpty,
        reason:
            'DocsPkgBlocPage must use DocsSectionLink instead of raw '
            '<a href="/docs/..."> links.',
      );
    });

    test('prose and code blocks avoid prohibited Latin abbreviations', () {
      final fullContent = _collectFullPageContent(const DocsPkgBlocPage());
      expect(fullContent, isNotEmpty);
      expect(
        fullContent,
        isNot(matches(RegExp(r'\be\.g\.', caseSensitive: false))),
      );
      expect(
        fullContent,
        isNot(matches(RegExp(r'\bi\.e\.', caseSensitive: false))),
      );
    });

    test('resolves CubitSignalToClassicCubitX API link without 404 BlocSignalToClassicCubitX href', () {
      final hrefs = _collectAnchorHrefs(const DocsPkgBlocPage());
      expect(
        hrefs,
        contains(DocSymbol.cubitSignalToClassicCubitX.url),
        reason: 'DocsPkgBlocPage must link to CubitSignalToClassicCubitX.html.',
      );
      expect(
        hrefs.where((href) => href.contains('BlocSignalToClassicCubitX.html')),
        isEmpty,
        reason:
            'DocsPkgBlocPage must not emit a broken '
            'BlocSignalToClassicCubitX.html link.',
      );
    });
  });
}
