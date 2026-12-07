import 'dart:async';
import 'dart:math' as math;

import 'package:bloc_signals_genui/bloc_signals_genui.dart';
import 'package:bloc_signals_genui_flutter/src/a2ui_flutter_catalog.dart';
import 'package:bloc_signals_genui_flutter/src/catalog/safe_prop_parser.dart';
import 'package:flutter/widgets.dart';

/// Context provided to component builders in [A2uiFlutterCatalog].
///
/// Encapsulates the target [component], resolved [props], the host
/// [surfaceBloc], and helper methods to render child components or
/// dispatch user interactions.
class A2uiComponentContext {
  /// Creates an [A2uiComponentContext].
  const A2uiComponentContext({
    required this.component,
    required this.props,
    required this.surfaceBloc,
    required this.buildChildCallback,
    required this.buildChildrenCallback,
    required this.surfaceId,
    this.buildIsolatedChildCallback,
    this.rawProps = const {},
    this.node,
    this.dataPath = '/',
  });

  /// The underlying A2UI [ComponentModel].
  final ComponentModel component;

  /// The resolved dynamic properties for this component.
  final Map<String, dynamic> props;

  /// The raw binder properties before unwrapping [ResolvedBinding] and
  /// [WritableBinding] instances.
  final Map<String, dynamic> rawProps;

  /// The optional resolved [ComponentNode] when rendered via [NodeResolver].
  ///
  /// ```dart
  /// final instanceId = componentContext.node?.instanceId;
  /// ```
  final ComponentNode<ComponentApi>? node;

  /// The optional component-level `metadata` envelope (A2UI 1.0+), resolved
  /// from [node] when available or [ComponentModel.metadata] otherwise.
  ///
  /// ```dart
  /// final meta = componentContext.metadata;
  /// ```
  Map<String, Object?>? get metadata =>
      node?.metadata.value ?? component.metadata;

  /// The data model scope path this component resolves against (for example
  /// `'/'` at the surface root or `'/items/0'` inside a template list item).
  ///
  /// ```dart
  /// final scope = componentContext.dataPath;
  /// ```
  final String dataPath;

  /// The parent [A2uiSurfaceBloc] orchestrating this surface.
  final A2uiSurfaceBloc surfaceBloc;

  /// The active surface identifier.
  final String surfaceId;

  /// Internal callback to recursively render a child component by its ID.
  final Widget Function(String childId) buildChildCallback;

  /// Internal callback to recursively render a list of child component IDs.
  final List<Widget> Function(List<String> childIds) buildChildrenCallback;

  /// Optional callback to render a child component with an isolated render
  /// budget (for example inside a modal dialog).
  final Widget Function(String childId)? buildIsolatedChildCallback;

  /// Whether this component currently passes all attached `CheckRule`
  /// validations.
  ///
  /// Defaults to `true` when no validation rules fail.
  ///
  /// ```dart
  /// final valid = componentContext.isValid;
  /// ```
  bool get isValid {
    final rawValid = props['isValid'];
    if (rawValid is bool) return rawValid;
    return validationErrors.isEmpty;
  }

  /// The list of error messages produced by failing `CheckRule` validations on
  /// this component.
  ///
  /// ```dart
  /// final errors = componentContext.validationErrors;
  /// ```
  List<String> get validationErrors {
    final rawErrors = props['validationErrors'];
    if (rawErrors is Iterable) {
      return List<String>.unmodifiable(
        rawErrors
            .where((item) => item != null)
            .map((item) => item.toString())
            .where((msg) => msg.isNotEmpty),
      );
    }
    return const <String>[];
  }

  /// The structured [ValidationResult] records produced by failing `CheckRule`
  /// validations on this component.
  ///
  /// ```dart
  /// final results = componentContext.validationResults;
  /// ```
  List<ValidationResult> get validationResults {
    final rawResults = props['validationResults'];
    if (rawResults is Iterable) {
      return List<ValidationResult>.unmodifiable(
        rawResults.whereType<ValidationResult>(),
      );
    }
    return const <ValidationResult>[];
  }

