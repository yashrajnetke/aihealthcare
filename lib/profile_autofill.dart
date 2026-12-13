import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

String? validProfileText(Object? value, {int maxLength = 100}) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isNotEmpty && text.length <= maxLength &&
      !RegExp(r'[\x00-\x1f\x7f-\x9f\u2028\u2029\u202a-\u202e\u2066-\u2069]').hasMatch(value) ? text : null;
}

// Existing edits take precedence over account suggestions.
String fillBlankProfileText(String current, Object? suggested) =>
    current.trim().isNotEmpty ? current : validProfileText(suggested) ?? current;

Future<Map<String, dynamic>> readOwnProfile(String expectedUid) async {
  final auth = FirebaseAuth.instance;
  if (auth.currentUser?.uid != expectedUid) throw StateError('Session changed');
  final snapshot = await FirebaseFirestore.instance.collection('users').doc(expectedUid)
    .get(const GetOptions(source: Source.server));
  if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) throw StateError('Profile not confirmed by server');
  final data = snapshot.data() ?? <String, dynamic>{};
  if (auth.currentUser?.uid != expectedUid) throw StateError('Session changed');
  return data;
}
