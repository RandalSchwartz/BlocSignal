import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/docs_section_link.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_decision_matrix.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_overview.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_state_management_primer.dart';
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
  group('(Issue #539) DocsStateManagementPrimerPage', () {
    test('defines expected TOC headings and matching anchor IDs', () {
      const page = DocsStateManagementPrimerPage();
      expect(page, isNotNull);
      expect(DocsStateManagementPrimerPage.headings, isNotEmpty);

      final anchors = DocsStateManagementPrimerPage.headings
          .map((h) => h.anchor)
          .toList();
      expect(
        anchors,
        containsAll([
          'what-is-state',
          'how-reactivity-works',
          'core-building-blocks',
          'connecting-to-ui',
          'glossary',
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

      for (final heading in DocsStateManagementPrimerPage.headings) {
        expect(
          renderedIds,
          contains(heading.anchor),
          reason:
              'TOC heading "${heading.title}" references anchor '
              '"${heading.anchor}" which must exist in the rendered DOM.',
        );
      }
    });

    test(
      'is registered under Getting Started immediately before quickstart',
      () {
        final gettingStarted = DocsRegistry.categories.firstWhere(
          (c) => c.title == 'Getting Started',
        );
        final sectionIds = gettingStarted.sections.map((s) => s.id).toList();

        final primerIndex = sectionIds.indexOf('state-management-primer');
        final quickstartIndex = sectionIds.indexOf('quickstart');

        expect(primerIndex, greaterThanOrEqualTo(0));
        expect(quickstartIndex, equals(primerIndex + 1));

        final section = DocsRegistry.resolveSection('state-management-primer');
        expect(section.id, equals('state-management-primer'));
        expect(section.category, equals('Getting Started'));
        expect(section.path, equals('/docs/state-management-primer'));
        expect(
          section.headings,
          equals(DocsStateManagementPrimerPage.headings),
        );

        final built = section.builder();
        expect(built, isA<DocsStateManagementPrimerPage>());
      },
    );

    test('code snippets include complete imports and awaited close()', () {
      final blocks = <DocsCodeBlock>[];
      _walkTree(
        const DocsStateManagementPrimerPage(),
        onComponent: (c) {
          if (c is DocsCodeBlock) {
            blocks.add(c);
          }
        },
      );

      final cubitBlock = blocks.firstWhere(
        (b) => b.title == 'counter_cubit.dart',
      );
      for (final snippet in [cubitBlock.dart313Code!, cubitBlock.dart35Code!]) {
        expect(
          snippet,
          contains("import 'package:bloc_signals/bloc_signals.dart';"),
        );
        expect(
          snippet,
          contains("import 'package:signals_core/signals_core.dart';"),
        );
        expect(snippet, contains('Future<void> main() async'));
        expect(snippet, contains('await counter.close();'));
      }

      final viewBlock = blocks.firstWhere(
        (b) => b.title == 'counter_view.dart',
      );
      for (final snippet in [viewBlock.dart313Code!, viewBlock.dart35Code!]) {
        expect(snippet, contains("import 'counter_cubit.dart';"));
      }
    });

    test('overview, decision matrix, and primer pages use DocsSectionLink with '
        'zero raw /docs/ anchor tags', () {
      final expectedLinks = <Component, List<String>>{
        const DocsOverviewPage(): ['state-management-primer'],
        const DocsDecisionMatrixPage(): ['state-management-primer'],
        const DocsStateManagementPrimerPage(): [
          'quickstart',
          'decision-matrix',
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
              '${entry.key.runtimeType} must not render raw <a href="/docs/..."> '
              'links that bypass SPA DocsCubit navigation.',
        );
      }
    });
  });

  group('(Issue #539) DocsSectionLink', () {
    late String originalHref;

    setUp(() {
      originalHref = web.window.location.href;
    });

    tearDown(() {
      web.window.history.replaceState(null, '', originalHref);
    });

    test(
      'builds a button and handles onClick safely when detached from DocsCubit',
      () async {
        final host = web.document.createElement('div')
          ..id = 'docs-section-link-detached-host';
        web.document.body!.appendChild(host);
        addTearDown(() => host.remove());

        jaspr_client.runApp(
          const DocsSectionLink(
            sectionId: 'quickstart',
            label: 'Quickstart Guide',
          ),
          attachTo: '#docs-section-link-detached-host',
        );

        await Future<void>.delayed(Duration.zero);

        final buttonEl =
            host.querySelector('button.docs-link') as web.HTMLButtonElement?;
        expect(buttonEl, isNotNull);
        expect(buttonEl!.type, equals('button'));
        expect(buttonEl.textContent, equals('Quickstart Guide'));

        expect(() => buttonEl.click(), returnsNormally);
      },
    );

    test('updates DocsCubit.stateValue.activeSectionId when clicked inside '
        'BlocSignalProvider<DocsCubit>', () async {
      final host = web.document.createElement('div')
        ..id = 'docs-section-link-test-host';
      web.document.body!.appendChild(host);
      addTearDown(() => host.remove());

      final cubit = DocsCubit(initialSectionId: 'overview');
      addTearDown(cubit.close);

      jaspr_client.runApp(
        BlocSignalProvider<DocsCubit>.value(
          value: cubit,
          child: const DocsSectionLink(
            sectionId: 'state-management-primer',
            label: 'New to State Management?',
          ),
        ),
        attachTo: '#docs-section-link-test-host',
      );

      // Allow Jaspr client binding to flush the initial DOM mount.
      await Future<void>.delayed(Duration.zero);

      final buttonEl =
          host.querySelector('button.docs-link') as web.HTMLButtonElement?;
      expect(buttonEl, isNotNull);
      expect(buttonEl!.textContent, equals('New to State Management?'));
      expect(cubit.stateValue.activeSectionId, equals('overview'));

      buttonEl.click();

      expect(
        cubit.stateValue.activeSectionId,
        equals('state-management-primer'),
      );
    });
  });
}
