import 'dart:async';

import 'package:flutter/foundation.dart';

enum StaffQueueAccessState { inactive, checking, allowed, denied }

/// A short-lived display gate, never an authorization grant. Verification must
/// use an operation the server already protects with the staff grant and MFA.
class StaffQueueAccess extends ChangeNotifier {
  StaffQueueAccess({
    this.recheckEvery = const Duration(seconds: 30),
    this.verifyTimeout = const Duration(seconds: 6),
  });

  final Duration recheckEvery;
  final Duration verifyTimeout;
  StaffQueueAccessState _state = StaffQueueAccessState.inactive;
  StaffQueueAccessState get state => _state;
  bool get allowed => _state == StaffQueueAccessState.allowed;
  Timer? _timer;
  int _generation = 0;

  void _set(StaffQueueAccessState value) {
    if (_state == value) return;
    _state = value;
    notifyListeners();
  }

  void start(Future<void> Function() verify) {
    _timer?.cancel();
    unawaited(_check(++_generation, verify));
  }

  Future<void> _check(int generation, Future<void> Function() verify) async {
    if (generation != _generation) return;
    _set(StaffQueueAccessState.checking);
    try {
      await Future<void>.sync(verify).timeout(verifyTimeout);
    } catch (_) {
      if (generation == _generation) _set(StaffQueueAccessState.denied);
      return;
    }
    if (generation != _generation) return;
    _timer = Timer(recheckEvery, () => unawaited(_check(generation, verify)));
    _set(StaffQueueAccessState.allowed);
  }

  void suspend() {
    _generation++;
    _timer?.cancel();
    _set(StaffQueueAccessState.inactive);
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    super.dispose();
  }
}
