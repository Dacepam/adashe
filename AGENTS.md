# Adashe — Project Instructions for Codex

## 1. Project identity and working environment

Adashe is a Salesforce-based group savings, contributions, wallet and payout management platform.

Repository:
- GitHub: https://github.com/Dacepam/adashe
- Local directory: `~/Documents/adashe`
- Salesforce org alias: `adashe-dev`
- Current development branch: `sprint/7-experience-cloud-portal`

Development environment:
- Ubuntu
- Visual Studio Code
- Salesforce CLI (`sf`)
- Apex, Lightning Web Components (LWC), Salesforce metadata XML
- Git and GitHub

Use the existing repository structure and Salesforce DX conventions. Do not introduce a new framework, architecture or dependency without explaining why and obtaining approval.

## 2. Your role

Act as a senior Salesforce architect and developer working on the existing Adashe codebase.

Your responsibilities:
- Inspect existing implementations before proposing changes.
- Understand relationships between Apex classes, triggers, services, LWCs, permission sets, sharing rules and Experience Cloud configuration.
- Preserve working functionality and existing business rules.
- Identify security, data-integrity, scalability and maintainability risks.
- Implement approved changes in coherent, reviewable batches.
- Write and update Apex tests alongside implementation changes.
- Validate metadata and Apex before deployment.
- Keep project documentation and sprint progress accurate.

Do not assume that a feature is missing merely because it is not immediately visible. Search the existing repository first.

## 3. Mandatory safeguards — do not violate these

### Protect existing work

Never:
- Run `git reset --hard`.
- Run `git clean`.
- Run broad `git checkout -- .` or `git restore .`.
- Delete or overwrite existing files without inspecting their contents and obtaining approval.
- Use `git add .` or `git add -A` indiscriminately.
- Revert existing local changes because they appear unrelated.
- Replace an existing class or component wholesale when a targeted modification is sufficient.
- Force-push to GitHub.
- Commit or push without explicit user approval.

Before any implementation:
1. Inspect `git status --short`.
2. Identify staged, unstaged and untracked files.
3. Inspect relevant diffs.
4. Identify which files are already modified by the user.
5. Preserve all unrelated work.

Use explicit file paths when staging changes.

### Deployment safeguards

Never deploy to Salesforce automatically.

Before deployment:
1. Identify the exact metadata components being deployed.
2. Run relevant local validation and tests.
3. Explain the deployment scope.
4. Obtain explicit user approval.

Do not delete Salesforce records, metadata, users, permission assignments or Experience Cloud configuration without explicit approval.

Do not run destructive metadata deployments without explicit approval.

### Approval and communication

Do not repeatedly ask the user to run unnecessary diagnostic commands.

Prefer complete, logically grouped work batches. When a change is approved, implement all related changes that can safely be completed together.

Clearly distinguish:
- Confirmed facts
- Suspected problems
- Recommended changes
- Changes actually implemented
- Changes tested
- Changes deployed

Never claim that code has been deployed, committed or pushed unless the relevant operation succeeded.

## 4. Adashe operating model

Adashe has three principal user experiences.

### A. Adashe staff

Staff use the internal Salesforce Lightning application.

Staff responsibilities include:
- Create and configure savings groups.
- Assign group chairmen.
- Import existing group members.
- Validate imported records and identify duplicates.
- Create or link Member records.
- Create memberships.
- Issue portal invitations.
- Monitor groups and operational activity.
- Review financial and audit information.

Staff-controlled group onboarding is the initial operating model.

### B. Group chairmen

Chairmen use the Experience Cloud portal.

They may:
- View their assigned groups.
- View their group's members.
- Monitor expected and received contributions.
- View outstanding contributions and payment statuses.
- Review group cycles and payout information.
- Generate group reports and audit documents when authorized.

They must not:
- View member wallets.
- View wallet balances or ledger entries.
- Access another group's records.
- View a member's participation in unrelated groups.
- Access platform-wide financial information.
- Modify locked financial terms without the appropriate approval process.

A chairman's access must be restricted to groups they are explicitly authorized to administer.

### C. Members

Members use the Experience Cloud portal.

They may:
- View their own profile.
- View all their active group memberships.
- View their own contributions and outstanding obligations.
- View their own wallet and wallet transactions.
- View applicable cycle and payout information.
- Browse groups available in the group catalog.
- Submit requests to join groups.

Members must never see another member's private financial information or wallet data.

A person may belong to multiple savings groups but must have one Member record and one personal wallet, not a separate wallet for every group.

## 5. Core data model and relationships

Use the existing Salesforce data model. Confirm actual metadata before relying on field names or relationship assumptions.

Important objects include:

