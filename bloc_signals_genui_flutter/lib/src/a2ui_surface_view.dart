import 'package:bloc_signals_flutter/bloc_signals_flutter.dart';
import 'package:bloc_signals_genui/bloc_signals_genui.dart';
import 'package:bloc_signals_genui_flutter/src/a2ui_component_context.dart';
import 'package:bloc_signals_genui_flutter/src/a2ui_flutter_catalog.dart';
import 'package:bloc_signals_genui_flutter/src/catalog/safe_prop_parser.dart';
// Preserves sdk: ^3.5.0 compatibility on Flutter <3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:json_schema_builder/json_schema_builder.dart'
    hide ValidationResult;

/// Callback signature for rendering when surface is in [SurfaceInitial] state.
typedef A2uiInitialBuilder = Widget Function(BuildContext context);

/// Callback signature for rendering when surface is in
/// [SurfaceStreaming] state.
typedef A2uiStreamingBuilder = Widget Function(
  BuildContext context,
  SurfaceStreaming streaming,
);

/// Callback signature for rendering when surface is in
/// [SurfaceSubmitting] state.
typedef A2uiSubmittingBuilder = Widget Function(
  BuildContext context,
  SurfaceSubmitting submitting,
);

/// Callback signature for rendering when surface encountered a [SurfaceError].
typedef A2uiErrorBuilder = Widget Function(
  BuildContext context,
  SurfaceError error,
);

/// Callback signature for rendering validation errors when
/// [SurfaceReady.isValid] is false.
typedef A2uiValidationErrorsBuilder = Widget Function(
  BuildContext context,
  List<String> errors,
);

/// A reactive Flutter widget that connects an [A2uiSurfaceBloc] to Flutter's
/// widget hierarchy.
///
/// Handles all states of the A2UI surface lifecycle:
/// - [SurfaceInitial]: Renders [placeholderBuilder] or empty container.
/// - [SurfaceStreaming]: Renders [streamingBuilder] or a skeleton indicator.
/// - [SurfaceReady]: Recursively evaluates component models and renders
///   catalog widgets. Displays validation errors via [validationErrorsBuilder]
///   or default error banner when [SurfaceReady.isValid] is false.
/// - [SurfaceSubmitting]: Renders [submittingBuilder] or interaction barrier.
/// - [SurfaceError]: Renders [errorBuilder] or a default error alert.
class A2uiSurfaceView extends StatefulWidget {
  /// Creates an [A2uiSurfaceView].
  ///
  /// If [catalog] is omitted, defaults to [A2uiFlutterCatalog.standard].
  /// If [surfaceId] is specified, targets and renders that specific surface
  /// rather than the globally active surface in [bloc].
  /// [maxDepth] defaults to [defaultMaxDepth] (`32`) and bounds the maximum
  /// component nesting depth per surface render pass.
  /// [nodeBudget] defaults to [defaultNodeBudget] (`1000`) and bounds the
  /// total number of rendered nodes per surface render pass to prevent
  /// exponential DAG fan-out.
  ///
  /// ```dart
  /// A2uiSurfaceView(
  ///   bloc: surfaceBloc,
  ///   maxDepth: 24,
  ///   nodeBudget: 500,
  /// )
  /// ```
  A2uiSurfaceView({
    required this.bloc,
    this.surfaceId,
    A2uiFlutterCatalog? catalog,
    this.placeholderBuilder,
    this.streamingBuilder,
    this.submittingBuilder,
    this.errorBuilder,
    this.validationErrorsBuilder,
    this.maxDepth = defaultMaxDepth,
    this.nodeBudget = defaultNodeBudget,
    super.key,
  })  : assert(maxDepth > 0, 'maxDepth must be greater than 0.'),
        assert(nodeBudget > 0, 'nodeBudget must be greater than 0.'),
        catalog = catalog ?? A2uiFlutterCatalog.standard();

  /// Default maximum component tree depth enforced per surface render pass.
  ///
  /// ```dart
  /// const depthLimit = A2uiSurfaceView.defaultMaxDepth;
  /// ```
  static const int defaultMaxDepth = 32;

  /// Default maximum number of component nodes rendered per surface render
  /// pass.
  ///
  /// ```dart
  /// const budgetLimit = A2uiSurfaceView.defaultNodeBudget;
  /// ```
  static const int defaultNodeBudget = 1000;

  /// The underlying [A2uiSurfaceBloc] orchestrating generative state.
  final A2uiSurfaceBloc bloc;

