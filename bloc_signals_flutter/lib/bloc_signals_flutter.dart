/// Flutter bindings and UI integrations for the reactive `BlocSignal` library.
///
/// Provides `BlocSignalProvider`, `MultiBlocSignalProvider`,
/// `BlocSignalBuilder`, `BlocSignalListener`, `MultiBlocSignalListener`,
/// `BlocSignalConsumer`, and `BlocSignalSelector` to bridge reactive states
/// with the Flutter widget tree.
library;

export 'package:bloc_signals/bloc_signals.dart';
export 'package:signals_flutter/signals_flutter.dart'
    show ComputedOptions, ReadonlySignalOptions, SignalOptions;
export 'src/bloc_signal_builder.dart';
export 'src/bloc_signal_consumer.dart';
export 'src/bloc_signal_listener.dart';
export 'src/bloc_signal_provider.dart' hide debugDisposeSelectSubscription;
export 'src/bloc_signal_selector.dart';
export 'src/listenable_adapter.dart';
export 'src/multi_bloc_signal_listener.dart';
export 'src/signal_build_extension.dart';