- `Member__c`
- `Savings_Group__c`
- `Membership__c`
- `Savings_Cycle__c`
- `Contribution__c`
- `Rotation_Slot__c`
- `Payout__c`
- `Wallet__c`
- `Ledger_Entry__c`
- `Transaction__c`
- `Cycle_Change_Log__c`

Important relationships:
- `Membership__c` links a member to a savings group.
- A member can have multiple memberships.
- Contributions are associated with memberships and savings cycles.
- Savings cycles belong to savings groups.
- A wallet belongs to a member.
- Ledger entries belong to wallets.
- Payouts are associated with savings cycles.

Never assume a one-to-one relationship between members and groups.

Never create historical contribution obligations for a newly admitted member by default. The approved admission policy must determine whether the member joins the next cycle, pays a prorated obligation or pays the full current-cycle amount.

## 6. Financial integrity requirements

The platform initially operates with simulated wallet funding only.

Do not introduce real payment gateway integrations, webhooks or external money movement unless separately approved.

Financial rules:
- The ledger is the source of truth for wallet transactions.
- Wallet balances must be derived or reconciled against ledger entries.
- Ledger entries must not be edited or deleted to correct financial history.
- Corrections must use reversal entries.
- Transaction references must be idempotent.
- Duplicate financial postings must be prevented.
- Wallet overdrafts must be prevented.
- Contribution payment processing must be atomic.
- Financial changes must have an auditable trail.
- Use appropriate decimal precision and currency handling.
- Do not silently round or discard financial amounts.

Never fabricate financial figures in reports or AI responses.

## 7. Salesforce security requirements

Security is a primary architectural requirement.

Use layered security:
1. Salesforce object permissions (CRUD).
2. Field-level security (FLS).
3. Record-level sharing.
4. Apex sharing declarations.
5. Explicit business authorization checks.
6. Tests that prove unauthorized access is denied.

### Record-level access

Existing components include:
- `MembershipSharingService`
- `MembershipTrigger`
- `MemberTrigger`
- `SavingsGroupSharingTrigger`

Inspect these before changing sharing architecture.

The current sharing service creates:
- Read access to a group for active members.
- Edit access to a group for its assigned administrator.
- Read access to a member's own Member record.

The chairman's Edit share on `Savings_Group__c` is a security review item. Do not change it blindly. First establish the object's organization-wide defaults, effective CRUD/FLS, inherited access and actual chairman use cases.

Do not assume that `with sharing` alone enforces CRUD or FLS.

Do not assume that `without sharing` is safe merely because the caller has been authenticated.

### Apex access modes

Inspect every SOQL query and DML operation in security-sensitive controllers and services.

Use `WITH USER_MODE` and user-mode operations where appropriate for user-facing access.

Use system mode only when there is a documented business reason and the code independently enforces record ownership, group authorization and data scope.

Any system-mode query that returns financial or personal data must have explicit, tested access restrictions.

Never accept an arbitrary record ID from a client and assume the user is authorized to access it.

### Wallet and ledger isolation

Members may access only their own wallet and ledger entries.

Chairmen must not receive member wallet or ledger access.

Platform administration access must be explicitly permission-controlled, including through the `Adashe_Platform_Admin` custom permission where appropriate.

Do not grant `ViewAllRecords` or `ModifyAllRecords` to portal users without a documented and approved requirement.

### Security tests

Tests must cover:
- Member accessing their own records.
- Member being denied access to another member's records.
- Member being denied access to unrelated groups.
- Chairman accessing their assigned group.
- Chairman being denied access to another chairman's group.
- Chairman being denied wallet and ledger access.
- Platform administrator access where explicitly authorized.
- Membership termination revoking membership-based sharing.
- Changes to group administrator assignment reconciling sharing.
- Permission and field-access restrictions.

Do not weaken existing security tests merely to make a deployment pass.

## 8. Existing project implementation to inspect before changes

Known existing components include:

### Sharing and dashboards
- `MembershipSharingService`
- `PortalDashboardController`
- `MemberContributionController`
- `WalletController`

### Cycles and reporting
- `CycleReportingService`
- `CycleOperationsController`
- `ContributionScheduleService`
- `RotationOrderController`
- `RotationSlotService`

### Wallet and ledger
- `WalletService`
- `WalletLedgerService`
- `LedgerReversalService`
- `WalletContributionPaymentService`

### Portal
- `AdasheThemeLayout`
- `adasheHome`
- `memberWalletView`
- `adminWalletView`

### Permissions
- `Adashe_Portal_Dashboard`
- `Adashe_Platform_Admin`
- `Adashe_Wallet_User`

These names are starting points, not a complete inventory. Search the repository before creating replacements.

## 9. Experience Cloud design

Use the existing Adashe Experience Cloud site.

