/// A reactive state management library bridging the BLoC pattern
/// with Rody Davis's signals (v7) primitives.
///
/// This core package provides [BlocSignal], [CubitSignal], [BlocSignalMixin],
/// [CubitSignalMixin], and [BlocSignalObserver] to manage synchronous state
/// updates, handle events, and monitor transitions.
library;

// Imported to resolve library doc comment references.
import 'package:bloc_signals/src/bloc_signal_mixin.dart';
import 'package:bloc_signals/src/bloc_signals_base.dart';
import 'package:bloc_signals/src/cubit_signal_mixin.dart';

export 'package:preact_signals/preact_signals.dart' show SignalEquality;
export 'src/bloc_signal_mixin.dart';
export 'src/bloc_signals_base.dart'
    hide ZoneDispatchContext, reportContainerError;
export 'src/bloc_telemetry_keys.dart';
export 'src/change.dart';
export 'src/concurrency/cancellation_token.dart' hide CancellationTokenSlot;
export 'src/concurrency/event_transformers.dart';
export 'src/concurrency/mutex.dart';
export 'src/cubit_signal_mixin.dart';
export 'src/devtools_observer.dart';
export 'src/devtools_service.dart';
export 'src/signal_adapter.dart';
export 'src/stream_adapter.dart';
export 'src/transition.dart';
