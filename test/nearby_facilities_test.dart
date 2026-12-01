import 'package:aihealthcare/nearby_facilities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('approximate location is rounded before request', () {
    final area = approximatePoint(18.52145, 73.85678);
    expect(area.latitude, 18.52);
    expect(area.longitude, 73.86);
    expect(() => approximatePoint(91, 0), throwsArgumentError);
  });
  test('only mapped hospitals and blood banks within radius are accepted', () {
    final results = parseNearbyFacilities({'elements': [
      {'type':'node','id':1,'lat':18.52,'lon':73.86,'tags':{'amenity':'hospital','name':'Example hospital'}},
      {'type':'way','id':2,'center':{'lat':18.53,'lon':73.86},'tags':{'healthcare':'blood_bank','name':'Example bank'}},
      {'type':'node','id':3,'lat':19.0,'lon':73.86,'tags':{'amenity':'hospital'}},
      {'type':'node','id':4,'lat':18.52,'lon':73.86,'tags':{'amenity':'restaurant'}},
      {'type':'node','id':5,'lat':999,'lon':73.86,'tags':{'amenity':'hospital'}},
    ]}, const LatLng(18.52,73.86));
    expect(results.length, 2);
    expect(results.first.kind, FacilityKind.hospital);
    expect(results.last.kind, FacilityKind.bloodBank);
    expect(facilityDirections(results.last).queryParameters['destination'], '18.53,73.86');
  });
  test('incomplete or invalid responses are errors, not empty success', () {
    expect(() => parseNearbyFacilities({'remark':'timeout','elements':[]}, const LatLng(0,0)), throwsFormatException);
    expect(() => parseNearbyFacilities({}, const LatLng(0,0)), throwsFormatException);
  });
}
