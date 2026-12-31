import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:bloc_signals_genui/bloc_signals_genui.dart' show A2uiMessage;
import 'package:bloc_signals_genui/src/a2ui_action_response.dart';
import 'package:bloc_signals_genui/src/a2ui_form_validator.dart';
import 'package:bloc_signals_genui/src/a2ui_surface_state.dart';
import 'package:meta/meta.dart';

/// Internal engine owning surface registry metadata, bounded response and
/// outbound message histories/streams, and active stream lifecycle pointers
/// for `A2uiSurfaceBloc`.
@internal
class A2uiSurfaceEngine {
  /// Creates an [A2uiSurfaceEngine].
  A2uiSurfaceEngine({
    required this.processor,
    required this.formValidator,
    required this.maxSurfaces,
    required this.maxResponseHistory,
    required this.onError,
  });

  /// The underlying message processor managing surfaces and RPC calls.
  final MessageProcessor<ComponentApi> processor;

  /// Form extraction and validation collaborator.
  final A2uiFormValidator formValidator;

  /// Optional maximum number of surfaces retained in memory.
  final int? maxSurfaces;

  /// Maximum number of buffered responses and outbound messages.
  final int maxResponseHistory;

  /// Callback forwarding non-fatal cancellation errors to the owning bloc.
  final void Function(Object error, StackTrace stackTrace) onError;

  /// Per-surface monotonically increasing content revision counters.
  final Map<String, int> surfaceVersions = <String, int>{};

  /// Least-Recently-Used (LRU) surface access order from oldest to most recent.
  final List<String> surfaceAccessOrder = <String>[];

  /// Buffered history of dispatched [A2uiActionResponse] instances.
  final List<A2uiActionResponse> responseHistory = <A2uiActionResponse>[];

  final StreamController<A2uiActionResponse> _actionResponsesController =
      StreamController<A2uiActionResponse>.broadcast();

  /// Buffered history of outbound [RendererToAgentMessage] envelopes.
  final List<RendererToAgentMessage> outboundMessageHistory =
      <RendererToAgentMessage>[];

  final StreamController<RendererToAgentMessage> _outboundMessagesController =
      StreamController<RendererToAgentMessage>.broadcast();

  /// Synchronous closing flag set at `close()` entry.
  bool isClosing = false;

  /// Active ingestion stream subscription, if any.
  // Cancelled via [cancelActiveStream], [cancelActiveStreamAsync], or
  // explicit `safeCancel` in `A2uiSurfaceBloc._onIngestStream`.
  // ignore: cancel_subscriptions
  StreamSubscription<dynamic>? activeStreamSubscription;

  /// Completer paired with [activeStreamSubscription], if any.
  Completer<void>? activeStreamCompleter;

  /// Cumulative ingested message count since creation or full reset.
  int messageCount = 0;

  /// Returns `true` if [error] is a fatal Dart VM error that must be rethrown.
  static bool isFatalVmError(Object error) =>
      error is OutOfMemoryError ||
      error is StackOverflowError ||
      error is AssertionError;

  /// Marks [surfaceId] as most-recently-used.
  void touchSurface(String surfaceId) {
    surfaceAccessOrder
      ..remove(surfaceId)
      ..add(surfaceId);
  }

  /// Increments and returns the monotonic content version for [surfaceId].
  int bumpSurfaceVersion(String surfaceId) {
    final next = (surfaceVersions[surfaceId] ?? 0) + 1;
    surfaceVersions[surfaceId] = next;
    return next;
  }

  /// Removes response history, version, and LRU metadata for [surfaceId].
  void pruneSurfaceMetadata(String surfaceId) {
    responseHistory.removeWhere((r) => r.surfaceId == surfaceId);
    surfaceVersions.remove(surfaceId);
    surfaceAccessOrder.remove(surfaceId);
  }

  /// Selects the most-recently-used surviving surface ID, or `null` if none
  /// remain.
  String? selectSurvivingSurfaceId() {
    for (var i = surfaceAccessOrder.length - 1; i >= 0; i--) {
      final candidate = surfaceAccessOrder[i];
      if (processor.model.getSurface(candidate) != null) {
        return candidate;
      }
    }
    final allSurfaces = processor.model.allSurfaces;
    if (allSurfaces.isNotEmpty) {
      return allSurfaces.first.id;
    }
    return null;
  }

