import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/donor_error.dart';

void main() {
  FirebaseException error(String code) => FirebaseException(plugin:'cloud_firestore',code:code,message:'private detail');
  test('permission failure is not reported as zero donors or a connection problem', () {
    final message = donorFailure(error('permission-denied'),'Donor search');
    expect(message,contains('Firestore access denied'));
    expect(message,isNot(contains('private detail')));
  });
  test('distinguishes authentication, missing configuration and network failure', () {
    expect(donorFailure(error('unauthenticated'),'Registration check'),contains('Sign out'));
    expect(donorFailure(error('failed-precondition'),'Donor search'),contains('query index'));
    expect(donorFailure(error('unavailable'),'Donor search'),contains('temporarily unreachable'));
    expect(donorFailure(TimeoutException('private detail'),'Registration check'),contains('timed out'));
  });
}
