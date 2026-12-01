import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/donation_history.dart';
void main() {
 test('Donation dates accept today and past but reject future and pre-1900', () {
 final today = DateTime(2026,12,1);
 expect(validDonationDate(today,today),isTrue);
 expect(validDonationDate(DateTime(2026,11,30),today),isTrue);
 expect(validDonationDate(DateTime(2026,12,2),today),isFalse);
 expect(validDonationDate(DateTime(1899,12,31),today),isFalse);
 });
}
