import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:bloc_signals/bloc_signals.dart';
import 'package:bloc_signals_hydrate/src/hydrated_storage.dart';
import 'package:meta/meta.dart';
import 'package:signals_core/signals_core.dart';

/// A mixin that provides state persistence and hydration capabilities for
/// [BlocSignalBase] containers.
mixin HydratedMixin<StateType> on BlocSignalBase<StateType> {
  /// The initial default state for this container when no persisted state
  /// exists.
  StateType get initialState;

  /// An optional unique identifier for this instance when multiple instances
  /// of the same class exist concurrently.
  String? get id => null;

  /// The prefix key used to scope this class in [HydratedStorage]. Defaults to
  /// `runtimeType.toString()`.
  ///
  /// **Production Minification Warning**: In release Flutter Web (`dart2js` /
  /// `dart2wasm`) or obfuscated builds, `runtimeType.toString()` is minified
  /// and can change across builds, causing persisted state to be orphaned or
  /// collide. Override [storagePrefix] with a stable string literal in
  /// production applications.
  String get storagePrefix => runtimeType.toString();

  /// The unique storage token key derived from [storagePrefix] and optional
  /// [id].
  ///
  /// [storagePrefix] is always percent-encoded via [Uri.encodeComponent] so
  /// keys with `id == null` cannot collide with encoded `prefix:id` tokens.
  /// When [id] is non-null, [id] is also percent-encoded and joined with `:`.
  String get storageToken => id != null
      ? '${Uri.encodeComponent(storagePrefix)}:${Uri.encodeComponent(id!)}'
      : Uri.encodeComponent(storagePrefix);

  /// An explicit [HydratedStorage] override instance for this container. If
  /// `null`, falls back to [HydratedStorage.storage].
  HydratedStorage? get storageOverride => null;

  /// An optional synchronous [HydratedCipher] used to encrypt payloads on
  /// write and decrypt/verify payloads on hydration.
  HydratedCipher? get cipher => null;

  /// An optional maximum UTF-8 byte length for the encoded payload written to
  /// storage.
  ///
  /// When non-null and the serialized (and optionally version-wrapped and
  /// encrypted) payload exceeds this limit, [persist] aborts the write before
  /// touching storage and reports a [FormatException] to [onError].
  int? get maxPayloadBytes => null;

  /// An optional schema version integer for persisted payloads.
  ///
  /// When non-null, persisted payloads are wrapped in a version envelope and
  /// older or legacy unversioned payloads are passed to [migrate] during
  /// hydration.
  int? get storageVersion => null;

  /// Migrates a persisted [json] payload from [fromVersion] to the current
  /// [storageVersion].
  ///
  /// Legacy unversioned payloads are passed with `fromVersion == 0`. Defaults
  /// to returning [json] unchanged.
  dynamic migrate(dynamic json, int fromVersion) => json;

  static const String _versionKey = '__bloc_signals_version__';
  static const String _dataKey = '__bloc_signals_data__';

  /// Resolves the active [HydratedStorage] instance.
  @protected
  HydratedStorage? get activeStorage =>
      storageOverride ?? HydratedStorage.storage;

  static const double _minInt64AsDouble = -9223372036854775808;
  static const double _maxInt64ExclusiveAsDouble = -_minInt64AsDouble;

  static int _strictToInt(dynamic value) {
    if (value is int) return value;
    if (value is double &&
        value.isFinite &&
        value.truncateToDouble() == value &&
        value >= _minInt64AsDouble &&
        value < _maxInt64ExclusiveAsDouble) {
      return value.toInt();
    }
    throw const FormatException('Expected an integer value.');
  }

  static int? _strictToNullableInt(dynamic value) =>
      value == null ? null : _strictToInt(value);

  StateType? _tryList<T>(
    List<dynamic> json,
    T Function(dynamic) convert,
  ) {
    try {
      final dynamic list = json.map(convert).toList();
      if (list is StateType) return list;
    } on Object catch (_) {}
    return null;
  }

  StateType? _tryMap<V>(
    Map<dynamic, dynamic> json,
    V Function(dynamic) convert,
  ) {
    try {
      final dynamic map = Map<String, V>.from(
        json.map((k, v) => MapEntry(k.toString(), convert(v))),
      );
      if (map is StateType) return map;
    } on Object catch (_) {}
    return null;
  }

  /// Converts stored JSON representation ([Object?]) back into [StateType].
  ///
  /// Accepts Maps, Lists, Strings, Numbers, Booleans, or null. Return `null` to
  /// fall back to initial state. Defaults to returning [json] directly if it
  /// is an instance of [StateType], or automatically casting collection types
  /// ([List], [Map]) when possible.
  StateType? fromJson(dynamic json) {
    if (json is StateType) {
      return json;
    }
    // Intentional `on Object catch` ladder (SCAR-TYPE-06 / SCAR-ERR-02):
    // primitive collection deserialization probes candidate element/value casts
    // (`as String`, `as num`) which throw `TypeError` (an `Error` subtype) on
    // mismatch before falling through to the next candidate type.
    if (json is List) {
      if (_tryList<dynamic>(json, (e) => e) case final list?) return list;
      if (_tryList<String?>(json, (e) => e as String?) case final list?) {
        return list;
      }
      if (_tryList<String>(json, (e) => e as String) case final list?) {
        return list;
      }
      if (_tryList<bool?>(json, (e) => e as bool?) case final list?) {
        return list;
      }
      if (_tryList<bool>(json, (e) => e as bool) case final list?) return list;
      if (_tryList<num?>(json, (e) => e as num?) case final list?) return list;
      if (_tryList<num>(json, (e) => e as num) case final list?) return list;
      if (_tryList<int?>(json, _strictToNullableInt) case final list?) {
        return list;
      }
      if (_tryList<int>(json, _strictToInt) case final list?) return list;
      if (_tryList<double?>(
        json,
        (e) => e == null ? null : (e as num).toDouble(),
      )
          case final list?) {
        return list;
      }
      if (_tryList<double>(json, (e) => (e as num).toDouble())
          case final list?) {
        return list;
      }
    }
    if (json is Map) {
      if (_tryMap<dynamic>(json, (v) => v) case final map?) return map;
      if (_tryMap<String?>(json, (v) => v as String?) case final map?) {
        return map;
      }
      if (_tryMap<String>(json, (v) => v as String) case final map?) return map;
      if (_tryMap<bool?>(json, (v) => v as bool?) case final map?) return map;
      if (_tryMap<bool>(json, (v) => v as bool) case final map?) return map;
      if (_tryMap<num?>(json, (v) => v as num?) case final map?) return map;
      if (_tryMap<num>(json, (v) => v as num) case final map?) return map;
      if (_tryMap<int?>(json, _strictToNullableInt) case final map?) return map;
      if (_tryMap<int>(json, _strictToInt) case final map?) return map;
      if (_tryMap<double?>(
        json,
        (v) => v == null ? null : (v as num).toDouble(),
      )
          case final map?) {
        return map;
      }
      if (_tryMap<double>(json, (v) => (v as num).toDouble()) case final map?) {
        return map;
      }
    }
    return null;
  }

  /// Converts current [state] into a JSON-encodable representation ([Object?]).
  ///
  /// Can return a Map, List, String, number, boolean, or null. Returning `null`
  /// will delete the key from storage. Defaults to returning [state] directly.
  dynamic toJson(StateType state) => state;

  /// Initializes hydration by loading stored state during constructor
  /// execution.
  ///
  /// Recoverable storage or deserialization [Exception] instances, non-[Error]
  /// platform objects (such as Web `DOMException`), and recoverable
  /// deserialization [Error] subtypes ([TypeError], [ArgumentError],
  /// [RangeError], [StateError], [UnsupportedError]) are caught and forwarded
  /// to [onError], falling back to [initial]. Fatal VM [Error] subtypes (such
  /// as [AssertionError], [OutOfMemoryError], and [StackOverflowError]) fail
  /// fast.
  @protected
  StateType initHydratedState(StateType initial) {
    final storage = activeStorage;
    if (storage == null) {
      onError(
        StateError(
          'HydratedStorage.storage must be initialized before creating '
          '$runtimeType or provide a storageOverride.',
        ),
        StackTrace.current,
      );
      return initial;
    }
    try {
      dynamic json = storage.read(storageToken);
      if (json != null) {
        final activeCipher = cipher;
        if (activeCipher != null) {
          json = activeCipher.decrypt(json);
        }
        final version = storageVersion;
        if (version != null) {
          if (json is Map &&
              json.containsKey(_versionKey) &&
              json.containsKey(_dataKey)) {
            final rawVersion = json[_versionKey];
            if (rawVersion is! int) {
              throw FormatException(
                'Invalid storage version type for $storageToken: '
                'expected int, got ${rawVersion.runtimeType}.',
              );
            }
            var data = json[_dataKey];
            if (rawVersion != version) {
              data = migrate(data, rawVersion);
            }
            json = data;
          } else {
            json = migrate(json, 0);
          }
        }
        final restored = fromJson(json);
        if (restored != null) {
          return restored;
        } else {
          onError(
            FormatException(
              'Failed to deserialize stored JSON for $storageToken into '
              '$StateType (payload type: ${json.runtimeType})',
            ),
            StackTrace.current,
          );
        }
      }
      // SCAR-ERR-02: Justified `on Object catch` at untrusted storage/JSON
      // deserialization boundary. Isolate recoverable exceptions, non-Error
      // platform objects (such as Web `DOMException`), and deserialization
      // Error subtypes (`TypeError`, `ArgumentError`/`RangeError`,
      // `StateError`, `UnsupportedError`) while rethrowing fatal VM errors.
    } on Object catch (error, stackTrace) {
      if (!_isRecoverableHydrationFailure(error)) {
        rethrow;
      }
      onError(error, stackTrace);
    }
    return initial;
  }

  static bool _isRecoverableHydrationFailure(Object error) =>
      error is Exception ||
      error is! Error ||
      error is TypeError ||
      error is ArgumentError ||
      error is StateError ||
      error is UnsupportedError;

  /// Persists [state] to [activeStorage].
  ///
  /// Serialization (`toJson`) and generation tagging run synchronously, while
  /// storage I/O is serialized through an internal [Mutex] so concurrent
  /// writes and [clear] calls execute in FIFO order. Any queued write whose
  /// generation has been superseded by a newer [persist] or [clear] call, or
  /// whose container has been closed, is skipped before touching storage.
  ///
  /// Recoverable serialization [Exception] instances in `toJson` and
  /// recoverable storage I/O [Exception] or non-[Error] platform objects (such
  /// as Web `QuotaExceededError` / `DOMException`) are forwarded to [onError],
  /// whereas Dart [Error] subtypes fail fast.
  @protected
  void persist(StateType state) {
    final storage = activeStorage;
    if (storage == null) {
      onError(
        StateError(
          'HydratedStorage.storage must be initialized before persisting '
          'state in $runtimeType.',
        ),
        StackTrace.current,
      );
      return;
    }
    final dynamic rawJson;
    try {
      rawJson = toJson(state);
    } on Exception catch (error, stackTrace) {
      onError(error, stackTrace);
      return;
    }
    dynamic payload = rawJson;
    if (payload != null) {
      final version = storageVersion;
      if (version != null) {
        payload = <String, dynamic>{
          _versionKey: version,
          _dataKey: payload,
        };
      }
      final activeCipher = cipher;
      if (activeCipher != null) {
        try {
          payload = activeCipher.encrypt(payload);
        } on Exception catch (error, stackTrace) {
          onError(error, stackTrace);
          return;
        }
      }
      final byteLimit = maxPayloadBytes;
      if (byteLimit != null) {
        final encoded = payload is String ? payload : jsonEncode(payload);
        final byteLength = utf8.encode(encoded).length;
        if (byteLength > byteLimit) {
          onError(
            FormatException(
              'Persisted payload for $storageToken exceeds maxPayloadBytes '
              '($byteLength > $byteLimit).',
            ),
            StackTrace.current,
          );
          return;
        }
      }
    }
    final targetGen = ++_storageGeneration;
    if (_storageMutex.tryAcquireSync()) {
      var handedOffToFuture = false;
      try {
        final result = payload != null
            ? storage.write(storageToken, payload)
            : storage.delete(storageToken);
        if (result is Future<dynamic>) {
          final future = result.then<void>(
            (_) {},
            onError: (Object error, StackTrace stackTrace) {
              if (error is Error) {
                Error.throwWithStackTrace(error, stackTrace);
              }
              onError(error, stackTrace);
            },
          ).whenComplete(_storageMutex.release);
          handedOffToFuture = true;
          unawaited(future);
        }
        // SCAR-ERR-02: Justified `on Object catch` at storage I/O boundary to
        // isolate `Exception` and non-`Error` platform objects (such as Web
        // `QuotaExceededError` / `DOMException`) while rethrowing Dart `Error`
        // instances.
      } on Object catch (error, stackTrace) {
        if (error is Error) rethrow;
        onError(error, stackTrace);
      } finally {
        if (!handedOffToFuture) {
          _storageMutex.release();
        }
      }
      return;
    }

    unawaited(
      _storageMutex.protect(() async {
        if (targetGen != _storageGeneration || isClosed) return;
        try {
          final result = payload != null
              ? storage.write(storageToken, payload)
              : storage.delete(storageToken);
          if (result is Future<dynamic>) {
            await result;
          }
          // SCAR-ERR-02: Justified `on Object catch` at storage I/O boundary to
          // isolate `Exception` and non-`Error` platform objects (such as Web
          // `QuotaExceededError` / `DOMException`) while rethrowing Dart `Error`
          // instances.
        } on Object catch (error, stackTrace) {
          if (error is Error) rethrow;
          onError(error, stackTrace);
        }
      }),
    );
  }

  /// Deletes stored state from storage and resets container state to
  /// [initialState].
  ///
  /// Advances the internal storage generation synchronously to invalidate any
  /// queued [persist] operations, then waits on the storage [Mutex] so any
  /// in-flight write completes before deleting [storageToken].
  ///
  /// Recoverable storage I/O [Exception] instances and non-[Error] platform
  /// objects (such as Web `DOMException`) are caught and forwarded to
  /// [onError], whereas Dart [Error] subtypes fail fast.
  Future<void> clear() async {
    ++_storageGeneration;
    final storage = activeStorage;
    if (storage != null) {
      await _storageMutex.protect(() async {
        try {
          final result = storage.delete(storageToken);
          if (result is Future<dynamic>) {
            await result;
          }
          // SCAR-ERR-02: Justified `on Object catch` at storage I/O boundary
          // to isolate `Exception` and non-`Error` platform objects (such as
          // Web `DOMException`) while rethrowing Dart `Error` instances.
        } on Object catch (error, stackTrace) {
          if (error is Error) rethrow;
          onError(error, stackTrace);
        }
      });
    }
    if (isClosed) return;
    batch(() {
      final Object self = this;
      if (self is ResettableContainer) {
        // Accessing protocol hook on host container.
        // ignore: invalid_use_of_protected_member
        self.onReset();
      } else {
        // 1.x fallback for bare BlocSignalBase subclasses without
        // ResettableContainer.
        // ignore: deprecated_member_use
        onReset();
      }
      _runWithoutHistory(() => super.emit(initialState));
    });
  }

  void _runWithoutHistory(void Function() action) {
    final Object self = this;
    if (self is HistorySuppressionHost) {
      // Accessing protocol hook on host container.
      // ignore: invalid_use_of_protected_member
      self.runWithoutHistory(action);
    } else {
      // 1.x fallback for bare BlocSignalBase subclasses without
      // HistorySuppressionHost.
      // ignore: deprecated_member_use
      runWithoutHistory(action);
    }
  }

  final _SyncFastPathMutex _storageMutex = _SyncFastPathMutex();
  int _storageGeneration = 0;
  bool _isHydrated = false;

  /// Whether [hydrate] has completed on this container.
  bool get isHydrated => _isHydrated;

  /// Restores persisted state from [activeStorage] into this container.
  ///
  /// Call [hydrate] in the constructor after initializing the signal state
  /// when mixing [HydratedMixin] directly into a [CubitSignalMixin] or
  /// [BlocSignalMixin] class. [HydratedCubitSignal] and
  /// [HydratedBlocSignal] invoke [hydrate] automatically in their
  /// constructors.
  ///
  /// ```dart
  /// class Counter with CubitSignalMixin<int>, HydratedMixin<int> {
  ///   Counter() {
  ///     initCubitSignal(initialState: initialState);
  ///     hydrate();
  ///   }
  ///
  ///   @override
  ///   int get initialState => 0;
  /// }
  /// ```
  void hydrate() {
    if (_isHydrated) return;
    _isHydrated = true;
    final restored = initHydratedState(initialState);
    if (!equals(stateValue, restored)) {
      _runWithoutHistory(() => super.emit(restored));
    }
  }

  @override
  void emit(StateType newState) {
    if (isClosed) return;
    final previousState = stateValue;
    super.emit(newState);
    if (!isClosed && !equals(previousState, stateValue)) {
      persist(stateValue);
    }
  }
}

