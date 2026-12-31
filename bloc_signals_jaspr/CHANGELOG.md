# Changelog

## Unreleased

- **Dependencies**: Bump `bloc_signals` constraint from `^1.11.0` to `^1.12.0` (#642).

## 1.4.3

- **Fix (provider)**: Guard `_selectFromProvider` slot reuse with exact `<T, R>` type matching (`_matchesSlotTypes<T, R>()`) and detach/dispose displaced subscriptions when a slot changes return type `R` (#400).
- **Fix (provider)**: Replace disposed `_SelectSubscription` slots in `_selectFromProvider` when an element reactivates or rebuilds under the same `BlocSignalProvider` (#570).

## 1.4.2

- **Fix (provider)**: Handle `GlobalKey` reparenting during sibling `deactivate()` in `context.select` and `context.value` without prematurely disposing active subscriptions (#574).

## 1.4.1
- **Fix (jaspr)**: Wrap `equals`, `buildWhen`, `listenWhen`, `takeWhile`, and listener/rebuild dispatch in `untracked()` across `BlocSignalBuilder`, `BlocSignalListener`, `BlocSignalSelector`, and `context.select`, and add `deactivate()` / `activate()` reparenting guards to `BlocSignalBuilder`, `BlocSignalListener`, and `BlocSignalSelector` (#552).
- **Fix (jaspr)**: Scope `context.select` subscription state per `(Element, Provider)` to prevent multi-provider wipeouts, and update `context.value` to use a canonical top-level selector with `bloc.equals` (#551).
- **Dependencies**: Align intra-workspace `bloc_signals*` dependency constraints to current workspace floors (#561).

## 1.4.0

- **Feat (jaspr)**: Add `take` and `takeWhile` execution quotas to `BlocSignalListener` and `BlocSignalConsumer` (#522).
- **Feat (jaspr)**: Add `BlocSignalProvider.maybeOf`, `context.maybeRead`, `context.maybeWatch`, structured `BlocSignalProviderNotFoundError` (extending `StateError`), `BlocSignalListener.transition` / `BlocSignalConsumer.transition`, `context.select(..., equals:)` with `Computed` memoization and `SCAR-JASPR-01` pre-evaluation liveness gate, and replace `_NullComponent` with `const Component.empty()` (#481).

## 1.3.1

- **Fix (jaspr)**: Track `_previousState` independently from rendered `_state` in `BlocSignalBuilder`, suppress initial-pass callbacks for non-reflexive `equals` and add `mounted` guards in `BlocSignalBuilder`, `BlocSignalListener`, and `BlocSignalSelector`, use `!identical()` for container swap checks, and handle `create:`/`.value` and `lazy` transitions in `BlocSignalProvider.didUpdateComponent` (#476).

## 1.3.0

- **Fix (jaspr)**: Upgrade bare `catch` in `BlocSignalProvider` lazy factory error caching to explicit `on Object catch` (#340).
- **Feat (jaspr)**: Replace `List<dynamic>` in `MultiBlocSignalProvider` and `MultiBlocSignalListener` with typed `BlocSignalProviderSingleChildComponent` and `BlocSignalListenerSingleChildComponent` interfaces and `*SingleChildWidget` aliases (#331).

## 1.2.0

- **Fix (jaspr)**: Replace brittle `'defunct'` `AssertionError` substring check in `context.select` with deterministic element lifecycle and root-attachment tracking (#327).
- **Feat (jaspr)**: Respect container `bloc.equals(previous, current)` in `BlocSignalBuilder` and `BlocSignalListener`, support custom `equals` and `SignalOptions.equalityCheck` in `BlocSignalSelector` while re-initializing `computed` when `options` or `equals` changes in `didUpdateComponent`, and pass `listen: true` when falling back to `BlocSignalProvider.of<T>(context, listen: true)` in `didUpdateComponent` (#320).
- **Dependencies**: Bump `bloc_signals` to `^1.6.0`.

## 1.1.2

- Fix `BlocSignalProvider` and `context.select`:
  - Skip spurious rebuild on lazy `BlocSignalProvider` when container was initialized in-frame (F5, #298).
  - Wrap lazy provider factory invocation in `try`/`finally` to prevent unbounded retry loops (F24, #298).
  - Clean up orphaned selector subscriptions on conditional select branches (F25, #298).
  - Catch only defunct `AssertionError` during Jaspr selector effect rebuild to cleanly dispose unmounted component subscriptions while bubbling real developer exceptions (F26, #298).

## 1.1.1

- Fix `BlocSignalListener` and `BlocSignalConsumer` subscription transfer when provider container instance is swapped above `const` subtrees (#273).

## 1.1.0

- Add `context.value<T, S>()` and `context.state<T, S>()` extensions on `BuildContext` establishing feature parity with `bloc_signals_flutter` (#251).
- Bump minimum `bloc_signals` dependency constraint to `^1.4.0` (#251).

## 1.0.1

- Fix `context.select` subscription transfer when provider container instance is swapped above `const` subtrees (#204).

## 1.0.0+1

- Maintenance patch release for pub.dev package score re-analysis.

## 1.0.0


- Official 1.0.0 production release.
- Update `bloc_signals` dependency constraint to `^1.0.0`.

## 0.9.0+1

- Metadata release to verify repository URL on pub.dev.

## 0.9.0

- Staging release candidate for the 1.0.0 production milestone.
- Update `bloc_signals` dependency constraint to `^0.9.0`.

## 0.1.2

- Fix OSI license detection in LICENSE file.

# 0.1.1

- Add top-level `example/example.dart` for 100% pub.dev score checklist compliance.
- Update `bloc_signals` dependency to `^0.2.9` for explicit default constructor doc comments.

## 0.1.0

- Initial release of `bloc_signals_jaspr`.
- `BlocSignalProvider` and `MultiBlocSignalProvider` for Jaspr web component tree injection via `InheritedComponent`.
- `context.read<T>()`, `context.watch<T>()`, and `context.select<T, R>()` extensions on Jaspr `BuildContext`.
- `BlocSignalBuilder`, `BlocSignalListener`, `BlocSignalConsumer`, `BlocSignalSelector`, and `MultiBlocSignalListener` Jaspr components.
