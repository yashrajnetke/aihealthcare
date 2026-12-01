import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/document_profile_parser.dart';

void main() {
  test('extracts labelled name and city, omits identity and medical data', () {
    final result = extractDocumentProfile('Full name: Example Person\nCity: Pune\nBlood group: O+\nID: 123456789012');
    expect(result.name, 'Example Person');
    expect(result.city, 'Pune');
  });
  test('handles labels on separate lines', () {
    final result = extractDocumentProfile('Name\nExample Person\nTown\nNashik');
    expect(result.name, 'Example Person');
    expect(result.city, 'Nashik');
  });
  test('rejects ambiguous and unlabelled personal information', () {
    expect(extractDocumentProfile('Name: Example Person\nName: Another Person').name, isNull);
    expect(extractDocumentProfile('Example Person\nPune\nO+').isEmpty, isTrue);
    expect(extractDocumentProfile('Name: 1234567890\nCity: 411001').isEmpty, isTrue);
    expect(extractDocumentProfile('Name: Government of India\nCity: Address').isEmpty, isTrue);
  });
}
