import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

class HealthBackend {
  static Future<void> initialize() async {
    const key = String.fromEnvironment('FIREBASE_API_KEY');
    if (key.isEmpty) {
      throw StateError('Firebase configuration is missing');
    }
    if (Firebase.apps.any((app) => app.name == '[DEFAULT]')) {
      final existing = Firebase.app();
      if (existing.options.projectId != 'aihc-81ac1' ||
          existing.options.appId != '1:859147327696:android:3e36adf5f63d620772e6d5') {
        throw StateError('Unexpected Firebase project configuration');
      }
      return;
    }
    await Firebase.initializeApp(options: const FirebaseOptions(
      apiKey: key,
      appId: '1:859147327696:android:3e36adf5f63d620772e6d5',
      messagingSenderId: '859147327696',
      projectId: 'aihc-81ac1',
      storageBucket: 'aihc-81ac1.appspot.com',
    ));
  }
  Stream<User?> get session => FirebaseAuth.instance.authStateChanges();
  Future<UserCredential> login(String email, String password) =>
    FirebaseAuth.instance.signInWithEmailAndPassword(email: email.trim(), password: password);
  Future<UserCredential> register(String email, String password) =>
    FirebaseAuth.instance.createUserWithEmailAndPassword(email: email.trim(), password: password);
  Future<void> reset(String email) =>
    FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
  Future<void> logout() => FirebaseAuth.instance.signOut();
}