  /// An optional specific surface identifier to target and render.
  ///
  /// When provided, this view will exclusively render components belonging to
  /// [surfaceId], even if another surface is currently active in [bloc].
  final String? surfaceId;

  /// The widget catalog providing UI builders for each A2UI component type.
  final A2uiFlutterCatalog catalog;

  /// Optional custom builder rendered during [SurfaceInitial].
  final A2uiInitialBuilder? placeholderBuilder;

  /// Optional custom builder rendered during [SurfaceStreaming].
  final A2uiStreamingBuilder? streamingBuilder;

  /// Optional custom builder rendered during [SurfaceSubmitting].
  final A2uiSubmittingBuilder? submittingBuilder;

  /// Optional custom builder rendered during [SurfaceError].
  final A2uiErrorBuilder? errorBuilder;

  /// Optional custom builder rendered when [SurfaceReady.isValid] is false.
  final A2uiValidationErrorsBuilder? validationErrorsBuilder;

  /// Maximum component nesting depth allowed per surface render pass.
  final int maxDepth;

  /// Maximum total component nodes rendered per surface render pass.
  final int nodeBudget;

  @override
  State<A2uiSurfaceView> createState() => _A2uiSurfaceViewState();
}

class _A2uiSurfaceViewState extends State<A2uiSurfaceView> {
  void Function()? _activeSurfaceUnsubscribe;
  String? _lastActiveSurfaceId;

  @override
  void initState() {
    super.initState();
    _subscribeActiveSurfaceId();
  }

