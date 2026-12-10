import 'package:blocsignal_website/src/components/docs/pages/docs_build_real_app.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_cubit_vs_bloc.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_decision_matrix.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_event_transformers.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_events_and_handlers.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_flutter_context.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_flutter_providers.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_flutter_widgets.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_installation.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_learning_path.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_lifecycle_and_observers.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_migration_bloc.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_migration_riverpod.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_overview.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_bloc.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_devtools.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_genui.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_genui_flutter.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_genui_jaspr.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_hydrate.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_jaspr.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_lint.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_otel.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_replay.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_pkg_riverpod.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_quickstart.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_recipe_batching.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_recipe_caching.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_recipe_controllers.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_recipe_domain_mixins.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_recipe_fine_grained_signals.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_recipe_form_validation.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_recipe_one_shot.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_signals_reactivity.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_state_management_primer.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_state_modeling.dart';
import 'package:blocsignal_website/src/components/docs/pages/docs_testing_guide.dart';
import 'package:blocsignal_website/src/models/docs_models.dart';
import 'package:blocsignal_website/src/models/static_routes.dart';

/// Central registry of all documentation topics and categories across all phases.
class const DocsRegistry() {
  static final List<DocCategory> categories = [
    const DocCategory(
      title: 'Getting Started',
      icon: '🚀',
      sections: [
        DocSectionItem(
          id: 'overview',
          title: 'Overview & Why BlocSignal',
          path: '/docs/overview',
          category: 'Getting Started',
          description: '0ms synchronous reactivity, signals graph integration, and comparison matrix.',
          builder: DocsOverviewPage.new,
          headings: DocsOverviewPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_overview.dart',
        ),
        DocSectionItem(
          id: 'learning-path',
          title: 'Guided Learning Path',
          path: '/docs/learning-path',
          category: 'Getting Started',
          description: 'Step-by-step Newcomer and Classic-BLoC learning tracks linking the recommended reading order.',
          builder: DocsLearningPathPage.new,
          headings: DocsLearningPathPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_learning_path.dart',
        ),
        DocSectionItem(
          id: 'installation',
          title: 'Installation & Package Matrix',
          path: '/docs/installation',
          category: 'Getting Started',
          description:
              'Platform-specific installation and monorepo package catalog.',
          builder: DocsInstallationPage.new,
          headings: DocsInstallationPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_installation.dart',
        ),
        DocSectionItem(
          id: 'state-management-primer',
          title: 'New to State Management?',
          path: '/docs/state-management-primer',
          category: 'Getting Started',
          description: 'Beginner primer and terminology glossary covering state, reactive signals, CubitSignal, BlocSignal, Flutter UI bindings, hydration, and replay.',
          builder: DocsStateManagementPrimerPage.new,
          headings: DocsStateManagementPrimerPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_state_management_primer.dart',
        ),
        DocSectionItem(
          id: 'quickstart',
          title: 'Quickstart Guide',
          path: '/docs/quickstart',
          category: 'Getting Started',
          description: '5-minute tutorial covering Cubit, Bloc, Flutter UI, and testing.',
          builder: DocsQuickstartPage.new,
          headings: DocsQuickstartPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_quickstart.dart',
        ),
        DocSectionItem(
          id: 'build-real-app',
          title: 'Build a Real App',
          path: '/docs/build-real-app',
          category: 'Getting Started',
          description: 'End-to-end Team Tasks Flutter tutorial covering AsyncState fetching, computed signals, form validation, navigation, one-shot SnackBars, and unit testing.',
          builder: DocsBuildRealAppPage.new,
          headings: DocsBuildRealAppPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_build_real_app.dart',
        ),
        DocSectionItem(
          id: 'decision-matrix',
          title: 'Architectural Decision Matrix',
          path: '/docs/decision-matrix',
          category: 'Getting Started',
          description: 'Interactive selector and decision guide: Signal vs. CubitSignal vs. BlocSignal vs. Hydrate.',
          builder: DocsDecisionMatrixPage.new,
          headings: DocsDecisionMatrixPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_decision_matrix.dart',
        ),
      ],
    ),
    const DocCategory(
      title: 'Core Concepts',
      icon: '🧠',
      sections: [
        DocSectionItem(
          id: 'cubit-vs-bloc',
          title: 'CubitSignal vs. BlocSignal',
          path: '/docs/cubit-vs-bloc',
          category: 'Core Concepts',
          description: 'Choosing between direct method invocation and event-driven architectures.',
          builder: DocsCubitVsBlocPage.new,
          headings: DocsCubitVsBlocPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_cubit_vs_bloc.dart',
        ),
        DocSectionItem(
          id: 'state-modeling',
          title: 'State Modeling & Immutability',
          path: '/docs/state-modeling',
          category: 'Core Concepts',
          description: 'Immutable data models, Dart Records, Fast Immutable Collections (FIC), and custom equality comparators.',
          builder: DocsStateModelingPage.new,
          headings: DocsStateModelingPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_state_modeling.dart',
        ),
        DocSectionItem(
          id: 'events-and-handlers',
          title: 'Events & Handlers',
          path: '/docs/events-and-handlers',
          category: 'Core Concepts',
          description: 'Registering typed event handlers with on<E>(), concurrency coordination, and error tracking.',
          builder: DocsEventsAndHandlersPage.new,
          headings: DocsEventsAndHandlersPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_events_and_handlers.dart',
        ),
        DocSectionItem(
          id: 'event-transformers',
          title: 'Event Transformers & Concurrency',
          path: '/docs/event-transformers',
          category: 'Core Concepts',
          description: 'concurrent(), droppable(), sequential(), restartable(), debounce(), throttle(), and custom streamless event transformers.',
          builder: DocsEventTransformersPage.new,
          headings: DocsEventTransformersPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_event_transformers.dart',
        ),
        DocSectionItem(
          id: 'lifecycle-and-observers',
          title: 'Lifecycle & Observers',
          path: '/docs/lifecycle-and-observers',
          category: 'Core Concepts',
          description: 'State container lifecycles, isClosed guarantees, and global observability with BlocSignalObserver.',
          builder: DocsLifecycleAndObserversPage.new,
          headings: DocsLifecycleAndObserversPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_lifecycle_and_observers.dart',
        ),
        DocSectionItem(
          id: 'signals-reactivity',
          title: 'Signals Graph Reactivity',
          path: '/docs/signals-reactivity',
          category: 'Core Concepts',
          description: 'Preact signals v7 integration, 0ms synchronous propagation, computed signals, and effects.',
          builder: DocsSignalsReactivityPage.new,
          headings: DocsSignalsReactivityPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_signals_reactivity.dart',
        ),
      ],
    ),
    const DocCategory(
      title: 'Flutter Integration',
      icon: '💙',
      sections: [
        DocSectionItem(
          id: 'flutter-providers',
          title: 'Providers & Dependency Injection',
          path: '/docs/flutter-providers',
          category: 'Flutter Integration',
          description: 'BlocSignalProvider scoping, lazy loading, and O(1) InheritedElement resolution.',
          builder: DocsFlutterProvidersPage.new,
          headings: DocsFlutterProvidersPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_flutter_providers.dart',
        ),
        DocSectionItem(
          id: 'flutter-widgets',
          title: 'Builders, Listeners & Selectors',
          path: '/docs/flutter-widgets',
          category: 'Flutter Integration',
          description: 'BlocSignalBuilder, BlocSignalListener, BlocSignalConsumer, and fine-grained BlocSignalSelector.',
          builder: DocsFlutterWidgetsPage.new,
          headings: DocsFlutterWidgetsPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_flutter_widgets.dart',
        ),
        DocSectionItem(
          id: 'flutter-context',
          title: 'Context Extensions',
          path: '/docs/flutter-context',
          category: 'Flutter Integration',
          description: 'context.read<T>(), context.watch<T>(), and two-type-parameter context.select<B, R>().',
          builder: DocsFlutterContextPage.new,
          headings: DocsFlutterContextPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_flutter_context.dart',
        ),
      ],
    ),
    const DocCategory(
      title: 'Testing',
      icon: '🧪',
      sections: [
        DocSectionItem(
          id: 'testing-guide',
          title: 'Declarative Testing with blocSignalTest',
          path: '/docs/testing-guide',
          category: 'Testing',
          description: 'Declarative unit testing, observer scoping, lifecycle verification, and async frame expectations.',
          builder: DocsTestingGuidePage.new,
          headings: DocsTestingGuidePage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_testing_guide.dart',
        ),
      ],
    ),
    const DocCategory(
      title: 'Satellite Packages',
      icon: '📦',
      sections: [
        DocSectionItem(
          id: 'pkg-hydrate',
          title: 'bloc_signals_hydrate',
          path: '/docs/pkg-hydrate',
          category: 'Satellite Packages',
          description: 'Synchronous frame 1 state persistence across restarts.',
          builder: DocsPkgHydratePage.new,
          headings: DocsPkgHydratePage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_pkg_hydrate.dart',
        ),
        DocSectionItem(
          id: 'pkg-replay',
          title: 'bloc_signals_replay',
          path: '/docs/pkg-replay',
          category: 'Satellite Packages',
          description: 'Undo and redo history management with ReplayCubit and ReplayBloc.',
          builder: DocsPkgReplayPage.new,
          headings: DocsPkgReplayPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_pkg_replay.dart',
        ),
        DocSectionItem(
          id: 'pkg-riverpod',
          title: 'bloc_signals_riverpod',
          path: '/docs/pkg-riverpod',
          category: 'Satellite Packages',
          description: 'Bidirectional Riverpod 3 interoperability adapters.',
          builder: DocsPkgRiverpodPage.new,
          headings: DocsPkgRiverpodPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_pkg_riverpod.dart',
        ),
        DocSectionItem(
          id: 'pkg-bloc',
          title: 'bloc_signals_bloc',
          path: '/docs/pkg-bloc',
          category: 'Satellite Packages',
          description:
              'Bidirectional classic BLoC 8 & 9 interoperability adapters.',
          builder: DocsPkgBlocPage.new,
          headings: DocsPkgBlocPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_pkg_bloc.dart',
        ),
        DocSectionItem(
          id: 'pkg-otel',
          title: 'bloc_signals_otel',
          path: '/docs/pkg-otel',
          category: 'Satellite Packages',
          description:
              'OpenTelemetry distributed tracing and observability spans.',
          builder: DocsPkgOtelPage.new,
          headings: DocsPkgOtelPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_pkg_otel.dart',
        ),
        DocSectionItem(
          id: 'pkg-devtools',
          title: 'bloc_signals_devtools',
          path: '/docs/pkg-devtools',
          category: 'Satellite Packages',
          description: 'DevTools timeline inspection and leak detector badge.',
          builder: DocsPkgDevtoolsPage.new,
          headings: DocsPkgDevtoolsPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_pkg_devtools.dart',
        ),
        DocSectionItem(
          id: 'pkg-lint',
          title: 'bloc_signals_lint',
          path: '/docs/pkg-lint',
          category: 'Satellite Packages',
          description: 'Static analysis rules and automated IDE quick-fixes.',
          builder: DocsPkgLintPage.new,
          headings: DocsPkgLintPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_pkg_lint.dart',
        ),
        DocSectionItem(
          id: 'pkg-jaspr',
          title: 'bloc_signals_jaspr',
          path: '/docs/pkg-jaspr',
          category: 'Satellite Packages',
          description:
              'High-performance web state management for Jaspr web apps.',
          builder: DocsPkgJasprPage.new,
          headings: DocsPkgJasprPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_pkg_jaspr.dart',
        ),
        DocSectionItem(
          id: 'pkg-genui',
          title: 'bloc_signals_genui',
          path: '/docs/pkg-genui',
          category: 'Satellite Packages',
          description: 'Pure-Dart A2UI streaming state machine and Generative UI runtime adapter.',
          builder: DocsPkgGenuiPage.new,
          headings: DocsPkgGenuiPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_pkg_genui.dart',
        ),
        DocSectionItem(
          id: 'pkg-genui-flutter',
          title: 'bloc_signals_genui_flutter',
          path: '/docs/pkg-genui-flutter',
          category: 'Satellite Packages',
          description: 'Declarative Flutter surface views and Material 3 catalog widgets for A2UI.',
          builder: DocsPkgGenuiFlutterPage.new,
          headings: DocsPkgGenuiFlutterPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_pkg_genui_flutter.dart',
        ),
        DocSectionItem(
          id: 'pkg-genui-jaspr',
          title: 'bloc_signals_genui_jaspr',
          path: '/docs/pkg-genui-jaspr',
          category: 'Satellite Packages',
          description: 'Declarative Jaspr web components and HTML DOM surface views for A2UI.',
          builder: DocsPkgGenuiJasprPage.new,
          headings: DocsPkgGenuiJasprPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_pkg_genui_jaspr.dart',
        ),
      ],
    ),
    const DocCategory(
      title: 'Architecture & Recipes',
      icon: '💡',
      sections: [
        DocSectionItem(
          id: 'recipe-one-shot',
          title: 'One-Shot UI Side Effects',
          path: '/docs/recipe-one-shot',
          category: 'Architecture & Recipes',
          description: 'Handling snackbars, dialogs, and navigation without polluting domain state.',
          builder: DocsRecipeOneShotPage.new,
          headings: DocsRecipeOneShotPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_recipe_one_shot.dart',
        ),
        DocSectionItem(
          id: 'recipe-form-validation',
          title: 'Form Validation',
          path: '/docs/recipe-form-validation',
          category: 'Architecture & Recipes',
          description: 'Primary input signals paired with computed() derived validation states.',
          builder: DocsRecipeFormValidationPage.new,
          headings: DocsRecipeFormValidationPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_recipe_form_validation.dart',
        ),
        DocSectionItem(
          id: 'recipe-controllers',
          title: 'Coordinating Controllers',
          path: '/docs/recipe-controllers',
          category: 'Architecture & Recipes',
          description: 'Bidirectional syncing of TextEditingControllers without build-phase mutation loops.',
          builder: DocsRecipeControllersPage.new,
          headings: DocsRecipeControllersPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_recipe_controllers.dart',
        ),
        DocSectionItem(
          id: 'recipe-caching',
          title: 'API Caching & TTL Expiration',
          path: '/docs/recipe-caching',
          category: 'Architecture & Recipes',
          description: 'Managing asynchronous server data with automatic cache invalidation.',
          builder: DocsRecipeCachingPage.new,
          headings: DocsRecipeCachingPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_recipe_caching.dart',
        ),
        DocSectionItem(
          id: 'recipe-batching',
          title: 'Batching & Atomic Transactions',
          path: '/docs/recipe-batching',
          category: 'Architecture & Recipes',
          description: 'State atomicity, avoiding multi-emit batching anti-patterns, and cross-bloc coordination.',
          builder: DocsRecipeBatchingPage.new,
          headings: DocsRecipeBatchingPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_recipe_batching.dart',
        ),
        DocSectionItem(
          id: 'recipe-domain-mixins',
          title: 'Domain Mixins & Reactive Composition',
          path: '/docs/recipe-domain-mixins',
          category: 'Architecture & Recipes',
          description: 'Decomposing complex domain rules into modular mixins with computed signals.',
          builder: DocsRecipeDomainMixinsPage.new,
          headings: DocsRecipeDomainMixinsPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_recipe_domain_mixins.dart',
        ),
        DocSectionItem(
          id: 'recipe-fine-grained-signals',
          title: 'Escaping Coarse BLoC Rebuilds with Fine-Grained Signals',
          path: '/docs/recipe-fine-grained-signals',
          category: 'Architecture & Recipes',
          description: 'Preserve interactive controls during async loads using computed projections, context.select, and scoped BlocSignalBuilder.',
          builder: DocsRecipeFineGrainedSignalsPage.new,
          headings: DocsRecipeFineGrainedSignalsPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_recipe_fine_grained_signals.dart',
        ),
      ],
    ),
    const DocCategory(
      title: 'Migration Guides',
      icon: '🔄',
      sections: [
        DocSectionItem(
          id: 'migration-bloc',
          title: 'Migrating from package:bloc',
          path: '/docs/migration-bloc',
          category: 'Migration Guides',
          description: 'Step-by-step migration guide from classic BLoC / flutter_bloc to BlocSignal.',
          builder: DocsMigrationBlocPage.new,
          headings: DocsMigrationBlocPage.headings,
          sourcePath:
              'website/lib/src/components/docs/pages/docs_migration_bloc.dart',
        ),
        DocSectionItem(
          id: 'migration-riverpod',
          title: 'Migrating from Riverpod',
          path: '/docs/migration-riverpod',
          category: 'Migration Guides',
          description: 'Step-by-step migration guide from Riverpod providers to BlocSignal.',
          builder: DocsMigrationRiverpodPage.new,
          headings: DocsMigrationRiverpodPage.headings,
          sourcePath: 'website/lib/src/components/docs/pages/docs_migration_riverpod.dart',
        ),
      ],
    ),
  ];

