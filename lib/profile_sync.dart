import 'profile_autofill.dart';

const profileGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

class ProfileConflict implements Exception {
  const ProfileConflict();
}

/// The baseline is the server snapshot, not a locally pending write.
/// Preserve unrelated fields and never overwrite a concurrently edited field.
class ProfileValues {
  ProfileValues(Map<String,dynamic> data)
      : raw = Map.unmodifiable({
        'displayName': data['displayName'],
        'city': data['city'],
        'bloodGroup': data['bloodGroup'],
      });
  final Map<String,dynamic> raw;
  String get name => validProfileText(raw['displayName']) ?? '';
  String get city => validProfileText(raw['city']) ?? '';
  String? get group => profileGroups.contains(raw['bloodGroup']) ? raw['bloodGroup'] as String : null;
  Map<String,dynamic> get normalized => {'displayName': name, 'city': city, 'bloodGroup': group};

  bool matchesDraft(String name, String city, String? group) =>
    this.name == name.trim() && this.city == city.trim() && this.group == group;

  bool sameServerValues(ProfileValues other) =>
    raw.keys.every((key) => raw[key] == other.raw[key]);

  Map<String,dynamic> changesAgainst(ProfileValues server, ProfileValues draft) {
    final updates = <String,dynamic>{};
    final before = normalized, desired = draft.normalized;
    for (final key in before.keys) {
      if (desired[key] == before[key]) continue;
      if (server.raw[key] != raw[key] && server.normalized[key] != desired[key]) {
        throw const ProfileConflict();
      }
      if (server.raw[key] != desired[key]) updates[key] = desired[key];
    }
    return updates;
  }
}
