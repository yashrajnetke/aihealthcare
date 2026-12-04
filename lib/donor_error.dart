import 'dart:async';
import 'package:firebase_core/firebase_core.dart';

String donorFailure(Object error, String operation) {
  if (error is TimeoutException) return '$operation timed out. Check your internet connection and retry.';
  if (error is FirebaseException) {
    final reason = switch (error.code) {
      'permission-denied' => 'Firestore access denied. Ask the administrator to verify donor directory security rules and App Check settings.',
      'unauthenticated' => 'Your session is not authorized. Sign out and sign in again.',
      'failed-precondition' => 'Firestore configuration or query index may be missing. Ask the administrator to check the donor query.',
      'unavailable' || 'deadline-exceeded' => 'Firestore is temporarily unreachable. Check your connection and retry.',
      'resource-exhausted' => 'Service quota exceeded. Retry later.',
      'not-found' => 'The requested database resource could not be found. Ask the administrator to check the project configuration.',
      _ => 'Database operation failed. Retry or contact support.',
    };
    return '$operation: $reason';
  }
  return '$operation failed. Retry or contact support.';
}
