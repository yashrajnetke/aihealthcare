import 'package:aihealthcare/hospital_resources.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const checked = 1800000000000;
Map<String, dynamic> report({int age = 1000}) => {
  'facilityId': 'facility_1', 'name': 'Test hospital', 'city': 'pune',
  'generalBeds': 5, 'icuBeds': 0, 'ventilators': 2,
  'reportedAtMs': checked - age, 'expiresAtMs': checked - age + resourceMaxAgeMs,
};

void main() {
  test('reject malformed counts and stale reports', () {
    expect(resourceCount('0'), 0);
    expect(resourceCount('-1'), isNull);
    expect(resourceCount('1.5'), isNull);
    expect(resourceCount('10001'), isNull);
    expect(HospitalReport.parse(report(), checked, 100).counts, [5, 0, 2]);
    expect(() => HospitalReport.parse(report(age: resourceMaxAgeMs), checked, 0), throwsFormatException);
    expect(() => HospitalReport.parse({...report(), 'icuBeds': '1'}, checked, 0), throwsFormatException);
  });
  testWidgets('patient can search city and distinguish unknown from zero counts', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(MaterialApp(home: HospitalResources(callOverride: (name, data) async {
      calls.add(name);
      expect(data, {'city': 'Pune'});
      return {'reports': [report()], 'checkedAtMs': checked, 'truncated': false};
    })));
    await tester.enterText(find.byType(TextField), 'Pune');
    await tester.tap(find.text('Check availability'));
    await tester.pumpAndSettle();
    expect(calls, ['listHospitalResourcesV1']);
    expect(find.text('Test hospital'), findsOneWidget);
    expect(find.text('ICU beds: 0'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('provider must load assignment and attest before publishing', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final calls = <String>[];
    await tester.pumpWidget(MaterialApp(home: HospitalResources(providerView: true,
      callOverride: (name, data) async {
        calls.add(name);
        if (name == 'getHospitalResourceAssignmentV1') {
          return {'facilityId': 'facility_1', 'name': 'Test hospital'};
        }
        expect(data, {'facilityId': 'facility_1', 'counts': {
          'generalBeds': 5, 'icuBeds': 0, 'ventilators': 2}, 'attest': true});
        return {'report': report(age: 0)};
      },
    )));
    await tester.tap(find.text('Load my authorized hospital'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '5');
    await tester.enterText(fields.at(1), '0');
    await tester.enterText(fields.at(2), '2');
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Publish availability')).onPressed, isNull);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish availability'));
    await tester.pumpAndSettle();
    expect(calls, ['getHospitalResourceAssignmentV1', 'publishHospitalResourcesV1']);
    expect(find.textContaining('Server accepted report'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
