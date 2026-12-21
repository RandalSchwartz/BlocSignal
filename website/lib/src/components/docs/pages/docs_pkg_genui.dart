import 'package:blocsignal_website/src/components/docs/docs_callout.dart';
import 'package:blocsignal_website/src/components/docs/docs_code_block.dart';
import 'package:blocsignal_website/src/components/docs/docs_toc.dart';
import 'package:blocsignal_website/src/models/pub_api_registry.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Documentation page covering the pure-Dart A2UI state machine in bloc_signals_genui.
class const DocsPkgGenuiPage({super.key}) extends StatelessComponent {
  static const List<TocHeading> headings = [
    TocHeading(title: 'Overview & Installation', anchor: 'overview-install'),
    TocHeading(title: 'A2uiSurfaceBloc State Machine', anchor: 'surface-bloc'),
    TocHeading(
      title: 'Streaming Ingestion & Concurrency',
      anchor: 'streaming-ingestion',
    ),
    TocHeading(
      title: '0ms Form Mutations & Action Responses',
      anchor: 'form-actions',
    ),
    TocHeading(
      title: 'NodeResolver Templates, CheckRule Validation & RPC',
      anchor: 'templates-validation-rpc',
    ),
    TocHeading(
      title: 'Multi-Surface Navigation & LRU Retention',
      anchor: 'multi-surface',
    ),
  ];

