import 'dart:async';

/// A slow write may already be queued in Firestore. Show feedback without
/// treating it as failed, retrying it, or allowing another write to race it.
Future<T> awaitCareWrite<T>(Future<T> Function() operation, {
  required void Function() onSlow,
  Duration slowAfter = const Duration(seconds: 12),
}) async {
  final timer = Timer(slowAfter, onSlow);
  try {
    return await operation();
  } finally {
    timer.cancel();
  }
}

bool validCareText(String value, int max) =>
    value.trim().isNotEmpty && value.trim().length <= max &&
    !RegExp(r'[\x00-\x1f\x7f-\x9f\u2028\u2029\u202a-\u202e\u2066-\u2069]').hasMatch(value);

/// Malformed server rows must not become actionable appointment cards.
List<Map<String, dynamic>> validatedAppointmentRows(Object? value,
    {required bool slots}) {
  if (value is! List || value.length > (slots ? 30 : 100)) {
    throw StateError('Invalid appointment list');
  }
  final ids = <String>{};
  final result = <Map<String, dynamic>>[];
  for (final entry in value) {
    if (entry is! Map) throw StateError('Invalid appointment record');
    final row = Map<String, dynamic>.from(entry);
    final id = row['id'], start = row['startMs'];
    if (id is! String || !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id) ||
        !ids.add(id) || start is! num || !start.isFinite ||
        start <= 0 || start > 8640000000000000 || start != start.truncate() ||
        row['providerName'] is! String || !validCareText(row['providerName'] as String, 100) ||
        row['facility'] is! String || !validCareText(row['facility'] as String, 150) ||
        row['city'] is! String || !validCareText(row['city'] as String, 100) ||
        (row['kind'] != null && !['clinic', 'donation'].contains(row['kind'])) ||
        (!slots && !['requested', 'confirmed', 'declined', 'canceled',
          'providerCanceled', 'completed'].contains(row['state']))) {
      throw StateError('Invalid appointment record');
    }
    result.add(row);
  }
  return result;
}

Duration appointmentRetryDelay(int failures) => Duration(
  seconds: failures <= 1 ? 15 : failures == 2 ? 30 : failures == 3 ? 60 : 120);