  /// Evicts least-recently-used non-active surfaces until total surface count
  /// is within [maxSurfaces].
  void enforceMaxSurfacesBound(String? activeSurfaceId) {
    final limit = maxSurfaces;
    if (limit == null) return;

    while (processor.model.allSurfaces.length > limit) {
      String? victimId;
      for (final id in surfaceAccessOrder) {
        if (id != activeSurfaceId && processor.model.getSurface(id) != null) {
          victimId = id;
          break;
        }
      }
      victimId ??= processor.model.allSurfaces
          .map((s) => s.id)
          .firstWhere((id) => id != activeSurfaceId);

      processor.rpc.cancelSurfaceCalls(victimId);
      processor.model.deleteSurface(victimId);
      pruneSurfaceMetadata(victimId);
    }
  }

  /// Updates surface metadata and cancels stale RPC calls before handing
  /// [messages] to [processor]. Returns the updated active surface ID.
  String? preProcessMessages(
    List<A2uiMessage> messages, {
    required String? activeSurfaceId,
  }) {
    var nextActiveId = activeSurfaceId;
    for (final msg in messages) {
      if (msg is CreateSurfaceMessage) {
        if (processor.model.getSurface(msg.surfaceId) != null) {
          processor.rpc.cancelSurfaceCalls(msg.surfaceId);
          processor.model.deleteSurface(msg.surfaceId);
        }
        nextActiveId = msg.surfaceId;
        touchSurface(msg.surfaceId);
        bumpSurfaceVersion(msg.surfaceId);
      } else if (msg is UpdateComponentsMessage) {
        touchSurface(msg.surfaceId);
        bumpSurfaceVersion(msg.surfaceId);
      } else if (msg is UpdateDataModelMessage) {
        touchSurface(msg.surfaceId);
        bumpSurfaceVersion(msg.surfaceId);
      } else if (msg is DeleteSurfaceMessage) {
        pruneSurfaceMetadata(msg.surfaceId);
        if (nextActiveId == msg.surfaceId) {
          nextActiveId = null;
        }
      }
    }
    return nextActiveId;
  }

  /// Unmodifiable list of all surface identifiers registered in [processor].
  List<String> get availableSurfaceIds => List<String>.unmodifiable(
        processor.model.allSurfaces.map((s) => s.id),
      );

  /// Returns a [SurfaceReady] snapshot for [surfaceId] if it exists, or
  /// `null` otherwise.
  SurfaceReady? getSurfaceReady(String surfaceId) {
    final surface = processor.model.getSurface(surfaceId);
    if (surface == null) return null;
    final formValues = formValidator.extractFormData(surface);
    final validationErrors = formValidator.validateForm(surface, formValues);
    return SurfaceReady(
      surfaceId: surfaceId,
      surface: surface,
      availableSurfaceIds: availableSurfaceIds,
      formValues: formValues,
      isValid: validationErrors.isEmpty,
      validationErrors: validationErrors,
      version: surfaceVersions[surfaceId] ?? 0,
    );
  }

  /// Builds the appropriate [A2uiSurfaceState] snapshot for the active surface
  /// and component readiness, updating the active surface via
  /// [setActiveSurfaceId] if a fallback surface is promoted or cleared.
  ///
  /// Surfaces with populated components produce [SurfaceReady]. Surfaces that
  /// are created without components remain in [SurfaceStreaming].
  A2uiSurfaceState buildSurfaceSnapshot({
    required String? activeSurfaceId,
    required void Function(String? value) setActiveSurfaceId,
    int? messageCount,
  }) {
    final count = messageCount ?? this.messageCount;
    var targetSurfaceId = activeSurfaceId;
    SurfaceModel<ComponentApi>? surface;

    if (targetSurfaceId != null) {
      surface = processor.model.getSurface(targetSurfaceId);
    }

    if (surface == null) {
      final fallbackId = selectSurvivingSurfaceId();
      if (fallbackId != null) {
        surface = processor.model.getSurface(fallbackId);
        targetSurfaceId = fallbackId;
        setActiveSurfaceId(targetSurfaceId);
      } else {
        targetSurfaceId = null;
        setActiveSurfaceId(null);
      }
    }

    if (surface != null && surface.componentsModel.all.isNotEmpty) {
      final formValues = formValidator.extractFormData(surface);
      final validationErrors = formValidator.validateForm(surface, formValues);
      return SurfaceReady(
        surfaceId: targetSurfaceId!,
        surface: surface,
        availableSurfaceIds: availableSurfaceIds,
        formValues: formValues,
        isValid: validationErrors.isEmpty,
        validationErrors: validationErrors,
        version: surfaceVersions[targetSurfaceId] ?? 0,
      );
    }

    if (surface != null) {
      return SurfaceStreaming(
        surfaceId: targetSurfaceId,
        messageCount: count,
      );
    }

    if (activeStreamSubscription != null) {
      return SurfaceStreaming(
        messageCount: count,
      );
    }

    return const SurfaceInitial();
  }

