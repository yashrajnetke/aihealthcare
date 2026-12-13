enum DonorCityState { maharashtra, bihar }

const _maharashtraKey = 'chhatrapati sambhajinagar';
const _biharKey = 'aurangabad, bihar';

String donorCityKey(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

bool validDonorCity(String value) {
  final key = donorCityKey(value);
  return key.isNotEmpty && key.length <= 100 &&
      !RegExp(r'[\x00-\x1f\x7f-\x9f\u2028\u2029\u202a-\u202e\u2066-\u2069]').hasMatch(value);
}

String _aliasKey(String value) =>
    donorCityKey(value).replaceAll(RegExp(r'\s*,\s*'), ', ');

bool requiresDonorCityState(String value) => _aliasKey(value) == 'aurangabad';

/// Never assign an unqualified old name to a state without confirmation.
String? resolvedDonorCityKey(String value, [DonorCityState? state]) {
  if (!validDonorCity(value)) return null;
  switch (_aliasKey(value)) {
    case 'aurangabad':
      return switch (state) {
        DonorCityState.maharashtra => _maharashtraKey,
        DonorCityState.bihar => _biharKey,
        null => null,
      };
    case 'aurangabad, maharashtra':
    case 'aurangabad maharashtra':
    case 'chhatrapati sambhajinagar, maharashtra':
    case 'chhatrapati sambhajinagar maharashtra':
    case _maharashtraKey:
      return _maharashtraKey;
    case 'aurangabad bihar':
    case _biharKey:
      return _biharKey;
    default:
      return donorCityKey(value);
  }
}
