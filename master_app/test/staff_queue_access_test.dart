import 'dart:async';

import 'package:aihplus/staff_queue_access.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const interval = Duration(seconds: 30);
  const timeout = Duration(seconds: 6);

  testWidgets(
    'idle display closes while rechecking and stays closed on denial',
    (tester) async {
      final access = StaffQueueAccess(
        recheckEvery: interval,
        verifyTimeout: timeout,
      );
      final second = Completer<void>();
      var checks = 0;
      access.start(() async {
        checks++;
        if (checks > 1) await second.future;
      });
      expect(access.allowed, isFalse);
      await tester.pump();
      expect(access.allowed, isTrue);
      await tester.pump(interval);
      expect(checks, 2);
      expect(access.state, StaffQueueAccessState.checking);
      second.completeError(StateError('synthetic access denied'));
      await tester.pump();
      expect(access.state, StaffQueueAccessState.denied);
      await tester.pump(interval);
      expect(checks, 2);
      access.dispose();
    },
  );

  testWidgets(
    'background and account changes invalidate in-flight verification',
    (tester) async {
      final access = StaffQueueAccess(
        recheckEvery: interval,
        verifyTimeout: timeout,
      );
      final old = Completer<void>();
      access.start(() => old.future);
      access.suspend();
      old.complete();
      await tester.pump();
      expect(access.state, StaffQueueAccessState.inactive);
      await tester.pump(interval);
      expect(access.allowed, isFalse);
      access.start(() async {});
      await tester.pump();
      expect(access.allowed, isTrue);
      access.dispose();
    },
  );

  testWidgets(
    'network timeout denies display and late success cannot reopen it',
    (tester) async {
      final access = StaffQueueAccess(
        recheckEvery: interval,
        verifyTimeout: timeout,
      );
      final attempt = Completer<void>();
      access.start(() => attempt.future);
      await tester.pump(timeout);
      expect(access.state, StaffQueueAccessState.denied);
      attempt.complete();
      await tester.pump();
      expect(access.allowed, isFalse);
      access.dispose();
    },
  );
}