/// A FIFO mutex that supports synchronous fast-path acquisition for
/// [HydratedMixin.persist] while serializing queued [HydratedMixin.persist] and
/// [HydratedMixin.clear] operations.
final class _SyncFastPathMutex {
  bool _locked = false;
  final Queue<Completer<void>> _waiters = Queue<Completer<void>>();

  bool tryAcquireSync() {
    if (_locked) return false;
    _locked = true;
    return true;
  }

  Future<void> acquire() {
    if (!_locked) {
      _locked = true;
      return Future<void>.value();
    }
    final completer = Completer<void>();
    _waiters.addLast(completer);
    return completer.future;
  }

  void release() {
    if (_waiters.isEmpty) {
      _locked = false;
    } else {
      _waiters.removeFirst().complete();
    }
  }

  Future<T> protect<T>(FutureOr<T> Function() action) async {
    await acquire();
    try {
      return await action();
    } finally {
      release();
    }
  }
}

/// A reactive [CubitSignal] container that automatically persists and restores
/// state across app restarts or container instantiation.
///
/// Example:
/// ```dart
/// class CounterCubit extends HydratedCubitSignal<int> {
///   CounterCubit() : super(initialState: 0);
///   void increment() => emit(stateValue + 1);
/// }
/// ```
abstract class HydratedCubitSignal<StateType> extends CubitSignal<StateType>
    with HydratedMixin<StateType> {
  /// Creates a [HydratedCubitSignal] with the specified [initialState].
  HydratedCubitSignal({
    required this.initialState,
    super.equals,
    super.options,
    this.id,
    HydratedStorage? storage,
  })  : _storageOverride = storage,
        super(initialState: initialState) {
    hydrate();
  }

  @override
  final StateType initialState;

  @override
  final String? id;

  final HydratedStorage? _storageOverride;

  @override
  HydratedStorage? get storageOverride => _storageOverride;
}

/// A reactive [BlocSignal] container that automatically persists and restores
/// state across app restarts or container instantiation.
///
/// Example:
/// ```dart
/// class CounterBloc extends HydratedBlocSignal<CounterEvent, int> {
///   CounterBloc() : super(initialState: 0) {
///     on<Increment>((event, emit) => emit(stateValue + 1));
///   }
/// }
/// ```
abstract class HydratedBlocSignal<Event, StateType>
    extends BlocSignal<Event, StateType> with HydratedMixin<StateType> {
  /// Creates a [HydratedBlocSignal] with the specified [initialState].
  HydratedBlocSignal({
    required this.initialState,
    super.equals,
    super.options,
    this.id,
    HydratedStorage? storage,
  })  : _storageOverride = storage,
        super(initialState: initialState) {
    hydrate();
  }

  @override
  final StateType initialState;

  @override
  final String? id;

  final HydratedStorage? _storageOverride;

  @override
  HydratedStorage? get storageOverride => _storageOverride;
}
