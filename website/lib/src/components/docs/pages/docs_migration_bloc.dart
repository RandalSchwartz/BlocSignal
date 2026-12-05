import 'package:blocsignal_website/src/models/pub_api_registry.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../docs_callout.dart';
import '../docs_code_block.dart';
import '../docs_section_link.dart';
import '../docs_toc.dart';

/// Documentation page covering incremental migration from package:bloc and flutter_bloc.
class const DocsMigrationBlocPage({super.key}) extends StatelessComponent {
  static const List<TocHeading> headings = [
    TocHeading(
      title: 'Overview & Key Differences',
      anchor: 'overview-differences',
    ),
    TocHeading(
      title: 'Side-by-Side Coexistence (Strangler Fig)',
      anchor: 'coexistence-strangler-fig',
    ),
    TocHeading(
      title: 'Concept Translation Matrix',
      anchor: 'translation-matrix',
    ),
    TocHeading(title: 'Cubit Migration', anchor: 'cubit-migration'),
    TocHeading(title: 'Bloc & Event Migration', anchor: 'bloc-migration'),
    TocHeading(
      title: 'RepositoryProvider & DI Migration',
      anchor: 'repository-provider-migration',
    ),
    TocHeading(
      title: 'BlocObserver & Coexistence',
      anchor: 'observer-migration',
    ),
    TocHeading(title: 'Flutter UI Migration', anchor: 'ui-migration'),
    TocHeading(
      title: 'buildWhen & listenWhen Mapping',
      anchor: 'build-when-listen-when',
    ),
    TocHeading(title: 'Testing Migration', anchor: 'testing-migration'),
  ];

