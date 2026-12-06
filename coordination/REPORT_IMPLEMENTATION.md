# AI Health Care project report comparison

Comparison with the 114-page AI Health Care project report, particularly sections 3.1, 4.6 and 5.1–5.8. The existing Flutter app continues to use its Firestore collections and Firebase project.

| Report feature | Implementation on this branch |
| --- | --- |
| Authentication, user profiles, facility map and regional language help | Existing email/password and Google sign-in, profile editing, nearby facility map and Marathi, Hindi and English assistance. Phone OTP and full-screen translation are separate gaps. |
| Recipient blood request and emergency mode | Home → Send a blood request. Select a registered facility, group, units and urgency, review the details and confirm. A saved private draft can prefill the form. Nothing sends automatically from a draft. |
| Matching and emergency response | Invitations go to opted-in volunteers with matching city and group, a listing updated within seven days and no donation in the recorded previous 90 days. This is a coordination filter. The blood bank assesses medical suitability. A request lasts 24 hours. The server limits new requests and repeat invitations to 30-minute intervals. |
| Donor response and recipient feedback | Private live inbox, accept, decline or withdraw, recipient counts, elapsed time, closing and SMS fallback after three minutes. Counts measure in-app invitations and responses. They do not establish handset delivery. Each request considers up to 50 opt-ins, with a limited-search indicator. |
| FCM and scheduling | Explicit device opt-in, generic notifications, registration refresh, foreground notice and navigation on tap. Authorized facilities publish donation slots and confirm appointments. A scheduled job sends a reminder when a confirmed visit is approaching. |
| Donation history and recognition | Booking reference can be checked at the facility. The assigned provider attests a completed visit and blood group. Badges count verified donations at 1, 5 and 10. Self-reported history and its private logging milestones remain separate. |
| Personal safety and location | A verified user can share their latest GPS fix with one named account for up to 15 minutes. The app stops updating when the screen closes or backgrounds. The server restricts reads by identity and expiry. No public donor map or background tracking. |
| Gemini and administration | The existing Gemini callable provides multilingual general education. Assigned staff manage hospital blood requests and donation visits inside the app. The report's separate browser portal, opt-in proximity ranking, public-facing rewards/coins and multi-turn AI guidance are not in this change. |

## Deployment and acceptance

The existing staff collection for appointments is `appointmentProvidersV1`. An authorized donation provider additionally needs `donationFacilityId` pointing at an active `hospitalResourceFacilitiesV1` record with a canonical city and facility name. No production accounts or facilities are seeded by the app. Donor enrollment requires publishing a current directory listing and separately enabling invitations. Device notifications are optional for both recipients and donors.

Before live rollout, merge the two private feed read rules and the time-limited safety-sharing rule with the project's actual deployed rules. Deploy the added callables, Firestore triggers and scheduled job alongside existing functions. The standard Android workflow generates native Firebase resources at build time. End-to-end release acceptance requires the configured APK, two verified devices, a staff assignment, a real FCM receipt in foreground/background and a closed or expired location share. Emulator fixtures never contact patients or send real notifications. No response-time or clinical accuracy targets have been verified.
