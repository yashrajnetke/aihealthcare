import 'package:aihealthcare/auth_gate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('credential and account-status failures have identical UI messages', () {
    for (final code in [
      'user-not-found',
      'wrong-password',
      'invalid-login-credentials',
      'invalid-credential',
      'user-disabled',
    ]) {
      expect(authFailureMessage(code), 'Check your email and password.');
    }
  });

  test('configuration and network errors remain actionable', () {
    expect(authFailureMessage('network-request-failed'),
        'Check your internet connection.');
    expect(authFailureMessage('invalid-api-key'),
        'Firebase API key is invalid.');
    expect(authFailureMessage('too-many-requests'),
        'Too many attempts. Try again later.');
    expect(authFailureMessage('unexpected-internal-error'),
        'Firebase rejected the request.');
  });
}
