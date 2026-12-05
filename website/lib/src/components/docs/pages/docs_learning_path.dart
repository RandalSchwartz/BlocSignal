import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../docs_callout.dart';
import '../docs_section_link.dart';
import '../docs_toc.dart';

/// Documentation page providing ordered, role-specific learning tracks for
/// newcomers and experienced classic BLoC developers.
class const DocsLearningPathPage({super.key}) extends StatelessComponent {
  /// Table of contents headings for the Guided Learning Path page.
  static const List<TocHeading> headings = [
    TocHeading(title: 'Choosing Your Track', anchor: 'choosing-your-track'),
    TocHeading(
      title: 'Track A: Newcomer Path (Zero to Production)',
      anchor: 'newcomer-track',
    ),
    TocHeading(
      title: 'Track B: Classic-BLoC Migration Path',
      anchor: 'classic-bloc-track',
    ),
    TocHeading(title: 'Beyond the Core Tracks', anchor: 'beyond-the-tracks'),
  ];

  @override
  Component build(BuildContext context) {
    return article(classes: 'docs-article', [
      header(classes: 'docs-article-header', [
        div(classes: 'docs-badge', [Component.text('🚀 Getting Started')]),
        h1([Component.text('Guided Learning Path')]),
        p(classes: 'docs-lead', [
          Component.text(
            'Follow a structured, step-by-step sequence tailored to your '
            'background—whether you are learning state management for the '
            'first time or migrating an existing flutter_bloc codebase.',
          ),
        ]),
      ]),

      // 1. Choosing Your Track
      section(id: 'choosing-your-track', classes: 'docs-section', [
        h2([Component.text('Choosing Your Track')]),
        p([
          Component.text(
            'BlocSignal documentation is organized as a complete reference '
            'catalog across seven categories. Rather than reading every '
            'reference page in sidebar order, pick the track below that '
            'matches your starting point:',
          ),
        ]),
        ul(classes: 'docs-list', [
          li([
            strong([Component.text('Track A (Newcomer Path): ')]),
            Component.text(
              'Best if you are new to reactive state management, Signals, or '
              'the BLoC pattern. Starts with foundational mental models and '
              'builds up to a complete multi-screen Flutter app.',
            ),
          ]),
          li([
            strong([Component.text('Track B (Classic-BLoC Migration Path): ')]),
            Component.text(
              'Best if you already ship apps with package:bloc or '
              'flutter_bloc. Skips introductory definitions and focuses on '
              'synchronous signal semantics, Strangler Fig coexistence, and '
              'drop-in testing parity.',
            ),
          ]),
        ]),
        const DocsCallout(
          type: CalloutType.tip,
          title: 'Interactive SPA Navigation',
          children: [
            p([
              Component.text(
                'Every step below links directly to its target guide inside '
                'this documentation hub, automatically expanding the matching '
                'sidebar category and updating your browser history.',
              ),
            ]),
          ],
        ),
      ]),

      // 2. Track A: Newcomer Path
      section(id: 'newcomer-track', classes: 'docs-section', [
        h2([Component.text('Track A: Newcomer Path (Zero to Production)')]),
        p([
          Component.text(
            'Work through these eight steps in order to build a solid '
            'foundation from first principles to production Flutter patterns:',
          ),
        ]),
        ol(classes: 'docs-list', [
          li([
            strong([Component.text('Build the Mental Model — ')]),
            const DocsSectionLink(
              sectionId: 'state-management-primer',
              label: 'New to State Management?',
            ),
            Component.text(
              ': Learn what application state is, how synchronous signals '
              'work, and the core vocabulary (CubitSignal, BlocSignal, emit, '
              'and computed).',
            ),
          ]),
          li([
            strong([Component.text('Set Up Dependencies — ')]),
            const DocsSectionLink(
              sectionId: 'installation',
              label: 'Installation & Package Matrix',
            ),
            Component.text(
              ': Add bloc_signals and bloc_signals_flutter to your pubspec '
              'and review SDK version baselines.',
            ),
          ]),
          li([
            strong([Component.text('Write Your First Counter — ')]),
            const DocsSectionLink(
              sectionId: 'quickstart',
              label: 'Quickstart Guide',
            ),
            Component.text(
              ': Create a CubitSignal, wire it into Flutter with '
              'BlocSignalProvider and BlocSignalBuilder, and write your first '
              'blocSignalTest.',
            ),
          ]),
          li([
            strong([Component.text('Build an End-to-End App — ')]),
            const DocsSectionLink(
              sectionId: 'build-real-app',
              label: 'Build a Real App',
            ),
            Component.text(
              ': Assemble a multi-screen Team Tasks app with AsyncState '
              'loading, computed counts and form validation, one-shot '
              'SnackBars, and unit tests.',
            ),
          ]),
          li([
            strong([Component.text('Master Core Containers — ')]),
            const DocsSectionLink(
              sectionId: 'cubit-vs-bloc',
              label: 'CubitSignal vs. BlocSignal',
            ),
            Component.text(' and '),
            const DocsSectionLink(
              sectionId: 'events-and-handlers',
              label: 'Events & Handlers',
            ),
            Component.text(
              ': Understand when to invoke methods directly versus '
              'dispatching typed events with on<E>().',
            ),
          ]),
          li([
            strong([Component.text('Connect Flutter UI Cleanly — ')]),
            const DocsSectionLink(
              sectionId: 'flutter-providers',
              label: 'Providers & Dependency Injection',
            ),
            Component.text(' and '),
            const DocsSectionLink(
              sectionId: 'flutter-widgets',
              label: 'Builders, Listeners & Selectors',
            ),
            Component.text(
              ': Scope state containers in the widget tree and separate '
              'rebuilds from one-off side effects.',
            ),
          ]),
          li([
            strong([Component.text('Verify with Declarative Tests — ')]),
            const DocsSectionLink(
              sectionId: 'testing-guide',
              label: 'Declarative Testing with blocSignalTest',
            ),
            Component.text(
              ': Assert synchronous state sequences, error handling, and '
              'observer lifecycle hooks.',
            ),
          ]),
          li([
            strong([Component.text('Scale Your Architecture — ')]),
            const DocsSectionLink(
              sectionId: 'recipe-domain-mixins',
              label: 'Domain Mixins & Reactive Composition',
            ),
            Component.text(' and '),
            const DocsSectionLink(
              sectionId: 'recipe-fine-grained-signals',
              label: 'Escaping Coarse BLoC Rebuilds with Fine-Grained Signals',
            ),
            Component.text(
              ': Keep containers modular and defend 60/120 FPS frame budgets.',
            ),
          ]),
        ]),
      ]),

      // 3. Track B: Classic-BLoC Migration Path
      section(id: 'classic-bloc-track', classes: 'docs-section', [
        h2([Component.text('Track B: Classic-BLoC Migration Path')]),
        p([
          Component.text(
            'If you already know package:bloc and flutter_bloc, follow this '
            'seven-step sequence to adopt synchronous signals incrementally:',
          ),
        ]),
        ol(classes: 'docs-list', [
          li([
            strong([Component.text('Compare Architectures — ')]),
            const DocsSectionLink(
              sectionId: 'overview',
              label: 'Overview & Why BlocSignal',
            ),
            Component.text(
              ': See how 0ms synchronous signal propagation replaces '
              'StreamController microtask queues.',
            ),
          ]),
          li([
            strong([Component.text('Plan Incremental Coexistence — ')]),
            const DocsSectionLink(
              sectionId: 'migration-bloc',
              label: 'Migrating from package:bloc',
            ),
            Component.text(
              ': Review the Strangler Fig migration strategy, '
              'RepositoryProvider mapping, and BlocObserver coexistence.',
            ),
          ]),
          li([
            strong([Component.text('Bridge Existing Blocs — ')]),
            const DocsSectionLink(
              sectionId: 'pkg-bloc',
              label: 'bloc_signals_bloc',
            ),
            Component.text(
              ': Wrap legacy Bloc and Cubit instances with .toBlocSignal() '
              'or expose new BlocSignals to legacy screens with '
              '.toClassicBloc().',
            ),
          ]),
          li([
            strong([Component.text('Adopt Signals & Concurrency — ')]),
            const DocsSectionLink(
              sectionId: 'signals-reactivity',
              label: 'Signals Graph Reactivity',
            ),
            Component.text(' and '),
            const DocsSectionLink(
              sectionId: 'event-transformers',
              label: 'Event Transformers & Concurrency',
            ),
            Component.text(
              ': Replace Stream transformations with computed(), effect(), and '
              'streamless sequential(), restartable(), and droppable() '
              'transformers.',
            ),
          ]),
          li([
            strong([Component.text('Optimize Widget Rebuilds — ')]),
            const DocsSectionLink(
              sectionId: 'flutter-context',
              label: 'Context Extensions',
            ),
            Component.text(
              ': Use two-type-parameter context.select<B, R>() and '
              'context.read<T>() safely without coarse widget rebuilds.',
            ),
          ]),
          li([
            strong([Component.text('Migrate Test Suites — ')]),
            const DocsSectionLink(
              sectionId: 'testing-guide',
              label: 'Declarative Testing with blocSignalTest',
            ),
            Component.text(
              ': Transition from blocTest to blocSignalTest with identical '
              'build/act/expect ergonomics.',
            ),
          ]),
          li([
            strong([Component.text('Choose Containers & Async Caching — ')]),
            const DocsSectionLink(
              sectionId: 'decision-matrix',
              label: 'Architectural Decision Matrix',
            ),
            Component.text(' and '),
            const DocsSectionLink(
              sectionId: 'recipe-caching',
              label: 'API Caching & TTL Expiration',
            ),
            Component.text(
              ': Standardize container selection and asynchronous server '
              'caching across teams.',
            ),
          ]),
        ]),
      ]),

      // 4. Beyond the Core Tracks
      section(id: 'beyond-the-tracks', classes: 'docs-section', [
        h2([Component.text('Beyond the Core Tracks')]),
        p([
          Component.text(
            'Once you have completed either track, explore specialized '
            'satellite packages for persistence, undo/redo history, static '
            'analysis, and Generative UI:',
          ),
        ]),
        ul(classes: 'docs-list', [
          li([
            const DocsSectionLink(
              sectionId: 'pkg-hydrate',
              label: 'bloc_signals_hydrate',
            ),
            Component.text(
              ': Synchronous frame-1 state persistence across app restarts.',
            ),
          ]),
          li([
            const DocsSectionLink(
              sectionId: 'pkg-replay',
              label: 'bloc_signals_replay',
            ),
            Component.text(': Undo and redo history for Cubits and Blocs.'),
          ]),
          li([
            const DocsSectionLink(
              sectionId: 'pkg-lint',
              label: 'bloc_signals_lint',
            ),
            Component.text(
              ': 28 static analyzer rules and 17 automated IDE quick-fixes.',
            ),
          ]),
          li([
            const DocsSectionLink(
              sectionId: 'pkg-genui',
              label: 'bloc_signals_genui',
            ),
            Component.text(
              ': Streaming A2UI generative UI state machine and interactive '
              'surface catalog.',
            ),
          ]),
        ]),
      ]),
    ]);
  }
}
