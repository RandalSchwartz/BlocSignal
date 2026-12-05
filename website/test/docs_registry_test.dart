import 'package:blocsignal_website/src/components/docs/docs_content.dart';
import 'package:blocsignal_website/src/models/app_route.dart';
import 'package:blocsignal_website/src/models/docs_registry.dart';
import 'package:blocsignal_website/src/models/string_escape.dart';
import 'package:test/test.dart';

void main() {
  group('DocsRegistry', () {
    test('contains all expected documentation categories', () {
      final categories = DocsRegistry.categories;
      expect(categories, isNotEmpty);
      expect(
        categories.map((c) => c.title),
        containsAll([
          'Getting Started',
          'Core Concepts',
          'Flutter Integration',
          'Testing',
          'Satellite Packages',
          'Architecture & Recipes',
          'Migration Guides',
        ]),
      );
    });

    test('resolveSection returns matching section by id', () {
      final overview = DocsRegistry.resolveSection('overview');
      expect(overview.id, equals('overview'));
      expect(overview.title, equals('Overview & Why BlocSignal'));
      expect(overview.category, equals('Getting Started'));

      final installation = DocsRegistry.resolveSection('installation');
      expect(installation.id, equals('installation'));
      expect(installation.path, equals('/docs/installation'));

      final quickstart = DocsRegistry.resolveSection('quickstart');
      expect(quickstart.id, equals('quickstart'));
      expect(quickstart.path, equals('/docs/quickstart'));

      final decisionMatrix = DocsRegistry.resolveSection('decision-matrix');
      expect(decisionMatrix.id, equals('decision-matrix'));
      expect(decisionMatrix.path, equals('/docs/decision-matrix'));
      expect(decisionMatrix.category, equals('Getting Started'));

      final cubitVsBloc = DocsRegistry.resolveSection('cubit-vs-bloc');
      expect(cubitVsBloc.id, equals('cubit-vs-bloc'));
      expect(cubitVsBloc.category, equals('Core Concepts'));

      final stateModeling = DocsRegistry.resolveSection('state-modeling');
      expect(stateModeling.id, equals('state-modeling'));
      expect(stateModeling.category, equals('Core Concepts'));

      final events = DocsRegistry.resolveSection('events-and-handlers');
      expect(events.id, equals('events-and-handlers'));

      final transformers = DocsRegistry.resolveSection('event-transformers');
      expect(transformers.id, equals('event-transformers'));

      final lifecycle = DocsRegistry.resolveSection('lifecycle-and-observers');
      expect(lifecycle.id, equals('lifecycle-and-observers'));

      final reactivity = DocsRegistry.resolveSection('signals-reactivity');
      expect(reactivity.id, equals('signals-reactivity'));

      final flutterProviders = DocsRegistry.resolveSection('flutter-providers');
      expect(flutterProviders.id, equals('flutter-providers'));
      expect(flutterProviders.category, equals('Flutter Integration'));

      final flutterWidgets = DocsRegistry.resolveSection('flutter-widgets');
      expect(flutterWidgets.id, equals('flutter-widgets'));
      expect(flutterWidgets.category, equals('Flutter Integration'));

      final flutterContext = DocsRegistry.resolveSection('flutter-context');
      expect(flutterContext.id, equals('flutter-context'));
      expect(flutterContext.category, equals('Flutter Integration'));

      final testingGuide = DocsRegistry.resolveSection('testing-guide');
      expect(testingGuide.id, equals('testing-guide'));
      expect(testingGuide.category, equals('Testing'));

      final pkgHydrate = DocsRegistry.resolveSection('pkg-hydrate');
      expect(pkgHydrate.id, equals('pkg-hydrate'));
      expect(pkgHydrate.category, equals('Satellite Packages'));

      final pkgReplay = DocsRegistry.resolveSection('pkg-replay');
      expect(pkgReplay.id, equals('pkg-replay'));
      expect(pkgReplay.category, equals('Satellite Packages'));

      final pkgRiverpod = DocsRegistry.resolveSection('pkg-riverpod');
      expect(pkgRiverpod.id, equals('pkg-riverpod'));
      expect(pkgRiverpod.category, equals('Satellite Packages'));

      final pkgBloc = DocsRegistry.resolveSection('pkg-bloc');
      expect(pkgBloc.id, equals('pkg-bloc'));
      expect(pkgBloc.category, equals('Satellite Packages'));

      final pkgOtel = DocsRegistry.resolveSection('pkg-otel');
      expect(pkgOtel.id, equals('pkg-otel'));
      expect(pkgOtel.category, equals('Satellite Packages'));

      final pkgDevtools = DocsRegistry.resolveSection('pkg-devtools');
      expect(pkgDevtools.id, equals('pkg-devtools'));
      expect(pkgDevtools.category, equals('Satellite Packages'));

      final pkgLint = DocsRegistry.resolveSection('pkg-lint');
      expect(pkgLint.id, equals('pkg-lint'));
      expect(pkgLint.category, equals('Satellite Packages'));

      final pkgJaspr = DocsRegistry.resolveSection('pkg-jaspr');
      expect(pkgJaspr.id, equals('pkg-jaspr'));
      expect(pkgJaspr.category, equals('Satellite Packages'));

      final recipeOneShot = DocsRegistry.resolveSection('recipe-one-shot');
      expect(recipeOneShot.id, equals('recipe-one-shot'));
      expect(recipeOneShot.category, equals('Architecture & Recipes'));

      final recipeFormValidation = DocsRegistry.resolveSection(
        'recipe-form-validation',
      );
      expect(recipeFormValidation.id, equals('recipe-form-validation'));
      expect(recipeFormValidation.category, equals('Architecture & Recipes'));

      final recipeControllers = DocsRegistry.resolveSection(
        'recipe-controllers',
      );
      expect(recipeControllers.id, equals('recipe-controllers'));
      expect(recipeControllers.category, equals('Architecture & Recipes'));

      final recipeCaching = DocsRegistry.resolveSection('recipe-caching');
      expect(recipeCaching.id, equals('recipe-caching'));
      expect(recipeCaching.category, equals('Architecture & Recipes'));

      final recipeBatching = DocsRegistry.resolveSection('recipe-batching');
      expect(recipeBatching.id, equals('recipe-batching'));
      expect(recipeBatching.category, equals('Architecture & Recipes'));

      final migrationBloc = DocsRegistry.resolveSection('migration-bloc');
      expect(migrationBloc.id, equals('migration-bloc'));
      expect(migrationBloc.category, equals('Migration Guides'));

      final migrationRiverpod = DocsRegistry.resolveSection(
        'migration-riverpod',
      );
      expect(migrationRiverpod.id, equals('migration-riverpod'));
      expect(migrationRiverpod.category, equals('Migration Guides'));

      // Variations with trailing slashes, index.html, and full paths
      expect(
        DocsRegistry.resolveSection('installation/').id,
        equals('installation'),
      );
      expect(
        DocsRegistry.resolveSection('/docs/installation/').id,
        equals('installation'),
      );
      expect(
        DocsRegistry.resolveSection('/docs/quickstart/index.html').id,
        equals('quickstart'),
      );
      expect(
        DocsRegistry.resolveSection('/docs/cubit-vs-bloc').id,
        equals('cubit-vs-bloc'),
      );
      expect(
        DocsRegistry.resolveSection('/docs/pkg-hydrate').id,
        equals('pkg-hydrate'),
      );
      expect(
        DocsRegistry.resolveSection('/docs/pkg-bloc').id,
        equals('pkg-bloc'),
      );
      expect(
        DocsRegistry.resolveSection('/docs/migration-bloc').id,
        equals('migration-bloc'),
      );
    });

    test('resolveSection falls back to first section on unknown id', () {
      final fallback = DocsRegistry.resolveSection('unknown-section-123');
      expect(fallback.id, equals('overview'));
    });

    test('getAdjacentSections returns correct prev and next sections', () {
      // First section has no previous
      final (firstPrev, firstNext) = DocsRegistry.getAdjacentSections(
        'overview',
      );
      expect(firstPrev, isNull);
      expect(firstNext?.id, equals('learning-path'));

      // Learning path sits between overview and installation
      final (learningPrev, learningNext) = DocsRegistry.getAdjacentSections(
        'learning-path',
      );
      expect(learningPrev?.id, equals('overview'));
      expect(learningNext?.id, equals('installation'));

      // Middle section has both prev and next
      final (midPrev, midNext) = DocsRegistry.getAdjacentSections(
        'installation',
      );
      expect(midPrev?.id, equals('learning-path'));
      expect(midNext?.id, equals('state-management-primer'));

      final (primerPrev, primerNext) = DocsRegistry.getAdjacentSections(
        'state-management-primer',
      );
      expect(primerPrev?.id, equals('installation'));
      expect(primerNext?.id, equals('quickstart'));

      final (buildAppPrev, buildAppNext) = DocsRegistry.getAdjacentSections(
        'build-real-app',
      );
      expect(buildAppPrev?.id, equals('quickstart'));
      expect(buildAppNext?.id, equals('decision-matrix'));

      // Unknown section returns (null, null)
      final (nonePrev, noneNext) = DocsRegistry.getAdjacentSections(
        'nonexistent',
      );
      expect(nonePrev, isNull);
      expect(noneNext, isNull);
    });

    test('all registered section builders instantiate valid components', () {
      for (final category in DocsRegistry.categories) {
        for (final section in category.sections) {
          final component = section.builder();
          expect(component, isNotNull, reason: 'Failed building ${section.id}');
        }
      }
    });
  });

  group('AppRoute & Location Parsing', () {
    test('fromLocation resolves /docs and sub-paths to AppRoute.docs', () {
      expect(AppRoute.fromLocation(path: '/docs'), equals(AppRoute.docs));
      expect(
        AppRoute.fromLocation(path: '/docs/overview'),
        equals(AppRoute.docs),
      );
      expect(
        AppRoute.fromLocation(path: '/docs/installation'),
        equals(AppRoute.docs),
      );
      expect(
        AppRoute.fromLocation(path: '/docs/quickstart'),
        equals(AppRoute.docs),
      );
      expect(
        AppRoute.fromLocation(hash: '#docs/quickstart'),
        equals(AppRoute.docs),
      );
    });

    test('fromLocation resolves other routes correctly', () {
      expect(AppRoute.fromLocation(path: '/'), equals(AppRoute.home));
      expect(
        AppRoute.fromLocation(path: '/showcase'),
        equals(AppRoute.showcase),
      );
      expect(
        AppRoute.fromLocation(path: '/ported-examples'),
        equals(AppRoute.portedExamples),
      );
      expect(
        AppRoute.fromLocation(path: '/minesweeper'),
        equals(AppRoute.minesweeper),
      );
      expect(
        AppRoute.fromLocation(path: '/publications'),
        equals(AppRoute.publications),
      );
      expect(
        AppRoute.fromLocation(path: '/playground'),
        equals(AppRoute.playground),
      );
    });
  });

  group(
    'DocsContent Section Mapping & Source Path Verification (scars.md:71)',
    () {
      test('all registered sections have non-empty TOC headings and '
          'existing source paths', () {
        final allSections = DocsRegistry.categories
            .expand((c) => c.sections)
            .toList();
        expect(allSections, isNotEmpty);

        for (final section in allSections) {
          final headings = DocsContent.getHeadingsForSection(section.id);
          expect(
            headings,
            isNotEmpty,
            reason:
                'Section "${section.id}" (${section.title}) must have '
                'non-empty TOC headings in DocsContent.getHeadingsForSection',
          );

          final sourcePath = DocsContent.getSourcePathForSection(section.id);
          expect(
            sourcePath,
            isNotEmpty,
            reason:
                'Section "${section.id}" (${section.title}) must have '
                'a non-empty source file path in DocsContent.getSourcePathForSection',
          );
          expect(
            sourcePath,
            startsWith('website/lib/src/components/docs/pages/docs_'),
            reason:
                'Source path for section "${section.id}" must point to a docs '
                'page component: $sourcePath',
          );
          expect(
            sourcePath,
            endsWith('.dart'),
            reason:
                'Source path for section "${section.id}" must be a Dart file: '
                '$sourcePath',
          );
        }
      });

      test('unknown section returns empty headings and fallback path', () {
        expect(
          DocsContent.getHeadingsForSection('nonexistent_section'),
          isEmpty,
        );
        expect(
          DocsContent.getSourcePathForSection('nonexistent_section'),
          equals('website/lib/src/models/docs_registry.dart'),
        );
      });

      test(
        '(Issue #313) testing-guide includes widget-golden-mocking TOC heading',
        () {
          final headings = DocsContent.getHeadingsForSection('testing-guide');
          expect(
            headings.map((h) => h.anchor),
            contains('widget-golden-mocking'),
          );
          final mockingHeading = headings.firstWhere(
            (h) => h.anchor == 'widget-golden-mocking',
          );
          expect(
            mockingHeading.title,
            equals('7. Mocking & Faking (Widget & Golden Tests)'),
          );
        },
      );
    },
  );

  group('(Issue #330: R16) Static Routes & Publication String Escaping', () {
    test('DocsRegistry.allStaticRoutes includes all top-level and section routes without duplicates', () {
      final allStaticRoutes = DocsRegistry.allStaticRoutes;
      expect(
        allStaticRoutes,
        containsAll([
          'showcase',
          'ported-examples',
          'minesweeper',
          'publications',
          'playground',
          'docs',
        ]),
      );
      expect(allStaticRoutes, contains('docs/pkg-bloc'));
      expect(allStaticRoutes, contains('docs/recipe-domain-mixins'));

      final expectedRoutes = [
        'showcase',
        'ported-examples',
        'minesweeper',
        'publications',
        'playground',
        'docs',
        for (final category in DocsRegistry.categories)
          for (final section in category.sections) 'docs/${section.id}',
      ];

      expect(allStaticRoutes, equals(expectedRoutes));
      expect(
        allStaticRoutes.toSet().length,
        equals(allStaticRoutes.length),
        reason: 'allStaticRoutes must not contain duplicate entries',
      );
    });

    test('escapeDartString properly escapes backslashes, dollar signs, quotes, and newlines', () {
      expect(escapeDartString(r'\'), equals(r'\\'));
      expect(
        escapeDartString(r'$100 and ${foo}'),
        equals(r'\$100 and \${foo}'),
      );
      expect(escapeDartString("It's"), equals(r"It\'s"));
      expect(escapeDartString('a\r\nb'), equals(r'a\r\nb'));
      expect(
        escapeDartString(r"Cost: $50 \ 'quote'"),
        equals(r"Cost: \$50 \\ \'quote\'"),
      );
    });
  });

  group('(Issue #334: R20) Consolidated DocSectionItem Metadata & Lookup', () {
    test('every DocSectionItem directly exposes non-empty headings and a valid sourcePath', () {
      final allSections = DocsRegistry.categories
          .expand((c) => c.sections)
          .toList();
      expect(allSections, isNotEmpty);

      for (final section in allSections) {
        expect(
          section.headings,
          isNotEmpty,
          reason:
              'Section "${section.id}" must directly expose non-empty headings',
        );
        expect(
          section.headings,
          equals(DocsContent.getHeadingsForSection(section.id)),
        );

        expect(
          section.sourcePath,
          startsWith('website/lib/src/components/docs/pages/docs_'),
          reason:
              'Section "${section.id}" sourcePath must point to a docs page component',
        );
        expect(section.sourcePath, endsWith('.dart'));
        expect(
          section.sourcePath,
          equals(DocsContent.getSourcePathForSection(section.id)),
        );
      }
    });

    test('maybeResolveSection returns matching DocSectionItem or null on unknown section', () {
      final overview = DocsRegistry.maybeResolveSection('overview');
      expect(overview, isNotNull);
      expect(overview!.id, equals('overview'));

      final pkgBloc = DocsRegistry.maybeResolveSection(
        '/docs/pkg-bloc/index.html',
      );
      expect(pkgBloc, isNotNull);
      expect(pkgBloc!.id, equals('pkg-bloc'));

      final unknown = DocsRegistry.maybeResolveSection('nonexistent_section');
      expect(unknown, isNull);

      final fallback = DocsRegistry.resolveSection('nonexistent_section');
      expect(fallback.id, equals('overview'));
    });
  });

  group('(Issue #294) GenUI Package Documentation Sections', () {
    test('pkg-genui is registered under Satellite Packages with TOC headings and sourcePath', () {
      final pkgGenui = DocsRegistry.resolveSection('pkg-genui');
      expect(pkgGenui.id, equals('pkg-genui'));
      expect(pkgGenui.title, equals('bloc_signals_genui'));
      expect(pkgGenui.path, equals('/docs/pkg-genui'));
      expect(pkgGenui.category, equals('Satellite Packages'));
      expect(
        pkgGenui.sourcePath,
        equals('website/lib/src/components/docs/pages/docs_pkg_genui.dart'),
      );
      expect(pkgGenui.headings, isNotEmpty);
      expect(
        DocsContent.getHeadingsForSection('pkg-genui'),
        equals(pkgGenui.headings),
      );
      expect(
        DocsContent.getSourcePathForSection('pkg-genui'),
        equals('website/lib/src/components/docs/pages/docs_pkg_genui.dart'),
      );
    });

    test('pkg-genui-flutter is registered under Satellite Packages with TOC headings and sourcePath', () {
      final pkgGenuiFlutter = DocsRegistry.resolveSection('pkg-genui-flutter');
      expect(pkgGenuiFlutter.id, equals('pkg-genui-flutter'));
      expect(pkgGenuiFlutter.title, equals('bloc_signals_genui_flutter'));
      expect(pkgGenuiFlutter.path, equals('/docs/pkg-genui-flutter'));
      expect(pkgGenuiFlutter.category, equals('Satellite Packages'));
      expect(
        pkgGenuiFlutter.sourcePath,
        equals(
          'website/lib/src/components/docs/pages/docs_pkg_genui_flutter.dart',
        ),
      );
      expect(pkgGenuiFlutter.headings, isNotEmpty);
      expect(
        DocsContent.getHeadingsForSection('pkg-genui-flutter'),
        equals(pkgGenuiFlutter.headings),
      );
      expect(
        DocsContent.getSourcePathForSection('pkg-genui-flutter'),
        equals(
          'website/lib/src/components/docs/pages/docs_pkg_genui_flutter.dart',
        ),
      );
    });

    test('pkg-genui-jaspr is registered under Satellite Packages with TOC headings and sourcePath', () {
      final pkgGenuiJaspr = DocsRegistry.resolveSection('pkg-genui-jaspr');
      expect(pkgGenuiJaspr.id, equals('pkg-genui-jaspr'));
      expect(pkgGenuiJaspr.title, equals('bloc_signals_genui_jaspr'));
      expect(pkgGenuiJaspr.path, equals('/docs/pkg-genui-jaspr'));
      expect(pkgGenuiJaspr.category, equals('Satellite Packages'));
      expect(
        pkgGenuiJaspr.sourcePath,
        equals(
          'website/lib/src/components/docs/pages/docs_pkg_genui_jaspr.dart',
        ),
      );
      expect(pkgGenuiJaspr.headings, isNotEmpty);
      expect(
        DocsContent.getHeadingsForSection('pkg-genui-jaspr'),
        equals(pkgGenuiJaspr.headings),
      );
      expect(
        DocsContent.getSourcePathForSection('pkg-genui-jaspr'),
        equals(
          'website/lib/src/components/docs/pages/docs_pkg_genui_jaspr.dart',
        ),
      );
    });
  });

  group('(Issue #263) Fine-Grained Signals Recipe Section', () {
    test('recipe-fine-grained-signals is registered under Architecture & Recipes with TOC headings and sourcePath', () {
      final section = DocsRegistry.resolveSection(
        'recipe-fine-grained-signals',
      );
      expect(section.id, equals('recipe-fine-grained-signals'));
      expect(section.path, equals('/docs/recipe-fine-grained-signals'));
      expect(section.category, equals('Architecture & Recipes'));
      expect(
        section.sourcePath,
        equals(
          'website/lib/src/components/docs/pages/docs_recipe_fine_grained_signals.dart',
        ),
      );
      expect(section.headings, isNotEmpty);
      expect(
        DocsContent.getHeadingsForSection('recipe-fine-grained-signals'),
        equals(section.headings),
      );
      expect(
        DocsContent.getSourcePathForSection('recipe-fine-grained-signals'),
        equals(
          'website/lib/src/components/docs/pages/docs_recipe_fine_grained_signals.dart',
        ),
      );
      expect(
        DocsRegistry.allStaticRoutes,
        contains('docs/recipe-fine-grained-signals'),
      );
    });
  });

  group('(Issue #539) State Management Primer Section', () {
    test('state-management-primer is registered under Getting Started before quickstart with TOC headings and sourcePath', () {
      final section = DocsRegistry.resolveSection('state-management-primer');
      expect(section.id, equals('state-management-primer'));
      expect(section.title, equals('New to State Management?'));
      expect(section.path, equals('/docs/state-management-primer'));
      expect(section.category, equals('Getting Started'));
      expect(
        section.sourcePath,
        equals(
          'website/lib/src/components/docs/pages/docs_state_management_primer.dart',
        ),
      );
      expect(section.headings, isNotEmpty);
      expect(
        DocsContent.getHeadingsForSection('state-management-primer'),
        equals(section.headings),
      );
      expect(
        DocsContent.getSourcePathForSection('state-management-primer'),
        equals(
          'website/lib/src/components/docs/pages/docs_state_management_primer.dart',
        ),
      );
      expect(
        DocsRegistry.allStaticRoutes,
        contains('docs/state-management-primer'),
      );
    });
  });

  group('(Issue #538) Build a Real App Tutorial Section', () {
    test('build-real-app is registered under Getting Started after quickstart and before decision-matrix with TOC headings and sourcePath', () {
      final section = DocsRegistry.resolveSection('build-real-app');
      expect(section.id, equals('build-real-app'));
      expect(section.title, equals('Build a Real App'));
      expect(section.path, equals('/docs/build-real-app'));
      expect(section.category, equals('Getting Started'));
      expect(
        section.sourcePath,
        equals(
          'website/lib/src/components/docs/pages/docs_build_real_app.dart',
        ),
      );
      expect(section.headings, isNotEmpty);
      expect(
        DocsContent.getHeadingsForSection('build-real-app'),
        equals(section.headings),
      );
      expect(
        DocsContent.getSourcePathForSection('build-real-app'),
        equals(
          'website/lib/src/components/docs/pages/docs_build_real_app.dart',
        ),
      );
      expect(DocsRegistry.allStaticRoutes, contains('docs/build-real-app'));

      final (prev, next) = DocsRegistry.getAdjacentSections('build-real-app');
      expect(prev?.id, equals('quickstart'));
      expect(next?.id, equals('decision-matrix'));
    });
  });
}