  /// Resolves the bound data model path for [propKey].
  ///
  /// Inspects [rawProps] for a [WritableBinding], then checks
  /// [ComponentModel.properties] for a `path` or `@path` binding map, falling
  /// back to [fallbackPath] or `'/${component.id}'` (scoped to [dataPath]).
  ///
  /// ```dart
  /// final path = componentContext.resolveBoundPath('value');
  /// ```
  String resolveBoundPath(String propKey, {String? fallbackPath}) {
    final rawBinding = rawProps[propKey];
    if (rawBinding is WritableBinding && rawBinding.path.isNotEmpty) {
      return _resolveOrScopePath(rawBinding.path);
    }
    final rawProp = component.properties[propKey];
    if (rawProp is Map &&
        (rawProp.containsKey('path') || rawProp.containsKey('@path'))) {
      final rawPath = (rawProp['path'] ?? rawProp['@path'])?.toString();
      if (rawPath != null && rawPath.isNotEmpty) {
        return _resolveOrScopePath(rawPath);
      }
    }
    if (fallbackPath != null) {
      if (!fallbackPath.startsWith('/') && dataPath != '/') {
        return _scopeRelativePath(fallbackPath);
      }
      return fallbackPath;
    }
    return _scopeRelativePath(component.id);
  }

  String _resolveOrScopePath(String rawPath) {
    if (!rawPath.startsWith('/')) {
      return node?.context?.dataContext.resolvePath(rawPath) ??
          _scopeRelativePath(rawPath);
    }
    return rawPath;
  }

  String _scopeRelativePath(String relativePath) {
    if (dataPath == '/' || dataPath.isEmpty) {
      return '/$relativePath';
    }
    return '$dataPath/$relativePath';
  }

  /// Updates the two-way bound data model value for [propKey] with [newValue]
  /// synchronously via [updateFormField].
  ///
  /// ```dart
  /// componentContext.updateBoundValue('value', true);
  /// ```
  void updateBoundValue(
    String propKey,
    Object? newValue, {
    String? fallbackPath,
  }) {
    final path = resolveBoundPath(propKey, fallbackPath: fallbackPath);
    updateFormField(path, newValue);
  }

  /// Recursively renders a child component with the specified [childId].
  Widget buildChild(String childId) => buildChildCallback(childId);

  /// Recursively renders a child component with the specified [childId] inside
  /// an isolated render budget when [buildIsolatedChildCallback] is provided,
  /// falling back to [buildChild].
  ///
  /// ```dart
  /// final dialogChild = componentContext.buildIsolatedChild(contentId);
  /// ```
  Widget buildIsolatedChild(String childId) =>
      buildIsolatedChildCallback != null
          ? buildIsolatedChildCallback!(childId)
          : buildChildCallback(childId);

  /// Recursively renders a list of child components with [childIds].
  List<Widget> buildChildren(List<String> childIds) =>
      buildChildrenCallback(childIds);

  /// Recursively renders [childIds] and wraps any child declaring a positive
  /// finite `weight` in a [Flexible] with
  /// `flex: weight.round().clamp(1, 1000)`.
  ///
  /// Intended exclusively for `Row` and `Column` containers so [Flexible] is
  /// always a direct child of a [Flex] widget.
  ///
  /// ```dart
  /// final children = componentContext.buildWeightedChildren(childIds);
  /// ```
  List<Widget> buildWeightedChildren(List<String> childIds) {
    final built = buildChildren(childIds);
    if (childIds.isEmpty) return built;

    final childNodeWeights = <String, Object?>{};
    final currentNode = node;
    if (currentNode != null) {
      void collect(Object? val) {
        final unwrapped = unwrapBinding(val);
        if (unwrapped is ComponentNode<ComponentApi>) {
          final w = unwrapBinding(unwrapped.props.value['weight']);
          childNodeWeights[unwrapped.instanceId] = w;
          childNodeWeights.putIfAbsent(unwrapped.componentId, () => w);
        } else if (unwrapped is Iterable) {
          unwrapped.forEach(collect);
        } else if (unwrapped is Map) {
          unwrapped.values.forEach(collect);
        }
      }

      currentNode.props.value.values.forEach(collect);
    }

    final componentsModel =
        surfaceBloc.getSurfaceReady(surfaceId)?.surface.componentsModel;

    return [
      for (var i = 0; i < built.length; i++)
        _wrapWithWeight(
          built[i],
          i < childIds.length
              ? (childNodeWeights.containsKey(childIds[i])
                  ? childNodeWeights[childIds[i]]
                  : unwrapBinding(
                      componentsModel?.get(childIds[i])?.properties['weight'],
                    ))
              : null,
        ),
    ];
  }

