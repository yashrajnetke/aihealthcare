'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {
  SEARCH_RADII_KM, normalizeEmergencyRequest, distanceKm,
  donorsWithinRadius, nextSearchRadius, notificationDedupeKey,
} = require('./emergency_blood_policy');

const request = {
  hospital: 'City Hospital', city: 'Pune', contactNumber: '+919876543210',
  bloodGroup: 'O+', units: 2, urgency: 'critical', latitude: 18.5204, longitude: 73.8567,
  requesterUid: 'patient-1',
};

test('emergency request accepts valid fields and normalizes phone spacing', () => {
  const result = normalizeEmergencyRequest({...request, contactNumber: '+91 98765-43210'});
  assert.equal(result.contactNumber, '+919876543210');
  assert.equal(result.bloodGroup, 'O+');
  assert.equal(result.units, 2);
});

test('emergency request rejects missing, malformed and unsafe medical/contact fields', () => {
  for (const patch of [
    {hospital: ''}, {city: 'x'.repeat(101)}, {contactNumber: '123'},
    {bloodGroup: 'unknown'}, {units: 0}, {units: 1.5}, {urgency: 'immediate'},
    {latitude: 91}, {longitude: NaN}, {patientName: 'unexpected'},
  ]) assert.equal(normalizeEmergencyRequest({...request, ...patch}), null);
});

test('distance calculation is bounded and rejects invalid coordinates', () => {
  assert.ok(distanceKm(request, {...request, latitude: 18.5204, longitude: 73.8567}) < 0.001);
  assert.ok(distanceKm(request, {...request, latitude: 18.6100, longitude: 73.8567}) > 9);
  assert.equal(distanceKm(request, {...request, latitude: 100}), Infinity);
});

test('donor matching requires exact group, availability, verification and radius', () => {
  const donors = [
    {uid: 'near', bloodGroup: 'O+', available: true, verified: true, latitude: 18.53, longitude: 73.8567},
    {uid: 'wrong-group', bloodGroup: 'A+', available: true, verified: true, latitude: 18.53, longitude: 73.8567},
    {uid: 'unavailable', bloodGroup: 'O+', available: false, verified: true, latitude: 18.53, longitude: 73.8567},
    {uid: 'unverified', bloodGroup: 'O+', available: true, verified: false, latitude: 18.53, longitude: 73.8567},
    {uid: 'far', bloodGroup: 'O+', available: true, verified: true, latitude: 19.5, longitude: 73.8567},
  ];
  assert.deepEqual(donorsWithinRadius(request, donors, 5).map(d => d.uid), ['near']);
  assert.deepEqual(donorsWithinRadius(request, donors, 5, ['near']), []);
});

test('search radius advances only through the required escalation ladder', () => {
  assert.deepEqual(SEARCH_RADII_KM, [5, 10, 25, 50, 100]);
  assert.equal(nextSearchRadius(5), 10);
  assert.equal(nextSearchRadius(10), 25);
  assert.equal(nextSearchRadius(25), 50);
  assert.equal(nextSearchRadius(50), 100);
  assert.equal(nextSearchRadius(100), null);
  assert.equal(nextSearchRadius(7), null);
});

test('notification dedupe key is stable and rejects empty identifiers', () => {
  assert.equal(notificationDedupeKey('req-1', 'donor-1'), 'req-1__donor-1');
  assert.equal(notificationDedupeKey('', 'donor-1'), null);
});
