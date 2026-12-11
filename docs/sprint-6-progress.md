# Sprint 6 — Member Onboarding, Payments and Production Readiness

## Current status

Member onboarding implementation is in progress on `sprint/6-member-onboarding`. Source changes are committed to the branch and remain in draft PR #62 pending Salesforce deployment and live acceptance.

### Implemented in source

- Private `Member_Invitation__c` object with member, email, token hash, expiry, status and redemption audit fields.
- Single-use invitation tokens stored only as SHA-256 hashes.
- Seven-day expiry and revocation of older pending invitations.
- Platform-admin-only invitation issuance and revocation.
- Member-record invitation admin LWC for issuing registration invitations.
- Invitation-only registration LWC replacing public self-registration.
- Registration LWC validates the invitation token and makes the invited email read-only.
- Registration validation for token, expiry, status, exact email match, password confirmation and existing member linkage.
- External-user provisioning through Salesforce Site APIs with explicit Account ID and external-user Profile ID configuration.
- Linkage to `Member__c.User__c`; no Guest-context PermissionSetAssignment is attempted.
- Unit tests for token handling, rejection paths and member linkage using a provisioning test seam.
- Setup and acceptance guidance in `docs/member-onboarding.md`.

### Org configuration still required

- Configure `Portal_Onboarding_Settings__mdt.Default` with the target org's 18-character portal Account ID, Experience Cloud Network ID and external-user Profile ID.
- Confirm the site's type supports `Site.createExternalUser`; Salesforce documents this API for sites associated with a Customer Portal. If the current site's configuration does not qualify, adapt the provisioning mechanism before live registration.
- Confirm the selected external-user license is available and the Profile is enabled as a member of the Adashe site.
- Confirm the portal Account owner has a Salesforce role.
- Grant Guest User Profile Apex access to `AdasheMemberOnboardingController` only.
- Configure least-privilege member object, field and Apex access on the external-user Profile.
- Configure the Member record Lightning page with the invitation admin component and confirm email deliverability.

### Not yet verified

- Salesforce deployment and Apex test results for this branch.
- Target-org onboarding metadata values and site provisioning compatibility.
- Guest User Profile Apex access and external-user Profile permissions.
- End-to-end invitation email delivery and successful portal registration.
- Cross-member and cross-group portal isolation using separate external users.

### Completion criteria

Sprint 6 onboarding is complete only after the code deploys, Apex tests pass, an invitation can be redeemed in the active Adashe site, the created User is linked to the correct Member, the invitation is marked redeemed and cannot be reused, and member/admin data isolation passes using separate logins.

Payment gateway integration, webhook idempotency, final regression and production-readiness review remain subsequent Sprint 6 work.
