import 'package:aihealthcare/community_blood.dart';
import 'package:aihealthcare/donation_history.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'open, empty, limited, closed and expired requests do not claim delivery',
    () {
      final r = {
        'state': 'open',
        'expiresMs': 100,
        'matching': 'pending',
        'invited': 0,
        'accepted': 0,
        'declined': 0,
      };
      expect(bloodRequestProgress(r, 1), contains('Finding'));
      expect(
        bloodRequestProgress({...r, 'matching': 'finished'}, 1),
        contains('No matching'),
      );
      expect(
        bloodRequestProgress({
          ...r,
          'matching': 'limited',
          'invited': 3,
          'accepted': 1,
        }, 1),
        '3 invited · 1 accepted · 0 declined',
      );
      expect(bloodRequestProgress(r, 100), 'Expired');
      expect(
        bloodRequestProgress({...r, 'state': 'closed'}, 1),
        'Closed by requester',
      );
    },
  );
  test('verified donation badge milestones', () {
    expect(donationBadge(0), contains('No verified'));
    expect(donationBadge(4), 'First verified donation');
    expect(donationBadge(5), '5 verified donations');
    expect(donationBadge(11), '10 verified donations');
  });
}
