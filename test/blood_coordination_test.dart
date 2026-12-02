import 'package:aihealthcare/blood_coordination.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('request identifiers are unique and unit input is bounded', () {
    final a = newBloodRequestId(), b = newBloodRequestId();
    expect(bloodId(a), isTrue);
    expect(a, isNot(b));
    expect(bloodUnits('1'), 1);
    expect(bloodUnits('20'), 20);
    for (final invalid in ['0','21','-1','1.5','']) {
      expect(bloodUnits(invalid), isNull);
    }
  });
  testWidgets('volunteer must confirm before sending an offer', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final calls = <String>[];
    var offered = false;
    final expires = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch;
    await tester.pumpWidget(MaterialApp(home: BloodCoordination(callOverride: (name,args) async {
      calls.add(name);
      if (name == 'respondHospitalBloodRequestV1') {
        expect(args, {'requestId':'test_req','action':'offer','consent':true});
        offered = true;
        return {'state':'offered'};
      }
      return {'requests':[{'requestId':'test_req','facilityName':'Test hospital','city':'pune',
        'bloodGroup':'O+','component':'redCells','units':2,'confirmedUnits':0,
        'expiresAtMs':expires,'response':offered?'offered':'none'}],'truncated':false};
    })));
    await tester.tap(find.text('Find matching requests'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Offer to volunteer'));
    await tester.pumpAndSettle();
    expect(calls, ['listEligibleHospitalBloodRequestsV1']);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Offer to volunteer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(calls, ['listEligibleHospitalBloodRequestsV1','respondHospitalBloodRequestV1','listEligibleHospitalBloodRequestsV1']);
    expect(find.text('Withdraw offer'), findsOneWidget);
  });
}