  @override
  void didUpdateWidget(A2uiSurfaceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bloc != oldWidget.bloc ||
        widget.surfaceId != oldWidget.surfaceId) {
      _subscribeActiveSurfaceId();
    }
  }

  void _subscribeActiveSurfaceId() {
    _activeSurfaceUnsubscribe?.call();
    _activeSurfaceUnsubscribe = null;
    _lastActiveSurfaceId = widget.bloc.activeSurfaceId.value;
    if (widget.surfaceId == null) {
      _activeSurfaceUnsubscribe = widget.bloc.activeSurfaceId.subscribe(
        (currentId) {
          if (_lastActiveSurfaceId != currentId) {
            _lastActiveSurfaceId = currentId;
            if (mounted) {
              setState(() {});
            }
          }
        },
      );
    }
  }

  @override
  void dispose() {
    _activeSurfaceUnsubscribe?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocSignalBuilder<A2uiSurfaceBloc, A2uiSurfaceState>(
      bloc: widget.bloc,
      builder: (context, state) {
        final targetId = widget.surfaceId ?? widget.bloc.activeSurfaceId.value;
        if (targetId != null) {
          if (state is SurfaceSubmitting && state.surfaceId == targetId) {
            return _buildSubmitting(context, state);
          }
          if (state is SurfaceError &&
              (state.surfaceId == targetId || state.surfaceId == null)) {
            return _buildError(context, state);
          }
          if (state is SurfaceStreaming &&
              (state.surfaceId == targetId ||
                  (widget.surfaceId == null && state.surfaceId == null))) {
            return _buildStreaming(context, state);
          }
          if (state is SurfaceReady && state.surfaceId == targetId) {
            return _SurfaceTreeRenderer(
              surfaceReady: state,
              catalog: widget.catalog,
              bloc: widget.bloc,
              maxDepth: widget.maxDepth,
              nodeBudget: widget.nodeBudget,
              validationErrorsBuilder: widget.validationErrorsBuilder,
            );
          }

          final targetedReady = widget.bloc.getSurfaceReady(targetId);
          if (targetedReady != null) {
            if (targetedReady.surface.componentsModel.all.isEmpty) {
              return _buildStreaming(
                context,
                SurfaceStreaming(surfaceId: targetId, messageCount: 1),
              );
            }
            return _SurfaceTreeRenderer(
              surfaceReady: targetedReady,
              catalog: widget.catalog,
              bloc: widget.bloc,
              maxDepth: widget.maxDepth,
              nodeBudget: widget.nodeBudget,
              validationErrorsBuilder: widget.validationErrorsBuilder,
            );
          }

          if (widget.surfaceId != null) {
            return _buildInitial(context);
          }
        }

        if (state is SurfaceStreaming) {
          return _buildStreaming(context, state);
        }
        if (state is SurfaceError) {
          return _buildError(context, state);
        }
        return _buildInitial(context);
      },
    );
  }

  Widget _buildInitial(BuildContext context) {
    if (widget.placeholderBuilder != null) {
      return widget.placeholderBuilder!(context);
    }
    return const SizedBox.shrink();
  }

  Widget _buildStreaming(BuildContext context, SurfaceStreaming streaming) {
    if (widget.streamingBuilder != null) {
      return widget.streamingBuilder!(context, streaming);
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              'Generating UI (${streaming.messageCount} chunks)...',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitting(BuildContext context, SurfaceSubmitting submitting) {
    if (widget.submittingBuilder != null) {
      return widget.submittingBuilder!(context, submitting);
    }
    return Stack(
      children: [
        const Opacity(
          opacity: 0.5,
          child: ModalBarrier(
            key: ValueKey('a2ui_submitting_barrier'),
            dismissible: false,
            color: Colors.black12,
          ),
        ),
        Center(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Text('Submitting ${submitting.actionName}...'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildError(BuildContext context, SurfaceError error) {
    if (widget.errorBuilder != null) {
      return widget.errorBuilder!(context, error);
    }
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline,
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Generative UI Error',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  error.error.toString(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RenderBudget {
  _RenderBudget({
    required this.maxDepth,
    required this.nodeBudget,
  });

  final int maxDepth;
  final int nodeBudget;
  int visitedNodes = 0;
}

class _SurfaceTreeRenderer extends StatefulWidget {
  const _SurfaceTreeRenderer({
    required this.surfaceReady,
    required this.catalog,
    required this.bloc,
    required this.maxDepth,
    required this.nodeBudget,
    this.validationErrorsBuilder,
  });

  final SurfaceReady surfaceReady;
  final A2uiFlutterCatalog catalog;
  final A2uiSurfaceBloc bloc;
  final int maxDepth;
  final int nodeBudget;
  final A2uiValidationErrorsBuilder? validationErrorsBuilder;

  @override
  State<_SurfaceTreeRenderer> createState() => _SurfaceTreeRendererState();
}

class _SurfaceTreeRendererState extends State<_SurfaceTreeRenderer> {
  final Map<String, GenericBinder> _binders = {};
  final Map<String, ComponentModel> _boundComponents = {};
  NodeResolver<ComponentApi>? _resolver;
  void Function()? _rootNodeUnsubscribe;
  ComponentNode<ComponentApi>? _lastRootNode;

  @override
  void initState() {
    super.initState();
    _initResolver();
    _reconcileBinders();
  }

  @override
  void didUpdateWidget(_SurfaceTreeRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final surfaceChanged = !identical(
      widget.surfaceReady.surface,
      oldWidget.surfaceReady.surface,
    );
    if (surfaceChanged) {
      _disposeResolver();
      _initResolver();
    }
    if (widget.surfaceReady.version != oldWidget.surfaceReady.version ||
        surfaceChanged) {
      _reconcileBinders();
    }
  }

  void _initResolver() {
    final resolver = NodeResolver<ComponentApi>(widget.surfaceReady.surface);
    _resolver = resolver;
    _lastRootNode = resolver.rootNode.value;
    _rootNodeUnsubscribe = resolver.rootNode.subscribe((nextRoot) {
      if (!identical(_lastRootNode, nextRoot)) {
        _lastRootNode = nextRoot;
        if (mounted) {
          setState(() {});
        }
      }
    });
  }

  void _disposeResolver() {
    _rootNodeUnsubscribe?.call();
    _rootNodeUnsubscribe = null;
    _resolver?.dispose();
    _resolver = null;
    _lastRootNode = null;
  }

  void _reconcileBinders() {
    final surface = widget.surfaceReady.surface;
    final currentComponents = surface.componentsModel.all;
    final activeIds = <String>{};

    for (final c in currentComponents) {
      activeIds.add(c.id);
      final existingBinder = _binders[c.id];
      final previousComponent = _boundComponents[c.id];
      // Only recreate binder if the component instance or type has changed
      if (existingBinder == null || previousComponent != c) {
        existingBinder?.dispose();
        final catalog = surface.resolveCatalog(c.catalog);
        final schema =
            catalog.resolvedComponentSchema(c.type) ?? Schema.fromMap(const {});
        final componentContext = ComponentContext(surface, c);
        _binders[c.id] = GenericBinder(componentContext, schema);
        _boundComponents[c.id] = c;
      }
    }

    // Prune stale binders for components removed from the surface
    _binders.removeWhere((id, binder) {
      if (!activeIds.contains(id)) {
        binder.dispose();
        _boundComponents.remove(id);
        return true;
      }
      return false;
    });
  }

  @override
  void dispose() {
    _disposeResolver();
    for (final binder in _binders.values) {
      binder.dispose();
    }
    _binders.clear();
    _boundComponents.clear();
    super.dispose();
  }

  Widget _buildNode(
    ComponentNode<ComponentApi> node,
    Set<String> ancestorPath, {
    required int depth,
    required _RenderBudget budget,
    String? siblingDisambiguator,
  }) {
    switch (node.state) {
      case NodeState.pending:
        return SizedBox.shrink(
          key: ValueKey('missing_${node.componentId}'),
        );
      case NodeState.cyclic:
        return SizedBox.shrink(
          key: ValueKey('circular_ref_${node.componentId}'),
        );
      case NodeState.unknownType:
        return KeyedSubtree(
          key: ValueKey('a2ui_error_${node.componentId}'),
          child: _buildComponentErrorFallback(
            context,
            node.componentId,
            StateError('Unknown component type "${node.type}"'),
          ),
        );
      case NodeState.resolved:
        final errorKeySuffix = siblingDisambiguator == null
            ? node.componentId
            : '${node.componentId}_$siblingDisambiguator';
        if (depth > budget.maxDepth) {
          return KeyedSubtree(
            key: ValueKey('a2ui_error_$errorKeySuffix'),
            child: _buildComponentErrorFallback(
              context,
              node.componentId,
              StateError(
                'Render depth $depth exceeded maxDepth (${budget.maxDepth})',
              ),
            ),
          );
        }
        if (++budget.visitedNodes > budget.nodeBudget) {
          return KeyedSubtree(
            key: ValueKey('a2ui_error_$errorKeySuffix'),
            child: _buildComponentErrorFallback(
              context,
              node.componentId,
              StateError(
                'Render node budget (${budget.nodeBudget}) exceeded',
              ),
            ),
          );
        }
        final nodeKeySuffix = siblingDisambiguator == null
            ? node.instanceId
            : '${node.instanceId}_$siblingDisambiguator';
        return _ResolvedNodeWidget(
          key: ValueKey('a2ui_node_$nodeKeySuffix'),
          node: node,
          ancestorPath: ancestorPath,
          depth: depth,
          budget: budget,
          catalog: widget.catalog,
          bloc: widget.bloc,
          surfaceId: widget.surfaceReady.surfaceId,
          buildNodeCallback: _buildNode,
          buildComponentCallback: _buildComponent,
          errorFallbackBuilder: _buildComponentErrorFallback,
        );
    }
  }

  Widget _buildComponent(
    String componentId,
    Set<String> ancestorPath, {
    required int depth,
    required _RenderBudget budget,
    String dataPath = '/',
    int? index,
    String? siblingDisambiguator,
  }) {
    final pathKey = dataPath == '/' || dataPath.isEmpty
        ? componentId
        : '$componentId-[$dataPath]';
    if (ancestorPath.contains(pathKey) || ancestorPath.contains(componentId)) {
      return SizedBox.shrink(
        key: ValueKey('circular_ref_$componentId'),
      );
    }

    final surface = widget.surfaceReady.surface;
    final component = surface.componentsModel.get(componentId);
    if (component == null) {
      return SizedBox.shrink(key: ValueKey('missing_$componentId'));
    }

    final errorKeySuffix = siblingDisambiguator == null
        ? componentId
        : '${componentId}_$siblingDisambiguator';
    if (depth > budget.maxDepth) {
      return KeyedSubtree(
        key: ValueKey('a2ui_error_$errorKeySuffix'),
        child: _buildComponentErrorFallback(
          context,
          componentId,
          StateError(
            'Render depth $depth exceeded maxDepth (${budget.maxDepth})',
          ),
        ),
      );
    }
    if (++budget.visitedNodes > budget.nodeBudget) {
      return KeyedSubtree(
        key: ValueKey('a2ui_error_$errorKeySuffix'),
        child: _buildComponentErrorFallback(
          context,
          componentId,
          StateError(
            'Render node budget (${budget.nodeBudget}) exceeded',
          ),
        ),
      );
    }

    final binder = dataPath == '/' || dataPath.isEmpty
        ? _binders[componentId]
        : _createScopedBinder(surface, component, dataPath, index);
    final boundKeySuffix = siblingDisambiguator == null
        ? pathKey
        : '${pathKey}_$siblingDisambiguator';
    return _BoundComponentWidget(
      key: ValueKey('a2ui_bound_$boundKeySuffix'),
      component: component,
      binder: binder,
      ownsBinder: dataPath != '/' && dataPath.isNotEmpty,
      dataPath: dataPath,
      ancestorPath: ancestorPath,
      depth: depth,
      budget: budget,
      catalog: widget.catalog,
      bloc: widget.bloc,
      surfaceId: widget.surfaceReady.surfaceId,
      surfaceVersion: widget.surfaceReady.version,
      buildComponentCallback: _buildComponent,
      errorFallbackBuilder: _buildComponentErrorFallback,
    );
  }

  GenericBinder _createScopedBinder(
    SurfaceModel<ComponentApi> surface,
    ComponentModel component,
    String dataPath,
    int? index,
  ) {
    final catalog = surface.resolveCatalog(component.catalog);
    final schema = catalog.resolvedComponentSchema(component.type) ??
        Schema.fromMap(const {});
    final componentContext = ComponentContext(
      surface,
      component,
      basePath: dataPath,
      index: index,
    );
    return GenericBinder(componentContext, schema);
  }

  Widget _buildComponentErrorFallback(
    BuildContext context,
    String componentId,
    Object error,
  ) {
    return Container(
      key: ValueKey('error_fallback_$componentId'),
      padding: const EdgeInsets.all(8),
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer.withAlpha(128),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: Theme.of(context).colorScheme.error,
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Failed to render component "$componentId"',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasErrors = !widget.surfaceReady.isValid &&
        widget.surfaceReady.validationErrors.isNotEmpty;

    Widget? errorBanner;
    if (hasErrors) {
      if (widget.validationErrorsBuilder != null) {
        errorBanner = widget.validationErrorsBuilder!(
          context,
          widget.surfaceReady.validationErrors,
        );
      } else {
        errorBanner = Container(
          key: const ValueKey('a2ui_validation_errors_banner'),
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.errorContainer,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Theme.of(context).colorScheme.error,
              width: 0.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final error in widget.surfaceReady.validationErrors)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 16,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          error,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onErrorContainer,
                                    fontWeight: FontWeight.w500,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      }
    }

    final components = widget.surfaceReady.surface.componentsModel.all;
    if (components.isEmpty) {
      return errorBanner ?? const SizedBox.shrink();
    }

    final budget = _RenderBudget(
      maxDepth: widget.maxDepth,
      nodeBudget: widget.nodeBudget,
    );
    final resolvedRoot = _resolver?.rootNode.value;
    Widget content;
    if (resolvedRoot != null) {
      content = _buildNode(
        resolvedRoot,
        const <String>{},
        depth: 0,
        budget: budget,
      );
    } else {
      // Identify root components not referenced as a child by any other
      // component
      final childIds = <String>{};
      void collectId(dynamic rawItem) {
        final item = unwrapBinding(rawItem);
        if (item is ChildNode) {
          childIds.add(item.id);
        } else if (item is Map && item.containsKey('id')) {
          childIds.add(unwrapBinding(item['id']).toString());
        } else if (item != null) {
          childIds.add(item.toString());
        }
      }

      for (final c in components) {
        final binder = _binders[c.id];
        final props = binder?.resolvedProps.value ?? c.properties;

        collectId(
          unwrapBinding(props['child']) ?? unwrapBinding(c.properties['child']),
        );
        collectId(
          unwrapBinding(props['trigger']) ??
              unwrapBinding(c.properties['trigger']),
        );
        collectId(
          unwrapBinding(props['entryPointChild']) ??
              unwrapBinding(c.properties['entryPointChild']),
        );
        collectId(
          unwrapBinding(props['content']) ??
              unwrapBinding(c.properties['content']),
        );
        collectId(
          unwrapBinding(props['contentChild']) ??
              unwrapBinding(c.properties['contentChild']),
        );

        final childrenProp = unwrapBinding(props['children']) ??
            unwrapBinding(c.properties['children']);
        if (childrenProp is List) {
          childrenProp.forEach(collectId);
        }

        final tabsProp =
            unwrapBinding(props['tabs']) ?? unwrapBinding(c.properties['tabs']);
        if (tabsProp is List) {
          for (final tab in tabsProp) {
            final unwrappedTab = unwrapBinding(tab);
            if (unwrappedTab is Map) {
              collectId(unwrappedTab['child']);
            }
          }
        }
      }

      final rootComponents =
          components.where((c) => !childIds.contains(c.id)).toList();

      if (rootComponents.isEmpty) {
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: components
              .map(
                (c) => _buildComponent(
                  c.id,
                  const <String>{},
                  depth: 0,
                  budget: budget,
                ),
              )
              .toList(),
        );
      } else if (rootComponents.length == 1) {
        content = _buildComponent(
          rootComponents.first.id,
          const <String>{},
          depth: 0,
          budget: budget,
        );
      } else {
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rootComponents
              .map(
                (c) => _buildComponent(
                  c.id,
                  const <String>{},
                  depth: 0,
                  budget: budget,
                ),
              )
              .toList(),
        );
      }
    }

    if (errorBanner != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          errorBanner,
          content,
        ],
      );
    }

    return content;
  }
}

class _ResolvedNodeWidget extends StatefulWidget {
  const _ResolvedNodeWidget({
    required this.node,
    required this.ancestorPath,
    required this.depth,
    required this.budget,
    required this.catalog,
    required this.bloc,
    required this.surfaceId,
    required this.buildNodeCallback,
    required this.buildComponentCallback,
    required this.errorFallbackBuilder,
    super.key,
  });

  final ComponentNode<ComponentApi> node;
  final Set<String> ancestorPath;
  final int depth;
  final _RenderBudget budget;
  final A2uiFlutterCatalog catalog;
  final A2uiSurfaceBloc bloc;
  final String surfaceId;
  final Widget Function(
    ComponentNode<ComponentApi> node,
    Set<String> ancestorPath, {
    required int depth,
    required _RenderBudget budget,
    String? siblingDisambiguator,
  }) buildNodeCallback;
  final Widget Function(
    String componentId,
    Set<String> ancestorPath, {
    required int depth,
    required _RenderBudget budget,
    String dataPath,
    int? index,
    String? siblingDisambiguator,
  }) buildComponentCallback;
  final Widget Function(
    BuildContext context,
    String componentId,
    Object error,
  ) errorFallbackBuilder;

  @override
  State<_ResolvedNodeWidget> createState() => _ResolvedNodeWidgetState();
}

class _ResolvedNodeWidgetState extends State<_ResolvedNodeWidget> {
  void Function()? _unsubscribe;
  NodeProps? _lastProps;
  bool _isSelfRebuild = false;

  @override
  void initState() {
    super.initState();
    _subscribeNode();
  }

  @override
  void didUpdateWidget(_ResolvedNodeWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    _isSelfRebuild = false;
    if (!identical(widget.node, oldWidget.node)) {
      _subscribeNode();
    }
  }

  void _subscribeNode() {
    _unsubscribe?.call();
    _unsubscribe = null;
    _lastProps = widget.node.props.value;
    _unsubscribe = widget.node.props.subscribe((nextProps) {
      if (!identical(_lastProps, nextProps)) {
        _lastProps = nextProps;
        if (mounted) {
          setState(() {
            _isSelfRebuild = true;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    _unsubscribe = null;
    super.dispose();
  }

  Map<String, ComponentNode<ComponentApi>> _collectChildNodes(
    Map<String, Object?> rawProps,
  ) {
    final childMap = <String, ComponentNode<ComponentApi>>{};
    void visit(Object? val) {
      final unwrapped = unwrapBinding(val);
      if (unwrapped is ComponentNode<ComponentApi>) {
        childMap[unwrapped.instanceId] = unwrapped;
        childMap.putIfAbsent(unwrapped.componentId, () => unwrapped);
      } else if (unwrapped is Iterable) {
        unwrapped.forEach(visit);
      } else if (unwrapped is Map) {
        unwrapped.values.forEach(visit);
      }
    }

    rawProps.values.forEach(visit);
    return childMap;
  }

  @override
  Widget build(BuildContext context) {
    final node = widget.node;
    final componentId = node.componentId;
    final instanceId = node.instanceId;
    final component = node.context!.componentModel;
    final nextPath = <String>{
      ...widget.ancestorPath,
      instanceId,
      if (node.dataPath == '/') componentId,
    };
    final rawProps = node.props.value;
    final resolvedProps = <String, dynamic>{
      for (final entry in rawProps.entries)
        entry.key: unwrapBinding(entry.value),
    };
    final childNodes = _collectChildNodes(rawProps);

    final activeBudget = _isSelfRebuild
        ? _RenderBudget(
            maxDepth: widget.budget.maxDepth,
            nodeBudget: widget.budget.nodeBudget,
          )
        : widget.budget;
    _isSelfRebuild = false;

    Widget buildSingleChild(
      String childId, {
      String? siblingDisambiguator,
      _RenderBudget? budgetOverride,
    }) {
      final targetBudget = budgetOverride ?? activeBudget;
      final childNode = childNodes[childId];
      if (childNode != null) {
        return widget.buildNodeCallback(
          childNode,
          nextPath,
          depth: widget.depth + 1,
          budget: targetBudget,
          siblingDisambiguator: siblingDisambiguator,
        );
      }
      return widget.buildComponentCallback(
        childId,
        nextPath,
        depth: widget.depth + 1,
        budget: targetBudget,
        dataPath: node.dataPath,
        siblingDisambiguator: siblingDisambiguator,
      );
    }

    final componentCtx = A2uiComponentContext(
      component: component,
      props: resolvedProps,
      rawProps: rawProps,
      node: node,
      dataPath: node.dataPath,
      surfaceBloc: widget.bloc,
      surfaceId: widget.surfaceId,
      buildChildCallback: buildSingleChild,
      buildIsolatedChildCallback: (childId) => buildSingleChild(
        childId,
        budgetOverride: _RenderBudget(
          maxDepth: widget.budget.maxDepth,
          nodeBudget: widget.budget.nodeBudget,
        ),
      ),
      buildChildrenCallback: (ids) {
        final seen = <String>{};
        return [
          for (var i = 0; i < ids.length; i++)
            buildSingleChild(
              ids[i],
              siblingDisambiguator: seen.add(ids[i]) ? null : '$i',
            ),
        ];
      },
    );

    try {
      final childWidget = _applyAccessibilityEnvelope(
        widget.catalog.build(context, componentCtx),
        resolvedProps,
      );
      return KeyedSubtree(
        key: ValueKey('a2ui_$instanceId'),
        child: childWidget,
      );
      // Intentional `on Object catch` (SCAR-A2UI-03 / SCAR-ERR-02): localized
      // per-component error boundary isolates any throwable (`TypeError`,
      // `FormatException`, `StateError`) produced by stochastic LLM payloads
      // into `errorFallbackBuilder` without tearing down the entire surface.
    } on Object catch (error) {
      return KeyedSubtree(
        key: ValueKey('a2ui_error_$componentId'),
        child: widget.errorFallbackBuilder(context, componentId, error),
      );
    }
  }
}

class _BoundComponentWidget extends StatefulWidget {
  const _BoundComponentWidget({
    required this.component,
    required this.binder,
    required this.ancestorPath,
    required this.depth,
    required this.budget,
    required this.catalog,
    required this.bloc,
    required this.surfaceId,
    required this.surfaceVersion,
    required this.buildComponentCallback,
    required this.errorFallbackBuilder,
    this.ownsBinder = false,
    this.dataPath = '/',
    super.key,
  });

  final ComponentModel component;
  final GenericBinder? binder;
  final bool ownsBinder;
  final String dataPath;
  final Set<String> ancestorPath;
  final int depth;
  final _RenderBudget budget;
  final A2uiFlutterCatalog catalog;
  final A2uiSurfaceBloc bloc;
  final String surfaceId;
  final int surfaceVersion;
  final Widget Function(
    String componentId,
    Set<String> ancestorPath, {
    required int depth,
    required _RenderBudget budget,
    String dataPath,
    int? index,
    String? siblingDisambiguator,
  }) buildComponentCallback;
  final Widget Function(
    BuildContext context,
    String componentId,
    Object error,
  ) errorFallbackBuilder;

  @override
  State<_BoundComponentWidget> createState() => _BoundComponentWidgetState();
}

class _BoundComponentWidgetState extends State<_BoundComponentWidget> {
  void Function()? _unsubscribe;
  Map<String, dynamic>? _lastProps;
  bool _isSelfRebuild = false;

  @override
  void initState() {
    super.initState();
    _subscribeBinder();
  }

  @override
  void didUpdateWidget(_BoundComponentWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    _isSelfRebuild = false;
    if (!identical(widget.binder, oldWidget.binder)) {
      if (oldWidget.ownsBinder) {
        oldWidget.binder?.dispose();
      }
      _subscribeBinder();
    }
  }

  void _subscribeBinder() {
    _unsubscribe?.call();
    _unsubscribe = null;
    final binder = widget.binder;
    _lastProps = binder?.resolvedProps.value;
    if (binder != null) {
      _unsubscribe = binder.resolvedProps.subscribe((nextProps) {
        if (!identical(_lastProps, nextProps)) {
          _lastProps = nextProps;
          if (mounted) {
            setState(() {
              _isSelfRebuild = true;
            });
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    _unsubscribe = null;
    if (widget.ownsBinder) {
      widget.binder?.dispose();
    }
    super.dispose();
  }

  List<ChildNode> _collectTemplateChildNodes(Map<String, dynamic> rawProps) {
    final childNodes = <ChildNode>[];
    final children = unwrapBinding(rawProps['children']);
    if (children is Iterable) {
      for (final item in children) {
        final unwrapped = unwrapBinding(item);
        if (unwrapped is ChildNode && unwrapped.basePath != '/') {
          childNodes.add(unwrapped);
        }
      }
    }
    return childNodes;
  }

  @override
  Widget build(BuildContext context) {
    final componentId = widget.component.id;
    final keySuffix = widget.dataPath == '/' || widget.dataPath.isEmpty
        ? componentId
        : '$componentId-[${widget.dataPath}]';
    final nextPath = <String>{...widget.ancestorPath, keySuffix};
    final rawProps =
        widget.binder?.resolvedProps.value ?? widget.component.properties;
    final resolvedProps = <String, dynamic>{
      for (final entry in rawProps.entries)
        entry.key: unwrapBinding(entry.value),
    };
    final templateChildNodes = _collectTemplateChildNodes(rawProps);
    final activeBudget = _isSelfRebuild
        ? _RenderBudget(
            maxDepth: widget.budget.maxDepth,
            nodeBudget: widget.budget.nodeBudget,
          )
        : widget.budget;
    _isSelfRebuild = false;

    final componentCtx = A2uiComponentContext(
      component: widget.component,
      props: resolvedProps,
      rawProps: rawProps,
      dataPath: widget.dataPath,
      surfaceBloc: widget.bloc,
      surfaceId: widget.surfaceId,
      buildChildCallback: (childId) => widget.buildComponentCallback(
        childId,
        nextPath,
        depth: widget.depth + 1,
        budget: activeBudget,
        dataPath: widget.dataPath,
      ),
      buildIsolatedChildCallback: (childId) => widget.buildComponentCallback(
        childId,
        nextPath,
        depth: widget.depth + 1,
        budget: _RenderBudget(
          maxDepth: widget.budget.maxDepth,
          nodeBudget: widget.budget.nodeBudget,
        ),
        dataPath: widget.dataPath,
      ),
      buildChildrenCallback: (ids) {
        if (templateChildNodes.length == ids.length &&
            templateChildNodes.isNotEmpty) {
          return [
            for (var i = 0; i < ids.length; i++)
              widget.buildComponentCallback(
                templateChildNodes[i].id,
                nextPath,
                depth: widget.depth + 1,
                budget: activeBudget,
                dataPath: templateChildNodes[i].basePath,
                index: templateChildNodes[i].index,
              ),
          ];
        }
        final seen = <String>{};
        return [
          for (var i = 0; i < ids.length; i++)
            widget.buildComponentCallback(
              ids[i],
              nextPath,
              depth: widget.depth + 1,
              budget: activeBudget,
              dataPath: widget.dataPath,
              siblingDisambiguator: seen.add(ids[i]) ? null : '$i',
            ),
        ];
      },
    );

    try {
      final childWidget = _applyAccessibilityEnvelope(
        widget.catalog.build(context, componentCtx),
        resolvedProps,
      );
      return KeyedSubtree(
        key: ValueKey('a2ui_$keySuffix'),
        child: childWidget,
      );
      // Intentional `on Object catch` (SCAR-A2UI-03 / SCAR-ERR-02): localized
      // per-component error boundary isolates any throwable (`TypeError`,
      // `FormatException`, `StateError`) produced by stochastic LLM payloads
      // into `errorFallbackBuilder` without tearing down the entire surface.
    } on Object catch (error) {
      return KeyedSubtree(
        key: ValueKey('a2ui_error_$componentId'),
        child: widget.errorFallbackBuilder(context, componentId, error),
      );
    }
  }
}

Widget _applyAccessibilityEnvelope(
  Widget child,
  Map<String, dynamic> resolvedProps,
) {
  final rawA11y = unwrapBinding(resolvedProps['@accessibility']) ??
      unwrapBinding(resolvedProps['accessibility']);
  if (rawA11y is! Map) return child;
  if (asBool(rawA11y['hidden'])) {
    return const SizedBox.shrink();
  }
  final rawLabel = unwrapBinding(rawA11y['label'])?.toString();
  final rawDescription = unwrapBinding(rawA11y['description'])?.toString();
  final label = rawLabel != null && rawLabel.isNotEmpty ? rawLabel : null;
  final hint = rawDescription != null && rawDescription.isNotEmpty
      ? rawDescription
      : null;
  if (label == null && hint == null) return child;
  return Semantics(
    label: label,
    hint: hint,
    child: child,
  );
}
