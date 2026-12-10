import 'package:bloc_signals_jaspr/bloc_signals_jaspr.dart';
import 'package:blocsignal_website/src/components/docs/docs_content.dart';
import 'package:blocsignal_website/src/components/docs/docs_section_link.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_learning_path.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_migration_bloc.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_overview.dart';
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
  group('(Issue #541) DocsLearningPathPage', () {
    test('defines expected TOC headings and matching DOM anchor IDs', () {
      const page = DocsLearningPathPage();
      expect(page, isNotNull);
      expect(DocsLearningPathPage.headings, isNotEmpty);

      final anchors = DocsLearningPathPage.headings
          .map((heading) => heading.anchor)
          .toList();
      expect(
        anchors,
        containsAll([
          'choosing-your-track',
          'newcomer-track',
          'classic-bloc-track',
          'beyond-the-tracks',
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

      for (final heading in DocsLearningPathPage.headings) {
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
      'is registered under Getting Started between overview and installation',
      () {
        final gettingStarted = DocsRegistry.categories.firstWhere(
          (category) => category.title == 'Getting Started',
        );
        final sectionIds = gettingStarted.sections
            .map((section) => section.id)
            .toList();

        final overviewIndex = sectionIds.indexOf('overview');
        final learningPathIndex = sectionIds.indexOf('learning-path');
        final installationIndex = sectionIds.indexOf('installation');

        expect(overviewIndex, equals(0));
        expect(learningPathIndex, equals(overviewIndex + 1));
        expect(installationIndex, equals(learningPathIndex + 1));

        final section = DocsRegistry.resolveSection('learning-path');
        expect(section.id, equals('learning-path'));
        expect(section.category, equals('Getting Started'));
        expect(section.path, equals('/docs/learning-path'));
        expect(section.headings, equals(DocsLearningPathPage.headings));
        expect(section.sourcePath, isNotEmpty);

        final built = section.builder();
        expect(built, isA<DocsLearningPathPage>());
      },
    );

    test('renders Newcomer and Classic-BLoC tracks with valid DocsSectionLink '
        'targets and zero raw /docs/ anchors', () {
      final sectionLinks = <String>[];
      final rawDocsAnchors = <String>[];

      _walkTree(
        const DocsLearningPathPage(),
        onComponent: (component) {
          if (component is DocsSectionLink) {
            sectionLinks.add(component.sectionId);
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

      const expectedTrackIds = [
        // Newcomer Track
        'state-management-primer',
        'installation',
        'quickstart',
        'build-real-app',
        'cubit-vs-bloc',
        'events-and-handlers',
        'flutter-providers',
        'flutter-widgets',
        'testing-guide',
        'recipe-domain-mixins',
        'recipe-fine-grained-signals',
        // Classic-BLoC Track
        'overview',
        'migration-bloc',
        'pkg-bloc',
        'signals-reactivity',
        'event-transformers',
        'flutter-context',
        'decision-matrix',
        'recipe-caching',
        // Beyond the Core Tracks
        'pkg-hydrate',
        'pkg-replay',
        'pkg-lint',
        'pkg-genui',
      ];

      expect(sectionLinks, containsAll(expectedTrackIds));
      for (final targetId in sectionLinks) {
        expect(targetId, isNotEmpty);
        expect(
          DocsRegistry.maybeResolveSection(targetId),
          isNotNull,
          reason:
              'DocsSectionLink target "$targetId" must resolve in DocsRegistry.',
        );
      }
      expect(rawDocsAnchors, isEmpty);
    });

    test('overview, quickstart, and migration-bloc entry pages link to '
        'learning-path via DocsSectionLink with zero raw /docs/ anchors', () {
      final entryPages = <Component>[
        const DocsOverviewPage(),
        const DocsQuickstartPage(),
        const DocsMigrationBlocPage(),
      ];

      for (final page in entryPages) {
        final sectionLinks = <String>[];
        final rawDocsAnchors = <String>[];

        _walkTree(
          page,
          onComponent: (component) {
            if (component is DocsSectionLink) {
              sectionLinks.add(component.sectionId);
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
          contains('learning-path'),
          reason:
              '${page.runtimeType} must render a DocsSectionLink to '
              '"learning-path".',
        );
        expect(rawDocsAnchors, isEmpty);
      }
    });

    test('prose avoids prohibited abbreviations (e.g. and i.e.)', () {
      final textBuffer = StringBuffer();
      _walkTree(
        const DocsLearningPathPage(),
        onComponent: (component) {
          if (component is Text) {
            textBuffer.writeln(component.text);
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
        const DocsLearningPathPage(),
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

      expect(headingCount, greaterThanOrEqualTo(4));
      expect(
        anchorsInHeadings,
        isEmpty,
        reason: 'Headings (h2/h3) must not contain nested <a> elements.',
      );
    });
  });

  group('(Issue #541) DocsLearningPathPage interactive navigation', () {
    late String originalHref;

    setUp(() {
      originalHref = web.window.location.href;
    });

    tearDown(() {
      web.window.history.replaceState(null, '', originalHref);
    });

    test(
      'tapping a track step DocsSectionLink updates DocsCubit active '
      'section, expands target category, and pushes browser history',
      () async {
        final host = web.document.createElement('div')
          ..id = 'docs-learning-path-nav-host';
        web.document.body!.appendChild(host);
        addTearDown(() => host.remove());

        final cubit = DocsCubit(initialSectionId: 'learning-path');
        addTearDown(cubit.close);

        jaspr_client.runApp(
          BlocSignalProvider<DocsCubit>.value(
            value: cubit,
            child: const DocsLearningPathPage(),
          ),
          attachTo: '#docs-learning-path-nav-host',
        );

        await Future<void>.delayed(Duration.zero);

        final buttons = host.querySelectorAll('button.docs-link');
        expect(buttons.length, greaterThan(0));

        web.HTMLButtonElement? migrationButton;
        for (var index = 0; index < buttons.length; index++) {
          final candidate = buttons.item(index) as web.HTMLButtonElement?;
          if (candidate != null &&
              (candidate.textContent?.contains('Migrating from') ?? false)) {
            migrationButton = candidate;
            break;
          }
        }

        expect(migrationButton, isNotNull);
        migrationButton!.click();

        expect(cubit.stateValue.activeSectionId, equals('migration-bloc'));
        expect(
          cubit.stateValue.expandedCategories,
          contains('Migration Guides'),
        );
        expect(web.window.location.pathname, equals('/docs/migration-bloc'));
      },
    );

    test('clicking DocsSectionLink when detached from DocsCubit is a safe '
        'no-op and unknown section IDs fall back to overview', () async {
      final host = web.document.createElement('div')
        ..id = 'docs-learning-path-detached-host';
      web.document.body!.appendChild(host);
      addTearDown(() => host.remove());

      jaspr_client.runApp(
        const DocsLearningPathPage(),
        attachTo: '#docs-learning-path-detached-host',
      );

      await Future<void>.delayed(Duration.zero);

      final firstButton =
          host.querySelector('button.docs-link') as web.HTMLButtonElement?;
      expect(firstButton, isNotNull);
      expect(() => firstButton!.click(), returnsNormally);

      final cubit = DocsCubit(initialSectionId: 'learning-path');
      addTearDown(cubit.close);

      cubit.selectSection('');
      expect(cubit.stateValue.activeSectionId, equals('overview'));

      cubit.selectSection('learning-path');
      expect(cubit.stateValue.activeSectionId, equals('learning-path'));

      cubit.selectSection('non-existent-section-id');
      expect(cubit.stateValue.activeSectionId, equals('overview'));
    });

    test('selectSection with pushHistory: false updates DocsCubit state '
        'without altering browser location pathname', () {
      final initialPathname = web.window.location.pathname;
      final cubit = DocsCubit(initialSectionId: 'learning-path');
      addTearDown(cubit.close);

      cubit.selectSection('quickstart', pushHistory: false);

      expect(cubit.stateValue.activeSectionId, equals('quickstart'));
      expect(web.window.location.pathname, equals(initialPathname));
    });

    test('DocsContent renders DocsToc, GitHub edit link, pagination, and '
        'transitions article and TOC when clicking a track step', () async {
      final host = web.document.createElement('div')
        ..id = 'docs-learning-path-content-host';
      web.document.body!.appendChild(host);
      addTearDown(() => host.remove());

      final cubit = DocsCubit(initialSectionId: 'learning-path');
      addTearDown(cubit.close);

      jaspr_client.runApp(
        BlocSignalProvider<DocsCubit>.value(
          value: cubit,
          child: const DocsContent(),
        ),
        attachTo: '#docs-learning-path-content-host',
      );

      await Future<void>.delayed(Duration.zero);

      // Verify initial article heading
      final initialH1 = host.querySelector('h1');
      expect(initialH1?.textContent, equals('Guided Learning Path'));

      // Verify DocsToc anchors match DocsLearningPathPage.headings
      final tocLinks = host.querySelectorAll('a.docs-toc-link');
      final tocHrefs = <String>[];
      for (var i = 0; i < tocLinks.length; i++) {
        final anchor = tocLinks.item(i) as web.HTMLAnchorElement?;
        final href = anchor?.getAttribute('href');
        if (href != null) {
          tocHrefs.add(href);
        }
      }
      expect(
        tocHrefs,
        equals(
          DocsLearningPathPage.headings
              .map((heading) => '#${heading.anchor}')
              .toList(),
        ),
      );

      // Verify GitHub sourcePath edit link
      final metaLinks = host.querySelectorAll('a.docs-toc-meta-link');
      final metaHrefs = <String>[];
      for (var i = 0; i < metaLinks.length; i++) {
        final anchor = metaLinks.item(i) as web.HTMLAnchorElement?;
        final href = anchor?.getAttribute('href');
        if (href != null) {
          metaHrefs.add(href);
        }
      }
      expect(
        metaHrefs,
        contains(
          'https://github.com/RandalSchwartz/BlocSignal/tree/main/'
          'website/lib/src/components/docs/pages/docs_learning_path.dart',
        ),
      );

      // Verify .docs-pagination Previous (overview) / Next (installation)
      final prevBtn = host.querySelector(
        '.docs-pagination .docs-pager-btn.prev',
      );
      final nextBtn = host.querySelector(
        '.docs-pagination .docs-pager-btn.next',
      );
      expect(prevBtn?.textContent, contains('Overview'));
      expect(nextBtn?.textContent, contains('Installation'));

      // Click a track step DocsSectionLink and verify DOM article & TOC transition
      final buttons = host.querySelectorAll('button.docs-link');
      web.HTMLButtonElement? migrationButton;
      for (var i = 0; i < buttons.length; i++) {
        final candidate = buttons.item(i) as web.HTMLButtonElement?;
        if (candidate != null &&
            (candidate.textContent?.contains('Migrating from') ?? false)) {
          migrationButton = candidate;
          break;
        }
      }
      expect(migrationButton, isNotNull);
      migrationButton!.click();

      await Future<void>.delayed(Duration.zero);

      expect(cubit.stateValue.activeSectionId, equals('migration-bloc'));
      expect(
        host.querySelector('h1')?.textContent,
        equals('Migrating from package:bloc'),
      );

      final updatedTocLinks = host.querySelectorAll('a.docs-toc-link');
      final updatedTocHrefs = <String>[];
      for (var i = 0; i < updatedTocLinks.length; i++) {
        final anchor = updatedTocLinks.item(i) as web.HTMLAnchorElement?;
        final href = anchor?.getAttribute('href');
        if (href != null) {
          updatedTocHrefs.add(href);
        }
      }
      expect(
        updatedTocHrefs,
        equals(
          DocsMigrationBlocPage.headings
              .map((heading) => '#${heading.anchor}')
              .toList(),
        ),
      );
    });
  });
}
