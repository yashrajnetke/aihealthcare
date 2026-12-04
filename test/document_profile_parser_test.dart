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
  test('missing OCR values do not import the next field label', () {
    final missingName = extractDocumentProfile('Name\nCity\nPune');
    expect(missingName.name, isNull);
    expect(missingName.city, 'Pune');
    final missingCity = extractDocumentProfile('City\nName\nExample Person');
    expect(missingCity.city, isNull);
    expect(missingCity.name, 'Example Person');
    for (final label in ['State', 'District', 'Country', 'Gender', 'DOB', 'Age', 'UID', 'Full name']) {
      expect(extractDocumentProfile('Name: $label').name, isNull, reason: label);
      expect(extractDocumentProfile('City\n$label').city, isNull, reason: label);
    }
    expect(extractDocumentProfile('Name: Example Person\nCity: New Town').city, 'New Town');
  });
}
