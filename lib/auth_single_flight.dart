import 'dart:async';

/// Coalesce duplicate native authentication operations without caching failures.
/// A second caller observes the same result rather than starting another dialog
/// or Firebase initialization. New attempts are allowed once it settles.
class AuthSingleFlight<T> {
  Future<T>? _pending;

  Future<T> run(FutureOr<T> Function() operation) {
    final pending = _pending;
    if (pending != null) return pending;
    final next = Future<T>.sync(operation).whenComplete(() => _pending = null);
    _pending = next;
    return next;
  }
}

/// Start platform initialization only once after success; retry on failure.
class AuthInitialization {
  final _flight = AuthSingleFlight<void>();
  bool _ready = false;

  bool get ready => _ready;

  Future<void> ensure(Future<void> Function() initialize) {
    if (_ready) return Future<void>.value();
    return _flight.run(() async {
      await initialize();
      _ready = true;
    });
  }
}
