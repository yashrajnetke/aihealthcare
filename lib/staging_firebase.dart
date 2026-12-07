import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

const aihcStaging = bool.fromEnvironment('AIHC_STAGING');

FirebaseOptions stagingFirebaseOptions() {
  const project = String.fromEnvironment('AIHC_STAGING_PROJECT_ID');
  const sender = String.fromEnvironment('AIHC_STAGING_SENDER_ID');
  const app = String.fromEnvironment('AIHC_STAGING_APP_ID');
  const key = String.fromEnvironment('AIHC_STAGING_API_KEY');
  if (!kDebugMode ||
      project == 'aihc-81ac1' ||
      project.startsWith('demo-') ||
      !RegExp(r'^[a-z][a-z0-9-]{4,28}[a-z0-9]$').hasMatch(project) ||
      !RegExp(r'^[0-9]+$').hasMatch(sender) ||
      !RegExp(r'^1:' + sender + r':android:[a-fA-F0-9]+$').hasMatch(app) ||
      key.trim().isEmpty) {
    throw StateError('Separate Firebase staging configuration is required');
  }
  return const FirebaseOptions(
    apiKey: key,
    appId: app,
    messagingSenderId: sender,
    projectId: project,
  );
}
