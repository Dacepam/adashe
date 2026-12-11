# Adashe member onboarding

## Design

Adashe's authoritative business identity remains `Member__c`. An Experience Cloud login is a Salesforce `User`; Salesforce also requires an external user to be connected to a `Contact` and an `Account`. The Account/Contact pair is platform identity infrastructure and does not replace the Adashe member model.

Registration is invitation-only:
1. An Adashe platform administrator issues an invitation for an existing `Member__c`.
2. The invitation is sent to the email stored on that member.
3. A cryptographically random token is sent once; only its SHA-256 hash is stored.
4. The invitation expires after seven days. A new invitation revokes older pending invitations for that member.
5. The registrant supplies the invitation code, exact invited email, name and password.
6. The server locks and validates the invitation and member, provisions the Experience Cloud user using the explicitly configured least-privilege external profile, links `Member__c.User__c`, and marks the invitation redeemed in one transaction.
7. Reuse, expiry, revoked invitations, email mismatch and already-linked members are rejected.

No member is created from public registration. No account is linked by matching a name alone.

## Administrator workflow

- Open an existing Adashe Member record.
- Add the `Adashe Member Invitation Admin` component to the Member Lightning Record Page and activate the page for the intended internal admin audience.
- A platform administrator with the `Adashe_Platform_Admin` custom permission uses **Send portal invitation**. The server sends the email and stores only the token hash.
- The member opens the emailed link. The registration page validates the token and locks the email field to the email bound to that invitation.

## Salesforce setup required after deployment

These settings are org-specific and must not be hard-coded into source control.

### 1. Create the technical portal account

- Create or designate one Salesforce Business Account for Adashe portal contacts (for example, `Adashe Portal Users`).
- Ensure the Account owner has a Salesforce role. Salesforce requires a role on the owner of an Account used for external users.
- Do not treat this Account as a savings group or member business record.

### 2. Configure the onboarding metadata

- Open Setup → Custom Metadata Types → Portal Onboarding Setting → Manage.
- Edit the `Default` record.
- Set `Portal Account ID` to the 18-character ID of the designated Account.
- Set `Portal Network ID` to the 18-character Network ID of the published Adashe Experience Cloud site (Setup → Digital Experiences → All Sites; open the site details or use the site's Network record ID).
- Set `Portal Profile ID` to the 18-character ID of the least-privilege external-user Profile selected for this site. Confirm that the profile's license is supported by the site and that the profile is enabled as a site member.
- Save.

The controller refuses registration if any of these IDs is absent or malformed. These values are deliberately blank in source because they differ by org. Invitation links use the configured Network ID because invitations are issued by internal administrators, where `Network.getNetworkId()` is null.

### 3. Configure Experience Cloud external-user provisioning

- Confirm the Adashe site is active and supports the selected external-user license.
- Confirm the selected external-user Profile is a member of the Adashe site and is the profile intended for self-registration.
- Confirm external-user licenses are available.
- Confirm the designated Account owner has a role.
- Confirm the org's email deliverability and Experience Cloud welcome/login settings.
- Confirm the Adashe site type supports `Site.createExternalUser`. Salesforce documents this method for sites associated with a Customer Portal; if the current LWR site's configuration does not meet that requirement, the provisioning implementation must be adapted before production.

Salesforce creates/uses the Contact associated with the configured Account as part of external-user provisioning. The code does not ask members to manage Contacts.

### 4. Grant Guest User Apex access

On the Adashe site's Guest User Profile, grant Apex class access to:
- `AdasheMemberOnboardingController`

Do not grant Guest User access to:
- `AdasheMemberInvitationService`
- `WalletController`
- `ContributionPaymentController`
- `CycleOperationsController`

The invitation service is internal-only and checks the `Adashe_Platform_Admin` custom permission. The public controller exposes only invitation validation and registration.

### 5. Configure the external-user profile's member access

Guest registration must not attempt to insert `PermissionSetAssignment`: Salesforce restricts access to that setup object to users with administrative permissions. Instead:

- Configure the site's selected external-user profile with the minimum member-facing object, field and Apex class access required by the portal.
- Use `Adashe_Wallet_User` as the access checklist: compare its Wallet, Ledger Entry and Member object/field permissions and Apex class access.
- Do not grant View All, Modify All, or platform-admin permissions to the member profile.
- Confirm the profile's license supports the required custom objects and Apex access.

The selected external-user profile is assigned during provisioning. The onboarding controller deliberately does not try to assign permission sets from the public Guest User context.

## Acceptance tests

1. A platform administrator can issue an invitation for a Member with an email and no linked User.
2. Issuing a new invitation revokes earlier pending invitations for that Member.
3. The invitation email is delivered and contains a single-use registration link.
4. A valid invitation and matching email create one Experience Cloud user.
5. The resulting User is linked to exactly the invited `Member__c` through `Member__c.User__c`.
6. The invitation becomes Redeemed and cannot be reused.
7. Expired, revoked, unknown and already-redeemed tokens are rejected.
8. An email mismatch is rejected.
9. A member already linked to a User cannot receive a second portal login.
10. A public visitor cannot issue or revoke invitations.
11. A registered member sees only their own Adashe records in the portal.

## Important implementation boundary

Apex unit tests cover token handling, authorization and rejection paths. Successful external-user provisioning depends on the target org's active Experience Cloud site, supported site type, license, self-registration profile, Account owner role, Guest User Apex access and configured Account/Profile IDs. That end-to-end path must be verified in the org after deployment.
