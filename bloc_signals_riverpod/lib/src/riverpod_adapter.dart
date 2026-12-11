// `$Notifier`, `$NotifierProvider`, `$AsyncNotifier`, `$AsyncNotifierProvider`,
// `$StreamNotifier`, and `$StreamNotifierProvider` are marked `@internal` in
// Riverpod 3.5+ but are the canonical base types for `@riverpod` codegen and
// third-party adapter extensions.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';

import 'package:bloc_signals/bloc_signals.dart';
import 'package:riverpod/riverpod.dart'
    hide AsyncData, AsyncError, AsyncLoading;
// `ProviderListenable` and legacy provider types are exported via Riverpod's
// internal library entrypoint in Riverpod 3 for third-party adapter authors.
// ignore: implementation_imports
import 'package:riverpod/src/internals.dart'
    hide AsyncData, AsyncError, AsyncLoading;
import 'package:signals_core/signals_core.dart';

/// A reactive state container wrapper that adapts an underlying Riverpod
/// [ProviderListenable] into a [BlocSignalBase].
class RiverpodBlocSignal<T> extends CubitSignal<T> {
  /// Creates a [RiverpodBlocSignal] wrapping a Riverpod [listenable] using a
  /// [container].
  RiverpodBlocSignal(
    ProviderContainer container,
    ProviderListenable<T> listenable, {
    super.equals,
    super.options,
  })  : _container = container,
        super(initialState: container.read(listenable)) {
    _subscription = container.listen<T>(
      listenable,
      (previous, next) => emit(next),
      onError: onError,
    );
  }

  /// Creates a [RiverpodBlocSignal] using a Riverpod [Ref].
  ///
  /// Automatically registers `ref.onDispose` to close this [RiverpodBlocSignal]
  /// when the [ref]'s scope is disposed.
  factory RiverpodBlocSignal.fromRef(
    Ref ref,
    ProviderListenable<T> listenable, {
    bool Function(T previous, T current)? equals,
    SignalOptions<T>? options,
  }) {
    final bloc = RiverpodBlocSignal<T>(
      ref.container,
      listenable,
      equals: equals,
      options: options,
    );
    ref.onDispose(bloc.close);
    return bloc;
  }

  final ProviderContainer _container;
  late final ProviderSubscription<T> _subscription;

  @override
  Future<void> close() async {
    _subscription.close();
    await super.close();
  }
}

/// A [RiverpodBlocSignal] that provides typed access to the underlying
/// Riverpod [notifier].
///
/// ```dart
/// final counterCubit = counterProvider.toBlocSignal(ref);
/// print(counterCubit.stateValue); // 0
/// counterCubit.notifier.increment();
/// ```
class RiverpodNotifierBlocSignal<NotifierT, T> extends RiverpodBlocSignal<T> {
  /// Creates a [RiverpodNotifierBlocSignal] wrapping a Riverpod provider with
  /// its [notifier] and [container].
  ///
  /// When [notifierProvider] is supplied, [notifier] resolves the live notifier
  /// dynamically from [container] so `container.invalidate` never leaves a
  /// stale reference. When [notifierProvider] is omitted, [notifier] falls back
  /// to the initial [notifier] instance passed to this constructor.
  RiverpodNotifierBlocSignal(
    NotifierT notifier,
    super.container,
    super.listenable, {
    ProviderListenable<NotifierT>? notifierProvider,
    super.equals,
    super.options,
  })  : _fallbackNotifier = notifier,
        _notifierProvider = notifierProvider;

  /// Creates a [RiverpodNotifierBlocSignal] using a Riverpod [Ref].
  ///
  /// Automatically registers `ref.onDispose` to close this
  /// [RiverpodNotifierBlocSignal] when the [ref]'s scope is disposed.
  ///
  /// When [notifierProvider] is supplied, [notifier] resolves the live notifier
  /// dynamically from `ref.container` so `container.invalidate` never leaves a
  /// stale reference. When [notifierProvider] is omitted, [notifier] falls back
  /// to the initial [notifier] instance passed to this constructor.
  factory RiverpodNotifierBlocSignal.fromRef(
    NotifierT notifier,
    Ref ref,
    ProviderListenable<T> listenable, {
    ProviderListenable<NotifierT>? notifierProvider,
    bool Function(T previous, T current)? equals,
    SignalOptions<T>? options,
  }) {
    final bloc = RiverpodNotifierBlocSignal<NotifierT, T>(
      notifier,
      ref.container,
      listenable,
      notifierProvider: notifierProvider,
      equals: equals,
      options: options,
    );
    ref.onDispose(bloc.close);
    return bloc;
  }

