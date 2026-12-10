import 'package:blocsignal_website/src/components/docs/docs_callout.dart';
import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/docs_toc.dart';
import 'package:blocsignal_website/src/models/pub_api_registry.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Documentation page covering event dispatching, `on<E>` handler registration, and error handling in BlocSignal.
class const DocsEventsAndHandlersPage({super.key}) extends StatelessComponent {
  static const List<TocHeading> headings = [
    TocHeading(
      title: 'Event Registration with on<E>',
      anchor: 'event-registration',
    ),
    TocHeading(
      title: 'Immutable Events & Sealed Hierarchies',
      anchor: 'immutable-events',
    ),
    TocHeading(
      title: 'Single-Registration Rule',
      anchor: 'single-registration-rule',
    ),
    TocHeading(
      title: 'Concurrent Async Coordination',
      anchor: 'async-coordination',
    ),
    TocHeading(
      title: 'Error Handling & Fault Routing',
      anchor: 'error-handling',
    ),
    TocHeading(
      title: 'Dynamic Zone Event Tracing',
      anchor: 'zone-event-tracing',
    ),
  ];

  @override
  Component build(BuildContext context) {
    return article(classes: 'docs-article', [
      header(classes: 'docs-article-header', [
        const div(classes: 'docs-badge', [Component.text('🧠 Core Concepts')]),
        const h1([Component.text('Events & Handlers')]),
        p(classes: 'docs-lead', [
          const Component.text('Master event-driven state pipelines in '),
          apiLink(DocSymbol.blocSignal),
          const Component.text(
            ': handler registration, asynchronous coordination, error routing, and zone-based event tracing.',
          ),
        ]),
      ]),

      // 1. Event Registration with on<E>
      section(id: 'event-registration', classes: 'docs-section', [
        const h2([Component.text('Event Registration with on<E>')]),
        p([
          const Component.text('In '),
          apiLink(DocSymbol.blocSignal),
          const Component.text(
            ', event handlers are registered inside constructor bodies using the ',
          ),
          apiLink(DocSymbol.blocSignalOn, label: 'on<E>((event, emit) => ...)'),
          const Component.text(
            ' registry. Handlers receive the strongly-typed event payload and an ',
          ),
          apiLink(DocSymbol.blocSignalEmit, label: 'emit'),
          const Component.text(' function to transition state.'),
        ]),
        const DocsCodeBlock(
          filename: 'counter_bloc.dart',
          dart313Code: '''
sealed class CounterEvent;
final class IncrementPressed extends CounterEvent;
final class DecrementPressed extends CounterEvent;

class CounterBloc() extends BlocSignal<CounterEvent, int> {
  this : super(initialState: 0) {
    on<IncrementPressed>((event, emit) => emit(stateValue + 1));
    on<DecrementPressed>((event, emit) => emit(stateValue - 1));
  }
}''',
          dart35Code: '''
sealed class CounterEvent {}
final class IncrementPressed extends CounterEvent {
  const IncrementPressed();
}
final class DecrementPressed extends CounterEvent {
  const DecrementPressed();
}

class CounterBloc extends BlocSignal<CounterEvent, int> {
  CounterBloc() : super(initialState: 0) {
    on<IncrementPressed>((event, emit) {
      emit(stateValue + 1);
    });

    on<DecrementPressed>((event, emit) {
      emit(stateValue - 1);
    });
  }
}''',
        ),
        const DocsCallout(
          type: CalloutType.tip,
          title: 'Decomposing Handlers & Explicit Helper Naming',
          children: [
            p([
              Component.text(
                'When breaking down complex event handling logic into private helper methods, any helper that calls emit() '
                'must explicitly indicate state emission in its name (for example _pruneAndEmit() instead of _prune()). '
                'Additionally, avoid multiple synchronous emit() calls along the same linear execution path to prevent intermediate '
                'invalid states from leaking to reactive listeners in frame 0.',
              ),
            ]),
          ],
        ),
      ]),

      // 2. Immutable Events & Sealed Hierarchies
      const section(id: 'immutable-events', classes: 'docs-section', [
        h2([Component.text('Immutable Events & Sealed Hierarchies')]),
        p([
          Component.text(
            'Event objects in BlocSignal represent historical facts—things that have already occurred in the application (for example, ',
          ),
          code([Component.text('SubmitOrder')]),
          Component.text(' or '),
          code([Component.text('QueryChanged')]),
          Component.text(
            '). Event classes should always be immutable, marked with ',
          ),
          code([Component.text('@immutable')]),
          Component.text(' or structured as Dart 3 '),
          code([Component.text('sealed')]),
          Component.text(' hierarchies with '),
          code([Component.text('const')]),
          Component.text(' constructors.'),
        ]),
        DocsCallout(
          type: CalloutType.tip,
          title: 'Why Immutable Events Matter',
          children: [
            p([
              Component.text(
                '1. Zero Allocations: Events without dynamic payloads can use const constructors (for example bloc.add(const RefreshFeed())), eliminating garbage collection overhead on high-frequency UI dispatches.',
              ),
            ]),
            p([
              Component.text(
                '2. Concurrency Transformer Safety: When events are queued or debounced by asynchronous transformers (such as restartable() or sequential()), immutability ensures the event payload cannot be mutated in flight.',
              ),
            ]),
            p([
              Component.text(
                '3. Deterministic Tracing: Observers, DevTools, and OpenTelemetry spans record the exact immutable payload dispatched at that instant in time.',
              ),
            ]),
          ],
        ),
        DocsCodeBlock(
          filename: 'search_events.dart',
          dart313Code: '''
import 'package:meta/meta.dart';

@immutable
sealed class SearchEvent;

final class QueryChanged(final String query) extends SearchEvent;

final class ClearQuery extends SearchEvent {
  const ClearQuery();
}

final class FilterToggled(final String filterCategory) extends SearchEvent;''',
          dart35Code: '''
import 'package:meta/meta.dart';

@immutable
sealed class SearchEvent {
  const SearchEvent();
}

final class QueryChanged extends SearchEvent {
  const QueryChanged(this.query);
  final String query;
}

final class ClearQuery extends SearchEvent {
  const ClearQuery();
}

final class FilterToggled extends SearchEvent {
  const FilterToggled(this.filterCategory);
  final String filterCategory;
}''',
        ),
      ]),

      // 3. Single-Registration Rule
      section(id: 'single-registration-rule', classes: 'docs-section', [
        const h2([Component.text('Single-Registration Rule')]),
        p([
          const Component.text(
            'Each event type E can be registered at most once in a given BlocSignal. '
            'Attempting to register ',
          ),
          apiLink(DocSymbol.blocSignalOn, label: 'on<E>()'),
          const Component.text(
            ' for the exact same event type twice will immediately throw a StateError during initialization.',
          ),
        ]),
        DocsCallout(
          type: CalloutType.warning,
          title: 'Duplicate Registration Detection',
          children: [
            p([
              const Component.text('Registering '),
              apiLink(DocSymbol.blocSignalOn, label: 'on<MyEvent>'),
              const Component.text(
                ' multiple times is disallowed to eliminate ambiguous execution order. '
                'Use polymorphic subclasses or consolidated handler functions instead.',
              ),
            ]),
          ],
        ),
      ]),

      // 3. Concurrent Async Coordination
      const section(id: 'async-coordination', classes: 'docs-section', [
        h2([Component.text('Concurrent Async Coordination')]),
        p([
          Component.text(
            'Event handlers in BlocSignal support FutureOr<void>. When multiple asynchronous events are dispatched in rapid succession, '
            'handlers execute concurrently by default. You can control execution strategy by applying concurrency transformers.',
          ),
        ]),
        DocsCodeBlock(
          filename: 'async_event_handling.dart',
          dart313Code: '''
class SearchBloc(final SearchService service)
    extends BlocSignal<SearchEvent, SearchState> {
  this : super(initialState: const SearchInitial()) {
    on<SearchQuerySubmitted>((event, emit) async {
      emit(const SearchLoading());
      try {
        final results = await service.search(event.query);
        emit(SearchSuccess(results));
      } on Exception catch (e, stack) {
        emit(SearchError(e.toString()));
      }
    }, transformer: restartable());
  }
}''',
          dart35Code: '''
class SearchBloc extends BlocSignal<SearchEvent, SearchState> {
  SearchBloc(this._service) : super(initialState: const SearchInitial()) {
    on<SearchQuerySubmitted>((event, emit) async {
      emit(const SearchLoading());
      try {
        final results = await _service.search(event.query);
        emit(SearchSuccess(results));
      } on Exception catch (e, stack) {
        emit(SearchError(e.toString()));
      }
    }, transformer: restartable());
  }

  final SearchService _service;
}''',
        ),
      ]),

      // 4. Error Handling & Fault Routing
      const section(id: 'error-handling', classes: 'docs-section', [
        h2([Component.text('Error Handling & Fault Routing')]),
        p([
          Component.text(
            'BlocSignal enforces strict fault isolation between operational exceptions and programmer errors:',
          ),
        ]),
        ul(classes: 'docs-list', [
          li([
            strong([
              Component.text(
                'Operational Exceptions (Exception, FormatException, etc.): ',
              ),
            ]),
            Component.text(
              'Caught automatically and routed to onError(error, stackTrace) and registered BlocSignalObserver instances without crashing the application.',
            ),
          ]),
          li([
            strong([
              Component.text(
                'Programmer Errors (Error, RangeError, TypeError): ',
              ),
            ]),
            Component.text(
              'Rethrown immediately to fail fast in development and highlight code defects.',
            ),
          ]),
        ]),
      ]),

      // 5. Dynamic Zone Event Tracing
      const section(id: 'zone-event-tracing', classes: 'docs-section', [
        h2([Component.text('Dynamic Zone Event Tracing')]),
        p([
          Component.text(
            'Whenever emit(newState) is called inside an on<E> handler, BlocSignal captures the causing event using Dart dynamic Zones. '
            'This means downstream observers receive a complete Transition(currentState, event, nextState) without requiring developers to pass the event explicitly to emit().',
          ),
        ]),
      ]),
    ]);
  }
}
