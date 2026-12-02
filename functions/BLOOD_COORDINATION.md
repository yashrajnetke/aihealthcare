# Hospital blood coordination V1

This isolated callable factory uses the authorized staff/facility registry introduced by PR #40, and the existing donorAvailabilityV1 listing. It intentionally does not publish private patient drafts or transfer patient identity, contact details, or medical records.

- Authorized hospital staff create a hospital-approved component/group/unit requirement with a client-generated unique request ID and attestation. Retries with identical input reuse that ID. Requests expire after 24 hours.
- Verified donors with a recent self-reported listing can check open exact city/group requests and explicitly offer or withdraw. A listing is not evidence of eligibility or compatibility. An offer is not a confirmed donation, reservation, or emergency dispatch.
- Staff view aggregate volunteer offers; authorized hospital staff alone record actual confirmed unit counts or cancel. Fulfilment is not inferred from volunteer offers.
- Calls are bounded and rate limited. Direct Firestore client access to new server collections must remain denied.
- Patient-side tracking, verified contact/arrival workflow and push alerts are not implemented here. The existing private draft feature remains unchanged.
- Integration gates: register the factory in functions/index.js after reconciling PR #40, add the new emulator suite to CI matrix, implement staff and donor screens with explicit consent and expiry, review queries/indexes/cost/abuse controls, verify security rules and deployment with real authorized partners. No live clinical claims.
