import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/docs_section_link.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_build_real_app.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_quickstart.dart';
import 'package:blocsignal_website/src/cubits/docs_cubit.dart';
import 'package:blocsignal_website/src/models/docs_registry.dart';
import 'package:jaspr/client.dart' as jaspr_client;
import 'package:jaspr/jaspr.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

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

void main() {
  group('(Issue #538) DocsBuildRealAppPage', () {
    test('defines expected TOC headings and matching anchor IDs', () {
      const page = DocsBuildRealAppPage();
      expect(page, isNotNull);
      expect(DocsBuildRealAppPage.headings, isNotEmpty);

      final anchors = DocsBuildRealAppPage.headings
          .map((h) => h.anchor)
          .toList();
      expect(
        anchors,
        containsAll([
          'app-architecture',
          'async-fetch-cubit',
          'task-list-screen',
          'create-task-form',
          'navigation-side-effects',
          'testing-async-cubit',
          'where-to-go-next',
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

      for (final heading in DocsBuildRealAppPage.headings) {
        expect(
          renderedIds,
          contains(heading.anchor),
          reason:
              'TOC heading "${heading.title}" references anchor '
              '"${heading.anchor}" which must exist in the rendered DOM.',
        );
      }
    });

    test('is registered under Getting Started after quickstart and before decision-matrix', () {
      final gettingStarted = DocsRegistry.categories.firstWhere(
        (c) => c.title == 'Getting Started',
      );
      final sectionIds = gettingStarted.sections.map((s) => s.id).toList();

      final quickstartIndex = sectionIds.indexOf('quickstart');
      final buildAppIndex = sectionIds.indexOf('build-real-app');
      final decisionMatrixIndex = sectionIds.indexOf('decision-matrix');

      expect(quickstartIndex, greaterThanOrEqualTo(0));
      expect(buildAppIndex, equals(quickstartIndex + 1));
      expect(decisionMatrixIndex, equals(buildAppIndex + 1));

      final section = DocsRegistry.resolveSection('build-real-app');
      expect(section.id, equals('build-real-app'));
      expect(section.category, equals('Getting Started'));
      expect(section.path, equals('/docs/build-real-app'));
      expect(section.headings, equals(DocsBuildRealAppPage.headings));

      final built = section.builder();
      expect(built, isA<DocsBuildRealAppPage>());
    });

    test('every DocsCodeBlock provides Dart 3.13 and Dart 3.5 snippets with complete imports', () {
      final blocks = <DocsCodeBlock>[];
      _walkTree(
        const DocsBuildRealAppPage(),
        onComponent: (c) {
          if (c is DocsCodeBlock) {
            blocks.add(c);
          }
        },
      );

      expect(blocks.length, greaterThanOrEqualTo(6));

      final asyncStateRegex = RegExp(
        r'\b(?:AsyncState|AsyncLoading|AsyncData|AsyncError)\b',
      );
      final computedRegex = RegExp(r'\bcomputed(?:<[^>]+>)?\(');

      var foundAsyncStateBlock = false;
      var foundComputedBlock = false;
      var foundExceptionCatch = false;
      var foundTestBlock = false;

      for (final block in blocks) {
        final label = block.displayTitle ?? 'Untitled';
        expect(
          block.dart313Code,
          isNotNull,
          reason: '$label must provide dart313Code',
        );
        expect(
          block.dart35Code,
          isNotNull,
          reason: '$label must provide dart35Code',
        );

        for (final snippet in [block.dart313Code!, block.dart35Code!]) {
          if (asyncStateRegex.hasMatch(snippet)) {
            foundAsyncStateBlock = true;
            expect(
              snippet,
              contains("import 'package:signals_core/signals_core.dart';"),
              reason:
                  '$label uses AsyncState types and must import '
                  'package:signals_core/signals_core.dart',
            );
          }

          if (computedRegex.hasMatch(snippet)) {
            foundComputedBlock = true;
            expect(
              snippet,
              contains("import 'package:signals_core/signals_core.dart';"),
              reason:
                  '$label uses computed() and must import '
                  'package:signals_core/signals_core.dart',
            );
          }

          if (snippet.contains('on Exception catch')) {
            foundExceptionCatch = true;
          }

          expect(
            snippet,
            isNot(contains('on Object catch')),
            reason:
                '$label must catch Exception rather than broad on Object catch',
          );
          expect(
            snippet,
            isNot(contains("StateError('offline')")),
            reason:
                '$label must throw Exception rather than StateError for '
                'recoverable offline failures',
          );

          expect(
            snippet,
            isNot(contains('context.watch<')),
            reason:
                '$label must not use context.watch<T>() to subscribe to state',
          );

          if (snippet.contains('blocSignalTest')) {
            foundTestBlock = true;
            expect(
              snippet,
              contains(
                "import 'package:bloc_signals_test/bloc_signals_test.dart';",
              ),
            );
            expect(
              snippet,
              isNot(contains('Future.delayed')),
              reason: '$label must not rely on Future.delayed hacks in tests',
            );
          }
        }
      }

      expect(foundAsyncStateBlock, isTrue);
      expect(foundComputedBlock, isTrue);
      expect(foundExceptionCatch, isTrue);
      expect(foundTestBlock, isTrue);
    });

    test('uses DocsSectionLink for all internal docs links with zero raw /docs/ anchors', () {
      final expectedLinks = <Component, List<String>>{
        const DocsQuickstartPage(): ['build-real-app'],
        const DocsBuildRealAppPage(): [
          'recipe-fine-grained-signals',
          'recipe-form-validation',
          'recipe-controllers',
          'recipe-one-shot',
          'recipe-caching',
          'recipe-batching',
          'testing-guide',
        ],
      };

      for (final entry in expectedLinks.entries) {
        final sectionLinks = <String>[];
        final rawDocsAnchors = <String>[];

        _walkTree(
          entry.key,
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
          containsAll(entry.value),
          reason:
              '${entry.key.runtimeType} must render DocsSectionLink controls '
              'for ${entry.value}.',
        );
        expect(
          rawDocsAnchors,
          isEmpty,
          reason:
              '${entry.key.runtimeType} must not render raw '
              '<a href="/docs/..."> links.',
        );
      }
    });

    test('prose avoids prohibited abbreviations (e.g. and i.e.)', () {
      final textBuffer = StringBuffer();
      _walkTree(
        const DocsBuildRealAppPage(),
        onComponent: (c) {
          if (c is Text) {
            textBuffer.writeln(c.text);
          }
        },
      );

      final prose = textBuffer.toString();
      expect(prose, isNotEmpty);
      expect(prose, isNot(matches(RegExp(r'\be\.g\.', caseSensitive: false))));
      expect(prose, isNot(matches(RegExp(r'\bi\.e\.', caseSensitive: false))));
    });

    test('h2 and h3 headings contain no nested <a> elements', () {
      var headingCount = 0;
      final anchorsInHeadings = <String>[];

      _walkTree(
        const DocsBuildRealAppPage(),
        onDom: (dom) {
          if (dom.tag == 'h2' || dom.tag == 'h3') {
            headingCount++;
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

      expect(headingCount, greaterThanOrEqualTo(7));
      expect(
        anchorsInHeadings,
        isEmpty,
        reason: 'Headings (h2/h3) must not contain nested <a> elements.',
      );
    });
  });

  group('(Issue #538) DocsSectionLink SPA Navigation', () {
    late String originalHref;

    setUp(() {
      originalHref = web.window.location.href;
    });

    tearDown(() {
      web.window.history.replaceState(null, '', originalHref);
    });

    test(
      'navigates DocsCubit from quickstart to build-real-app when clicked',
      () async {
        final host = web.document.createElement('div')
          ..id = 'docs-build-real-app-link-host';
        web.document.body!.appendChild(host);
        addTearDown(() => host.remove());

        final cubit = DocsCubit(initialSectionId: 'quickstart');
        addTearDown(cubit.close);

        jaspr_client.runApp(
          BlocSignalProvider<DocsCubit>.value(
            value: cubit,
            child: const DocsSectionLink(
              sectionId: 'build-real-app',
              label: 'Build a Real App',
            ),
          ),
          attachTo: '#docs-build-real-app-link-host',
        );

        await Future<void>.delayed(Duration.zero);

        final buttonEl =
            host.querySelector('button.docs-link') as web.HTMLButtonElement?;
        expect(buttonEl, isNotNull);
        expect(buttonEl!.textContent, equals('Build a Real App'));
        expect(cubit.stateValue.activeSectionId, equals('quickstart'));

        buttonEl.click();

        expect(cubit.stateValue.activeSectionId, equals('build-real-app'));
      },
    );
  });
}
