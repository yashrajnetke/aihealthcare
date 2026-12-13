import 'dart:async';
import 'package:aihealthcare/care_backend_safety.dart';
import 'package:aihealthcare/donor_city.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> row() => {
  'id': 'appointment_1', 'providerName': 'Clinic doctor', 'facility': 'City Clinic',
  'city': 'Pune', 'startMs': 1800000000000, 'state': 'requested',
};

void main() {
  testWidgets('Slow write reports pending, not failure, and never retries', (t) async {
    final pending = Completer<void>();
    var calls = 0, notices = 0;
    var completed = false;
    final operation = awaitCareWrite(() {
      calls++;
      return pending.future;
    }, onSlow: () => notices++).then((_) { completed = true; });
    await t.pump(const Duration(seconds: 12));
    expect(notices, 1);
    expect(calls, 1);
    expect(completed, isFalse);
    pending.complete();
    await t.pump();
    await operation;
    expect(completed, isTrue);
    await t.pump(const Duration(seconds: 30));
    expect(notices, 1);
  });

  testWidgets('Completed or rejected write cancels pending timer', (t) async {
    var notices = 0;
    final success = awaitCareWrite(() async => 1, onSlow: () => notices++);
    await t.pump();
    expect(await success, 1);
    final failure = awaitCareWrite<int>(() async => throw StateError('denied'),
      onSlow: () => notices++);
    final assertion = expectLater(failure, throwsStateError);
    await t.pump();
    await assertion;
    await t.pump(const Duration(seconds: 20));
    expect(notices, 0);
  });

  test('Appointment response validates rows, state, timestamps and identifiers', () {
    expect(validatedAppointmentRows([row()], slots: false), hasLength(1));
    expect(validatedAppointmentRows([{...row()}..remove('state')], slots: true), hasLength(1));
    for (final invalid in [
      {...row(), 'id': 'bad/id'},
      {...row(), 'state': 'unknown'},
      {...row(), 'startMs': double.nan},
      {...row(), 'startMs': double.infinity},
      {...row(), 'startMs': 1.5},
      {...row(), 'startMs': 8640000000000001},
      {...row(), 'city': ' '},
      {...row(), 'providerName': 'Name\nOther'},
      {...row(), 'kind': 'unexpected'},
    ]) {
      expect(() => validatedAppointmentRows([invalid], slots: false), throwsStateError);
    }
    expect(() => validatedAppointmentRows([row(), row()], slots: false), throwsStateError);
    expect(() => validatedAppointmentRows(List.generate(31, (_) => row()), slots: true), throwsStateError);
  });

  test('Retry delays are bounded and increase during service outages', () {
    expect([1, 2, 3, 4, 100].map((n) => appointmentRetryDelay(n).inSeconds),
      [15, 30, 60, 120, 120]);
  });

  test('Care input protects single-line fields without rejecting Marathi names', () {
    expect(validCareText('छत्रपती संभाजीनगर', 100), isTrue);
    expect(validDonorCity('Pune\nMumbai'), isFalse);
    expect(validCareText('Clinic\u202e', 100), isFalse);
    expect(validDonorCity('पुणे'), isTrue);
  });
}
