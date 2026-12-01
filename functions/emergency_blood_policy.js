'use strict';

const BLOOD_GROUPS = Object.freeze(['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']);
const SEARCH_RADII_KM = Object.freeze([5, 10, 25, 50, 100]);
const URGENCIES = Object.freeze(['routine', 'urgent', 'critical']);

function validCoordinate(value, min, max) {
  return typeof value === 'number' && Number.isFinite(value) && value >= min && value <= max;
}

function normalizeEmergencyRequest(input) {
  if (!input || typeof input !== 'object' || Array.isArray(input) ||\n      Object.keys(input).some(key => !['hospital','city','contactNumber','bloodGroup','units','urgency','latitude','longitude'].includes(key))) return null;
  const hospital = typeof input.hospital === 'string' ? input.hospital.trim() : '';
  const city = typeof input.city === 'string' ? input.city.trim() : '';
  const phone = typeof input.contactNumber === 'string' ? input.contactNumber.replace(/[\s()-]/g, '') : '';
  const bloodGroup = input.bloodGroup;
  const units = input.units;
  const urgency = input.urgency;
  if (!hospital || hospital.length > 150 || !city || city.length > 100) return null;
  if (!/^\+?[0-9]{8,15}$/.test(phone)) return null;
  if (!BLOOD_GROUPS.includes(bloodGroup) || !Number.isSafeInteger(units) || units < 1 || units > 20) return null;
  if (!URGENCIES.includes(urgency)) return null;
  if (!validCoordinate(input.latitude, -90, 90) || !validCoordinate(input.longitude, -180, 180)) return null;
  return Object.freeze({hospital, city, contactNumber: phone, bloodGroup, units, urgency,
    latitude: input.latitude, longitude: input.longitude});
}

function distanceKm(a, b) {
  if (!a || !b || !validCoordinate(a.latitude, -90, 90) ||
      !validCoordinate(a.longitude, -180, 180) ||
      !validCoordinate(b.latitude, -90, 90) ||
      !validCoordinate(b.longitude, -180, 180)) return Infinity;
  const rad = degrees => degrees * Math.PI / 180;
  const dLat = rad(b.latitude - a.latitude);
  const dLon = rad(b.longitude - a.longitude);
  const lat1 = rad(a.latitude), lat2 = rad(b.latitude);
  const h = Math.sin(dLat / 2) ** 2 +
    Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLon / 2) ** 2;
  return 6371.0088 * 2 * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));
}

function donorsWithinRadius(request, donors, radiusKm, alreadyNotified = []) {
  if (!SEARCH_RADII_KM.includes(radiusKm) || !Array.isArray(donors)) return [];
  const seen = new Set(alreadyNotified);
  return donors.filter(donor => donor && typeof donor.uid === 'string' &&
    donor.uid !== request.requesterUid && !seen.has(donor.uid) &&
    donor.available === true && donor.verified === true &&
    donor.bloodGroup === request.bloodGroup &&
    distanceKm(request, donor) <= radiusKm)
    .sort((a, b) => distanceKm(request, a) - distanceKm(request, b));
}

function nextSearchRadius(currentRadiusKm) {
  const index = SEARCH_RADII_KM.indexOf(currentRadiusKm);
  return index < 0 || index === SEARCH_RADII_KM.length - 1 ? null : SEARCH_RADII_KM[index + 1];
}

function notificationDedupeKey(requestId, donorUid) {
  if (typeof requestId !== 'string' || !requestId || typeof donorUid !== 'string' || !donorUid) return null;
  return requestId + '__' + donorUid;
}

module.exports = {BLOOD_GROUPS, SEARCH_RADII_KM, URGENCIES, normalizeEmergencyRequest,
  distanceKm, donorsWithinRadius, nextSearchRadius, notificationDedupeKey};
