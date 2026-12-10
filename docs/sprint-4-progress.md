# Sprint 4 – Experience Cloud Portal

## Sprint Objective

Build the Adashe Experience Cloud portal, providing member and administrator
interfaces while reusing the existing wallet, ledger, contribution, and
savings-group backend implemented in earlier sprints.

## Implementation Completed

### 1. Experience Cloud Site
- Enabled Salesforce Digital Experiences.
- Created the Adashe Experience Cloud site.
- Selected the Build Your Own (LWR) template.
- Configured the site URL:
  `https://orgfarm-cec7435f36-dev-ed.develop.my.site.com/adashe`
- Site remains in Preview and has not been published.

### 2. Portal Dashboard Backend
- Created `PortalDashboardController.cls`.
- Implemented member dashboard data retrieval.
- Implemented administrator dashboard data retrieval.
- Added the `Adashe_Portal_Dashboard` permission set.
- Assigned the permission set to the development user.

### 3. Member Portal Components
- Created `memberPortalDashboard` LWC.
- Integrated the existing `memberWalletView` component.
- Integrated the existing `memberContributionView` component.
- Exposed the relevant components for Experience Cloud pages.

### 4. Administrator Portal Components
- Created `adminPortalDashboard` LWC.
- Integrated the existing `adminWalletView` component.
- Administrator dashboard access is protected by the platform-admin
  permission check in Apex.

### 5. Experience Builder Configuration
- Configured the Member Home page with:
  - Member Portal Dashboard
  - Member Wallet View
  - Member Contribution View
- Created the Administration page.
- Added:
  - Admin Portal Dashboard
  - Admin Wallet View
- Configured portal navigation.

## Deployment Evidence

- Target org: `adashe-dev`
- Deployment ID: `0Affj00000cwxTFCAY`
- Deployment status: Succeeded
- Metadata components/bundles reported deployed: 5
- Apex tests during deployment: Skipped (`NoTestRun`).

## Apex Smoke Test

Executed anonymous Apex successfully for:

- `PortalDashboardController.getMemberDashboard()`
- `PortalDashboardController.getAdminDashboard()`

Both methods compiled and executed without exceptions.

Member dashboard returned:
- Member: Pyerat Pam
- Group count: 2
- Active cycle count: 2
- Outstanding contribution count: 3
- Outstanding amount: 30,000
- Upcoming payout count: 1

Administrator dashboard returned:
- Platform administrator: true
- Member count: 6
- Group count: 3
- Active group count: 3
- Active cycle count: 2

These results represent development-org test data, not production data.

## Git Checkpoint

- Branch: `sprint/4-experience-cloud-portal`
- Commit: `f48f578`
- Commit message: `Complete Sprint 4 portal dashboard implementation`
- Remote: `origin/sprint/4-experience-cloud-portal`
- Implementation commit was pushed successfully.
- Working tree was confirmed clean after the commit.


## Security Remediation Source Changes

The security remediation is committed to the Sprint 4 branch as source code:
- Dedicated Apex sharing reasons for a member's own Member record and a group administrator's group access.
- Member record shares are synchronized when Member records are inserted or their linked Salesforce User changes.
- Group membership shares and group administrator shares are reconciled independently.
- Direct Contribution object-read access has been removed from the member and portal dashboard permission sets. Member contribution retrieval is filtered to the authenticated user's linked Member through a server-side controller.
- Dashboard aggregate queries use scoped server-side queries so the UI can retrieve contribution totals without granting members direct Contribution object access.
- Tests cover Member record access, group administrator group scope, and same-group contribution filtering.

**Deployment status:** These source changes are committed to GitHub. They have not yet been deployed to `adashe-dev`; deployment and Apex tests remain outstanding. No security acceptance criteria are marked as passed yet.

## Outstanding Acceptance Tests

The following tasks remain before Sprint 4 can be considered fully accepted
and the portal ready for publication:

1. Verify that the Experience Builder page configuration persists and renders
   correctly after leaving and reopening Builder.
2. Test the Member Home page in portal preview.
3. Test the Administration page in portal preview.
4. Provision a separate Experience Cloud member user linked to an existing
   Member__c record.
5. Verify that a member can access only their own wallet, ledger,
   contributions, groups, and related records.
6. Verify that a member cannot retrieve administrator dashboard or wallet
   data.
7. Confirm administrator page and Apex access restrictions.
8. Publish the portal only after the required security and rendering tests pass.

## Sprint 4 Status

**Implementation:** Completed and deployed.

**Documentation:** Updated with security remediation source checkpoint.

**Acceptance testing:** Outstanding; Salesforce deployment and portal identity verification are required.

**Portal publication:** Not yet completed.

## Final Verification and Git Handoff — 10 December 2026

### Completed
- Experience Cloud portal implementation and publication.
- Member dashboard and admin dashboard implementation.
- Wallet and ledger portal controller access.
- Membership sharing and trigger security implementation.
- Apex controller coverage tests deployed successfully.

### Final Apex Verification
Focused test run: `707fj00001SP4Ht`

- Tests run: 6
- Passed: 6
- Failed: 0
- Pass rate: 100%
- Org-wide Apex coverage: 81%

Class coverage:
- PortalDashboardController: 96%
- WalletController: 75%
- MembershipSharingService: 100%
- MembershipTrigger: 100%
- MemberWalletTrigger: 100%

### Source Control
- Branch: `sprint/4-experience-cloud-portal`
- Final implementation commit: `7ed604c`
- Commit message: Complete Sprint 4 portal implementation and controller tests
- GitHub push: Successful
- Working tree after push: Clean

### Outstanding Acceptance Criteria
The following security acceptance tests remain open:
1. Verify Member A cannot access Member B's wallet, ledger, contributions or payouts.
2. Verify direct record access and Apex calls cannot bypass member isolation.
3. Verify group administrators can access only groups they administer.
4. Verify platform administrators retain authorized oversight.

Sprint 4 implementation and focused Apex verification are complete. Full portal security acceptance remains pending.
