# Appointment service configuration (not deployed)

Only Firebase Admin operators may provision the new collections. Existing client rules deny unmatched paths, and all operations use callable functions with verified-account authentication. Review existing deployed rules for broad overlapping grants before deployment. Never grant clients direct writes to these collections.

- appointmentProvidersV1/{providerFirebaseUid}: {active: true} after independent provider identity/credential verification.
- appointmentSlotsV1/{slotId}: providerUid (same verified UID), providerName, facility, cityKey (trimmed lowercase), startMs (UTC epoch milliseconds, within next 90 days), state: available. Create only real non-overlapping clinic-approved slots; do not create demo rows in production. Registry/slot changes are administrator-managed; never overwrite reserved slots. The application checks active registry membership on search, request, and provider response.
- appointmentRequestsV1 and internalAppointmentQuotaV1 are server-managed only. Atomic transaction prevents two patients requesting one slot. Daily five-request limit. Cancellation and decline reopen a future slot; confirmation reserves it. Status is never inferred from UI.

Deploy only after emulator transaction/concurrency tests, review of deployed rules, and provider consent. No provider records, live appointments or production permissions changed by this implementation. Listings are limited to 100 candidate documents per city/account and do not guarantee completeness. Patient identifiers are not returned in provider list; operational identity/contact coordination and notification workflow remain pending.

Authorized assigned providers may withdraw a confirmed future appointment. The request becomes `providerCanceled` and its slot becomes `withdrawn`, not available for rebooking. Clinic staff must use approved patient contact procedures; no automated notification is sent. The patient can see the cancellation after refreshing. This requires deployment and transaction testing before live use.

Appointment state transitions now create private participant inbox events transactionally. `appointmentInboxV1/{uid}/events/{id}` remains server-only; callables list and mark read exclusively for the verified signed-in account. This is not push notification delivery. Verify deployed rules and emulator authorization before enabling live use.

Active reservation recovery is owner-only and returns the existing request only when the complete slot identity, provider, location, time and state still match. It performs no extra quota charge, write or notification. After cancellation/decline this is not a general idempotency key; refresh before creating a new request. Changed reservation details must be reconciled by authorized staff.