  /// All static route paths generated by `tool/build_static.dart`,
  /// combining top-level pages with every registered documentation section.
  static List<String> get allStaticRoutes => allWebsiteStaticRoutes;

  /// Resolves a section by its ID or path, or returns `null` if not found.
  static DocSectionItem? maybeResolveSection(String id) {
    var cleanId = id.trim();
    if (cleanId.startsWith('/')) cleanId = cleanId.substring(1);
    if (cleanId.endsWith('/')) {
      cleanId = cleanId.substring(0, cleanId.length - 1);
    }
    if (cleanId.endsWith('/index.html')) {
      cleanId = cleanId.substring(0, cleanId.length - '/index.html'.length);
    } else if (cleanId.endsWith('index.html')) {
      cleanId = cleanId.substring(0, cleanId.length - 'index.html'.length);
    }
    if (cleanId.startsWith('docs/')) {
      cleanId = cleanId.substring('docs/'.length);
    }

    for (final category in categories) {
      for (final section in category.sections) {
        if (section.id == id ||
            section.id == cleanId ||
            section.path == id ||
            section.path == '/$id' ||
            section.path == '/docs/$cleanId' ||
            section.path == '/$cleanId') {
          return section;
        }
      }
    }
    return null;
  }

  /// Resolves a section by its ID or returns the default overview.
  static DocSectionItem resolveSection(String id) {
    return maybeResolveSection(id) ?? categories.first.sections.first;
  }

  /// Resolves the next and previous section items for footer pagination.
  static (DocSectionItem? prev, DocSectionItem? next) getAdjacentSections(
    String currentId,
  ) {
    final allSections = [
      for (final cat in categories)
        for (final sec in cat.sections) sec,
    ];

    final index = allSections.indexWhere((s) => s.id == currentId);
    if (index == -1) return (null, null);

    final prev = index > 0 ? allSections[index - 1] : null;
    final next = index < allSections.length - 1 ? allSections[index + 1] : null;
    return (prev, next);
  }
}
