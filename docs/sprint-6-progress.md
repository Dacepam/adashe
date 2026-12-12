# Sprint 6 — Member Onboarding, Payments and Final QA

## Current status

Implementation is in progress on `sprint/6-member-onboarding` and tracked by draft PR #62. This source update corrects the Experience Cloud provisioning path and makes the Account/Contact/Member identity relationship explicit. Salesforce deployment and live external-user acceptance remain pending.

## Implemented in source

- Invitation-only onboarding for existing `Member__c` records.
- SHA-256 token storage, seven-day expiry and revocation of earlier pending invitations.
- Platform-admin-only invitation issuance and revocation.
- Member invitation and registration LWCs.
- Explicit `Member__c.Contact__c` lookup to standard Contact.
- One shared technical portal Account; one Contact per member under that Account.
- External User created with the exact ContactId; Member links to both Contact and User.
- Validation of invitation token, expiry, status, exact email, duplicate active Contact user and existing Member login.
- Explicit system-mode DML for narrowly scoped Guest registration; no Guest permission-set assignment.
- Unit tests for token, rejection, contact-linkage and invitation-redemption paths.

## Provisioning design correction

The old implementation called `Site.createExternalUser()`. Salesforce documents this method as valid only for sites associated with a Customer Portal. Adashe is an LWR Experience Cloud site, so that call has been removed. The revised controller explicitly creates/reuses the Contact, creates the external User with `User.ContactId`, sets the password, and updates `Member__c.Contact__c` and `Member__c.User__c` in the same transaction. It no longer relies on email-based automatic Contact matching.

## Target-org configuration still required

- Create/designate the shared technical portal Account and ensure its owner has a Salesforce role.
- Populate `Portal_Onboarding_Settings__mdt.Default` with Account ID, Network ID and least-privilege external Profile ID.
- Confirm profile license/site membership and minimum member object/field/Apex access.
- Grant Guest User Apex access to `AdasheMemberOnboardingController` only.
- Confirm email deliverability and activate the Member invitation component on the Member record page.

## Verification status

- Repository source and metadata changes are committed in this branch.
- Salesforce CLI deployment and Apex test execution have not been run from the GitHub connection.
- Test coverage percentage is not claimed until org tests run.
- Real external registration, Contact/User association, login, and cross-member/cross-group isolation remain target-org acceptance tests.

## Remaining Sprint 6 work

1. Deploy the source and run all local tests in `adashe-dev`.
2. Correct any compile/test failures and commit the corrections to this branch.
3. Configure the portal Account, Network and external Profile.
4. Complete real invitation → registration → login acceptance using separate external members.
5. Complete member/admin isolation and remaining portal acceptance.
6. Finish simulated-payment acceptance, full regression and final documentation.
7. Defer real payment gateway integration and commercial production launch; they are outside the portfolio MVP scope.

Sprint 6 is not complete until deployment, tests, live onboarding and isolation acceptance pass.
