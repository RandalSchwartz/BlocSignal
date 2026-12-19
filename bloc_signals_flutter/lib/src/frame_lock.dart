import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Returns `true` when the Flutter framework is in a frame-locked phase where
/// synchronous `setState`, `markNeedsBuild`, or listener dispatch must be
/// deferred to a post-frame callback.
///
/// Specifically, this checks whether the scheduler is currently executing
/// [SchedulerPhase.persistentCallbacks] (build, layout, or paint) or whether
/// the [WidgetsBinding.buildOwner] is actively building (`debugBuilding`).
bool get isFrameLocked =>
    SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks ||
    (WidgetsBinding.instance.buildOwner?.debugBuilding ?? false);
