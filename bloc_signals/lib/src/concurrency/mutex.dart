import 'dart:async';

/// An asynchronous mutual exclusion lock.
///
/// Ensures that only one async operation executes at a time within a protected
/// block, queueing subsequent invocations in FIFO order.
///
/// Example:
/// ```dart
/// final mutex = Mutex();
/// await mutex.protect(() async {
///   // Exclusive asynchronous critical section
/// });
/// ```
class Mutex {
  /// Creates a new [Mutex] lock.
  Mutex();

  Completer<void>? _current;

  /// Whether the lock is currently held by an active operation.
  bool get isLocked => _current != null;

  /// Executes [computation] exclusively under the mutex lock, running
  /// synchronously without microtask delay when the lock is uncontended and
  /// [computation] returns synchronously.
  ///
  /// If another computation is currently executing, this computation waits in
  /// FIFO order until prior computations complete and returns a [Future].
  ///
  /// ```dart
  /// final mutex = Mutex();
  /// final value = mutex.protectSync(() => 42);
  /// print(value); // 42 (synchronous when uncontended)
  /// ```
  FutureOr<T> protectSync<T>(FutureOr<T> Function() computation) {
    final previous = _current;
    final completer = Completer<void>();
    _current = completer;

    void release() {
      if (!completer.isCompleted) {
        completer.complete();
      }
      if (identical(_current, completer)) {
        _current = null;
      }
    }

    if (previous == null) {
      var isAsync = false;
      try {
        final result = computation();
        if (result is Future<T>) {
          isAsync = true;
          return result.whenComplete(release);
        }
        return result;
      } finally {
        if (!isAsync) {
          release();
        }
      }
    }

    return _protectQueued<T>(previous, computation, release);
  }

  Future<T> _protectQueued<T>(
    Completer<void> previous,
    FutureOr<T> Function() computation,
    void Function() release,
  ) async {
    try {
      await previous.future;
    } on Object catch (_) {
      // Intentional `on Object catch` (SCAR-ERR-02): a prior computation
      // failing with either `Exception` or `Error` must never permanently
      // deadlock the mutex queue for subsequent callers.
    }

    try {
      return await computation();
    } finally {
      release();
    }
  }

  /// Executes [computation] exclusively under the mutex lock.
  ///
  /// If another computation is currently executing, this computation will wait
  /// in line until prior computations complete.
  Future<T> protect<T>(FutureOr<T> Function() computation) {
    try {
      final result = protectSync<T>(computation);
      return result is Future<T> ? result : Future<T>.value(result);
      // Intentional on Object catch (SCAR-ERR-02): preserve async Future.error
      // rejection semantics for both Exception and Error sync throwables.
    } on Object catch (error, stackTrace) {
      return Future<T>.error(error, stackTrace);
    }
  }
}
