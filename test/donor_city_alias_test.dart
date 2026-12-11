import 'package:aihealthcare/donor_city.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Maharashtra old and new names resolve to one canonical city', () {
    final current = resolvedDonorCityKey(' Chhatrapati   Sambhajinagar ');
    expect(current, 'chhatrapati sambhajinagar');
    expect(resolvedDonorCityKey('Aurangabad', DonorCityState.maharashtra), current);
    expect(resolvedDonorCityKey('Aurangabad ,Maharashtra'), current);
    expect(resolvedDonorCityKey('Chhatrapati Sambhajinagar, Maharashtra'), current);
  });

  test('an old unqualified listing requires its owner to choose a state', () {
    expect(requiresDonorCityState('  AURANGABAD  '), isTrue);
    expect(resolvedDonorCityKey('Aurangabad'), isNull);
    expect(resolvedDonorCityKey('Aurangabad', DonorCityState.bihar),
        'aurangabad, bihar');
    expect(resolvedDonorCityKey('Aurangabad, Bihar'), 'aurangabad, bihar');
    expect(resolvedDonorCityKey('Pune'), 'pune');
  });

  test('B- exact-key selection excludes Bihar, B+, and ambiguous legacy rows', () {
    final key = resolvedDonorCityKey('Aurangabad', DonorCityState.maharashtra);
    const rows = [
      ('mh', 'chhatrapati sambhajinagar', 'B-'),
      ('bh', 'aurangabad, bihar', 'B-'),
      ('other-group', 'chhatrapati sambhajinagar', 'B+'),
      ('unconfirmed', 'aurangabad', 'B-'),
    ];
    expect(rows.where((r) => r.$2 == key && r.$3 == 'B-').map((r) => r.$1),
        ['mh']);
  });

  test('invalid raw city input is rejected before normalization', () {
    for (final value in [
      'Pu\u0000ne',
      'Pune\n',
      'New\tDelhi',
      'Pune\r',
      'Pune\u007f',
      'Pune\u0085',
      'Pune\u2028',
      'Pune\u2029',
      'Pune' + (' ' * 100),
    ]) {
      expect(validDonorCity(value), isFalse, reason: 'Rejected input');
      expect(resolvedDonorCityKey(value), isNull);
    }
    expect(resolvedDonorCityKey('Aurangabad\n', DonorCityState.maharashtra),
        isNull);
  });

  test('ordinary spaces and Unicode city names remain valid', () {
    expect(validDonorCity('  New   Delhi  '), isTrue);
    expect(resolvedDonorCityKey('  New   Delhi  '), 'new delhi');
    expect(resolvedDonorCityKey('पुणे'), 'पुणे');
    expect(validDonorCity('a' * 100), isTrue);
    expect(validDonorCity('a' * 101), isFalse);
    expect(validDonorCity('   '), isFalse);
  });
}
