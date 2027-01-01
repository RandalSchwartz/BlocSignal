import 'package:bloc_signals_replay/bloc_signals_replay.dart';

class CounterCubit extends ReplayCubit<int> {
  CounterCubit({
    super.limit,
    bool Function(int state)? shouldReplayCallback,
  })  : _shouldReplayCallback = shouldReplayCallback,
        super(initialState: 0);

  final bool Function(int state)? _shouldReplayCallback;

  void increment() => emit(stateValue + 1);
  void decrement() => emit(stateValue - 1);
  void emitSelf() => emit(stateValue);

  void Function() attachAutoIncrementEffect(int triggerState) {
    return createEffect(() {
      if (stateValue == triggerState) {
        increment();
      }
    });
  }

  @override
  bool shouldReplay(int state) {
    return _shouldReplayCallback?.call(state) ?? super.shouldReplay(state);
  }
}

// Verifies backward compatibility of deprecated ReplayCubitMixin alias.
// ignore: deprecated_member_use_from_same_package
class CounterCubitMixin extends CubitSignal<int> with ReplayCubitMixin<int> {
  CounterCubitMixin({
    int? limit,
    bool Function(int state)? shouldReplayCallback,
  })  : _shouldReplayCallback = shouldReplayCallback,
        super(initialState: 0) {
    if (limit != null) this.limit = limit;
  }

  final bool Function(int state)? _shouldReplayCallback;

  void increment() => emit(stateValue + 1);
  void decrement() => emit(stateValue - 1);
  void emitSelf() => emit(stateValue);

  @override
  bool shouldReplay(int state) {
    return _shouldReplayCallback?.call(state) ?? super.shouldReplay(state);
  }
}