  final NotifierT _fallbackNotifier;
  final ProviderListenable<NotifierT>? _notifierProvider;

  /// The underlying Riverpod notifier for dispatching mutations and actions.
  NotifierT get notifier => _notifierProvider != null
      ? _container.read(_notifierProvider)
      : _fallbackNotifier;
}

ProviderContainer _resolveContainer(Object refOrContainer) {
  if (refOrContainer is Ref) {
    return refOrContainer.container;
  } else if (refOrContainer is ProviderContainer) {
    return refOrContainer;
  } else {
    throw ArgumentError(
      'refOrContainer must be a Ref or ProviderContainer, '
      'but was ${refOrContainer.runtimeType}. '
      'If you are in a Flutter widget (WidgetRef), WidgetRef is not supported '
      'directly because it has no onDispose hook; pass '
      'ProviderScope.containerOf(context, listen: false) instead, or call '
      'toBlocSignal(ref) inside a provider.',
    );
  }
}

void _bindDispose(Object refOrContainer, void Function() dispose) {
  if (refOrContainer is Ref) {
    refOrContainer.onDispose(dispose);
  }
}

/// Extension methods on [$NotifierProvider] (including [NotifierProvider] and
/// `@riverpod` generated providers) for typed notifier access.
extension NotifierProviderBlocSignalX<NotifierT extends $Notifier<T>, T>
    on $NotifierProvider<NotifierT, T> {
  /// Adapts this [$NotifierProvider] into a [RiverpodNotifierBlocSignal]
  /// providing both reactive signal state consumption and typed access to
  /// [notifier].
  RiverpodNotifierBlocSignal<NotifierT, T> toBlocSignal(
    Object refOrContainer, {
    bool Function(T previous, T current)? equals,
    SignalOptions<T>? options,
  }) {
    final container = _resolveContainer(refOrContainer);
    final notifier = container.read(this.notifier);
    final bloc = RiverpodNotifierBlocSignal<NotifierT, T>(
      notifier,
      container,
      this,
      notifierProvider: this.notifier,
      equals: equals,
      options: options,
    );
    _bindDispose(refOrContainer, bloc.close);
    return bloc;
  }
}

/// Extension methods on [$AsyncNotifierProvider] (including
/// [AsyncNotifierProvider] and `@riverpod` generated providers) for typed
/// notifier access.
extension AsyncNotifierProviderBlocSignalX<NotifierT extends $AsyncNotifier<T>,
    T> on $AsyncNotifierProvider<NotifierT, T> {
  /// Adapts this [$AsyncNotifierProvider] into a [RiverpodNotifierBlocSignal]
  /// providing both reactive signal state consumption and typed access to
  /// [notifier].
  RiverpodNotifierBlocSignal<NotifierT, AsyncValue<T>> toBlocSignal(
    Object refOrContainer, {
    bool Function(AsyncValue<T> previous, AsyncValue<T> current)? equals,
    SignalOptions<AsyncValue<T>>? options,
  }) {
    final container = _resolveContainer(refOrContainer);
    final notifier = container.read(this.notifier);
    final bloc = RiverpodNotifierBlocSignal<NotifierT, AsyncValue<T>>(
      notifier,
      container,
      this,
      notifierProvider: this.notifier,
      equals: equals,
      options: options,
    );
    _bindDispose(refOrContainer, bloc.close);
    return bloc;
  }
}

/// Extension methods on [StateNotifierProvider] for typed notifier access.
extension StateNotifierProviderBlocSignalX<NotifierT extends StateNotifier<T>,
    T> on StateNotifierProvider<NotifierT, T> {
  /// Adapts this [StateNotifierProvider] into a [RiverpodNotifierBlocSignal]
  /// providing both reactive signal state consumption and typed access to
  /// [notifier].
  RiverpodNotifierBlocSignal<NotifierT, T> toBlocSignal(
    Object refOrContainer, {
    bool Function(T previous, T current)? equals,
    SignalOptions<T>? options,
  }) {
    final container = _resolveContainer(refOrContainer);
    final notifier = container.read(this.notifier);
    final bloc = RiverpodNotifierBlocSignal<NotifierT, T>(
      notifier,
      container,
      this,
      notifierProvider: this.notifier,
      equals: equals,
      options: options,
    );
    _bindDispose(refOrContainer, bloc.close);
    return bloc;
  }
}

