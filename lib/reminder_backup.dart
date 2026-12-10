import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

abstract interface class ReminderBackup {
  bool get available;
  Future<DateTime?> read();
  Future<void> save(DateTime when);
  Future<void> remove();
}

/// One opt-in timestamp. The account guard is for UI/session safety; Firestore
/// rules independently enforce owner-only access and validate the document.
class FirestoreReminderBackup implements ReminderBackup {
  FirestoreReminderBackup(FirebaseAuth auth, FirebaseFirestore db)
    : _auth = auth,
      _db = db,
      _uid = auth.currentUser?.uid;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final String? _uid;
  static const _timeout = Duration(seconds: 12);

  @override
  bool get available {
    final user = _auth.currentUser;
    return _uid != null && user?.uid == _uid && user?.emailVerified == true;
  }

  void _checkSession() {
    if (!available) throw StateError('Verified reminder account required');
  }

  DocumentReference<Map<String, dynamic>> get _document {
    _checkSession();
    return _db
        .collection('users')
        .doc(_uid!)
        .collection('sparkReminderBackupV1')
        .doc('general');
  }

  @override
  Future<DateTime?> read() async {
    final snapshot = await _document
        .get(const GetOptions(source: Source.server))
        .timeout(_timeout);
    _checkSession();
    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) {
      throw StateError('Backup not confirmed by server');
    }
    if (!snapshot.exists) return null;
    final value = snapshot.data()?['scheduledAtUtc'];
    if (value is! Timestamp) throw StateError('Unrecognized reminder backup');
    return value.toDate().toLocal();
  }

  @override
  Future<void> save(DateTime when) async {
    final document = _document;
    await _db.runTransaction<void>(
      (transaction) async {
        await transaction.get(document);
        _checkSession();
        transaction.set(document, {
          'scheduledAtUtc': Timestamp.fromDate(when.toUtc()),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      },
      timeout: _timeout,
      maxAttempts: 3,
    );
    _checkSession();
  }

  @override
  Future<void> remove() async {
    final document = _document;
    await _db.runTransaction<void>(
      (transaction) async {
        final record = await transaction.get(document);
        _checkSession();
        if (record.exists) transaction.delete(document);
      },
      timeout: _timeout,
      maxAttempts: 3,
    );
    _checkSession();
  }
}
