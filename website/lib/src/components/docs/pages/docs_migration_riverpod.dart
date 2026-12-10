import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/docs_toc.dart';
import 'package:blocsignal_website/src/models/pub_api_registry.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Documentation page covering migration from flutter_riverpod.
class const DocsMigrationRiverpodPage({super.key}) extends StatelessComponent {
  static const List<TocHeading> headings = [
    TocHeading(title: 'Overview & Mental Model Shift', anchor: 'mental-model'),
    TocHeading(
      title: 'Concept Translation Matrix',
      anchor: 'translation-matrix',
    ),
    TocHeading(
      title: 'StateNotifier to CubitSignal',
      anchor: 'notifier-to-cubit',
    ),
    TocHeading(title: 'Widget Refactoring', anchor: 'widget-refactoring'),
    TocHeading(title: 'Derived State with computed()', anchor: 'derived-state'),
    TocHeading(
      title: 'Incremental Migration & Bidirectional State Bridging',
      anchor: 'bidirectional-bridging',
    ),
  ];

  @override
  Component build(BuildContext context) {
    return article(classes: 'docs-article', [
      const header(classes: 'docs-article-header', [
        div(classes: 'docs-badge', [Component.text('🔄 Migration Guides')]),
        h1([Component.text('Migrating from Riverpod')]),
        p(classes: 'docs-lead', [
          Component.text(
            'Understand the architectural shift from global provider graphs to scoped reactive containers, with side-by-side widget and state translation patterns.',
          ),
        ]),
      ]),

      // 1. Overview & Mental Model Shift
      const section(id: 'mental-model', classes: 'docs-section', [
        h2([Component.text('Overview & Mental Model Shift')]),
        p([
          Component.text(
            'Riverpod organizes state as a global declarative dependency graph accessed via WidgetRef. '
            'BlocSignal organizes state into scoped, self-contained containers provided through the Flutter Element tree '
            'using standard BuildContext lookups and 0ms synchronous Preact signals.',
          ),
        ]),
      ]),

      // 2. Concept Translation Matrix
      section(id: 'translation-matrix', classes: 'docs-section', [
        const h2([Component.text('Concept Translation Matrix')]),
        table(classes: 'docs-table', [
          const thead([
            tr([
              th([Component.text('Riverpod 2 / 3')]),
              th([Component.text('BlocSignal / Flutter')]),
            ]),
          ]),
          tbody([
            const tr([
              td([Component.text('StateNotifier<State> / Notifier<State>')]),
              td([Component.text('CubitSignal<State>')]),
            ]),
            const tr([
              td([Component.text('ProviderScope')]),
              td([
                Component.text('BlocSignalProvider / MultiBlocSignalProvider'),
              ]),
            ]),
            tr([
              const td([Component.text('ref.watch(provider)')]),
              td([
                apiLink(
                  DocSymbol.contextSelect,
                  label: 'context.select<B, R>()',
                ),
                const Component.text(' or '),
                apiLink(DocSymbol.blocSignalBuilder),
              ]),
            ]),
            tr([
              const td([Component.text('ref.read(provider.notifier)')]),
              td([apiLink(DocSymbol.contextRead, label: 'context.read<B>()')]),
            ]),
            tr([
              const td([Component.text('ref.listen(provider, ...)')]),
              td([apiLink(DocSymbol.blocSignalListener)]),
            ]),
            const tr([
              td([Component.text('ProviderContainer / Overrides')]),
              td([
                Component.text(
                  'Constructor injection / BlocSignalProvider.value',
                ),
              ]),
            ]),
          ]),
        ]),
      ]),

      // 3. Provider Definition Refactoring
      const section(id: 'notifier-to-cubit', classes: 'docs-section', [
        h2([Component.text('Provider Definition Refactoring')]),
        DocsCodeBlock(
          title: 'Side-by-Side: StateNotifier / Notifier to CubitSignal',
          code: r'''
// --- BEFORE: Riverpod Notifier ---
@riverpod
class CounterNotifier extends _$CounterNotifier {
  @override
  int build() => 0;

  void increment() => state++;
}

// --- AFTER: Pure Dart CubitSignal ---
class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void increment() => emit(stateValue + 1);
}''',
        ),
      ]),

      // 4. Widget Refactoring
      const section(id: 'widget-refactoring', classes: 'docs-section', [
        h2([Component.text('Widget Refactoring')]),
        p([
          Component.text(
            'Replace ConsumerWidget and ConsumerStatefulWidget with standard StatelessWidget and StatefulWidget, '
            'accessing state directly through BuildContext extensions:',
          ),
        ]),
        DocsCodeBlock(
          title: 'Side-by-Side: Widget Consumption',
          code: r'''
// --- BEFORE: Riverpod ConsumerWidget ---
class CounterScreen extends ConsumerWidget {
  const CounterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(counterProvider);
    return Scaffold(
      body: Center(child: Text('$count')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => ref.read(counterProvider.notifier).increment(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

// --- AFTER: BlocSignal with context.select and context.read ---
class CounterScreen extends StatelessWidget {
  const CounterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final count = context.select<CounterCubit, int>((c) => c.stateValue);
    return Scaffold(
      body: Center(child: Text('$count')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.read<CounterCubit>().increment(),
        child: const Icon(Icons.add),
      ),
    );
  }
}''',
        ),
      ]),

      // 5. Derived State with computed()
      const section(id: 'derived-state', classes: 'docs-section', [
        h2([Component.text('Derived State with computed()')]),
        p([
          Component.text(
            'In Riverpod, derived state is declared using dependent functional providers. '
            'In BlocSignal, derived state is declared inside or alongside Cubits using computed() signals:',
          ),
        ]),
        DocsCodeBlock(
          title: 'Side-by-Side: Derived Computations',
          code: '''
// --- BEFORE: Riverpod Functional Provider ---
final isEvenProvider = Provider<bool>((ref) {
  final count = ref.watch(counterProvider);
  return count.isEven;
});

// --- AFTER: BlocSignal computed() Signal ---
extension CounterDerived on CounterCubit {
  ReadonlySignal<bool> get isEven => computed(() => state.value.isEven);
}''',
        ),
      ]),

      // 6. Incremental Migration & Bidirectional State Bridging
      const section(id: 'bidirectional-bridging', classes: 'docs-section', [
        h2([
          Component.text(
            'Incremental Migration & Bidirectional State Bridging',
          ),
        ]),
        p([
          Component.text(
            'You do not need to rewrite entire applications overnight. Using ',
          ),
          code([Component.text('bloc_signals_riverpod')]),
          Component.text(
            ', Riverpod notifiers and BlocSignal containers can coexist and mutate each other across architectural boundaries:',
          ),
        ]),
        DocsCodeBlock(
          title: 'lib/incremental_bridge.dart',
          code: r'''
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:bloc_signals_riverpod/bloc_signals_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// 1. Consume and mutate Riverpod notifiers inside a provider using Ref
//    (or pass a ProviderContainer outside Widget.build):
final counterBlocProvider =
    Provider.autoDispose<RiverpodNotifierBlocSignal<CounterNotifier, int>>(
  (ref) => counterProvider.toBlocSignal(ref),
);

Future<void> consumeRiverpodInsideBloc(ProviderContainer container) async {
  final counterBloc = counterProvider.toBlocSignal(container);
  print(counterBloc.stateValue); // Read state synchronously
  counterBloc.notifier.increment(); // Mutate Riverpod notifier directly!
  await counterBloc.close();
}

// 2. Expose and mutate BlocSignal containers inside Riverpod ConsumerWidgets
final countCubit = CounterCubit();
final counterNotifierProvider = countCubit.toProvider();

class HybridRiverpodWidget extends ConsumerWidget {
  const HybridRiverpodWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(counterNotifierProvider);

    return ElevatedButton(
      // Mutate the underlying Cubit/Bloc directly via typed .cubit alias:
      onPressed: () => ref.read(counterNotifierProvider.notifier).cubit.increment(),
      child: Text('Count: $count'),
    );
  }
}''',
        ),
      ]),
    ]);
  }
}
