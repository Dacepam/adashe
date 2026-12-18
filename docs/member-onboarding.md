# Adashe member onboarding

## Identity model

- `Member__c` remains the authoritative Adashe business identity.
- Salesforce `Account` is the shared technical account for Experience Cloud identities; it is not a savings group or member record.
- Each Adashe member has one Salesforce `Contact` under that Account.
- `Member__c.Contact__c` explicitly links the business member to that Contact.
- The external Experience Cloud `User` is created against that Contact. `Member__c.User__c` links the login back to the business member.
- Contributions, memberships, wallets, ledger entries, cycles and payouts continue to relate to `Member__c` and the existing Adashe objects. No financial records are moved to Account or Contact.

## Invitation and registration

1. A platform administrator with `Adashe_Platform_Admin` issues an invitation for an existing member.
2. A cryptographically random token is emailed; only its SHA-256 hash is stored.
3. Invitations expire after seven days. Issuing a new invitation revokes earlier pending invitations.
4. The registration page receives the token in the `code` query parameter. The member supplies their name and password; the invited email is resolved server-side and is read-only in the LWC.
5. The controller locks the Member and Invitation records, verifies token status, expiry, email equality and that no login is already linked.
6. It validates the configured Account/Profile IDs and confirms the Account owner has a Salesforce role.
7. It creates or reuses exactly one Contact under the configured Account, requiring the Contact email to match the invitation.
8. It creates the external User with that ContactId, sets the password, links both `Member__c.Contact__c` and `Member__c.User__c`, and redeems the invitation in the same transaction.
9. Reused, expired, revoked, unknown, mismatched and already-redeemed invitations are rejected. A Contact already associated with any Salesforce User cannot be reused.

The registration path does not call `Site.createExternalUser()`. Salesforce documents that API as valid only for a site associated with a Customer Portal. Adashe uses an LWR Experience Cloud site. The current implementation uses explicit Contact association and system-mode DML scoped to the single Member and validated single-use invitation; it does not rely on Salesforce guessing a Contact from an email address.

## Administrator workflow

- Open an existing Adashe Member record.
- Add `Adashe Member Invitation Admin` to the Member Lightning Record Page.
- A platform administrator sends the invitation from that record.
- The member follows the link and completes registration.

## Salesforce setup after deployment

These are target-org values and must not be committed as source metadata.

1. Create/designate one Business Account named, for example, `Adashe Portal Users`.
2. Assign the Account owner a Salesforce role. Salesforce requires a role for the owner of an Account used by external users.
3. In `Portal_Onboarding_Settings__mdt.Default`, set:
   - `Portal_Account_Id__c`: the 18-character Account ID.
   - `Portal_Network_Id__c`: the 18-character Network ID of the published Adashe LWR site (used to build invitation URLs).
   - `Portal_Profile_Id__c`: the 18-character ID of the least-privilege external-user Profile enabled as a member of the Adashe site.
4. Confirm the selected profile has the intended external-user license and member-facing object, field and Apex access. Do not grant View All, Modify All or platform-admin access.
5. Grant the Adashe site's Guest User Profile Apex access to `AdasheMemberOnboardingController` only. Do not expose the invitation service or member financial controllers to the guest user.
6. Confirm email deliverability and the Experience Cloud site's login/registration page settings.

The external-user insert and Contact operations use explicit `AccessLevel.SYSTEM_MODE` because the Guest User must not receive broad standing CRUD access to private Account, Contact, Member or Invitation records. The controller is tightly scoped: the visitor cannot supply a Member, Contact, Account, Profile or User ID; those are resolved from the one-time invitation and administrator-controlled metadata. Review this security boundary during deployment acceptance.

## Tests and acceptance

Apex tests cover token generation/hash, invalid/expired/redeemed tokens, email binding, contact creation/linkage, invitation redemption and invitation-issuance authorization. The test seam isolates org-specific external licensing; it does not prove a live external user can log in.

After deployment, verify:
- A real invitation email arrives and its URL opens the published LWR registration page.
- Registration creates one Contact under the configured Account.
- The Contact ID is written to `Member__c.Contact__c`.
- One external User is created with `User.ContactId` equal to that Contact ID.
- `Member__c.User__c` equals that User ID and the invitation is Redeemed.
- A second attempt with the same token is rejected.
- Two distinct external members cannot read each other's member, membership, contribution, wallet, ledger or payout data.
- Group admins are restricted to their own groups and platform admins retain authorized oversight.

Do not mark onboarding complete until those real-user acceptance checks pass.
