import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_jaspr/src/bloc_signal_provider.dart';
import 'package:jaspr/jaspr.dart';
import 'package:signals_core/signals_core.dart';

/// A Jaspr component that rebuilds dynamically when the state of a
/// [BlocSignal] changes.
///
/// Example:
/// ```dart
/// BlocSignalBuilder<CounterBloc, int>(
///   builder: (context, state) {
///     return div([Component.text('Count: $state')]);
///   },
/// )
/// ```
class BlocSignalBuilder<T extends BlocSignalBase<S>, S>
    extends StatefulComponent {
  /// Creates a [BlocSignalBuilder] that listens to the specified [bloc].
  ///
  /// If [bloc] is null, it is looked up from the component tree
  /// via [BlocSignalProvider].
  const BlocSignalBuilder({
    required this.builder,
    super.key,
    this.bloc,
    this.buildWhen,
  });

  /// The [BlocSignal] to listen to. If null, it is retrieved from the context.
  final T? bloc;

  /// An optional predicate function that takes the previous and current state
  /// and determines whether to rebuild the component.
  final bool Function(S previous, S current)? buildWhen;

  /// The builder function that creates the component subtree given the
  /// current state.
  final Component Function(BuildContext context, S state) builder;

  @override
  State<BlocSignalBuilder<T, S>> createState() =>
      _BlocSignalBuilderState<T, S>();
}

class _BlocSignalBuilderState<T extends BlocSignalBase<S>, S>
    extends State<BlocSignalBuilder<T, S>> {
  T? _bloc;
  S? _state;
  S? _previousState;
  void Function()? _cleanup;
  bool _isActive = true;
  bool _hasPendingUpdate = false;

  void _reconcileState(S currentState, {required bool notify}) {
    final previous = _previousState as S;
    if (!_bloc!.equals(previous, currentState)) {
      _previousState = currentState;
      if (component.buildWhen == null ||
          component.buildWhen!(previous, currentState)) {
        _state = currentState;
        if (notify) {
          setState(() {});
        }
      }
    }
  }

  void _subscribe() {
    _cleanup?.call();
    _hasPendingUpdate = false;
    final initialState = _bloc!.state.value;
    _state = initialState;
    _previousState = initialState;
    var isInitial = true;

    _cleanup = effect(
      () {
        final currentState = _bloc!.state.value;
        if (isInitial) {
          isInitial = false;
          return;
        }
        untracked(() {
          if (!mounted) return;
          if (!_isActive) {
            _hasPendingUpdate = true;
            return;
          }
          _reconcileState(currentState, notify: true);
        });
      },
      options: EffectOptions(name: 'BlocSignalBuilder<$T, $S>.effect'),
    );
  }

  @override
  void activate() {
    super.activate();
    _isActive = true;
    if (_hasPendingUpdate) {
      _hasPendingUpdate = false;
      untracked(() {
        _reconcileState(_bloc!.state.value, notify: false);
      });
    }
  }

  @override
  void deactivate() {
    _isActive = false;
    super.deactivate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final effectiveBloc =
        component.bloc ?? BlocSignalProvider.of<T>(context, listen: true);
    if (!identical(_bloc, effectiveBloc)) {
      _bloc = effectiveBloc;
      _subscribe();
    }
  }

  @override
  void didUpdateComponent(BlocSignalBuilder<T, S> oldComponent) {
    super.didUpdateComponent(oldComponent);
    final effectiveBloc =
        component.bloc ?? BlocSignalProvider.of<T>(context, listen: true);
    if (!identical(_bloc, effectiveBloc)) {
      _bloc = effectiveBloc;
      _subscribe();
    }
  }

  @override
  void dispose() {
    _hasPendingUpdate = false;
    _cleanup?.call();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    return component.builder(context, _state as S);
  }
}
