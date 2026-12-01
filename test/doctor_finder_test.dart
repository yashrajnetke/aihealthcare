import 'package:aihealthcare/doctor_finder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('doctor search encodes locality and allowlisted specialty', () {
    final uri = doctorSearchUri('  Pune & Camp  ', 'General physician')!;
    expect(uri.scheme, 'https');
    expect(uri.host, 'www.google.com');
    expect(uri.path, '/maps/search/');
    expect(uri.queryParameters, {'api': '1', 'query': 'General physician in Pune & Camp'});
  });
  test('doctor search rejects unsupported specialty and invalid locality', () {
    expect(doctorSearchUri(' ', 'Dentist'), isNull);
    expect(doctorSearchUri(List.filled(101, 'x').join(), 'Dentist'), isNull);
    expect(doctorSearchUri('Pune', 'unexpected value'), isNull);
  });
}