  /// Replay-enabled stream of validated [A2uiActionResponse] items.
  Stream<A2uiActionResponse> get actionResponses {
    late final StreamController<A2uiActionResponse> controller;
    StreamSubscription<A2uiActionResponse>? sub;
    controller = StreamController<A2uiActionResponse>(
      onListen: () {
        sub = _actionResponsesController.stream.listen(
          controller.add,
          onError: controller.addError,
          onDone: controller.close,
        );

        List<A2uiActionResponse>.of(responseHistory).forEach(controller.add);
      },
      onCancel: () async {
        await sub?.cancel();
      },
    );
    return controller.stream;
  }

  /// Records and broadcasts [response], enforcing [maxResponseHistory].
  void recordActionResponse(A2uiActionResponse response) {
    responseHistory.add(response);
    if (responseHistory.length > maxResponseHistory) {
      responseHistory.removeRange(
        0,
        responseHistory.length - maxResponseHistory,
      );
    }
    _actionResponsesController.add(response);
  }

  /// Unmodifiable snapshot of buffered outbound [RendererToAgentMessage] items.
  List<RendererToAgentMessage> get unmodifiableOutboundMessageHistory =>
      List<RendererToAgentMessage>.unmodifiable(outboundMessageHistory);

  /// Replay-enabled stream of outbound [RendererToAgentMessage] envelopes.
  Stream<RendererToAgentMessage> get outboundMessages {
    late final StreamController<RendererToAgentMessage> controller;
    StreamSubscription<RendererToAgentMessage>? sub;
    controller = StreamController<RendererToAgentMessage>(
      onListen: () {
        sub = _outboundMessagesController.stream.listen(
          controller.add,
          onError: controller.addError,
          onDone: controller.close,
        );

        List<RendererToAgentMessage>.of(outboundMessageHistory)
            .forEach(controller.add);
      },
      onCancel: () async {
        await sub?.cancel();
      },
    );
    return controller.stream;
  }

  /// Records and broadcasts [message], enforcing [maxResponseHistory].
  void recordOutboundMessage(RendererToAgentMessage message) {
    outboundMessageHistory.add(message);
    if (outboundMessageHistory.length > maxResponseHistory) {
      outboundMessageHistory.removeRange(
        0,
        outboundMessageHistory.length - maxResponseHistory,
      );
    }
    if (!_outboundMessagesController.isClosed) {
      _outboundMessagesController.add(message);
    }
  }

  /// Marks the engine as closing synchronously and clears buffered histories.
  void beginClosing() {
    isClosing = true;
    responseHistory.clear();
    outboundMessageHistory.clear();
  }

  /// Completes and clears the active stream pointers, cancelling the old
  /// subscription asynchronously.
  void cancelActiveStream() {
    final oldCompleter = activeStreamCompleter;
    activeStreamCompleter = null;
    if (oldCompleter != null && !oldCompleter.isCompleted) {
      oldCompleter.complete();
    }
    final oldSub = activeStreamSubscription;
    activeStreamSubscription = null;
    if (oldSub != null) {
      unawaited(safeCancel(oldSub));
    }
  }

  /// Completes and clears the active stream pointers, awaiting cancellation of
  /// the old subscription.
  Future<void> cancelActiveStreamAsync() async {
    final oldCompleter = activeStreamCompleter;
    activeStreamCompleter = null;
    if (oldCompleter != null && !oldCompleter.isCompleted) {
      oldCompleter.complete();
    }
    final oldSub = activeStreamSubscription;
    activeStreamSubscription = null;
    await safeCancel(oldSub);
  }

  /// Cancels [sub] if non-null, forwarding any [Exception] to [onError].
  Future<void> safeCancel(StreamSubscription<dynamic>? sub) async {
    if (sub == null) return;
    try {
      await sub.cancel();
    } on Exception catch (error, stackTrace) {
      onError(error, stackTrace);
    }
  }

  /// Closes the action response and outbound message broadcast controllers.
  Future<void> closeControllers() async {
    await _actionResponsesController.close();
    await _outboundMessagesController.close();
  }
}
