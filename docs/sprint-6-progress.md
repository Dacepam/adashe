# Sprint 6 — Member Onboarding, Payments and Production Readiness

## Current status

Member onboarding implementation is in progress on `sprint/6-member-onboarding`.

### Implemented in source

- Private `Member_Invitation__c` object with member, email, token hash, expiry, status and redemption audit fields.
- Single-use invitation tokens stored only as SHA-256 hashes.
- Seven-day expiry and revocation of older pending invitations.
- Platform-admin-only invitation issuance and revocation.
- Member-record invitation admin LWC for issuing registration invitations.
- Registration LWC validates the invitation token and locks the email field to the invited address.
- Invitation-only registration LWC replacing the public self-registration form.
- Registration validation for token, expiry, status, exact email match, password confirmation and existing member linkage.
- External-user provisioning through Salesforce Site APIs.
- Linkage to `Member__c.User__c`; the site applies its configured least-privilege external-user profile. `Adashe_Wallet_User` is used as the profile-access checklist, not assigned from Guest User context.
- Unit tests for token handling and rejection paths.
- Setup and acceptance guidance in `docs/member-onboarding.md`.

### Not yet verified

- Salesforce deployment and Apex test results for this branch.
- Target-org custom metadata Account ID.
- External-user license and site self-registration profile.
- Guest User Profile Apex class access.
- External-profile permissions and license compatibility with the portal's required objects and Apex classes.
- End-to-end email invitation and successful portal registration.
- Cross-member and cross-group portal isolation using separate external users.

### Completion criteria

Sprint 6 onboarding is complete only after the code deploys, Apex tests pass, an invitation can be redeemed in the active Adashe site, the created User is linked to the correct Member, and member/admin data isolation passes using separate logins.

Payment gateway integration, webhook idempotency, final regression and production-readiness review remain subsequent Sprint 6 work.
