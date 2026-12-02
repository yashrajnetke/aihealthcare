# Hospital blood coordination V1

This isolated callable factory uses the authorized staff/facility registry introduced by PR #40, and the existing donorAvailabilityV1 listing. It intentionally does not publish private patient drafts or transfer patient identity, contact details, or medical records.

- Authorized hospital staff create a hospital-approved component/group/unit requirement with a client-generated unique request ID and attestation. Retries with identical input reuse that ID. Requests expire after 24 hours.
- Verified donors with a recent self-reported listing can check open exact city/group requests and explicitly offer or withdraw. A listing is not evidence of eligibility or compatibility. An offer is not a confirmed donation, reservation, or emergency dispatch.
- Staff view aggregate volunteer offers; authorized hospital staff alone record actual confirmed unit counts or cancel. Fulfilment is not inferred from volunteer offers.
- Calls are bounded and rate limited. Direct Firestore client access to new server collections must remain denied.
- Patient-side tracking, verified contact/arrival workflow and push alerts are not implemented here. The existing private draft feature remains unchanged.
- Integration: callable exports, emulator CI matrix, and staff and donor screens are wired on this branch. Donor and provider actions require confirmation; ambiguous create retries preserve the request ID while the screen remains open. Before release, verify end-to-end tests, durable retry recovery, donor withdrawal after directory changes, authorized contact workflow, patient tracking, queries/indexes/cost/abuse controls, security rules and deployment with real authorized partners. No live clinical claims.
