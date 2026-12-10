import 'package:blocsignal_website/src/components/docs/docs_callout.dart';
import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/docs_toc.dart';
import 'package:blocsignal_website/src/models/pub_api_registry.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Documentation page covering event concurrency transformers in BlocSignal.
class const DocsEventTransformersPage({super.key}) extends StatelessComponent {
  static const List<TocHeading> headings = [
    TocHeading(
      title: 'Streamless Concurrency Architecture',
      anchor: 'streamless-architecture',
    ),
    TocHeading(title: 'concurrent()', anchor: 'concurrent-transformer'),
    TocHeading(title: 'droppable()', anchor: 'droppable-transformer'),
    TocHeading(title: 'sequential()', anchor: 'sequential-transformer'),
    TocHeading(title: 'restartable()', anchor: 'restartable-transformer'),
    TocHeading(title: 'debounce()', anchor: 'debounce-transformer'),
    TocHeading(title: 'throttle()', anchor: 'throttle-transformer'),
    TocHeading(
      title: 'Custom Transformer Recipes',
      anchor: 'custom-transformers',
    ),
    TocHeading(
      title: 'Contextual Transformers (withBloc & traced)',
      anchor: 'contextual-transformers',
    ),
  ];

  @override
  Component build(BuildContext context) {
    return article(classes: 'docs-article', [
      const header(classes: 'docs-article-header', [
        div(classes: 'docs-badge', [Component.text('⚡ Core Concepts')]),
        h1([Component.text('Event Concurrency Transformers')]),
        p(classes: 'docs-lead', [
          Component.text(
            'Control asynchronous event execution with zero Rx Stream overhead using pure Dart higher-order functions and Mutex coordination.',
          ),
        ]),
      ]),

      // 1. Streamless Concurrency Architecture
      const section(id: 'streamless-architecture', classes: 'docs-section', [
        h2([Component.text('Streamless Concurrency Architecture')]),
        p([
          Component.text(
            'Unlike classic BLoC which depends on package:bloc_concurrency and Rx Streams, BlocSignal event transformers '
            'are implemented as pure Dart higher-order functions: (event, handler, emit) => FutureOr<void>. '
            'This completely avoids Stream subscription allocations and microtask queue delays.',
          ),
        ]),
        DocsCallout(
          type: CalloutType.tip,
          title: 'Zero Stream Allocations',
          children: [
            p([
              Component.text(
                'By coordinating Futures directly rather than piping through Rx operators, transformer overhead is reduced to zero during high-frequency event bursts.',
              ),
            ]),
          ],
        ),
      ]),

      // 2. concurrent()
      section(id: 'concurrent-transformer', classes: 'docs-section', [
        const h2([Component.text('concurrent()')]),
        p([
          apiLink(DocSymbol.concurrent),
          const Component.text(
            ' dispatches every incoming event immediately without queueing, dropping, or superseding in-flight handlers, '
            'while guarding post-close emissions.',
          ),
        ]),
        const DocsCodeBlock(
          filename: 'concurrent_example.dart',
          dart313Code: '''
on<FetchNotification>((event, emit) async {
  final item = await api.fetch(event.id);
  emit([...stateValue, item]);
}, transformer: concurrent());
''',
          dart35Code: '''
on<FetchNotification>((event, emit) async {
  final item = await _api.fetch(event.id);
  emit([...stateValue, item]);
}, transformer: concurrent());
''',
        ),
      ]),

      // 3. droppable()
      section(id: 'droppable-transformer', classes: 'docs-section', [
        const h2([Component.text('droppable()')]),
        p([
          apiLink(DocSymbol.droppable),
          const Component.text(
            ' ignores and drops any incoming events while the current event handler is actively processing an asynchronous Future. '
            'Ideal for submit buttons, login actions, checkout forms, and infinite scroll pagination to prevent duplicate requests.',
          ),
        ]),
        const DocsCodeBlock(
          filename: 'droppable_pagination_example.dart',
          dart313Code: '''
// Drops duplicate scroll triggers while a page fetch is active
on<PostsFetched>((event, emit) async {
  if (stateValue.hasReachedMax) return;
  final newPosts = await api.fetchPosts(startIndex: stateValue.posts.length);
  emit(stateValue.copyWith(
    posts: [...stateValue.posts, ...newPosts],
    hasReachedMax: newPosts.isEmpty,
  ));
}, transformer: droppable());
''',
          dart35Code: '''
// Drops duplicate scroll triggers while a page fetch is active
on<PostsFetched>((event, emit) async {
  if (stateValue.hasReachedMax) return;
  final newPosts = await _api.fetchPosts(startIndex: stateValue.posts.length);
  emit(stateValue.copyWith(
    posts: [...stateValue.posts, ...newPosts],
    hasReachedMax: newPosts.isEmpty,
  ));
}, transformer: droppable());
''',
        ),
        const DocsCallout(
          type: CalloutType.tip,
          title: 'Infinite Scroll Pagination Showcase',
          children: [
            p([
              Component.text(
                'Explore a complete, production-ready Flutter infinite scroll app with search debouncing in ',
              ),
              a(
                href: 'https://github.com/RandalSchwartz/BlocSignal/tree/main/examples/infinite_scroll',
                target: Target.blank,
                attributes: {'rel': 'noopener noreferrer'},
                classes: 'docs-inline-link',
                [Component.text('examples/infinite_scroll ↗')],
              ),
              Component.text('.'),
            ]),
          ],
        ),
      ]),

      // 4. sequential()
      section(id: 'sequential-transformer', classes: 'docs-section', [
        const h2([Component.text('sequential()')]),
        p([
          apiLink(DocSymbol.sequential),
          const Component.text(
            ' queues and processes incoming events strictly in the order they were dispatched using an internal Mutex lock. '
            'Guarantees FIFO order without dropping events.',
          ),
        ]),
        const DocsCodeBlock(
          filename: 'sequential_example.dart',
          dart313Code: '''
on<SyncDatabaseRecord>((event, emit) async {
  await database.syncRecord(event.record);
  emit(DatabaseSynced(event.record.id));
}, transformer: sequential());
''',
          dart35Code: '''
on<SyncDatabaseRecord>((event, emit) async {
  await _database.syncRecord(event.record);
  emit(DatabaseSynced(event.record.id));
}, transformer: sequential());
''',
        ),
      ]),

      // 5. restartable()
      section(id: 'restartable-transformer', classes: 'docs-section', [
        const h2([Component.text('restartable()')]),
        p([
          apiLink(DocSymbol.restartable),
          const Component.text(
            ' abandons prior in-flight emissions when a newer event of the same type arrives and signals cooperative cancellation via ',
          ),
          const code([Component.text('isCanceled')]),
          const Component.text(' and '),
          const code([Component.text('onCancel')]),
          const Component.text(' (plus '),
          const code([Component.text('CancellationToken.current')]),
          const Component.text(
            '). Registered cleanup callbacks run synchronously in LIFO order inside the superseded handler Zone on preemption or ',
          ),
          const code([Component.text('close()')]),
          const Component.text(
            '. Ideal for search typeaheads and autocomplete fields where only the latest query result matters.',
          ),
        ]),
        const DocsCodeBlock(
          filename: 'restartable_example.dart',
          dart313Code: '''
on<SearchQueryChanged>((event, emit) async {
  emit(const SearchLoading());
  final client = HttpClient();
  onCancel(() => client.close(force: true));
  final results = await searchService.query(event.text, client: client);
  if (isCanceled) return;
  emit(SearchResults(results));
}, transformer: restartable());
''',
          dart35Code: '''
on<SearchQueryChanged>((event, emit) async {
  emit(const SearchLoading());
  final client = HttpClient();
  onCancel(() => client.close(force: true));
  final results = await _searchService.query(event.text, client: client);
  if (isCanceled) return;
  emit(SearchResults(results));
}, transformer: restartable());
''',
        ),
      ]),

      // 6. debounce()
      section(id: 'debounce-transformer', classes: 'docs-section', [
        const h2([Component.text('debounce()')]),
        p([
          apiLink(DocSymbol.debounce),
          const Component.text(
            ' delays handler execution until a quiet period of the given duration elapses without another event arriving. '
            'Superseded events emit ',
          ),
          const code([Component.text('event_dropped')]),
          const Component.text(' telemetry with '),
          const code([Component.text("reason: 'coalesced'")]),
          const Component.text(
            ' and pending timers are cancelled automatically when the container closes.',
          ),
        ]),
        const DocsCodeBlock(
          filename: 'debounce_builtin_example.dart',
          dart313Code: '''
on<SearchQueryChanged>((event, emit) async {
  final results = await searchService.query(event.text);
  emit(SearchResults(results));
}, transformer: debounce(const Duration(milliseconds: 300)));
''',
          dart35Code: '''
on<SearchQueryChanged>((event, emit) async {
  final results = await _searchService.query(event.text);
  emit(SearchResults(results));
}, transformer: debounce(const Duration(milliseconds: 300)));
''',
        ),
      ]),

      // 7. throttle()
      section(id: 'throttle-transformer', classes: 'docs-section', [
        const h2([Component.text('throttle()')]),
        p([
          apiLink(DocSymbol.throttle),
          const Component.text(
            ' rate-limits event execution to at most once per cooldown duration. '
            'By default (',
          ),
          const code([Component.text('trailing: false')]),
          const Component.text(
            '), the leading event runs immediately and mid-cooldown events are dropped. Set ',
          ),
          const code([Component.text('trailing: true')]),
          const Component.text(
            ' to coalesce mid-cooldown events and execute the latest event when the cooldown expires.',
          ),
        ]),
        const DocsCodeBlock(
          filename: 'throttle_builtin_example.dart',
          dart313Code: '''
on<ScrollUpdated>(
  (event, emit) => emit(ScrollState(offset: event.offset)),
  transformer: throttle(
    const Duration(milliseconds: 100),
    trailing: true,
  ),
);
''',
          dart35Code: '''
on<ScrollUpdated>(
  (event, emit) => emit(ScrollState(offset: event.offset)),
  transformer: throttle(
    const Duration(milliseconds: 100),
    trailing: true,
  ),
);
''',
        ),
      ]),

      // 8. Custom Transformer Recipes
      const section(id: 'custom-transformers', classes: 'docs-section', [
        h2([Component.text('Custom Transformer Recipes')]),
        p([
          Component.text(
            'You can easily author custom transformers to satisfy bespoke concurrency requirements. '
            'When a custom timed transformer uses a ',
          ),
          code([Component.text('Completer')]),
          Component.text(', always complete any superseded '),
          code([Component.text('Completer')]),
          Component.text(' so event lifecycles and tracing spans never leak:'),
        ]),
        DocsCodeBlock(
          filename: 'custom_debounce_transformer.dart',
          dart313Code: '''
import 'dart:async';
import 'package:bloc_signals/bloc_signals.dart';

EventTransformer<E, S> customDebounce<E, S>(Duration duration) {
  Timer? timer;
  Completer<void>? pendingCompleter;
  return (event, handler, emit) {
    if (timer?.isActive ?? false) {
      timer?.cancel();
      final prev = pendingCompleter;
      pendingCompleter = null;
      if (prev != null && !prev.isCompleted) {
        prev.complete();
      }
    }
    final completer = Completer<void>();
    pendingCompleter = completer;
    timer = Timer(duration, () async {
      timer = null;
      if (identical(pendingCompleter, completer)) {
        pendingCompleter = null;
      }
      try {
        await handler(event, emit);
        completer.complete();
      } on Object catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    return completer.future;
  };
}

// Usage in Bloc constructor:
// on<SearchInputChanged>(..., transformer: customDebounce(const Duration(milliseconds: 300)));
''',
          dart35Code: '''
import 'dart:async';
import 'package:bloc_signals/bloc_signals.dart';

EventTransformer<E, S> customDebounce<E, S>(Duration duration) {
  Timer? timer;
  Completer<void>? pendingCompleter;
  return (event, handler, emit) {
    if (timer?.isActive ?? false) {
      timer?.cancel();
      final prev = pendingCompleter;
      pendingCompleter = null;
      if (prev != null && !prev.isCompleted) {
        prev.complete();
      }
    }
    final completer = Completer<void>();
    pendingCompleter = completer;
    timer = Timer(duration, () async {
      timer = null;
      if (identical(pendingCompleter, completer)) {
        pendingCompleter = null;
      }
      try {
        await handler(event, emit);
        completer.complete();
      } on Object catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    return completer.future;
  };
}

// Usage in Bloc constructor:
// on<SearchInputChanged>(..., transformer: customDebounce(const Duration(milliseconds: 300)));
''',
        ),
        p([
          Component.text(
            'Here is a custom circuit breaker transformer that fast-drops events after repeated failures until a cooldown period passes:',
          ),
        ]),
        DocsCodeBlock(
          filename: 'circuit_breaker_transformer.dart',
          dart313Code: '''
import 'package:bloc_signals/bloc_signals.dart';

EventTransformer<E, S> circuitBreaker<E, S>({
  int failureThreshold = 3,
  Duration resetTimeout = const Duration(seconds: 30),
}) {
  var failureCount = 0;
  DateTime? trippedAt;

  return (event, handler, emit) async {
    final now = DateTime.now();
    if (trippedAt != null) {
      if (now.difference(trippedAt!) < resetTimeout) {
        return; // Circuit is OPEN: fast-drop incoming events
      }
      trippedAt = null; // Half-open trial
      failureCount = 0;
    }

    try {
      await handler(event, emit);
      failureCount = 0; // Success! Reset failures
    } on Exception catch (e) {
      failureCount++;
      if (failureCount >= failureThreshold) {
        trippedAt = DateTime.now(); // Trip circuit OPEN!
      }
      rethrow;
    }
  };
}

// Usage in Bloc constructor:
// on<FetchPaymentGateway>(..., transformer: circuitBreaker(failureThreshold: 3));
''',
          dart35Code: '''
import 'package:bloc_signals/bloc_signals.dart';

EventTransformer<E, S> circuitBreaker<E, S>({
  int failureThreshold = 3,
  Duration resetTimeout = const Duration(seconds: 30),
}) {
  var failureCount = 0;
  DateTime? trippedAt;

  return (event, handler, emit) async {
    final now = DateTime.now();
    if (trippedAt != null) {
      if (now.difference(trippedAt!) < resetTimeout) {
        return; // Circuit is OPEN: fast-drop incoming events
      }
      trippedAt = null; // Half-open trial
      failureCount = 0;
    }

    try {
      await handler(event, emit);
      failureCount = 0; // Success! Reset failures
    } on Exception catch (e) {
      failureCount++;
      if (failureCount >= failureThreshold) {
        trippedAt = DateTime.now(); // Trip circuit OPEN!
      }
      rethrow;
    }
  };
}

// Usage in Bloc constructor:
// on<FetchPaymentGateway>(..., transformer: circuitBreaker(failureThreshold: 3));
''',
        ),
      ]),

      // 9. Contextual Transformers (withBloc & traced)
      section(id: 'contextual-transformers', classes: 'docs-section', [
        const h2([
          Component.text('Contextual Transformers (withBloc & traced)'),
        ]),
        p([
          const Component.text(
            'While standard transformers operate purely on incoming events and handlers, contextual transformers accept the host ',
          ),
          const code([Component.text('bloc')]),
          const Component.text(' container as their first argument via '),
          apiLink(DocSymbol.blocEventTransformer),
          const Component.text(
            '. This unlocks typed access to current state (',
          ),
          const code([Component.text('bloc.stateValue')]),
          const Component.text(
            '), operational telemetry, and distributed tracing without awkward closure capturing.',
          ),
        ]),
        const DocsCodeBlock(
          filename: 'contextual_debounce_telemetry.dart',
          dart313Code: '''
import 'dart:async';
import 'package:bloc_signals/bloc_signals.dart';

// Contextual transformer with direct access to the host bloc:
BlocEventTransformer<E, S> debounceWithTelemetry<E, S>(Duration duration) {
  Timer? timer;
  Completer<void>? pendingCompleter;
  E? pendingEvent;
  Zone? pendingZone;
  return (bloc, event, handler, emit) {
    if (bloc.isClosed) return null;
    while (timer?.isActive ?? false) {
      timer?.cancel();
      timer = null;
      final prevEvent = pendingEvent;
      final prevZone = pendingZone;
      final prevCompleter = pendingCompleter;
      pendingEvent = null;
      pendingZone = null;
      pendingCompleter = null;
      if (prevCompleter != null && !prevCompleter.isCompleted) {
        prevCompleter.complete();
      }
      (prevZone ?? Zone.current).run(() {
        emitContainerTelemetry(
          bloc,
          BlocTelemetryKeys.eventDropped,
          event: prevEvent,
          metadata: const {'reason': 'coalesced'},
        );
      });
      if (bloc.isClosed) return null;
    }
    final completer = Completer<void>();
    pendingCompleter = completer;
    pendingEvent = event;
    pendingZone = Zone.current;
    timer = Timer(duration, () async {
      timer = null;
      pendingEvent = null;
      pendingZone = null;
      if (identical(pendingCompleter, completer)) {
        pendingCompleter = null;
      }
      if (bloc.isClosed) {
        if (!completer.isCompleted) completer.complete();
        return;
      }
      try {
        await handler(event, emit);
        completer.complete();
      } on Object catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    return completer.future;
  };
}

class SearchBloc extends BlocSignal<SearchEvent, SearchState> {
  SearchBloc() : super(initialState: SearchInitial()) {
    // 1. Direct registration via blocTransformer:
    on<SearchQueryChanged>(
      _onSearchQueryChanged,
      blocTransformer: debounceWithTelemetry(const Duration(milliseconds: 300)),
    );

    // 2. Adapting a standard transformer using .toBlocTransformer():
    on<QuickFilterApplied>(
      _onFilter,
      blocTransformer: droppable<QuickFilterApplied, SearchState>().toBlocTransformer(),
    );

    // 3. Adapting a contextual transformer to standard transformer using withBloc:
    on<RefreshRequested>(
      _onRefresh,
      transformer: withBloc(debounceWithTelemetry(const Duration(seconds: 1))),
    );
  }

  void _onSearchQueryChanged(SearchQueryChanged event, void Function(SearchState) emit) {}
  void _onFilter(QuickFilterApplied event, void Function(SearchState) emit) {}
  void _onRefresh(RefreshRequested event, void Function(SearchState) emit) {}
}
''',
          dart35Code: '''
import 'dart:async';
import 'package:bloc_signals/bloc_signals.dart';

// Contextual transformer with direct access to the host bloc:
BlocEventTransformer<E, S> debounceWithTelemetry<E, S>(Duration duration) {
  Timer? timer;
  Completer<void>? pendingCompleter;
  E? pendingEvent;
  Zone? pendingZone;
  return (bloc, event, handler, emit) {
    if (bloc.isClosed) return null;
    while (timer?.isActive ?? false) {
      timer?.cancel();
      timer = null;
      final prevEvent = pendingEvent;
      final prevZone = pendingZone;
      final prevCompleter = pendingCompleter;
      pendingEvent = null;
      pendingZone = null;
      pendingCompleter = null;
      if (prevCompleter != null && !prevCompleter.isCompleted) {
        prevCompleter.complete();
      }
      (prevZone ?? Zone.current).run(() {
        emitContainerTelemetry(
          bloc,
          BlocTelemetryKeys.eventDropped,
          event: prevEvent,
          metadata: const {'reason': 'coalesced'},
        );
      });
      if (bloc.isClosed) return null;
    }
    final completer = Completer<void>();
    pendingCompleter = completer;
    pendingEvent = event;
    pendingZone = Zone.current;
    timer = Timer(duration, () async {
      timer = null;
      pendingEvent = null;
      pendingZone = null;
      if (identical(pendingCompleter, completer)) {
        pendingCompleter = null;
      }
      if (bloc.isClosed) {
        if (!completer.isCompleted) completer.complete();
        return;
      }
      try {
        await handler(event, emit);
        completer.complete();
      } on Object catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    return completer.future;
  };
}

class SearchBloc extends BlocSignal<SearchEvent, SearchState> {
  SearchBloc() : super(initialState: SearchInitial()) {
    // 1. Direct registration via blocTransformer:
    on<SearchQueryChanged>(
      _onSearchQueryChanged,
      blocTransformer: debounceWithTelemetry(const Duration(milliseconds: 300)),
    );

    // 2. Adapting a standard transformer using .toBlocTransformer():
    on<QuickFilterApplied>(
      _onFilter,
      blocTransformer: droppable<QuickFilterApplied, SearchState>().toBlocTransformer(),
    );

    // 3. Adapting a contextual transformer to standard transformer using withBloc:
    on<RefreshRequested>(
      _onRefresh,
      transformer: withBloc(debounceWithTelemetry(const Duration(seconds: 1))),
    );
  }

  void _onSearchQueryChanged(SearchQueryChanged event, void Function(SearchState) emit) {}
  void _onFilter(QuickFilterApplied event, void Function(SearchState) emit) {}
  void _onRefresh(RefreshRequested event, void Function(SearchState) emit) {}
}
''',
        ),
        p([
          const Component.text('With the '),
          const code([Component.text('bloc_signals_otel')]),
          const Component.text(' package, wrap any transformer with '),
          apiLink(DocSymbol.traced),
          const Component.text(
            ' to automatically instrument OpenTelemetry trace spans with bloc and event metadata:',
          ),
        ]),
        const DocsCodeBlock(
          filename: 'traced_transformer_example.dart',
          dart313Code: '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_otel/bloc_signals_otel.dart';

class OrderBloc extends BlocSignal<OrderEvent, OrderState> {
  OrderBloc() : super(initialState: OrderInitial()) {
    on<SubmitOrder>(
      _onSubmitOrder,
      // Automatically tags spans with bloc.type and records errors:
      blocTransformer: traced(droppable()),
    );
  }

  void _onSubmitOrder(SubmitOrder event, void Function(OrderState) emit) {}
}
''',
          dart35Code: '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_otel/bloc_signals_otel.dart';

class OrderBloc extends BlocSignal<OrderEvent, OrderState> {
  OrderBloc() : super(initialState: OrderInitial()) {
    on<SubmitOrder>(
      _onSubmitOrder,
      // Automatically tags spans with bloc.type and records errors:
      blocTransformer: traced(droppable()),
    );
  }

  void _onSubmitOrder(SubmitOrder event, void Function(OrderState) emit) {}
}
''',
        ),
      ]),
    ]);
  }
}
