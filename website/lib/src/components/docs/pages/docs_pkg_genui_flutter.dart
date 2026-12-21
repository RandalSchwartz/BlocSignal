import 'package:blocsignal_website/src/components/docs/docs_callout.dart';
import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/docs_toc.dart';
import 'package:blocsignal_website/src/models/pub_api_registry.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Documentation page covering Flutter A2UI rendering in bloc_signals_genui_flutter.
class const DocsPkgGenuiFlutterPage({super.key}) extends StatelessComponent {
  static const List<TocHeading> headings = [
    TocHeading(title: 'Overview & Installation', anchor: 'overview-install'),
    TocHeading(title: 'Rendering with A2uiSurfaceView', anchor: 'surface-view'),
    TocHeading(
      title: 'BasicCatalog v0.9/v1.0 Widget Suite & CheckRule UI',
      anchor: 'basic-catalog-widgets',
    ),
    TocHeading(
      title: 'Extending A2uiFlutterCatalog',
      anchor: 'flutter-catalog',
    ),
    TocHeading(
      title: 'Granular Signal Bindings & Split-Panes',
      anchor: 'signal-bindings',
    ),
    TocHeading(
      title: 'GenUiControllerAdapter Interop',
      anchor: 'controller-adapter',
    ),
  ];

  @override
  Component build(BuildContext context) {
    return article(classes: 'docs-article', [
      const header(classes: 'docs-article-header', [
        div(classes: 'docs-badge', [Component.text('📦 Satellite Packages')]),
        h1([Component.text('bloc_signals_genui_flutter')]),
        p(classes: 'docs-lead', [
          Component.text(
            "Declarative Flutter surface views, Material 3 catalog widgets, and 0ms leaf-level signal bindings for Google's A2UI Generative UI protocol.",
          ),
        ]),
      ]),

      // 1. Overview & Installation
      section(id: 'overview-install', classes: 'docs-section', [
        const h2([Component.text('Overview & Installation')]),
        p([
          const Component.text(
            'The bloc_signals_genui_flutter package connects ',
          ),
          apiLink(DocSymbol.a2uiSurfaceBloc),
          const Component.text(" to Flutter's widget tree via "),
          apiLink(DocSymbol.a2uiSurfaceView),
          const Component.text(' and '),
          apiLink(DocSymbol.a2uiFlutterCatalog),
          const Component.text(
            '. Each rendered component subscribes to its own resolved property signal so user input updates leaf widgets in 0ms without rebuilding the entire surface.',
          ),
        ]),
        const DocsCodeBlock(
          title: 'terminal',
          language: 'bash',
          code: 'flutter pub add bloc_signals_genui_flutter bloc_signals_genui bloc_signals_flutter',
        ),
        const DocsCodeBlock(
          title: 'pubspec.yaml',
          language: 'yaml',
          code: '''
dependencies:
  flutter:
    sdk: flutter
  bloc_signals: ^1.11.0
  bloc_signals_flutter: ^1.7.0
  bloc_signals_genui: ^2.2.2
  bloc_signals_genui_flutter: ^2.2.4
  a2ui_core: ">=0.7.0 <0.12.0"
''',
        ),
      ]),

      // 2. Rendering with A2uiSurfaceView
      section(id: 'surface-view', classes: 'docs-section', [
        const h2([Component.text('Rendering with A2uiSurfaceView')]),
        p([
          const Component.text('Provide an '),
          apiLink(DocSymbol.a2uiSurfaceBloc),
          const Component.text(' and render '),
          apiLink(DocSymbol.a2uiSurfaceView),
          const Component.text(
            ' inside your screen. Customize loading skeletons, submission overlays, and validation banners using optional builder callbacks:',
          ),
        ]),
        const DocsCodeBlock(
          title: 'lib/agent_surface_screen.dart',
          dart313Code: '''
import 'package:bloc_signals_genui/bloc_signals_genui.dart';
import 'package:bloc_signals_genui_flutter/bloc_signals_genui_flutter.dart';
import 'package:flutter/material.dart';

class const AgentSurfaceScreen({
  required this.surfaceBloc,
  super.key,
}) extends StatelessWidget {
  final A2uiSurfaceBloc surfaceBloc;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Assistant Surface')),
      body: A2uiSurfaceView(
        bloc: surfaceBloc,
        catalog: A2uiFlutterCatalog.standard(),
      ),
    );
  }
}''',
          dart35Code: '''
import 'package:bloc_signals_genui/bloc_signals_genui.dart';
import 'package:bloc_signals_genui_flutter/bloc_signals_genui_flutter.dart';
import 'package:flutter/material.dart';

class AgentSurfaceScreen extends StatelessWidget {
  const AgentSurfaceScreen({
    required this.surfaceBloc,
    super.key,
  });

  final A2uiSurfaceBloc surfaceBloc;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Assistant Surface')),
      body: A2uiSurfaceView(
        bloc: surfaceBloc,
        catalog: A2uiFlutterCatalog.standard(),
      ),
    );
  }
}''',
        ),
      ]),

      // 3. BasicCatalog v0.9/v1.0 Widget Suite & CheckRule UI
      section(id: 'basic-catalog-widgets', classes: 'docs-section', [
        const h2([
          Component.text('BasicCatalog v0.9/v1.0 Widget Suite & CheckRule UI'),
        ]),
        p([
          apiLink(DocSymbol.a2uiFlutterCatalog),
          const Component.text(
            '.standard() provides Material 3 builders for all 16 BasicCatalog v0.9/v1.0 components plus layout containers:',
          ),
        ]),
        ul([
          const li([
            strong([Component.text('Interactive Form Controls')]),
            Component.text(
              ': TextField (with CheckRule errorText), CheckBox (CheckboxListTile), ChoicePicker (FilterChip, RadioListTile, and CheckboxListTile variants), Slider (both Material Slider and buildCupertinoSlider clamp min/max to [-1e12, 1e12] and divisions to [1, 1000]), DateTimeInput, and Button (ElevatedButton, OutlinedButton, and TextButton variants).',
            ),
          ]),
          const li([
            strong([Component.text('Layout & Navigation Containers')]),
            Component.text(
              ': Row, Column, Card, Divider, List (supporting dynamic NodeResolver ChildList templates), Tabs (DefaultTabController), and Modal (InlineDialog Trigger).',
            ),
          ]),
          li([
            const strong([Component.text('Content & Media Display')]),
            const Component.text(
              ': Text (h1 through h5, subtitle, body, and caption variants), Icon, Image (enforcing ',
            ),
            apiLink(DocSymbol.a2uiImageUrlPolicy),
            const Component.text(
              ' scheme/host allowlisting and DPR-bounded decode cacheWidth/cacheHeight), Video, and AudioPlayer. Defensive property parsing rejects non-finite NaN and Infinity numbers.',
            ),
          ]),
        ]),
        p([
          const Component.text(
            'When a component declares a checks list (CheckRule), ',
          ),
          apiLink(DocSymbol.a2uiComponentContext),
          const Component.text(
            '.firstValidationErrorSignal reactively evaluates the rules against the DataModel in 0ms—displaying inline error text on TextField widgets and automatically disabling Button submissions until all required checks pass.',
          ),
        ]),
        DocsCallout(
          type: CalloutType.note,
          title: 'Image URL Policy & Decode Bounds',
          children: [
            p([
              const Component.text('All '),
              apiLink(DocSymbol.a2uiFlutterCatalog),
              const Component.text(
                ' factories (.standard(), .cupertino(), and .adaptive()) accept an ',
              ),
              apiLink(DocSymbol.a2uiImageUrlPolicy),
              const Component.text(
                ' (shared from bloc_signals_genui and re-exported by bloc_signals_genui_flutter; defaulting to https and blocking http://, loopback, link-local, private/CGNAT/ULA/IPv4-compat/NAT64 networks with allowPrivateNetworks: false, and IPv4 SSRF parser differentials such as octal, hex, shorthand, and 32-bit integer hosts) and bound Image.network decode memory using DPR-scaled cacheWidth/cacheHeight.',
              ),
            ]),
          ],
        ),
      ]),

      // 4. Extending A2uiFlutterCatalog
      section(id: 'flutter-catalog', classes: 'docs-section', [
        const h2([Component.text('Extending A2uiFlutterCatalog')]),
        p([
          const Component.text(
            'Use copyWith, copyWithout, or registerAll to compose custom domain widget catalogs with ',
          ),
          apiLink(DocSymbol.a2uiComponentContext),
          const Component.text(':'),
        ]),
        const DocsCodeBlock(
          title: 'lib/custom_catalog.dart',
          code: r'''
import 'package:bloc_signals_genui_flutter/bloc_signals_genui_flutter.dart';
import 'package:flutter/material.dart';

final customCatalog = A2uiFlutterCatalog.standard().copyWith({
  'MetricBadge': (context, A2uiComponentContext componentContext) {
    final label = componentContext.props['label'] as String? ?? 'Metric';
    final value = componentContext.props['value']?.toString() ?? '0';
    return ActionChip(
      label: Text('$label: $value'),
      onPressed: () => componentContext.dispatchAction('inspect_metric'),
    );
  },
});''',
        ),
      ]),

      // 5. Granular Signal Bindings & Split-Panes
      section(id: 'signal-bindings', classes: 'docs-section', [
        const h2([Component.text('Granular Signal Bindings & Split-Panes')]),
        p([
          const Component.text('When surfaceId is omitted, '),
          apiLink(DocSymbol.a2uiSurfaceView),
          const Component.text(
            ' reactively subscribes to bloc.activeSurfaceId. To pin multiple independent surfaces side-by-side in a split-pane or tabbed layout, pass an explicit surfaceId to each view:',
          ),
        ]),
        const DocsCodeBlock(
          title: 'lib/split_pane_surfaces.dart',
          code: '''
Row(
  children: [
    Expanded(
      child: A2uiSurfaceView(
        bloc: surfaceBloc,
        surfaceId: 'flight_search',
      ),
    ),
    const VerticalDivider(width: 1),
    Expanded(
      child: A2uiSurfaceView(
        bloc: surfaceBloc,
        surfaceId: 'itinerary_summary',
      ),
    ),
  ],
)''',
        ),
        const DocsCallout(
          type: CalloutType.note,
          title: 'Error Boundary & Render Budget Protection',
          children: [
            p([
              Component.text(
                'Every catalog component rendered by A2uiSurfaceView is wrapped in an isolation boundary, ancestor-path cycle detector, bounded nesting limit (maxDepth defaulting to A2uiSurfaceView.defaultMaxDepth = 32), and per-surface render node budget (nodeBudget defaulting to A2uiSurfaceView.defaultNodeBudget = 1000), preventing malformed or exponentially fanned-out LLM DAGs from hanging the Flutter widget tree.',
              ),
            ]),
          ],
        ),
      ]),

      // 6. GenUiControllerAdapter Interop
      section(id: 'controller-adapter', classes: 'docs-section', [
        const h2([Component.text('GenUiControllerAdapter Interop')]),
        p([
          const Component.text('Use '),
          apiLink(DocSymbol.genUiControllerAdapter),
          const Component.text(
            ' when bridging an A2uiSurfaceBloc with imperative controller APIs, external chat SDKs, or custom navigation toolbars via selectSurface(id) and closeSurface(id).',
          ),
        ]),
      ]),
    ]);
  }
}
