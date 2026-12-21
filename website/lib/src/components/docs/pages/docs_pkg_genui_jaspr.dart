import 'package:blocsignal_website/src/components/docs/docs_callout.dart';
import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/docs_toc.dart';
import 'package:blocsignal_website/src/models/pub_api_registry.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Documentation page covering Jaspr web A2UI rendering in bloc_signals_genui_jaspr.
class const DocsPkgGenuiJasprPage({super.key}) extends StatelessComponent {
  static const List<TocHeading> headings = [
    TocHeading(title: 'Overview & Installation', anchor: 'overview-install'),
    TocHeading(title: 'A2uiSurfaceView DOM Component', anchor: 'surface-view'),
    TocHeading(
      title: 'Standard Component Suite',
      anchor: 'standard-components',
    ),
    TocHeading(
      title: 'Custom Component Handlers & A2uiJasprCatalog',
      anchor: 'custom-components',
    ),
    TocHeading(
      title: 'Synchronous Form Mutations & Action Dispatch',
      anchor: 'form-actions',
    ),
    TocHeading(title: 'Styling & Theme Integration', anchor: 'styling-themes'),
  ];

  @override
  Component build(BuildContext context) {
    return article(classes: 'docs-article', [
      const header(classes: 'docs-article-header', [
        div(classes: 'docs-badge', [Component.text('📦 Satellite Packages')]),
        h1([Component.text('bloc_signals_genui_jaspr')]),
        p(classes: 'docs-lead', [
          Component.text(
            "Declarative Jaspr web components, HTML DOM catalog adapters, and reactive surface views for Google's A2UI Generative UI protocol.",
          ),
        ]),
      ]),

      // 1. Overview & Installation
      section(id: 'overview-install', classes: 'docs-section', [
        const h2([Component.text('Overview & Installation')]),
        p([
          const Component.text(
            'The bloc_signals_genui_jaspr package connects ',
          ),
          apiLink(DocSymbol.a2uiSurfaceBloc),
          const Component.text(
            ' to the HTML DOM using Jaspr web components. It provides production-ready Web DOM renderers for all 16 BasicCatalog v0.9 and v1.0 A2UI components, including layout containers, display widgets, and reactive form controls.',
          ),
        ]),
        const DocsCodeBlock(
          title: 'terminal',
          language: 'bash',
          code: 'dart pub add bloc_signals_genui bloc_signals_genui_jaspr',
        ),
        const DocsCodeBlock(
          title: 'pubspec.yaml',
          language: 'yaml',
          code: '''
dependencies:
  bloc_signals: ^1.11.0
  bloc_signals_genui: ^2.2.2
  bloc_signals_genui_jaspr: ^2.2.3
  a2ui_core: ">=0.7.0 <0.12.0"
''',
        ),
        const p([
          Component.text(
            'Add both the pure-Dart state machine (bloc_signals_genui) and the Jaspr DOM bindings (bloc_signals_genui_jaspr) to your web project dependencies.',
          ),
        ]),
      ]),

      // 2. A2uiSurfaceView DOM Component
      section(id: 'surface-view', classes: 'docs-section', [
        const h2([Component.text('A2uiSurfaceView DOM Component')]),
        p([
          const Component.text(
            'Mounting an A2UI surface in Jaspr requires only instantiating ',
          ),
          apiLink(DocSymbol.a2uiJasprSurfaceView),
          const Component.text(' with an active surface bloc:'),
        ]),
        const DocsCodeBlock(
          title: 'surface_view_example.dart',
          code: '''
import 'package:bloc_signals_genui/bloc_signals_genui.dart';
import 'package:bloc_signals_genui_jaspr/bloc_signals_genui_jaspr.dart';
import 'package:jaspr/jaspr.dart';

Component buildSurface(A2uiSurfaceBloc bloc) {
  return A2uiSurfaceView(
    bloc: bloc,
    catalog: A2uiJasprCatalog.standard(),
  );
}''',
        ),
        const p([
          Component.text(
            'A2uiSurfaceView automatically observes surface transitions and renders the appropriate UI: an empty placeholder for SurfaceInitial, a skeleton for SurfaceStreaming, and interactive HTML elements for SurfaceReady.',
          ),
        ]),
        const DocsCallout(
          type: CalloutType.note,
          title: 'Render Depth & Node Budget Guards',
          children: [
            p([
              Component.text(
                'To prevent exponential DAG fan-out from freezing the browser DOM, A2uiSurfaceView enforces per-render nesting depth (maxDepth defaulting to A2uiSurfaceView.defaultMaxDepth = 32) and total component node limits (nodeBudget defaulting to A2uiSurfaceView.defaultNodeBudget = 1000).',
              ),
            ]),
          ],
        ),
      ]),

      // 3. Standard Component Suite
      section(id: 'standard-components', classes: 'docs-section', [
        const h2([Component.text('Standard Component Suite')]),
        const p([
          Component.text(
            'The standard catalog includes DOM-native renderers for all 16 BasicCatalog A2UI components:',
          ),
        ]),
        ul([
          const li([
            strong([Component.text('Text: ')]),
            Component.text(
              'Semantic typography headers (h1-h5), caption, and body text.',
            ),
          ]),
          const li([
            strong([Component.text('Button: ')]),
            Component.text(
              'Interactive actions with strictly allowlisted primary and borderless variants before DOM CSS class interpolation, CheckRule validation gating, and NodeAction execution.',
            ),
          ]),
          const li([
            strong([Component.text('Card: ')]),
            Component.text(
              'Containers with elevation box shadows, radius, and padding.',
            ),
          ]),
          const li([
            strong([Component.text('Column & Row: ')]),
            Component.text(
              'Flexbox layout containers with alignment, distribution, and weighted flex-grow children.',
            ),
          ]),
          const li([
            strong([Component.text('List, Tabs & Modal: ')]),
            Component.text(
              'Scrollable collections, interactive tabbed panels, and accessible dialog overlays.',
            ),
          ]),
          li([
            const strong([Component.text('Icon & Image: ')]),
            const Component.text(
              'Semantic icon glyphs and responsive images enforcing ',
            ),
            apiLink(DocSymbol.a2uiImageUrlPolicy),
            const Component.text(
              ' (shared from bloc_signals_genui and re-exported by bloc_signals_genui_jaspr) with alt descriptions and fit styling.',
            ),
          ]),
          const li([
            strong([Component.text('TextField: ')]),
            Component.text(
              'Single-line, multi-line, numeric, and obscured inputs with two-way data model synchronization.',
            ),
          ]),
          const li([
            strong([
              Component.text(
                'CheckBox, ChoicePicker, Slider & DateTimeInput: ',
              ),
            ]),
            Component.text(
              'Two-way bound selection controls, filterable choice pickers, stepped range sliders (clamping min/max to [-1e12, 1e12] and steps to [1, 1000]), and ISO 8601 date/time inputs.',
            ),
          ]),
          const li([
            strong([Component.text('Divider: ')]),
            Component.text('Horizontal or vertical rule separating sections.'),
          ]),
        ]),
        const p([
          Component.text(
            'Property parsing across all Jaspr BasicCatalog components uses safe_prop_parser.dart, guarding asDouble and asInt against non-finite NaN and Infinity numeric or string values. '
            'Pass imagePolicy: to A2uiJasprCatalog.standard(imagePolicy: ...) to customize A2uiImageUrlPolicy (which by default allows only https:// public hosts and blocks http://, loopback, link-local, private/CGNAT/ULA/IPv4-compat/NAT64 networks with allowPrivateNetworks: false, and IPv4 SSRF parser differentials).',
          ),
        ]),
      ]),

      // 4. Custom Component Handlers & A2uiJasprCatalog
      section(id: 'custom-components', classes: 'docs-section', [
        const h2([
          Component.text('Custom Component Handlers & A2uiJasprCatalog'),
        ]),
        p([
          const Component.text('Extend '),
          apiLink(DocSymbol.a2uiJasprCatalog),
          const Component.text(
            ' to register custom domain components in your catalog:',
          ),
        ]),
        const DocsCodeBlock(
          title: 'custom_catalog_example.dart',
          code: '''
import 'package:bloc_signals_genui_jaspr/bloc_signals_genui_jaspr.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

A2uiJasprCatalog createCustomCatalog() {
  final catalog = A2uiJasprCatalog.standard();

  catalog.register('MetricBadge', (context, componentContext) {
    final label = componentContext.props['label']?.toString() ?? '';
    final value = componentContext.props['value']?.toString() ?? '';

    return div(classes: 'metric-badge', [
      span(classes: 'badge-label', [Component.text(label)]),
      span(classes: 'badge-value', [Component.text(value)]),
    ]);
  });

  return catalog;
}''',
        ),
      ]),

      // 5. Synchronous Form Mutations & Action Dispatch
      const section(id: 'form-actions', classes: 'docs-section', [
        h2([Component.text('Synchronous Form Mutations & Action Dispatch')]),
        p([
          Component.text(
            'Form inputs write directly to the surface DataModel with 0ms synchronous latency. Action submissions packaging structured form values and context are dispatched directly to the host bloc:',
          ),
        ]),
        DocsCodeBlock(
          title: 'action_dispatch_example.dart',
          code: '''
import 'package:bloc_signals_genui_jaspr/bloc_signals_genui_jaspr.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

Component buildActionButton(A2uiComponentContext ctx) {
  return button(
    classes: 'btn-submit',
    onClick: () {
      ctx.dispatchAction(
        'submitOrder',
        context: {'orderId': '123'},
      );
    },
    [Component.text('Submit Order')],
  );
}''',
        ),
        DocsCallout(
          type: CalloutType.tip,
          title: 'Production Tip',
          children: [
            p([
              Component.text(
                'Listen to A2uiSurfaceBloc.actionResponses to bridge client interactions to remote agent orchestrators or LLM inference loops.',
              ),
            ]),
          ],
        ),
      ]),

      // 6. Styling & Theme Integration
      const section(id: 'styling-themes', classes: 'docs-section', [
        h2([Component.text('Styling & Theme Integration')]),
        p([
          Component.text(
            'All DOM elements rendered by bloc_signals_genui_jaspr include standard CSS class names (for example a2ui-card, a2ui-button, a2ui-text, a2ui-input) making them straightforward to style using standard CSS or CSS modules.',
          ),
        ]),
      ]),
    ]);
  }
}