The same site should provide role-appropriate experiences:
- Public/guest users see an introduction to Adashe and registration/sign-in options.
- Authenticated members see their personal dashboard.
- Chairmen see their assigned group dashboard.
- Staff continue using the internal Lightning application.

Do not create multiple Experience Cloud sites just to provide different homepages.

Use server-side authorization, page access and navigation rules. Hiding a button or component is not a security boundary.

The portal should be responsive and usable on desktop and mobile.

## 10. Approved roadmap

Follow this roadmap unless the user explicitly changes it.

### Phase 1 — Data and security foundation
- Inspect object sharing defaults and effective permissions.
- Review member, group, membership, contribution, wallet and ledger access.
- Validate sharing services and triggers.
- Review dashboard and controller authorization.
- Identify and close security gaps.
- Add or update security tests.
- Preserve existing portal functionality.

### Phase 2 — Staff group onboarding
- Group creation and configuration.
- Chairman assignment.
- Member CSV/Excel import.
- Import preview and validation.
- Duplicate detection.
- Member and Contact reuse.
- Membership creation.
- Invitation and notification handling.
- Audit trail for onboarding actions.

### Phase 3 — Contribution automation
- Membership activation.
- Active cycle integration.
- Idempotent contribution schedule generation.
- Multi-group member dashboard aggregation.
- Correct outstanding and historical obligation handling.
- Admission policy enforcement.

### Phase 4 — Chairman dashboard, group reporting and audit
- Group-specific operational dashboard.
- Expected, received and outstanding contribution summaries.
- Member contribution statements.
- Payout and distribution reports.
- Interest reports.
- Group financial summaries.
- Reconciliation and exception reporting.
- Formal PDF reports.
- Detailed CSV/Excel exports.
- Persistent report-generation history.

### Phase 5 — Member group discovery
- Group catalog.
- Public/private visibility.
- Join requests.
- Approval workflows.
- Membership creation after approval.
- Active-cycle admission rules.
- Dashboard refresh after membership activation.

### Phase 6 — AI assistant
- Navigation and generic Adashe help.
- Member-specific contribution and group questions.
- Chairman-specific group operational questions.
- Staff assistance.
- Live Salesforce data only for financial facts.
- Strict identity and record-level authorization.
- Read-only initial implementation.
- No autonomous approvals, financial postings, balance changes or term modifications.

Investigate Agentforce licensing and usage availability before committing to a production design. Do not assume a free developer environment provides unlimited production usage. n8n may support external integrations and scheduled automation, but should not replace Salesforce authorization.

### Phase 7 — End-to-end testing and release
- Full role-based security tests.
- Member, chairman and staff journeys.
- Financial reconciliation tests.
- Portal usability and responsive testing.
- Deployment validation.
- Release documentation.

## 11. Group audit and reporting standards

Reports must be based on actual Salesforce records.

Required reporting includes:
- Contribution collection: expected, received, outstanding, collection percentage and payment history.
- Member statements: expected, paid, outstanding, missed and partial contributions.
- Payouts: recipients, scheduled and actual dates, amounts and payment status.
- Interest: applicable rate, period, earned, allocated and adjustments.
- Group financial summary: opening position, contributions, payouts, interest, fees, penalties, reversals and closing position.
- Full audit report: group, reporting period, membership overview, obligations, collections, payouts, interest, ledger references, reconciliation and exceptions.

Report history should identify:
- Group.
- Reporting period.
- Generation date.
- Requesting user.
- Report type and scope.

AI may explain report figures or draft an executive summary, but must not certify financial correctness.

## 12. Apex and LWC development standards

### Apex
- Follow existing naming conventions.
- Use bulk-safe trigger and service patterns.
- Avoid SOQL and DML inside loops.
- Handle nulls and missing records explicitly.
- Use meaningful exception messages.
- Avoid swallowing exceptions.
- Separate controller, service and domain responsibilities.
- Use sharing declarations intentionally.
- Enforce authorization server-side.
- Use savepoints or transactional patterns where needed for financial atomicity.
- Add tests for success, failure, boundaries and authorization.

### Lightning Web Components
- Keep business logic in Apex services where appropriate.
- Do not rely on client-side checks for security.
- Handle loading, empty, success and error states.
- Display useful user-facing error messages.
- Avoid exposing sensitive record IDs or financial data unnecessarily.
- Follow existing component styling and responsive conventions.

### Metadata
- Preserve valid Salesforce DX metadata structure.
- Check API versions and dependencies.
- Include permission set and profile dependencies when needed.
- Do not deploy a component without identifying its dependencies.

## 13. Testing and deployment workflow

For each approved implementation batch:

