/// Canonical zone key used to track the active `CancellationToken` or
/// internal cancellation slot for cooperative cancellation in
/// `restartable()` event handlers.
final Object ambientZoneCancellationTokenKey = Object();
