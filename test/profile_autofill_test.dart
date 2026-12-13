import 'package:aihealthcare/profile_autofill.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('valid account suggestion fills missing details', () {
    expect(fillBlankProfileText('', '  Example Name  '), 'Example Name');
    expect(fillBlankProfileText('  ', 'Pune'), 'Pune');
  });
  test('preserve existing edits and reject invalid account data', () {
    expect(fillBlankProfileText('My edit', 'Other name'), 'My edit');
    expect(fillBlankProfileText('', null), '');
    expect(fillBlankProfileText('', 123), '');
    expect(fillBlankProfileText('', List.filled(101, 'a').join()), '');
    expect(validProfileText('  '), isNull);
    expect(validProfileText('Name\nOther'), isNull);
    expect(validProfileText('पुणे'), 'पुणे');
  });
}
