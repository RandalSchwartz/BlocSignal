# Changelog

## 1.0.6

- **Refactor (bloc)**: Prefer `ManagedResourceScope` when registering close effects in `BlocSignalToClassicCubit`, retaining a `1.x` fallback for bare `BlocSignalBase` subclasses (#634).
- **Dependencies**: Bump `bloc_signals` to `^1.12.0`.

## 1.0.5
- **Dependencies**: Align intra-workspace `bloc_signals*` dependency constraints to current workspace floors (#561).

## 1.0.4

- **Fix (bloc)**: Isolate `BlocSignalObserver.onEvent` exceptions and pair `onEventCompleted` in `finally` inside `ClassicBlocSignal.add`, and automatically close `BlocSignalToClassicBloc` and `BlocSignalToClassicCubit` when the wrapped `BlocSignalBase` closes (#470).

## 1.0.3

- **Dependencies**: Align intra-workspace `bloc_signals` dependency constraint to `^1.5.0` (#334).

## 1.0.2

- Correct `ClassicBlocSignal` and `ClassicCubitSignal` documentation and README to accurately describe classic BLoC stream latency contracts (Issue #303).
- Add integration tests asserting microtask-level stream latency behavior for classic BLoC and Cubit adapters (Issue #303).

## 1.0.1

- Add `value` getter on `BlocSignalToClassicBloc` and `BlocSignalToClassicCubit` adapters (#251).
- Update adapter doc comments to reference `.value` (#251).
- Bump minimum `bloc_signals` dependency constraint to `^1.4.0` (#251).

## 1.0.0

- Initial release of `bloc_signals_bloc`.
- Bidirectional interoperability adapters and extensions:
  - `classicBloc.toBlocSignal()`: Convert any `package:bloc` `Bloc` into a `ClassicBlocSignal` with synchronous reactive signals and `.add(event)` forwarding.
  - `classicCubit.toBlocSignal()`: Convert any `package:bloc` `Cubit` into a `ClassicCubitSignal` with synchronous reactive signals and typed `.cubit` method access.
  - `blocSignal.toClassicBloc()`: Convert any modern `BlocSignal` into a classic `Bloc` for drop-in compatibility with legacy `flutter_bloc` widgets (`BlocBuilder`, `BlocListener`, `BlocConsumer`, `BlocSelector`).
  - `cubitSignal.toClassicCubit()`: Convert any modern `CubitSignal` into a classic `Cubit`.
  - `blocSignalBase.toClassicBloc()` and `blocSignalBase.toClassicCubit()`: Generic base adapters for all `BlocSignalBase` containers.
