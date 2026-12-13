import 'dart:async';
import 'package:aihealthcare/auth_single_flight.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('duplicate Google requests share the same in-flight result', () async {
    final flight = AuthSingleFlight<bool>();
    final pending = Completer<bool>();
    var calls = 0;
    final first = flight.run(() { calls++; return pending.future; });
    final second = flight.run(() { calls++; return false; });
    expect(identical(first, second), isTrue);
    expect(calls, 1);
    pending.complete(true);
    expect(await first, isTrue);
    expect(await second, isTrue);
    expect(await flight.run(() { calls++; return false; }), isFalse);
    expect(calls, 2);
  });

  test('failed and synchronous initialization errors allow retry', () async {
    final init = AuthInitialization();
    var calls = 0;
    Future<void> fail() async { calls++; throw StateError('failed'); }
    final first = init.ensure(fail);
    final second = init.ensure(fail);
    await Future.wait([
      expectLater(first, throwsStateError),
      expectLater(second, throwsStateError),
    ]);
    expect(calls, 1);
    expect(init.ready, isFalse);
    await expectLater(init.ensure(() { throw StateError('sync'); }), throwsStateError);
    await init.ensure(() async { calls++; });
    await init.ensure(() async { calls++; });
    expect(calls, 2);
    expect(init.ready, isTrue);
  });
}