  @override
  Component build(BuildContext context) {
    return article(classes: 'docs-article', [
      header(classes: 'docs-article-header', [
        div(classes: 'docs-badge', [Component.text('🔄 Migration Guides')]),
        h1([Component.text('Migrating from package:bloc')]),
        p(classes: 'docs-lead', [
          Component.text(
            'A comprehensive incremental guide for migrating applications from classic BLoC and flutter_bloc to BlocSignal—covering side-by-side coexistence, repositories, observers, conditional widgets, and tests.',
          ),
        ]),
      ]),

      // 1. Overview & Key Differences
      section(id: 'overview-differences', classes: 'docs-section', [
        h2([Component.text('Overview & Key Differences')]),
        p([
          Component.text(
            'BlocSignal preserves the familiar mental model of BLoC (Events, States, Transitions, Cubits, Blocs, Observers, Providers, Builders) '
            'while replacing asynchronous microtask Stream pipelines with synchronous Preact Signals v7 primitives.',
          ),
        ]),
        ul([
          li([
            strong([Component.text('0ms Synchronous Propagation')]),
            Component.text(
              ': emit() recalculates downstream signal graphs and updates UI immediately in the current frame without microtask delay.',
            ),
          ]),
          li([
            strong([Component.text('Streamless Concurrency')]),
            Component.text(
              ': Event transformers (droppable, restartable, sequential, debounce, throttle) operate via pure Dart functions and mutexes with zero stream allocation.',
            ),
          ]),
          li([
            strong([Component.text('Automatic Signal Interop')]),
            Component.text(
              ': State is exposed as ReadonlySignal<S>, allowing direct composition with computed() and effect(). Use value (preferred modern getter) or stateValue (permanent alias) for raw value reads.',
            ),
          ]),
        ]),
        const DocsCallout(
          type: CalloutType.tip,
          title: 'Incremental Migration with bloc_signals_bloc',
          children: [
            p([
              Component.text(
                'Migrating a large codebase? You do not need to rewrite everything at once. Use the ',
              ),
              DocsSectionLink(
                sectionId: 'pkg-bloc',
                label: 'bloc_signals_bloc',
              ),
              Component.text(
                ' bridge package to adapt classic Blocs and Cubits into BlocSignals (.toBlocSignal()) or modern BlocSignals into classic Blocs and Cubits (.toClassicBloc() / .toClassicCubit()) for a seamless 3-phase Strangler Fig migration. You can also follow the ',
              ),
              const DocsSectionLink(
                sectionId: 'learning-path',
                label: 'Classic-BLoC Learning Track',
              ),
              Component.text(' for a curated reading order.'),
            ]),
          ],
        ),
      ]),

      // 2. Side-by-Side Coexistence (Strangler Fig)
      section(id: 'coexistence-strangler-fig', classes: 'docs-section', [
        h2([Component.text('Side-by-Side Coexistence (Strangler Fig)')]),
        p([
          Component.text(
            'Production applications rarely stop feature delivery for a big-bang rewrite. With ',
          ),
          const DocsSectionLink(
            sectionId: 'pkg-bloc',
            label: 'bloc_signals_bloc',
          ),
          Component.text(
            ', classic flutter_bloc screens and modern BlocSignal screens coexist safely in the same widget tree across three incremental phases:',
          ),
        ]),
        ol([
          li([
            strong([Component.text('Phase 1 — Adapt Classic Blocs & Cubits')]),
            Component.text(': Wrap an existing classic Bloc or Cubit with '),
            apiLink(
              DocSymbol.classicBlocToBlocSignalX,
              label: '.toBlocSignal()',
            ),
            Component.text(' (returning '),
            apiLink(DocSymbol.classicBlocSignal),
            Component.text(' or '),
            apiLink(DocSymbol.classicCubitSignal),
            Component.text(
              ' with typed .cubit access) and provide it to modernized subtrees via ',
            ),
            code([Component.text('BlocSignalProvider.value')]),
            Component.text('.'),
          ]),
          li([
            strong([
              Component.text('Phase 2 — Migrate Containers First, UI Later'),
            ]),
            Component.text(
              ': Rewrite a container to BlocSignal or CubitSignal and expose it to untouched legacy BlocBuilder widgets via ',
            ),
            apiLink(
              DocSymbol.blocSignalToClassicBlocX,
              label: '.toClassicBloc()',
            ),
            Component.text(' or '),
            apiLink(
              DocSymbol.cubitSignalToClassicCubitX,
              label: '.toClassicCubit()',
            ),
            Component.text('.'),
          ]),
          li([
            strong([Component.text('Phase 3 — Remove the Bridge')]),
            Component.text(
              ': Once both container and UI use BlocSignal, delete the adapter calls and drop package:bloc_signals_bloc and package:flutter_bloc.',
            ),
          ]),
        ]),
        const DocsCodeBlock(
          title: 'coexistence_adapters.dart',
          language: 'dart',
          code: '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_bloc/bloc_signals_bloc.dart';
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' as fb;

// Phase 1: Expose a classic Bloc or Cubit to BlocSignal widgets.
// autoClose defaults to false so the outer fb.BlocProvider keeps ownership.
final ClassicBlocSignal<AuthEvent, AuthState> authAdapter =
    classicAuthBloc.toBlocSignal();
final ClassicCubitSignal<ThemeCubit, ThemeMode> themeAdapter =
    classicThemeCubit.toBlocSignal();

// Dispatch events or call typed Cubit methods through the adapters:
authAdapter.add(const AuthRefreshRequested());
themeAdapter.cubit.toggleTheme();

// Provide an already-managed adapter without closing it on unmount:
BlocSignalProvider<ClassicBlocSignal<AuthEvent, AuthState>>.value(
  value: authAdapter,
  child: const ModernProfileScreen(),
);

// Phase 2: Expose a modern BlocSignal or CubitSignal to legacy flutter_bloc UI.
final classicBlocAdapter = modernCartBloc.toClassicBloc();
final classicCubitAdapter = modernFilterCubit.toClassicCubit();

fb.BlocBuilder<fb.Bloc<CartEvent, CartState>, CartState>(
  bloc: classicBlocAdapter,
  builder: (context, state) => LegacyCartBadge(count: state.items.length),
);''',
        ),
        const DocsCallout(
          type: CalloutType.warning,
          title: 'Lifecycle Ownership: autoClose Defaults to false & Never Adapt Inline in build()',
          children: [
            p([
              Component.text('All bidirectional adapters default to '),
              code([Component.text('autoClose: false')]),
              Component.text(
                '. Closing an adapter does not close the wrapped Bloc or Cubit unless you explicitly pass ',
              ),
              code([Component.text('autoClose: true')]),
              Component.text(
                ' when transferring ownership. Always create adapters inside ',
              ),
              code([Component.text('BlocSignalProvider(create: ...)')]),
              Component.text(' or '),
              code([Component.text('State.initState()')]),
              Component.text(
                ' (and close them in dispose())—never call .toBlocSignal(), .toClassicBloc(), .toClassicCubit(), or .toStream() inline inside build(), which leaks subscriptions on every rebuild.',
              ),
            ]),
          ],
        ),
        h3([Component.text('Raw Stream Fallback (Without bloc_signals_bloc)')]),
        p([
          Component.text(
            'If you only need one-way read interoperability with an arbitrary Dart Stream or legacy BLoC without adding bloc_signals_bloc, core ',
          ),
          code([Component.text('bloc_signals')]),
          Component.text(' provides '),
          code([Component.text('stream.toBlocSignal(initialState: ...)')]),
          Component.text(' and '),
          code([Component.text('blocSignal.toStream()')]),
          Component.text(
            '. Store the resulting container or stream in a State field rather than creating it inside build().',
          ),
        ]),
      ]),

      // 3. Concept Translation Matrix
      section(id: 'translation-matrix', classes: 'docs-section', [
        h2([Component.text('Concept Translation Matrix')]),
        table(classes: 'docs-table', [
          thead([
            tr([
              th([Component.text('classic package:bloc / flutter_bloc')]),
              th([Component.text('bloc_signals ecosystem')]),
            ]),
          ]),
          tbody([
            tr([
              td([
                code([Component.text('Cubit<State>')]),
              ]),
              td([apiLink(DocSymbol.cubitSignal, label: 'CubitSignal<State>')]),
            ]),
            tr([
              td([
                code([Component.text('Bloc<Event, State>')]),
              ]),
              td([
                apiLink(
                  DocSymbol.blocSignal,
                  label: 'BlocSignal<Event, State>',
                ),
              ]),
            ]),
            tr([
              td([
                code([Component.text('BlocProvider<B>')]),
              ]),
              td([
                apiLink(
                  DocSymbol.blocSignalProvider,
                  label: 'BlocSignalProvider<B>',
                ),
              ]),
            ]),
            tr([
              td([
                code([Component.text('MultiBlocProvider')]),
              ]),
              td([
                apiLink(
                  DocSymbol.multiBlocSignalProvider,
                  label: 'MultiBlocSignalProvider',
                ),
              ]),
            ]),
            tr([
              td([
                code([Component.text('RepositoryProvider<T>')]),
              ]),
              td([
                Component.text(
                  'Keep during coexistence, or use constructor injection / ',
                ),
                code([Component.text('package:provider')]),
                Component.text(' / '),
                code([Component.text('get_it')]),
                Component.text(' (see '),
                const DocsSectionLink(
                  sectionId: 'flutter-providers',
                  label: 'Providers & DI',
                ),
                Component.text(')'),
              ]),
            ]),
            tr([
              td([
                code([Component.text('BlocObserver / Bloc.observer')]),
              ]),
              td([
                apiLink(DocSymbol.blocSignalObserver),
                Component.text(' / '),
                code([Component.text('addObserver')]),
                Component.text(' / '),
                apiLink(DocSymbol.compositeBlocSignalObserver),
                Component.text(' (see '),
                const DocsSectionLink(
                  sectionId: 'lifecycle-and-observers',
                  label: 'Lifecycle & Observers',
                ),
                Component.text(')'),
              ]),
            ]),
            tr([
              td([
                code([Component.text('BlocBuilder<B, S>(buildWhen:)')]),
              ]),
              td([
                apiLink(
                  DocSymbol.blocSignalBuilder,
                  label: 'BlocSignalBuilder<B, S>(buildWhen:)',
                ),
                Component.text(', '),
                apiLink(DocSymbol.blocSignalSelector),
                Component.text(', or '),
                apiLink(DocSymbol.contextSelect, label: 'context.select<B, R>'),
              ]),
            ]),
            tr([
              td([
                code([Component.text('BlocListener<B, S>(listenWhen:)')]),
              ]),
              td([
                apiLink(
                  DocSymbol.blocSignalListener,
                  label: 'BlocSignalListener<B, S>',
                ),
                Component.text(' (+ '),
                code([Component.text('take')]),
                Component.text(', '),
                code([Component.text('takeWhile')]),
                Component.text(', '),
                code([Component.text('.transition')]),
                Component.text(')'),
              ]),
            ]),
            tr([
              td([
                code([Component.text('MultiBlocListener')]),
              ]),
              td([
                apiLink(DocSymbol.multiBlocSignalListener),
                Component.text(' (no placeholder '),
                code([Component.text('child:')]),
                Component.text(' needed)'),
              ]),
            ]),
            tr([
              td([
                code([Component.text('BlocConsumer<B, S>')]),
              ]),
              td([
                apiLink(
                  DocSymbol.blocSignalConsumer,
                  label: 'BlocSignalConsumer<B, S>',
                ),
                Component.text(' (see '),
                const DocsSectionLink(
                  sectionId: 'flutter-widgets',
                  label: 'Builders & Listeners',
                ),
                Component.text(')'),
              ]),
            ]),
            tr([
              td([
                code([Component.text('BlocSelector<B, S, T>')]),
              ]),
              td([
                apiLink(
                  DocSymbol.blocSignalSelector,
                  label: 'BlocSignalSelector<B, S, T>',
                ),
              ]),
            ]),
            tr([
              td([
                code([Component.text('context.read<B>()')]),
              ]),
              td([apiLink(DocSymbol.contextRead, label: 'context.read<B>()')]),
            ]),
            tr([
              td([
                code([Component.text('context.select<B, T>((b) => ...)')]),
              ]),
              td([
                apiLink(
                  DocSymbol.contextSelect,
                  label: 'context.select<B, R>((b) => ...)',
                ),
              ]),
            ]),
            tr([
              td([
                code([Component.text('context.watch<B>().state')]),
              ]),
              td([
                Component.text('Use '),
                apiLink(
                  DocSymbol.contextSelect,
                  label: 'context.select<B, R>()',
                ),
                Component.text(' or '),
                apiLink(
                  DocSymbol.blocSignalBuilder,
                  label: 'BlocSignalBuilder<B, S>',
                ),
                Component.text(
                  ' (context.watch in BlocSignal tracks provider instance only)',
                ),
              ]),
            ]),
            tr([
              td([
                code([Component.text('hydrated_bloc')]),
              ]),
              td([
                const DocsSectionLink(
                  sectionId: 'pkg-hydrate',
                  label: 'bloc_signals_hydrate',
                ),
                Component.text(' ('),
                apiLink(DocSymbol.hydratedCubitSignal),
                Component.text(' / '),
                apiLink(DocSymbol.hydratedBlocSignal),
                Component.text(')'),
              ]),
            ]),
            tr([
              td([
                code([Component.text('replay_bloc')]),
              ]),
              td([
                const DocsSectionLink(
                  sectionId: 'pkg-replay',
                  label: 'bloc_signals_replay',
                ),
                Component.text(' ('),
                apiLink(DocSymbol.replayCubit),
                Component.text(' / '),
                apiLink(DocSymbol.replayBloc),
                Component.text(')'),
              ]),
            ]),
            tr([
              td([
                code([Component.text('blocTest<B, S>(seed: ...)')]),
              ]),
              td([
                apiLink(
                  DocSymbol.blocSignalTest,
                  label: 'blocSignalTest<B, S>(seed: ...)',
                ),
                Component.text(' or '),
                code([Component.text('build: () => B(initialState: ...)')]),
              ]),
            ]),
          ]),
        ]),
      ]),

      // 4. Cubit Migration
      section(id: 'cubit-migration', classes: 'docs-section', [
        h2([Component.text('Cubit Migration')]),
        p([
          Component.text('Pass initial state via the required named '),
          code([Component.text('initialState:')]),
          Component.text(' parameter, and read the raw current state via '),
          code([Component.text('value')]),
          Component.text(' (the preferred modern getter) or '),
          apiLink(DocSymbol.blocSignalStateValue),
          Component.text(' (permanent alias). '),
          apiLink(DocSymbol.blocSignalState),
          Component.text(' exposes the underlying '),
          code([Component.text('ReadonlySignal<S>')]),
          Component.text('.'),
        ]),
        const DocsCodeBlock(
          title: 'Side-by-Side: Cubit',
          language: 'dart',
          dart313Code: '''
// --- BEFORE: package:bloc ---
import 'package:flutter_bloc/flutter_bloc.dart';

class CounterCubit extends Cubit<int> {
  CounterCubit() : super(0);
  void increment() => emit(state + 1);
}

// --- AFTER: bloc_signals (Dart 3.13+) ---
import 'package:bloc_signals/bloc_signals.dart';

class CounterCubit() extends CubitSignal<int> {
  this : super(initialState: 0);

  void increment() => emit(value + 1); // stateValue is a permanent alias
}''',
          dart35Code: '''
// --- BEFORE: package:bloc ---
import 'package:flutter_bloc/flutter_bloc.dart';

class CounterCubit extends Cubit<int> {
  CounterCubit() : super(0);
  void increment() => emit(state + 1);
}

// --- AFTER: bloc_signals (Dart 3.5) ---
import 'package:bloc_signals/bloc_signals.dart';

class CounterCubit extends CubitSignal<int> {
  CounterCubit() : super(initialState: 0);

  void increment() => emit(value + 1); // stateValue is a permanent alias
}''',
        ),
      ]),

      // 5. Bloc & Event Migration
      section(id: 'bloc-migration', classes: 'docs-section', [
        h2([Component.text('Bloc & Event Migration')]),
        const DocsCodeBlock(
          title: 'Side-by-Side: Bloc with Transformers',
          language: 'dart',
          dart313Code: '''
// --- BEFORE: package:bloc ---
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc() : super(SearchInitial()) {
    on<QuerySubmitted>(
      (event, emit) async => _onSearch(event, emit),
      transformer: restartable(),
    );
  }
}

// --- AFTER: bloc_signals (Dart 3.13+) ---
import 'package:bloc_signals/bloc_signals.dart';

class SearchBloc() extends BlocSignal<SearchEvent, SearchState> {
  this : super(initialState: SearchInitial()) {
    on<QuerySubmitted>(
      (event, emit) async => _onSearch(event, emit),
      transformer: restartable(), // Zero-stream pure function transformer
    );
  }
}''',
          dart35Code: '''
// --- BEFORE: package:bloc ---
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc() : super(SearchInitial()) {
    on<QuerySubmitted>(
      (event, emit) async => _onSearch(event, emit),
      transformer: restartable(),
    );
  }
}

// --- AFTER: bloc_signals (Dart 3.5) ---
import 'package:bloc_signals/bloc_signals.dart';

class SearchBloc extends BlocSignal<SearchEvent, SearchState> {
  SearchBloc() : super(initialState: SearchInitial()) {
    on<QuerySubmitted>(
      (event, emit) async => _onSearch(event, emit),
      transformer: restartable(), // Zero-stream pure function transformer
    );
  }
}''',
        ),
      ]),

      // 6. RepositoryProvider & DI Migration
      section(id: 'repository-provider-migration', classes: 'docs-section', [
        h2([Component.text('RepositoryProvider & Dependency Injection')]),
        p([
          apiLink(DocSymbol.blocSignalProvider),
          Component.text(' enforces the type constraint '),
          code([Component.text('T extends BlocSignalBase<dynamic>')]),
          Component.text(
            '. Unlike flutter_bloc (which re-exports package:provider for arbitrary repositories), bloc_signals_flutter intentionally does not ship a RepositoryProvider or MultiRepositoryProvider so state-container scoping stays focused and dependency-free.',
          ),
        ]),
        ul([
          li([
            strong([Component.text('Step 1 (During Coexistence)')]),
            Component.text(': Keep flutter_bloc\'s '),
            code([Component.text('RepositoryProvider')]),
            Component.text(' / '),
            code([Component.text('MultiRepositoryProvider')]),
            Component.text(
              ' mounted above your BlocSignalProvider tree. Import ',
            ),
            code([Component.text('package:flutter_bloc/flutter_bloc.dart')]),
            Component.text(' with a prefix (for example '),
            code([Component.text('as fb')]),
            Component.text(') so its '),
            code([Component.text('context.read')]),
            Component.text(' / '),
            code([Component.text('context.watch')]),
            Component.text(' / '),
            code([Component.text('context.select')]),
            Component.text(' extensions do not collide with '),
            code([Component.text('BlocSignalProviderExtension')]),
            Component.text(', and resolve repositories via '),
            code([
              Component.text(
                'fb.RepositoryProvider.of<OrdersRepository>(context)',
              ),
            ]),
            Component.text(' inside '),
            code([Component.text('BlocSignalProvider(create: ...)')]),
            Component.text(' (avoiding '),
            code([Component.text('BlocSignalProviderExtension.read')]),
            Component.text('\'s '),
            code([Component.text('T extends BlocSignalBase<dynamic>')]),
            Component.text(' bound).'),
          ]),
          li([
            strong([Component.text('Step 2 (After Removing flutter_bloc)')]),
            Component.text(
              ': Inject repositories directly through widget or app-root constructors, or use ',
            ),
            code([Component.text('package:provider')]),
            Component.text(', '),
            code([Component.text('get_it')]),
            Component.text(', or a lightweight custom '),
            code([Component.text('InheritedWidget')]),
            Component.text('.'),
          ]),
        ]),
        const DocsCodeBlock(
          title: 'repository_provider_migration.dart',
          language: 'dart',
          dart313Code: '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart' as fb;

class OrdersCubit(final OrdersRepository repository)
    extends CubitSignal<OrdersState> {
  this : super(initialState: const OrdersInitial());
}

// 1. During coexistence: keep flutter_bloc's MultiRepositoryProvider above
//    MultiBlocSignalProvider and read repositories inside create:.
Widget buildCoexistingTree(OrdersRepository ordersRepo) {
  return fb.MultiRepositoryProvider(
    providers: [
      fb.RepositoryProvider<OrdersRepository>.value(value: ordersRepo),
    ],
    child: MultiBlocSignalProvider(
      providers: [
        BlocSignalProvider<OrdersCubit>(
          create: (context) => OrdersCubit(
            fb.RepositoryProvider.of<OrdersRepository>(context),
          ),
        ),
      ],
      child: const OrdersScreen(),
    ),
  );
}

// 2. After removing flutter_bloc: pass repositories via constructor injection
//    (or package:provider / get_it / InheritedWidget).
Widget buildPostMigrationTree(OrdersRepository ordersRepo) {
  return BlocSignalProvider<OrdersCubit>(
    create: (context) => OrdersCubit(ordersRepo),
    child: const OrdersScreen(),
  );
}''',
          dart35Code: '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart' as fb;

class OrdersCubit extends CubitSignal<OrdersState> {
  OrdersCubit(this.repository) : super(initialState: const OrdersInitial());

  final OrdersRepository repository;
}

// 1. During coexistence: keep flutter_bloc's MultiRepositoryProvider above
//    MultiBlocSignalProvider and read repositories inside create:.
Widget buildCoexistingTree(OrdersRepository ordersRepo) {
  return fb.MultiRepositoryProvider(
    providers: [
      fb.RepositoryProvider<OrdersRepository>.value(value: ordersRepo),
    ],
    child: MultiBlocSignalProvider(
      providers: [
        BlocSignalProvider<OrdersCubit>(
          create: (context) => OrdersCubit(
            fb.RepositoryProvider.of<OrdersRepository>(context),
          ),
        ),
      ],
      child: const OrdersScreen(),
    ),
  );
}

// 2. After removing flutter_bloc: pass repositories via constructor injection
//    (or package:provider / get_it / InheritedWidget).
Widget buildPostMigrationTree(OrdersRepository ordersRepo) {
  return BlocSignalProvider<OrdersCubit>(
    create: (context) => OrdersCubit(ordersRepo),
    child: const OrdersScreen(),
  );
}''',
        ),
      ]),

      // 7. BlocObserver -> BlocSignalObserver Migration & Coexistence
      section(id: 'observer-migration', classes: 'docs-section', [
        h2([
          Component.text('BlocObserver to BlocSignalObserver & Coexistence'),
        ]),
        p([
          Component.text('Classic '),
          code([Component.text('Bloc.observer')]),
          Component.text(' and '),
          apiLink(DocSymbol.blocSignalObserver),
          Component.text(
            ' occupy completely independent static slots. During incremental migration, register both in ',
          ),
          code([Component.text('main()')]),
          Component.text(
            ' so legacy BLoCs keep reporting to your existing BlocObserver while newly migrated containers report to BlocSignalObserver with zero interference.',
          ),
        ]),
        ul([
          li([
            strong([Component.text('Full 8-Hook Lifecycle')]),
            Component.text(': '),
            code([
              Component.text(
                'onCreate, onEvent, onEventCompleted, onTransition, onChange, onError, onTelemetry, onClose',
              ),
            ]),
            Component.text('.'),
          ]),
          li([
            strong([Component.text('onTransition Signature')]),
            Component.text(': Global '),
            code([
              Component.text(
                'BlocSignalObserver.onTransition(BlocSignalBase bloc, Object? event, Object? state)',
              ),
            ]),
            Component.text(
              ' receives the event and next state directly (whereas classic BlocObserver takes a Transition object). Local ',
            ),
            code([Component.text('BlocSignal.onTransition')]),
            Component.text(' overrides still receive '),
            apiLink(DocSymbol.transition),
            Component.text('.'),
          ]),
          li([
            strong([Component.text('Composable Registration')]),
            Component.text(': Assign '),
            code([Component.text('BlocSignalObserver.observer')]),
            Component.text(', attach/detach dynamically with '),
            code([Component.text('BlocSignalObserver.addObserver')]),
            Component.text(' / '),
            code([Component.text('removeObserver')]),
            Component.text(', or compose multiple observers via '),
            apiLink(DocSymbol.compositeBlocSignalObserver),
            Component.text(
              '. Observer exceptions are isolated and forwarded to onError without aborting state transitions.',
            ),
          ]),
        ]),
        const DocsCodeBlock(
          title: 'observer_coexistence.dart',
          language: 'dart',
          code: '''
import 'package:bloc/bloc.dart' as classic;
import 'package:bloc_signals/bloc_signals.dart';

class AppBlocSignalObserver extends BlocSignalObserver {
  @override
  void onCreate(BlocSignalBase<dynamic> bloc) {
    super.onCreate(bloc);
    log('Created: \${bloc.runtimeType}');
  }

  @override
  void onEvent(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    log('Event: \${bloc.runtimeType} -> \$event');
  }

  @override
  void onEventCompleted(BlocSignalBase<dynamic> bloc, Object? event) {
    super.onEventCompleted(bloc, event);
    log('Completed: \${bloc.runtimeType} -> \$event');
  }

  @override
  void onTransition(
    BlocSignalBase<dynamic> bloc,
    Object? event,
    Object? state,
  ) {
    super.onTransition(bloc, event, state);
    log('Transition: \${bloc.runtimeType} (\$event -> \$state)');
  }

  @override
  void onChange(BlocSignalBase<dynamic> bloc, Change<dynamic> change) {
    super.onChange(bloc, change);
    log('Change: \${bloc.runtimeType} \$change');
  }

  @override
  void onError(
    BlocSignalBase<dynamic> bloc,
    Object error,
    StackTrace stackTrace,
  ) {
    super.onError(bloc, error, stackTrace);
    reportError(error, stackTrace);
  }

  @override
  void onTelemetry(
    BlocSignalBase<dynamic> bloc,
    String name, {
    Object? event,
    Map<String, dynamic>? metadata,
  }) {
    super.onTelemetry(bloc, name, event: event, metadata: metadata);
    recordMetric(name, event: event, metadata: metadata);
  }

  @override
  void onClose(BlocSignalBase<dynamic> bloc) {
    super.onClose(bloc);
    log('Closed: \${bloc.runtimeType}');
  }
}

void main() {
  // 1. Both static observer slots coexist independently during migration:
  classic.Bloc.observer = LegacyBlocObserver();
  BlocSignalObserver.observer = CompositeBlocSignalObserver([
    AppBlocSignalObserver(),
    AnalyticsObserver(),
  ]);

  // 2. Or attach/detach observers dynamically at runtime:
  final debugObserver = DebugLoggingObserver();
  BlocSignalObserver.addObserver(debugObserver);
  // Later: BlocSignalObserver.removeObserver(debugObserver);
}''',
        ),
      ]),

      // 8. Flutter UI Migration
      section(id: 'ui-migration', classes: 'docs-section', [
        h2([Component.text('Flutter UI Migration')]),
        const DocsCallout(
          type: CalloutType.warning,
          title: 'Migration Trap: context.watch vs State Changes',
          children: [
            p([
              Component.text(
                'In classic flutter_bloc, context.watch<B>().state rebuilt widgets on every state emission. '
                'In BlocSignal, context.watch only tracks provider instance replacement. '
                'To rebuild widgets on state changes, use context.select<B, R>((b) => ...) or BlocSignalBuilder<B, S>.',
              ),
            ]),
          ],
        ),
        const DocsCodeBlock(
          title: 'Side-by-Side: Flutter Widgets & Context Extensions Migration',
          language: 'dart',
          code: '''
// --- BEFORE: flutter_bloc ---
// 1. Reading actions
context.read<CounterBloc>().add(Increment());

// 2. Watching state in build()
final count = context.watch<CounterBloc>().state;

// 3. Declarative builder
BlocBuilder<CounterCubit, int>(
  builder: (context, count) => Text('\$count'),
);

// --- AFTER: bloc_signals_flutter ---
// 1. Reading actions
context.read<CounterBloc>().add(Increment());

// 2. Selecting state in build()
final count = context.select<CounterBloc, int>((b) => b.value);

// 3. Declarative builder
BlocSignalBuilder<CounterCubit, int>(
  builder: (context, count) => Text('\$count'),
);''',
        ),
      ]),

      // 9. buildWhen & listenWhen Mapping
      section(id: 'build-when-listen-when', classes: 'docs-section', [
        h2([Component.text('buildWhen & listenWhen Mapping')]),
        p([
          Component.text('Both '),
          code([Component.text('buildWhen')]),
          Component.text(' and '),
          code([Component.text('listenWhen')]),
          Component.text(' carry over directly into '),
          apiLink(DocSymbol.blocSignalBuilder),
          Component.text(', '),
          apiLink(DocSymbol.blocSignalListener),
          Component.text(', and '),
          apiLink(DocSymbol.blocSignalConsumer),
          Component.text(
            '—with extra signal-native options that often remove predicate boilerplate altogether.',
          ),
        ]),
        ul([
          li([
            strong([Component.text('buildWhen vs Fine-Grained Selectors')]),
            Component.text(': '),
            code([
              Component.text(
                'BlocSignalBuilder(buildWhen: (previous, current) => ...)',
              ),
            ]),
            Component.text(
              ' tracks consecutive state transitions across suppressed rebuilds just like BlocBuilder. For single-field rebuild filtering, prefer ',
            ),
            apiLink(DocSymbol.blocSignalSelector),
            Component.text(', '),
            apiLink(DocSymbol.contextSelect, label: 'context.select<B, R>'),
            Component.text(', or '),
            code([Component.text('late final ... = computed(...)')]),
            Component.text(' on the container.'),
          ]),
          li([
            strong([Component.text('listenWhen & Declarative Modifiers')]),
            Component.text(': '),
            apiLink(DocSymbol.blocSignalListener),
            Component.text(' and '),
            apiLink(DocSymbol.blocSignalConsumer),
            Component.text(' support '),
            code([Component.text('listenWhen')]),
            Component.text(' plus '),
            code([Component.text('take')]),
            Component.text(', '),
            code([Component.text('takeWhile')]),
            Component.text(', '),
            code([Component.text('debounce')]),
            Component.text(', '),
            code([Component.text('throttle')]),
            Component.text(', and the '),
            code([Component.text('.transition')]),
            Component.text(
              ' constructor receiving (context, previous, current).',
            ),
          ]),
          li([
            strong([Component.text('MultiBlocSignalListener')]),
            Component.text(
              ': Nest multiple listeners cleanly without passing dummy child: placeholders on inner BlocSignalListener entries.',
            ),
          ]),
        ]),
        const DocsCodeBlock(
          title: 'build_when_and_listen_when.dart',
          language: 'dart',
          code: '''
import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:flutter/material.dart';

// 1. Direct buildWhen parity (tracks consecutive states across skipped rebuilds)
BlocSignalBuilder<CheckoutBloc, CheckoutState>(
  buildWhen: (previous, current) => previous.status != current.status,
  builder: (context, state) => CheckoutStatusBanner(status: state.status),
);

// 2. Fine-grained alternatives when filtering by a single derived field:
BlocSignalSelector<CheckoutBloc, CheckoutState, int>(
  selector: (state) => state.items.length,
  builder: (context, count) => Text('Items: \$count'),
);

final totalLabel = context.select<CheckoutBloc, String>(
  (bloc) => bloc.value.formattedTotal,
);

// 3. BlocSignalListener with listenWhen, take, takeWhile, debounce, throttle,
//    and .transition inside MultiBlocSignalListener (no dummy child: needed):
MultiBlocSignalListener(
  listeners: [
    BlocSignalListener<CheckoutBloc, CheckoutState>(
      listenWhen: (previous, current) => current.error != null,
      take: 1, // Fire only once
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(state.error!)),
        );
      },
    ),
    BlocSignalListener<CheckoutBloc, CheckoutState>.transition(
      takeWhile: (current) => !current.isCompleted,
      debounce: const Duration(milliseconds: 250),
      listener: (context, previous, current) {
        debugPrint('Checkout moved from \${previous.step} to \${current.step}');
      },
    ),
    BlocSignalListener<AnalyticsCubit, AnalyticsState>(
      throttle: const Duration(seconds: 1),
      listener: (context, state) => flushAnalytics(state),
    ),
  ],
  child: BlocSignalConsumer<CheckoutBloc, CheckoutState>(
    listenWhen: (previous, current) => current.isCompleted,
    buildWhen: (previous, current) => previous.isBusy != current.isBusy,
    listener: (context, state) => Navigator.of(context).pushNamed('/receipt'),
    builder: (context, state) => CheckoutBody(isBusy: state.isBusy),
  ),
);''',
        ),
      ]),

      // 10. Unit Test Migration
      section(id: 'testing-migration', classes: 'docs-section', [
        h2([Component.text('Unit Test Migration')]),
        p([
          Component.text(
            'bloc_signals_test supports both constructor seeding in build and a dedicated seed: parameter, plus expectComputed: for derived signals and Matcher predicates in isTelemetry:',
          ),
        ]),
        const DocsCodeBlock(
          title: 'Side-by-Side: Unit Tests',
          language: 'dart',
          code: '''
// --- BEFORE: bloc_test ---
blocTest<CounterCubit, int>(
  'emits [11] when increment is called with seed 10',
  build: () => CounterCubit(),
  seed: () => 10,
  act: (cubit) => cubit.increment(),
  expect: () => [11],
);

// --- AFTER: bloc_signals_test ---
blocSignalTest<CounterCubit, int>(
  'emits [11] when increment is called with seed 10',
  build: CounterCubit.new,
  seed: () => 10,
  act: (cubit) => cubit.increment(),
  expect: () => [11],
);''',
        ),
      ]),
    ]);
  }
}