/// Extension methods on [StateProvider] for typed notifier access.
extension StateProviderBlocSignalX<T> on StateProvider<T> {
  /// Adapts this [StateProvider] into a [RiverpodNotifierBlocSignal]
  /// providing both reactive signal state consumption and typed access to
  /// [StateController].
  RiverpodNotifierBlocSignal<StateController<T>, T> toBlocSignal(
    Object refOrContainer, {
    bool Function(T previous, T current)? equals,
    SignalOptions<T>? options,
  }) {
    final container = _resolveContainer(refOrContainer);
    final notifier = container.read(this.notifier);
    final bloc = RiverpodNotifierBlocSignal<StateController<T>, T>(
      notifier,
      container,
      this,
      notifierProvider: this.notifier,
      equals: equals,
      options: options,
    );
    _bindDispose(refOrContainer, bloc.close);
    return bloc;
  }
}

/// Extension methods on [$StreamNotifierProvider] (including
/// [StreamNotifierProvider] and `@riverpod` generated providers) for typed
/// notifier access.
extension StreamNotifierProviderBlocSignalX<
    NotifierT extends $StreamNotifier<T>,
    T> on $StreamNotifierProvider<NotifierT, T> {
  /// Adapts this [$StreamNotifierProvider] into a [RiverpodNotifierBlocSignal]
  /// providing both reactive signal state consumption and typed access to
  /// [notifier].
  RiverpodNotifierBlocSignal<NotifierT, AsyncValue<T>> toBlocSignal(
    Object refOrContainer, {
    bool Function(AsyncValue<T> previous, AsyncValue<T> current)? equals,
    SignalOptions<AsyncValue<T>>? options,
  }) {
    final container = _resolveContainer(refOrContainer);
    final notifier = container.read(this.notifier);
    final bloc = RiverpodNotifierBlocSignal<NotifierT, AsyncValue<T>>(
      notifier,
      container,
      this,
      notifierProvider: this.notifier,
      equals: equals,
      options: options,
    );
    _bindDispose(refOrContainer, bloc.close);
    return bloc;
  }
}

/// Extension methods on [ProviderListenable] for [BlocSignalBase] conversion.
extension ProviderListenableBlocSignalX<T> on ProviderListenable<T> {
  /// Adapts this Riverpod [ProviderListenable] into a [BlocSignalBase]
  /// container.
  ///
  /// The [refOrContainer] parameter must be either a [Ref] or a
  /// [ProviderContainer]. If a [Ref] is provided, `onDispose` is
  /// automatically registered to close the container when the provider is
  /// disposed.
  BlocSignalBase<T> toBlocSignal(
    Object refOrContainer, {
    bool Function(T previous, T current)? equals,
    SignalOptions<T>? options,
  }) {
    final container = _resolveContainer(refOrContainer);
    final bloc = RiverpodBlocSignal<T>(
      container,
      this,
      equals: equals,
      options: options,
    );
    _bindDispose(refOrContainer, bloc.close);
    return bloc;
  }
}

final Expando<Map<bool, NotifierProvider<dynamic, dynamic>>> _providerCache =
    Expando<Map<bool, NotifierProvider<dynamic, dynamic>>>();

/// A Riverpod [Notifier] that wraps an underlying [BlocSignalBase] and exposes
/// it via [bloc] (and [cubit]).
class BlocSignalNotifier<B extends BlocSignalBase<T>, T> extends Notifier<T> {
  /// Creates a [BlocSignalNotifier] wrapping [bloc].
  ///
  /// If [autoClose] is `true`, closing or disposing the Riverpod provider scope
  /// will also call `close()` on the underlying [bloc]. Defaults to `false`.
  BlocSignalNotifier(this.bloc, {this.autoClose = false});

  /// The underlying [BlocSignalBase] instance.
  final B bloc;

  /// Whether to close [bloc] when this notifier is disposed.
  final bool autoClose;

  /// Alias for [bloc] when wrapping a cubit container.
  B get cubit => bloc;

