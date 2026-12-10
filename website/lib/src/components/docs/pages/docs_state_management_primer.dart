import 'package:blocsignal_website/src/components/docs/docs_callout.dart';
import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/docs_section_link.dart';
import 'package:blocsignal_website/src/components/docs/docs_toc.dart';
import 'package:blocsignal_website/src/models/pub_api_registry.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Documentation page introducing state management fundamentals, signals
/// reactivity, core BlocSignal building blocks, and a beginner glossary.
class const DocsStateManagementPrimerPage({super.key})
    extends StatelessComponent {
  /// Table of contents headings for the State Management Primer page.
  static const List<TocHeading> headings = [
    TocHeading(title: 'What Is State Management?', anchor: 'what-is-state'),
    TocHeading(
      title: 'How Reactivity Works (Signals)',
      anchor: 'how-reactivity-works',
    ),
    TocHeading(
      title: 'Core BlocSignal Building Blocks',
      anchor: 'core-building-blocks',
    ),
    TocHeading(
      title: 'Connecting State to Your UI',
      anchor: 'connecting-to-ui',
    ),
    TocHeading(title: 'Core Terminology Glossary', anchor: 'glossary'),
  ];

  @override
  Component build(BuildContext context) {
    return article(classes: 'docs-article', [
      const header(classes: 'docs-article-header', [
        div(classes: 'docs-badge', [Component.text('🚀 Getting Started')]),
        h1([Component.text('New to State Management?')]),
        p(classes: 'docs-lead', [
          Component.text(
            'A plain-language primer on application state, reactive signals, '
            'and the core BlocSignal building blocks—designed to give you a '
            'clear mental model before diving into the Quickstart.',
          ),
        ]),
      ]),

      // 1. What Is State Management?
      const section(id: 'what-is-state', classes: 'docs-section', [
        h2([Component.text('What Is State Management?')]),
        p([
          Component.text(
            'Every interactive application holds data that changes over time: '
            'whether a toggle is switched on, the items currently in a '
            'shopping cart, the signed-in user profile, or whether a network '
            'request is loading. That changing data is called ',
          ),
          strong([Component.text('state')]),
          Component.text(
            ', and your user interface is simply a visual reflection of the '
            'current state at any given moment.',
          ),
        ]),
        p([
          Component.text(
            'In small screens, keeping state inside a single widget (for '
            'example a local checkbox or tab index) works fine. As your app '
            'grows, multiple widgets across different screens need to read and '
            'update the same data—such as an authentication session or a cart '
            'badge in the app bar. ',
          ),
          strong([Component.text('State management')]),
          Component.text(
            ' separates that shared data and business logic from your UI '
            'widgets so changes stay predictable, testable, and easy to '
            'follow.',
          ),
        ]),
        ul(classes: 'docs-list', [
          li([
            strong([Component.text('Local UI State: ')]),
            Component.text(
              'Temporary view details owned by one widget, for example whether '
              'a dropdown is expanded or a text field has focus.',
            ),
          ]),
          li([
            strong([Component.text('Shared Application State: ')]),
            Component.text(
              'Domain data needed across multiple widgets or screens, for '
              'example user preferences, fetched API records, or a shopping '
              'cart.',
            ),
          ]),
        ]),
      ]),

      // 2. How Reactivity Works (Signals)
      const section(id: 'how-reactivity-works', classes: 'docs-section', [
        h2([Component.text('How Reactivity Works (Signals)')]),
        p([
          Component.text(
            'Think of reactive signals like cells in a spreadsheet. When you '
            'store a number in cell ',
          ),
          code([Component.text('A1')]),
          Component.text(' and write a formula '),
          code([Component.text('=A1 * 2')]),
          Component.text(' in cell '),
          code([Component.text('B1')]),
          Component.text(', you never manually tell '),
          code([Component.text('B1')]),
          Component.text(
            ' to recalculate—it updates automatically the instant ',
          ),
          code([Component.text('A1')]),
          Component.text(' changes.'),
        ]),
        p([
          Component.text(
            'Signals bring that same automatic dependency tracking to Dart '
            'through three core primitives:',
          ),
        ]),
        ul(classes: 'docs-list', [
          li([
            code([Component.text('signal()')]),
            Component.text(
              ' holds a single reactive value (like cell A1). Reading it '
              'inside a computed value, effect, or widget automatically '
              'subscribes that listener to future updates.',
            ),
          ]),
          li([
            code([Component.text('computed()')]),
            Component.text(
              ' derives a read-only value from one or more signals (like '
              'formula cell B1) and only recalculates when its dependencies '
              'actually change.',
            ),
          ]),
          li([
            code([Component.text('effect()')]),
            Component.text(
              ' runs a side effect (for example logging or syncing to a '
              'controller) whenever any signal it reads changes.',
            ),
          ]),
        ]),
        DocsCallout(
          type: CalloutType.tip,
          title: 'Synchronous Same-Frame Updates vs. Async Streams',
          children: [
            p([
              Component.text(
                'Traditional stream-based libraries deliver state changes '
                'asynchronously through microtask queues. Signals propagate '
                'synchronously in 0ms within the exact same frame—so derived '
                'values and subscribed widgets always see a consistent '
                'snapshot immediately after an update.',
              ),
            ]),
          ],
        ),
      ]),

      // 3. Core BlocSignal Building Blocks
      section(id: 'core-building-blocks', classes: 'docs-section', [
        const h2([Component.text('Core BlocSignal Building Blocks')]),
        const p([
          Component.text(
            'Raw signals are great for individual values, while structured '
            'features benefit from a dedicated ',
          ),
          strong([Component.text('state container')]),
          Component.text(
            ' that encapsulates rules for how state may change. BlocSignal '
            'gives you two primary containers built directly on signals:',
          ),
        ]),
        ul(classes: 'docs-list', [
          li([
            apiLink(DocSymbol.cubitSignal),
            const Component.text(
              ': The simplest starting point. You expose ordinary Dart methods '
              '(for example ',
            ),
            const code([Component.text('increment()')]),
            const Component.text(') that call '),
            apiLink(DocSymbol.blocSignalEmit, label: 'emit()'),
            const Component.text(' with the next state.'),
          ]),
          li([
            apiLink(DocSymbol.blocSignal),
            const Component.text(
              ': Designed for complex flows and concurrency control. Instead '
              'of calling methods directly, the UI dispatches typed event '
              'objects via ',
            ),
            apiLink(DocSymbol.blocSignalAdd, label: 'add()'),
            const Component.text(', and registered '),
            apiLink(DocSymbol.blocSignalOn, label: 'on<Event>()'),
            const Component.text(' handlers emit new states.'),
          ]),
        ]),
        p([
          const Component.text(
            'Inside any container, read the current value with ',
          ),
          const code([Component.text('value')]),
          const Component.text(' (or its permanent alias '),
          apiLink(DocSymbol.blocSignalStateValue),
          const Component.text('), push a new snapshot with '),
          apiLink(DocSymbol.blocSignalEmit, label: 'emit()'),
          const Component.text(', and expose the reactive '),
          const code([Component.text('ReadonlySignal')]),
          const Component.text(' to listeners via '),
          apiLink(DocSymbol.blocSignalState),
          const Component.text(
            '. Data always flows in one predictable direction:',
          ),
        ]),
        const div(classes: 'docs-architecture-card', [
          div(classes: 'docs-arch-step', [
            span(classes: 'docs-arch-badge', [
              Component.text('1. User Action'),
            ]),
            span(classes: 'docs-arch-desc', [
              Component.text(
                'Widget calls a Cubit method or dispatches an Event.',
              ),
            ]),
          ]),
          div(classes: 'docs-arch-arrow', [Component.text('➔')]),
          div(classes: 'docs-arch-step', [
            span(classes: 'docs-arch-badge', [
              Component.text('2. State Container'),
            ]),
            span(classes: 'docs-arch-desc', [
              Component.text(
                'CubitSignal or BlocSignal runs logic and calls emit(next).',
              ),
            ]),
          ]),
          div(classes: 'docs-arch-arrow', [Component.text('➔')]),
          div(classes: 'docs-arch-step', [
            span(classes: 'docs-arch-badge', [
              Component.text('3. Signal Update'),
            ]),
            span(classes: 'docs-arch-desc', [
              Component.text(
                'Underlying ReadonlySignal updates synchronously in 0ms.',
              ),
            ]),
          ]),
          div(classes: 'docs-arch-arrow', [Component.text('➔')]),
          div(classes: 'docs-arch-step', [
            span(classes: 'docs-arch-badge', [Component.text('4. UI Rebuild')]),
            span(classes: 'docs-arch-desc', [
              Component.text(
                'Only subscribed widgets and computed signals refresh.',
              ),
            ]),
          ]),
        ]),
        const DocsCodeBlock(
          title: 'counter_cubit.dart',
          dart313Code: r'''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:signals_core/signals_core.dart';

class CounterCubit() extends CubitSignal<int> {
  this : super(initialState: 0);

  // Derived signal recalculates automatically whenever `state` changes.
  late final isEven = computed(() => state().isEven);

  void increment() => emit(value + 1);
  void decrement() => emit(value - 1);
}

Future<void> main() async {
  final counter = CounterCubit();
  print('Count: ${counter.value}, even: ${counter.isEven.value}'); // 0, true

  counter.increment();
  print('Count: ${counter.value}, even: ${counter.isEven.value}'); // 1, false

  await counter.close();
}
''',
          dart35Code: r'''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:signals_core/signals_core.dart';

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  // Derived signal recalculates automatically whenever `state` changes.
  late final isEven = computed(() => state().isEven);

  void increment() => emit(value + 1);
  void decrement() => emit(value - 1);
}

Future<void> main() async {
  final counter = CounterCubit();
  print('Count: ${counter.value}, even: ${counter.isEven.value}'); // 0, true

  counter.increment();
  print('Count: ${counter.value}, even: ${counter.isEven.value}'); // 1, false

  await counter.close();
}
''',
        ),
      ]),

      // 4. Connecting State to Your UI
      section(id: 'connecting-to-ui', classes: 'docs-section', [
        const h2([Component.text('Connecting State to Your UI')]),
        const p([
          Component.text('In Flutter (with '),
          code([Component.text('bloc_signals_flutter')]),
          Component.text(
            '), five small tools connect your state containers to the widget '
            'tree cleanly:',
          ),
        ]),
        ul(classes: 'docs-list', [
          li([
            apiLink(DocSymbol.blocSignalProvider),
            const Component.text(
              ' makes a container available to descendant widgets and '
              'automatically calls ',
            ),
            apiLink(DocSymbol.blocSignalClose, label: 'close()'),
            const Component.text(' when the provider leaves the widget tree.'),
          ]),
          li([
            apiLink(DocSymbol.blocSignalBuilder),
            const Component.text(
              ' rebuilds its builder subtree whenever the container emits a '
              'new state.',
            ),
          ]),
          li([
            apiLink(DocSymbol.blocSignalListener),
            const Component.text(
              ' runs one-off side effects in response to state changes (for '
              'example showing a snackbar or navigating) without rebuilding '
              'its child widget.',
            ),
          ]),
          li([
            apiLink(DocSymbol.contextRead, label: 'context.read<T>()'),
            const Component.text(
              ' fetches the container once without subscribing—ideal inside '
              'button ',
            ),
            const code([Component.text('onPressed')]),
            const Component.text(' callbacks.'),
          ]),
          li([
            apiLink(DocSymbol.contextSelect, label: 'context.select<B, R>()'),
            const Component.text(
              ' subscribes a widget to a single derived slice of state and '
              'rebuilds only when that slice changes.',
            ),
          ]),
        ]),
        DocsCallout(
          type: CalloutType.warning,
          title: 'Why Not context.watch<T>() for State Rebuilds?',
          children: [
            p([
              const Component.text('In '),
              const code([Component.text('bloc_signals_flutter')]),
              const Component.text(', '),
              apiLink(DocSymbol.contextWatch, label: 'context.watch<T>()'),
              const Component.text(
                ' only listens for the container instance itself being replaced '
                'in an ancestor ',
              ),
              apiLink(DocSymbol.blocSignalProvider),
              const Component.text('—it does '),
              const strong([Component.text('not')]),
              const Component.text(
                ' rebuild when the state inside the container changes. Always '
                'use ',
              ),
              apiLink(DocSymbol.blocSignalBuilder),
              const Component.text(' or '),
              apiLink(DocSymbol.contextSelect, label: 'context.select<B, R>()'),
              const Component.text(
                ' to react to state updates in your widgets.',
              ),
            ]),
          ],
        ),
        const DocsCodeBlock(
          title: 'counter_view.dart',
          dart313Code: r'''
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:flutter/material.dart';

import 'counter_cubit.dart';

class const CounterPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocSignalProvider(
      create: (_) => CounterCubit(),
      child: const CounterView(),
    );
  }
}

class const CounterView({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Rebuilds only when the even/odd boolean flips.
    final isEven = context.select<CounterCubit, bool>((c) => c.value.isEven);

    return Scaffold(
      body: Center(
        child: BlocSignalBuilder<CounterCubit, int>(
          builder: (context, count) {
            return Text('Count: $count (${isEven ? "even" : "odd"})');
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.read<CounterCubit>().increment(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
''',
          dart35Code: r'''
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:flutter/material.dart';

import 'counter_cubit.dart';

class CounterPage extends StatelessWidget {
  const CounterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocSignalProvider(
      create: (_) => CounterCubit(),
      child: const CounterView(),
    );
  }
}

class CounterView extends StatelessWidget {
  const CounterView({super.key});

  @override
  Widget build(BuildContext context) {
    // Rebuilds only when the even/odd boolean flips.
    final isEven = context.select<CounterCubit, bool>((c) => c.value.isEven);

    return Scaffold(
      body: Center(
        child: BlocSignalBuilder<CounterCubit, int>(
          builder: (context, count) {
            return Text('Count: $count (${isEven ? "even" : "odd"})');
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.read<CounterCubit>().increment(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
''',
        ),
      ]),

      // 5. Core Terminology Glossary
      section(id: 'glossary', classes: 'docs-section', [
        const h2([Component.text('Core Terminology Glossary')]),
        const p([
          Component.text(
            'Use this quick reference whenever you encounter an unfamiliar '
            'term in the Quickstart, Decision Matrix, or package guides:',
          ),
        ]),
        div(classes: 'docs-table-wrapper', [
          table(classes: 'docs-table', [
            const thead([
              tr([
                th([Component.text('Term')]),
                th([Component.text('What It Means')]),
              ]),
            ]),
            tbody([
              const tr([
                td([
                  strong([Component.text('State')]),
                ]),
                td([
                  Component.text(
                    'Any data in your application that can change over time '
                    'and determines what the UI renders.',
                  ),
                ]),
              ]),
              const tr([
                td([
                  strong([Component.text('State Container')]),
                ]),
                td([
                  Component.text(
                    'A dedicated class (such as a Cubit or Bloc) that owns a '
                    'piece of state and controls every allowed transition.',
                  ),
                ]),
              ]),
              const tr([
                td([
                  code([Component.text('signal()')]),
                ]),
                td([
                  Component.text(
                    'A reactive value wrapper from signals_core that notifies '
                    'dependents synchronously when its value changes.',
                  ),
                ]),
              ]),
              const tr([
                td([
                  code([Component.text('computed()')]),
                ]),
                td([
                  Component.text(
                    'A derived read-only signal that automatically '
                    'recalculates when any signal it reads changes.',
                  ),
                ]),
              ]),
              const tr([
                td([
                  code([Component.text('effect()')]),
                ]),
                td([
                  Component.text(
                    'A reactive callback that re-runs automatically whenever '
                    'its tracked signal dependencies update.',
                  ),
                ]),
              ]),
              tr([
                td([apiLink(DocSymbol.cubitSignal)]),
                const td([
                  Component.text(
                    'A lightweight state container whose state transitions '
                    'are triggered by calling ordinary Dart methods.',
                  ),
                ]),
              ]),
              tr([
                td([apiLink(DocSymbol.blocSignal)]),
                const td([
                  Component.text(
                    'An event-driven state container that maps incoming '
                    'events to state transitions with built-in concurrency '
                    'transformers.',
                  ),
                ]),
              ]),
              tr([
                const td([
                  strong([Component.text('Event')]),
                ]),
                td([
                  const Component.text(
                    'An immutable message describing a user action or '
                    'external trigger dispatched to a BlocSignal via ',
                  ),
                  apiLink(DocSymbol.blocSignalAdd, label: 'add()'),
                  const Component.text('.'),
                ]),
              ]),
              tr([
                td([apiLink(DocSymbol.blocSignalEmit, label: 'emit()')]),
                const td([
                  Component.text(
                    'Publishes a new state synchronously within the same '
                    'frame; identical consecutive states are automatically '
                    'skipped.',
                  ),
                ]),
              ]),
              tr([
                td([
                  const code([Component.text('value')]),
                  const Component.text(' / '),
                  apiLink(DocSymbol.blocSignalStateValue),
                ]),
                const td([
                  Component.text(
                    'Synchronous getters returning the current raw state '
                    'snapshot inside or outside a container.',
                  ),
                ]),
              ]),
              tr([
                td([apiLink(DocSymbol.blocSignalState)]),
                const td([
                  Component.text(
                    'The underlying ReadonlySignal exposing reactive '
                    'subscriptions for widgets, computed signals, and effects.',
                  ),
                ]),
              ]),
              tr([
                td([apiLink(DocSymbol.blocSignalProvider)]),
                const td([
                  Component.text(
                    'A Flutter widget that provides a state container to its '
                    'descendants and closes it automatically on disposal.',
                  ),
                ]),
              ]),
              tr([
                td([apiLink(DocSymbol.blocSignalBuilder)]),
                const td([
                  Component.text(
                    'A Flutter widget that rebuilds its UI whenever the '
                    'provided state container emits a new state.',
                  ),
                ]),
              ]),
              tr([
                td([apiLink(DocSymbol.blocSignalListener)]),
                const td([
                  Component.text(
                    'A Flutter widget that invokes a side-effect callback on '
                    'state changes without rebuilding its child.',
                  ),
                ]),
              ]),
              tr([
                td([apiLink(DocSymbol.contextRead, label: 'context.read')]),
                const td([
                  Component.text(
                    'Looks up a provided state container once without '
                    'subscribing to updates (used in event callbacks).',
                  ),
                ]),
              ]),
              tr([
                td([apiLink(DocSymbol.contextSelect, label: 'context.select')]),
                const td([
                  Component.text(
                    'Subscribes a widget to a specific derived slice of state '
                    'so it only rebuilds when that slice changes.',
                  ),
                ]),
              ]),
              const tr([
                td([
                  code([Component.text('batch()')]),
                ]),
                td([
                  Component.text(
                    'Groups multiple signal updates into a single atomic '
                    'notification so dependents recalculate only once.',
                  ),
                ]),
              ]),
              tr([
                td([
                  const strong([Component.text('Hydration')]),
                  const Component.text(' ('),
                  apiLink(DocSymbol.hydratedMixin),
                  const Component.text(')'),
                ]),
                const td([
                  Component.text(
                    'Automatic persistence that saves state to storage and '
                    'restores it synchronously on frame 1 after app restart.',
                  ),
                ]),
              ]),
              tr([
                td([
                  const strong([Component.text('Replay')]),
                  const Component.text(' ('),
                  apiLink(DocSymbol.replayMixin),
                  const Component.text(')'),
                ]),
                const td([
                  Component.text(
                    'Built-in history stack tracking that adds undo and redo '
                    'support to any CubitSignal or BlocSignal.',
                  ),
                ]),
              ]),
            ]),
          ]),
        ]),
        const DocsCallout(
          type: CalloutType.tip,
          title: 'Ready to Build?',
          children: [
            p([
              Component.text(
                'Now that the core vocabulary is clear, jump into the ',
              ),
              DocsSectionLink(
                sectionId: 'quickstart',
                label: 'Quickstart Guide',
              ),
              Component.text(
                ' to build and test your first BlocSignal app in 5 minutes, '
                'or explore the ',
              ),
              DocsSectionLink(
                sectionId: 'decision-matrix',
                label: 'Architectural Decision Matrix',
              ),
              Component.text(' to compare containers side by side.'),
            ]),
          ],
        ),
      ]),
    ]);
  }
}