  @override
  Component build(BuildContext context) {
    return article(classes: 'docs-article', [
      const header(classes: 'docs-article-header', [
        div(classes: 'docs-badge', [Component.text('📦 Satellite Packages')]),
        h1([Component.text('bloc_signals_genui')]),
        p(classes: 'docs-lead', [
          Component.text(
            'Pure-Dart A2UI (Agent-to-User Interface) streaming state machine and Generative UI runtime adapter with 0ms synchronous form state and bounded surface retention.',
          ),
        ]),
      ]),

      // 1. Overview & Installation
      section(id: 'overview-install', classes: 'docs-section', [
        const h2([Component.text('Overview & Installation')]),
        p([
          const Component.text(
            "The bloc_signals_genui package bridges Google's A2UI v0.9 and v1.0 declarative UI protocol with BlocSignal reactive architecture. "
            'Because it is pure Dart with zero Flutter dependency, ',
          ),
          apiLink(DocSymbol.a2uiSurfaceBloc),
          const Component.text(
            ' runs identically across CLI tools, backend orchestrators, Jaspr web apps, and Flutter clients.',
          ),
        ]),
        const DocsCodeBlock(
          title: 'terminal',
          language: 'bash',
          code: 'dart pub add bloc_signals_genui bloc_signals',
        ),
        const DocsCodeBlock(
          title: 'pubspec.yaml',
          language: 'yaml',
          code: '''
dependencies:
  bloc_signals: ^1.11.0
  bloc_signals_genui: ^2.2.1
  a2ui_core: ">=0.7.0 <0.12.0"
''',
        ),
      ]),

      // 2. A2uiSurfaceBloc State Machine
      section(id: 'surface-bloc', classes: 'docs-section', [
        const h2([Component.text('A2uiSurfaceBloc State Machine')]),
        p([
          apiLink(DocSymbol.a2uiSurfaceBloc),
          const Component.text(' registers '),
          apiLink(DocSymbol.standardCatalog),
          const Component.text(
            ', BasicCatalog.v0_9(), and BasicCatalog.v1_0() out of the box (supporting all 16 BasicCatalog v0.9/v1.0 component schemas) and models the surface lifecycle through the sealed ',
          ),
          apiLink(DocSymbol.a2uiSurfaceState),
          const Component.text(' hierarchy and '),
          apiLink(DocSymbol.a2uiSurfaceEvent),
          const Component.text(' envelopes:'),
        ]),
        const ul([
          li([
            strong([
              code([Component.text('SurfaceInitial')]),
            ]),
            Component.text(
              ': Initial state before any stream connection or after all surfaces are closed.',
            ),
          ]),
          li([
            strong([
              code([Component.text('SurfaceStreaming')]),
            ]),
            Component.text(
              ': Chunks are actively arriving or a surface has been created while awaiting initial components.',
            ),
          ]),
          li([
            strong([
              code([Component.text('SurfaceReady')]),
            ]),
            Component.text(
              ': Surface has populated components and is ready for user interaction, carrying a per-surface monotonic version counter.',
            ),
          ]),
          li([
            strong([
              code([Component.text('SurfaceSubmitting')]),
            ]),
            Component.text(
              ': User triggered an action button; holds the pending action name and payload.',
            ),
          ]),
          li([
            strong([
              code([Component.text('SurfaceError')]),
            ]),
            Component.text(
              ': Untrusted JSON wire-payload type mismatches, stream parsing errors, missing surface targets, or network failures routed cleanly through onError().',
            ),
          ]),
        ]),
        const DocsCallout(
          type: CalloutType.note,
          title: 'ReDoS-Safe Form Validation & Structural Wire Hardening',
          children: [
            p([
              Component.text(
                'Built-in schema pattern checks enforce bounded pattern lengths (maxValidationPatternLength = 256), bounded input lengths (maxValidationInputLength = 2048), and linear-time ReDoS screening against nested quantifiers, backreferences, and lookarounds. Supply a custom patternValidator callback on A2uiSurfaceBloc when an app needs custom dialect semantics. '
                'Ingestion budgets default to maxChunkLength = 1048576, maxMessagesPerBatch = 256, and maxComponentsPerSurface = 2000, while validationConfig defaults to ValidationConfig.relaxed (pass validationConfig: null to opt out for incremental/partial component streaming). '
                'Component normalization preserves top-level structural keys (for example id, type, component, child, children, and checks) so nested properties cannot overwrite them, while integer coercion guards reject non-finite NaN and Infinity values. '
                'UI Slider widgets clamp min/max to [-1e12, 1e12] with steps/divisions capped at 1000, and bloc_signals_genui owns the shared A2uiImageUrlPolicy (re-exported by bloc_signals_genui_flutter and bloc_signals_genui_jaspr) which blocks http://, loopback, link-local, private/CGNAT/ULA/IPv4-compat/NAT64 ranges (allowPrivateNetworks: false), and IPv4 SSRF parser differentials (octal, hex, shorthand, and 32-bit integer hosts).',
              ),
            ]),
          ],
        ),
      ]),

      // 3. Streaming Ingestion & Concurrency
      const section(id: 'streaming-ingestion', classes: 'docs-section', [
        h2([Component.text('Streaming Ingestion & Concurrency')]),
        p([
          Component.text(
            'Dispatch IngestStream to consume SSE or WebSocket JSON message streams from an LLM agent. '
            'In-flight streams are protected by the restartable() concurrency transformer so any new user prompt immediately cancels stale streams:',
          ),
        ]),
        DocsCodeBlock(
          title: 'lib/agent_session.dart',
          code: r'''
import 'dart:async';
import 'package:bloc_signals_genui/bloc_signals_genui.dart';

void runAgentSession(Stream<Map<String, dynamic>> wireStream) {
  final surfaceBloc = A2uiSurfaceBloc(
    maxSurfaces: 10,
    maxResponseHistory: 100,
  );

  surfaceBloc.state.subscribe((state) {
    switch (state) {
      case SurfaceInitial():
        print('Waiting for agent stream...');
      case SurfaceStreaming(:final messageCount):
        print('Streaming ($messageCount chunks)...');
      case SurfaceReady(:final surfaceId, :final version):
        print('Surface $surfaceId ready (v$version)');
      case SurfaceSubmitting(:final actionName):
        print('Submitting $actionName...');
      case SurfaceError(:final error):
        print('Surface error: $error');
    }
  });

  surfaceBloc.add(IngestStream(wireStream));
}''',
        ),
      ]),

      // 4. 0ms Form Mutations & Action Responses
      section(id: 'form-actions', classes: 'docs-section', [
        const h2([Component.text('0ms Form Mutations & Action Responses')]),
        p([
          const Component.text(
            'Form input changes dispatch UpdateFormField to mutate the underlying DataModel synchronously in 0ms. '
            'When the user triggers an action via SubmitAction, validated form values are packaged into a structured ',
          ),
          apiLink(DocSymbol.a2uiActionResponse),
          const Component.text(' emitted on actionResponses:'),
        ]),
        const DocsCodeBlock(
          title: 'lib/form_submission.dart',
          code: r'''
// 1. Listen for validated user action responses to forward to your LLM tool handler:
surfaceBloc.actionResponses.listen((A2uiActionResponse response) {
  final name = response.getFormValue<String>('/user/name');
  final toolPayload = response.toToolResult();
  print('Forwarding action ${response.actionName} for $name: $toolPayload');
});

// 2. Update form fields synchronously in the current frame:
surfaceBloc.add(
  const UpdateFormField(
    path: '/user/name',
    value: 'Randal L. Schwartz',
  ),
);

// 3. Submit action and complete or cancel when the agent responds:
surfaceBloc.add(
  const SubmitAction(
    actionName: 'save_profile',
    sourceComponentId: 'save_btn',
  ),
);
surfaceBloc.add(const CompleteAction());''',
        ),
        const DocsCallout(
          type: CalloutType.note,
          title: 'Local functionCall Operational Telemetry',
          children: [
            p([
              Component.text(
                'When SubmitAction or a NodeResolver-bound NodeAction button (bridged via A2uiSurfaceBloc.recordFunctionCallTelemetry) targets a local functionCall, call, or @call action, A2uiSurfaceBloc evaluates or records it without transitioning to SurfaceSubmitting and emits a function_call_evaluated telemetry event with surface_id, source_component_id, optional call, latency_ms, status (ok or error), and error_type (on failure), omitting args and raw error messages.',
              ),
            ]),
          ],
        ),
        const DocsCallout(
          type: CalloutType.warning,
          title: 'Zero-Chunk Stream Rollback (SCAR-GENUI-3)',
          children: [
            p([
              Component.text(
                'In conversational LLM APIs (for example Gemini or Firebase Genkit), turns strictly alternate between user and model. '
                'If you optimistically append a user turn before calling IngestStream and the stream fails with zero chunks, prune that optimistic user turn before retrying.',
              ),
            ]),
          ],
        ),
      ]),

      // 5. NodeResolver Templates, CheckRule Validation & RPC
      const section(id: 'templates-validation-rpc', classes: 'docs-section', [
        h2([
          Component.text('NodeResolver Templates, CheckRule Validation & RPC'),
        ]),
        p([
          Component.text(
            'Surfaces registered with BasicCatalog.v0_9() or BasicCatalog.v1_0() support dynamic ChildList template expansion via NodeResolver, '
            'declarative CheckRule validation (checks) on inputs and action buttons, and bidirectional agent RPC calls via callAgentFunction() and outboundMessages:',
          ),
        ]),
        DocsCodeBlock(
          title: 'lib/templates_and_rpc.dart',
          code: r'''
// 1. Inspect resolved NodeResolver tree (including dynamic ChildList templates):
final ready = surfaceBloc.getSurfaceReady('booking_surface')!;
final resolver = NodeResolver<ComponentApi>(ready.surface);
final rootNode = resolver.rootNode.value;
print('Resolved root node state: ${rootNode?.state}');
resolver.dispose();

// 2. Forward outbound callFunction envelopes to your agent and return functionResponse:
surfaceBloc.outboundMessages.listen((RendererToAgentMessage message) {
  if (message is CallAgentFunctionMessage) {
    final fnName =
        (message.callFunction['@call'] ?? message.callFunction['call'])
            ?.toString();
    if (fnName == 'assignPreferredSeat') {
      surfaceBloc.add(
        ProcessMessage(
          AgentFunctionResponseMessage(
            version: 'v1.0',
            response: A2uiFunctionResponse.value(
              message.functionCallId,
              '14A (Window)',
            ),
          ),
        ),
      );
    }
  }
});

// 3. Invoke a remote agent function and await the result:
final seat = await surfaceBloc.callAgentFunction(
  'booking_surface',
  const FunctionCall(
    call: 'assignPreferredSeat',
    args: {'tier': 'Business'},
  ),
);''',
        ),
      ]),

      // 6. Multi-Surface Navigation & LRU Retention
      section(id: 'multi-surface', classes: 'docs-section', [
        const h2([Component.text('Multi-Surface Navigation & LRU Retention')]),
        p([
          apiLink(DocSymbol.a2uiSurfaceBloc),
          const Component.text(
            ' decouples active navigation coordinates (activeSurfaceId) from per-surface content revisions. '
            'Dispatch SelectSurface to switch the active surface without bumping component versions, or CloseSurface to evict a surface and promote the most-recently-accessed survivor.',
          ),
        ]),
        const p([
          Component.text(
            'To prevent unbounded multi-turn memory growth, maxSurfaces defaults to A2uiSurfaceBloc.defaultMaxSurfaces (20) with LRU eviction; pass maxSurfaces: null to opt out explicitly.',
          ),
        ]),
      ]),
    ]);
  }
}