  Widget _wrapWithWeight(Widget child, Object? rawWeight) {
    if (rawWeight is num && rawWeight.isFinite && rawWeight > 0) {
      return Flexible(
        flex: math.max(1, math.min(1000, rawWeight.round())),
        child: child,
      );
    }
    return child;
  }

  /// Executes the resolved `action` on this component, invoking [NodeAction]
  /// closures only for `functionCall`, `call`, or `@call` (with telemetry) or
  /// when `component.properties['action']` is neither a `Map` nor a `String`,
  /// whereas `Map` / `String` `event` actions dispatch [SubmitAction] directly
  /// without invoking `rawAction()`.
  ///
  /// When a [NodeAction] targets a local `functionCall`, `call`, or `@call`
  /// action, execution latency and outcome are bridged to
  /// [A2uiSurfaceBloc.recordFunctionCallTelemetry]
  /// (`'function_call_evaluated'`) while swallowing recoverable [Exception]s
  /// and rethrowing fatal [Error]s.
  ///
  /// ```dart
  /// componentContext.triggerAction();
  /// ```
  void triggerAction() {
    final rawAction = props['action'];
    final modelAction = component.properties['action'];

    if (rawAction is NodeAction) {
      final isFunctionCall = modelAction is Map &&
          (modelAction['functionCall'] is Map ||
              modelAction['call'] != null ||
              modelAction['@call'] != null);
      if (isFunctionCall) {
        final fc = modelAction['functionCall'] is Map
            ? modelAction['functionCall'] as Map
            : modelAction;
        final rawCallName = fc['call'] ?? fc['@call'];
        final callName = rawCallName is String && rawCallName.isNotEmpty
            ? rawCallName
            : null;
        final stopwatch = Stopwatch()..start();

        void handleFailure(Object error, StackTrace stackTrace) {
          stopwatch.stop();
          surfaceBloc.recordFunctionCallTelemetry(
            surfaceId: surfaceId,
            sourceComponentId: component.id,
            callName: callName,
            latencyMs: stopwatch.elapsedMilliseconds,
            status: 'error',
            errorType: error.runtimeType.toString(),
          );
          if (error is Exception) return;
          Error.throwWithStackTrace(error, stackTrace);
        }

        try {
          unawaited(
            rawAction().then<void>(
              (_) {
                stopwatch.stop();
                surfaceBloc.recordFunctionCallTelemetry(
                  surfaceId: surfaceId,
                  sourceComponentId: component.id,
                  callName: callName,
                  latencyMs: stopwatch.elapsedMilliseconds,
                  status: 'ok',
                );
              },
              onError: handleFailure,
            ),
          );
        } on Object catch (error, stackTrace) {
          // SCAR-ERR-02: Justified exception: record failure telemetry before
          // swallowing recoverable Exception or rethrowing fatal Error.
          handleFailure(error, stackTrace);
        }
        return;
      }

      if (modelAction is Map || modelAction is String) {
        _dispatchParsedAction(modelAction);
        return;
      }

      unawaited(
        rawAction().then<void>(
          (_) {},
          onError: (Object error, StackTrace stackTrace) {
            if (error is Exception) return;
            Error.throwWithStackTrace(error, stackTrace);
          },
        ),
      );
      return;
    }

    final sourceAction =
        rawAction is Map || rawAction is String ? rawAction : modelAction;
    _dispatchParsedAction(sourceAction);
  }