  @override
  T build() {
    var isInitial = true;
    final unsubscribe = bloc.state.subscribe((newValue) {
      if (isInitial) {
        isInitial = false;
        return;
      }
      state = newValue;
    });
    ref.onDispose(() {
      unsubscribe();
      if (autoClose) {
        _providerCache[bloc]?.remove(true);
        unawaited(bloc.close());
      }
    });
    return bloc.state.value;
  }

  @override
  bool updateShouldNotify(T previous, T next) {
    // Interop adapter delegates state equality checks to the wrapped container.
    return !bloc.equals(previous, next);
  }
}

/// Extension methods on [BlocSignalBase] for Riverpod provider conversion.
extension BlocSignalRiverpodX<B extends BlocSignalBase<T>, T> on B {
  /// Converts this [BlocSignalBase] into a Riverpod [NotifierProvider].
  ///
  /// Subscribes to `state` updates and automatically unbinds the subscription
  /// when the Riverpod provider is disposed via `ref.onDispose`.
  ///
  /// If [autoClose] is `true`, closing or disposing the Riverpod provider scope
  /// will also call `close()` on the underlying [BlocSignalBase]. Defaults to
  /// `false`.
  ///
  /// Multiple invocations on the same [BlocSignalBase] container with the same
  /// [autoClose] configuration return the identical cached [NotifierProvider]
  /// instance.
  ///
  /// The resulting provider's notifier exposes typed access to the underlying
  /// [BlocSignalNotifier.bloc] (and [BlocSignalNotifier.cubit]).
  NotifierProvider<BlocSignalNotifier<B, T>, T> toProvider({
    bool autoClose = false,
  }) {
    final cache =
        _providerCache[this] ??= <bool, NotifierProvider<dynamic, dynamic>>{};
    final existing = cache[autoClose];
    if (existing != null && !(autoClose && isClosed)) {
      return existing as NotifierProvider<BlocSignalNotifier<B, T>, T>;
    }
    final provider = NotifierProvider<BlocSignalNotifier<B, T>, T>(
      () => BlocSignalNotifier<B, T>(this, autoClose: autoClose),
    );
    cache[autoClose] = provider;
    return provider;
  }
}

/// Extension methods on Riverpod [AsyncValue] for Signals [AsyncState]
/// conversion.
extension AsyncValueToAsyncStateX<T> on AsyncValue<T> {
  /// Converts this Riverpod [AsyncValue] into a Signals [AsyncState].
  AsyncState<T> toAsyncState() {
    if (hasError) {
      if (isRefreshing) {
        return AsyncState<T>.errorRefreshing(error!, stackTrace);
      } else if (isReloading) {
        return AsyncState<T>.errorReloading(error!, stackTrace);
      } else {
        return AsyncState<T>.error(error!, stackTrace);
      }
    } else if (hasValue) {
      if (isRefreshing) {
        return AsyncState<T>.dataRefreshing(requireValue);
      } else if (isReloading) {
        return AsyncState<T>.dataReloading(requireValue);
      } else {
        return AsyncState<T>.data(requireValue);
      }
    } else {
      return AsyncState<T>.loading();
    }
  }
}

/// Extension methods on Signals [AsyncState] for Riverpod [AsyncValue]
/// conversion.
extension AsyncStateToAsyncValueX<T> on AsyncState<T> {
  /// Converts this Signals [AsyncState] into a Riverpod [AsyncValue].
  AsyncValue<T> toAsyncValue() {
    if (hasError) {
      final baseError = AsyncValue<T>.error(
        error!,
        stackTrace ?? StackTrace.empty,
      );
      if (isLoading) {
        // `copyWithPrevious` is marked `@internal` in Riverpod 3 but is the
        // canonical way to preserve refreshing/reloading flags with prior state.
        return AsyncValue<T>.loading().copyWithPrevious(
          baseError,
          isRefresh: isRefreshing,
        );
      }
      return baseError;
    } else if (hasValue) {
      final baseData = AsyncValue<T>.data(value as T);
      if (isLoading) {
        // `copyWithPrevious` is `@internal` in Riverpod 3; used here to
        // preserve refreshing/reloading flags when converting from `AsyncState`.
        return AsyncValue<T>.loading().copyWithPrevious(
          baseData,
          isRefresh: isRefreshing,
        );
      }
      return baseData;
    } else {
      return AsyncValue<T>.loading();
    }
  }
}
