import 'blood_push.dart';
import 'auth_single_flight.dart';
import 'package:firebase_core/firebase_core.dart';
import 'push_settings.dart';
import 'staging_firebase.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class HealthBackend {
  // Public OAuth client identifier from the existing Firebase Android config.
  // This is not a client secret or service-account credential.
  static const googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '859147327696-4gp2a2m8cm4npsl01nb4gbp5nfm6n1av.apps.googleusercontent.com',
  );
  static final _googleInitialization = AuthInitialization();
  static final _firebaseInitialization = AuthSingleFlight<void>();
  static final _googleSignIn = AuthSingleFlight<bool>();
  static final _signOut = AuthSingleFlight<void>();

  static Future<void> _initializeGoogle() =>
    _googleInitialization.ensure(() => GoogleSignIn.instance.initialize(
      serverClientId: googleServerClientId,
    ));

  Future<bool> loginWithGoogle() => _googleSignIn.run(_loginWithGoogle);

  Future<bool> _loginWithGoogle() async {
    if (aihcStaging) {
      throw FirebaseAuthException(code: 'staging-email-password-only');
    }
    await _initializeGoogle();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw FirebaseAuthException(code: 'missing-google-id-token');
      }
      final result = await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(idToken: token),
      );
      if (result.user == null) {
        throw FirebaseAuthException(code: 'missing-firebase-user');
      }
      return true;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }
  }

  static Future<void> initialize() => _firebaseInitialization.run(_initializeFirebase);

  static Future<void> _initializeFirebase() async {
    if (aihcStaging) {
      final staging = stagingFirebaseOptions();
      if (Firebase.apps.any((app) => app.name == '[DEFAULT]')) {
        final existing = Firebase.app().options;
        if (existing.projectId != staging.projectId ||
            existing.appId != staging.appId) {
          throw StateError('Unexpected Firebase staging project');
        }
        return;
      }
      await Firebase.initializeApp(options: staging);
      return;
    }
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
  Future<void> logout() => _signOut.run(_logout);

  Future<void> _logout() async {
    final auth = FirebaseAuth.instance;
    final owner=auth.currentUser?.uid;
    if(owner!=null){try{await BloodPush.detach(owner);}catch(_){/* Continue sign-out. */}}
    try { await PushPreferences.logoutCleanup(); } catch (_) { /* Never block Firebase sign-out on optional notification cleanup. */ }
    // An external account/session change must not sign out the new owner.
    if (auth.currentUser?.uid != owner) return;
    final googleUser = auth.currentUser?.providerData.any(
      (provider) => provider.providerId == 'google.com',
    ) ?? false;
    try {
      if (googleUser || _googleInitialization.ready) {
        await _initializeGoogle();
        await GoogleSignIn.instance.signOut();
      }
    } finally {
      // Always end the Firebase session, even if Google sign-out fails.
      if (auth.currentUser?.uid == owner) await auth.signOut();
    }
  }
}