  void _dispatchParsedAction(Object? sourceAction) {
    var actionName = 'submit';
    var actionContext = const <String, dynamic>{};

    if (sourceAction is Map) {
      final eventMap =
          sourceAction['event'] is Map ? sourceAction['event'] as Map : null;
      if (eventMap != null) {
        actionName = eventMap['name']?.toString() ?? 'submit';
        if (eventMap['context'] is Map) {
          actionContext = Map<String, dynamic>.from(eventMap['context'] as Map);
        }
      } else if (sourceAction['name'] != null) {
        actionName = sourceAction['name'].toString();
      }

      if (actionContext.isEmpty && sourceAction['context'] is Map) {
        actionContext =
            Map<String, dynamic>.from(sourceAction['context'] as Map);
      }
    } else if (sourceAction is String) {
      actionName = sourceAction;
    }

    dispatchAction(actionName, context: actionContext);
  }

  /// Dispatches a form field update event synchronously to the [surfaceBloc].
  void updateFormField(String path, Object? value) {
    surfaceBloc.add(
      UpdateFormField(
        path: path,
        value: value,
        surfaceId: surfaceId,
      ),
    );
  }

  /// Dispatches an action submission event back to the [surfaceBloc].
  void dispatchAction(
    String actionName, {
    Map<String, dynamic> context = const {},
  }) {
    surfaceBloc.add(
      SubmitAction(
        actionName: actionName,
        sourceComponentId: component.id,
        surfaceId: surfaceId,
        context: context,
      ),
    );
  }

  /// Cancels an in-flight action submission, restoring the surface to
  /// [SurfaceReady] and preserving entered form field inputs.
  ///
  /// If [error] is provided, it is appended to [SurfaceReady.validationErrors]
  /// and [SurfaceReady.isValid] is set to `false`.
  ///
  /// ```dart
  /// // Example: aborting action from a cancellation button or timeout
  /// componentContext.cancelSubmission(
  ///   error: 'Submission cancelled by user.',
  /// );
  /// ```
  void cancelSubmission({String? error}) {
    surfaceBloc.add(
      CancelSubmission(
        error: error,
        surfaceId: surfaceId,
      ),
    );
  }

  /// Completes an in-flight action submission, returning the surface to
  /// [SurfaceReady].
  ///
  /// If [error] is provided, the action is marked as failed:
  /// [SurfaceReady.isValid] becomes `false` and [error] is appended to
  /// [SurfaceReady.validationErrors].
  /// If [error] is null, the action succeeded without streaming new UI.
  ///
  /// ```dart
  /// // Example: completing action after backend acknowledgment
  /// componentContext.completeAction();
  /// ```
  void completeAction({String? error}) {
    surfaceBloc.add(
      CompleteAction(
        error: error,
        surfaceId: surfaceId,
      ),
    );
  }

  /// Dispatches a surface selection event to [surfaceBloc], activating
  /// [targetSurfaceId].
  ///
  /// ```dart
  /// // Example: navigating from a catalog tab button
  /// componentContext.selectSurface('surf_budget');
  /// ```
  void selectSurface(String targetSurfaceId) {
    surfaceBloc.add(
      SelectSurface(
        surfaceId: targetSurfaceId,
      ),
    );
  }

  /// Dispatches a [CloseSurface] event to [surfaceBloc], closing and evicting
  /// [targetSurfaceId] (or this component's [surfaceId] when omitted).
  ///
  /// ```dart
  /// // Example: dismissing the current modal surface
  /// componentContext.closeSurface();
  ///
  /// // Example: closing a specific background surface
  /// componentContext.closeSurface('surf_sidebar');
  /// ```
  void closeSurface([String? targetSurfaceId]) {
    surfaceBloc.add(
      CloseSurface(
        surfaceId: targetSurfaceId ?? surfaceId,
      ),
    );
  }
}
