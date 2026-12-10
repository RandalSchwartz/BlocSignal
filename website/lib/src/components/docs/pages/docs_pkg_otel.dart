import 'package:blocsignal_website/src/components/docs/docs_callout.dart';
import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/docs_toc.dart';
import 'package:blocsignal_website/src/models/pub_api_registry.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Documentation page covering OpenTelemetry distributed tracing with bloc_signals_otel.
class const DocsPkgOtelPage({super.key}) extends StatelessComponent {
  static const List<TocHeading> headings = [
    TocHeading(title: 'Overview & Installation', anchor: 'overview-install'),
    TocHeading(title: 'OtelBlocSignalObserver', anchor: 'otel-observer'),
    TocHeading(title: 'Span Lifecycle & Hierarchy', anchor: 'span-lifecycle'),
    TocHeading(
      title: 'Span Correlation on Errors',
      anchor: 'error-correlation',
    ),
    TocHeading(title: 'Memory Leak Prevention', anchor: 'leak-prevention'),
    TocHeading(
      title: 'Data Safety & Metadata Normalization',
      anchor: 'data-safety',
    ),
  ];

  @override
  Component build(BuildContext context) {
    return article(classes: 'docs-article', [
      const header(classes: 'docs-article-header', [
        div(classes: 'docs-badge', [Component.text('📦 Satellite Packages')]),
        h1([Component.text('bloc_signals_otel')]),
        p(classes: 'docs-lead', [
          Component.text(
            'Enterprise OpenTelemetry distributed tracing and observability for BlocSignal and CubitSignal pipelines.',
          ),
        ]),
      ]),

      // 1. Overview & Installation
      const section(id: 'overview-install', classes: 'docs-section', [
        h2([Component.text('Overview & Installation')]),
        p([
          Component.text(
            'The bloc_signals_otel package transforms your state layer into an observable telemetry source. '
            'It instruments container creation, event dispatches, state transitions, and asynchronous operational exceptions '
            'into standard OpenTelemetry Spans ready for export to Jaeger, Grafana Tempo, Datadog, or Cloud Trace.',
          ),
        ]),
        DocsCodeBlock(
          title: 'terminal',
          language: 'bash',
          code: 'dart pub add bloc_signals_otel bloc_signals dartastic_opentelemetry dartastic_opentelemetry_api',
        ),
      ]),

      // 2. OtelBlocSignalObserver
      section(id: 'otel-observer', classes: 'docs-section', [
        const h2([Component.text('OtelBlocSignalObserver Setup')]),
        p([
          const Component.text('Attach '),
          apiLink(DocSymbol.otelBlocSignalObserver),
          const Component.text(
            ' to the global BlocSignalObserver delegate during app bootstrap:',
          ),
        ]),
        const DocsCodeBlock(
          title: 'lib/main.dart',
          code: '''
import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_otel/bloc_signals_otel.dart';
import 'package:dartastic_opentelemetry/dartastic_opentelemetry.dart';
import 'package:dartastic_opentelemetry_api/dartastic_opentelemetry_api.dart';

Future<void> main() async {
  await OTel.initialize(serviceName: 'my_app');
  final tracer = OTelAPI.tracerProvider().getTracer('my_app_tracer');

  // Register the OpenTelemetry observer
  BlocSignalObserver.observer = OtelBlocSignalObserver(
    tracer: tracer,
    maxActiveSpans: 100, // Bound active span maps against memory leaks
  );

  runApp();
}''',
        ),
      ]),

      // 3. Span Lifecycle & Hierarchy
      const section(id: 'span-lifecycle', classes: 'docs-section', [
        h2([Component.text('Span Lifecycle & Hierarchy')]),
        p([
          Component.text(
            'The observer generates standard OpenTelemetry spans across the state lifecycle:',
          ),
        ]),
        ul([
          li([
            strong([Component.text('Container Span (onCreate → onClose)')]),
            Component.text(
              ': Represents the full active lifespan of the Cubit or Bloc instance.',
            ),
          ]),
          li([
            strong([Component.text('Event Span (onEvent → onTransition)')]),
            Component.text(
              ': Measures the exact time taken to process an event and compute the next state.',
            ),
          ]),
          li([
            strong([
              Component.text('Transition Span (onChange / onTransition)'),
            ]),
            Component.text(
              ': Records the previous state, next state, and transition latency.',
            ),
          ]),
        ]),
      ]),

      // 4. Span Correlation on Errors
      const section(id: 'error-correlation', classes: 'docs-section', [
        h2([Component.text('Span Correlation on Errors')]),
        p([
          Component.text(
            'When an asynchronous operational exception occurs during event handling, OtelBlocSignalObserver '
            'uses per-invocation zone dispatch token correlation to attach the error and sanitized stack trace '
            'strictly to the failing event span without closing unrelated concurrent spans.',
          ),
        ]),
        DocsCallout(
          type: CalloutType.tip,
          title: 'Direct Error Tracing',
          children: [
            p([
              Component.text(
                'This guarantees that distributed trace viewers display the failing event and the causing exception within the exact same flamegraph hierarchy.',
              ),
            ]),
          ],
        ),
      ]),

      // 5. Memory Leak Prevention
      const section(id: 'leak-prevention', classes: 'docs-section', [
        h2([Component.text('Memory Leak Prevention')]),
        p([
          Component.text(
            'In high-throughput systems, some events may be de-duplicated or dropped (for example via droppable() transformers). '
            'To prevent un-ended spans from accumulating in memory indefinitely, OtelBlocSignalObserver caps internal span maps '
            '(default 100 entries) with automatic FIFO (oldest-span) eviction and enforces flush on onClose().',
          ),
        ]),
      ]),

      // 6. Data Safety & Metadata Normalization
      section(id: 'data-safety', classes: 'docs-section', [
        const h2([Component.text('Data Safety & Metadata Normalization')]),
        p([
          const Component.text(
            'Configure stateRedactor, eventRedactor, errorRedactor, stackTraceRedactor, maxAttributeLength, and '
            'maxStackTraceLength on OtelBlocSignalObserver (and on ',
          ),
          apiLink(DocSymbol.traced),
          const Component.text(' / '),
          apiLink(DocSymbol.tracedBloc),
          const Component.text(
            ', which also activate otel.Context.current.withSpan(span) across handler execution and tag bypassed or dropped invocations with bloc.contention = true) to scrub PII or secrets and bound attribute '
            'string lengths. Returning null from stateRedactor or eventRedactor omits the attribute, returning null '
            'from errorRedactor omits the span status description and records [REDACTED] for exception.message, and '
            'returning an empty string from stackTraceRedactor omits exception.stacktrace. '
            'onTelemetry also normalizes metadata values (preserving primitives and homogeneous primitive lists, converting '
            'mixed numeric lists to List<double>, stringifying other iterables and objects, and applying maxAttributeLength).',
          ),
        ]),
        const DocsCodeBlock(
          filename: 'otel_redaction.dart',
          code: '''
BlocSignalObserver.observer = OtelBlocSignalObserver(
  stateRedactor: (bloc, state) => '[REDACTED_STATE]',
  eventRedactor: (bloc, event) => null, // Omit event.value
  errorRedactor: (bloc, error) => 'SanitizedError',
  maxAttributeLength: 512,
);''',
        ),
      ]),
    ]);
  }
}