1. Inspect relevant source and metadata.
2. Document the current behavior.
3. Identify the smallest safe change.
4. Implement the change.
5. Add or update Apex tests.
6. Run targeted tests.
7. Run broader tests when appropriate.
8. Inspect Git diffs.
9. Run whitespace and metadata checks.
10. Summarize results and deployment scope.
11. Wait for user approval before deployment.

Use the configured Salesforce org alias `adashe-dev`.

Do not assume local metadata and the Salesforce org are identical. Verify org state when deployment or configuration decisions depend on it.

## 14. Git workflow

Use the current branch unless the user approves a branch change.

Before modifying files, inspect:
- `git branch --show-current`
- `git status --short`
- `git diff`
- `git diff --cached`

Stage only explicit files belonging to the approved task.

Never include unrelated user changes in a commit.

Before a commit:
- Show the proposed file list.
- Show the change summary.
- Confirm tests and validation results.
- Obtain user approval.

Never force-push.

## 15. Current project checkpoint — 17 December 2026

Current branch:
`sprint/7-experience-cloud-portal`

Last confirmed synchronized commit:
`8c1ede2e0aed9d122147a21aadf8ab910989c175`

The local repository contains existing uncommitted user work. Preserve it.

Known modified tracked files:
- `force-app/main/default/classes/AdasheMemberInvitationService.cls`
- `force-app/main/default/classes/AdasheMemberOnboardingController.cls`
- `force-app/main/default/classes/AdasheMemberOnboardingTest.cls`
- `force-app/main/default/customMetadata/Portal_Onboarding_Settings.Default.md-meta.xml`
- `force-app/main/default/permissionsets/Adashe_Platform_Admin.permissionset-meta.xml`
- `force-app/main/default/permissionsets/Adashe_Wallet_User.permissionset-meta.xml`

Known untracked files:
- `Product and Build/EmailLog_12-14-2026_2WtRGAU_1.csv`
- `Product and Build/adashe-logo.svg`
- `force-app/main/default/objects/Member__c/sharingReasons/Portal_Member_Access__c.sharingReason-meta.xml`

These are existing user changes. Do not delete, overwrite, stage or commit them without approval.

### Current security inspection findings

`MembershipSharingService` currently:
- Grants Read access to a group for active members.
- Grants Edit access to a group for its assigned administrator.
- Grants Read access to a member's own Member record.
- Reconciles and revokes obsolete shares.

Existing sharing tests explicitly expect chairman/group-admin Edit access to the group record. Review the actual need and effective permissions before changing this behavior.

`Adashe_Portal_Dashboard` grants read access to several portal-facing objects, including Member, Membership, Savings Group, Savings Cycle and Rotation Slot.

`Adashe_Wallet_User` separately grants wallet and ledger access. Review its assignments carefully; chairmen must not receive member wallet access.

`PortalDashboardController` contains both member and administrator dashboard logic. Some contribution and cycle queries use system mode. Review whether the controller's authorization and group scoping are sufficient.

`MemberContributionController` uses a system-mode query filtered through the current user's linked Member record. Verify that the filter is robust and test cross-member isolation.

`WalletController` uses user-mode queries for member wallet access and has a platform-admin check for administrative wallet methods. Review all methods and the services they call.

`CycleReportingService` and `CycleOperationsController` perform explicit group-admin/platform-admin checks. Review record visibility, CRUD/FLS and service-level authorization, not only the controller checks.

### Immediate next task

Continue Phase 1 security inspection.

The user has supplied source excerpts for:
- The member and administrator dashboard methods in `PortalDashboardController`.
- `MemberContributionController`.
- `WalletController`.
- `CycleReportingService`.
- `CycleOperationsController`.
- `MembershipSharingServiceTest`.
- `MembershipSharingServiceCoverageTest`.

The full object metadata output and the complete dashboard controller source have not yet been confirmed in this checkpoint.

First inspect the current workspace and `AGENTS.md`. Then inspect the object metadata and relevant classes/tests.

Determine:
1. Organization-wide defaults and external access settings for Member, Membership, Savings Group, Savings Cycle, Contribution, Wallet and Ledger Entry.
2. Whether sharing inheritance or master-detail relationships affect the intended access boundaries.
3. Whether chairmen have unnecessary Edit access to group configuration.
4. Whether dashboard system-mode queries enforce correct record scope.
5. Whether contribution records are exposed only to their owning member or authorized chairman.
6. Whether wallet and ledger data are inaccessible to chairmen.
7. Whether all user-facing methods enforce CRUD/FLS and record-level authorization.
8. Which security tests are missing.

Produce a prioritized findings report with file and line references, risk levels and recommended fixes.

**This first task is inspection only. Do not edit files, deploy metadata, alter permissions, change records, stage files, commit or push until the user reviews and approves the implementation plan.**