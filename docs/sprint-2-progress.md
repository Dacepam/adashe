# Sprint 2 Progress — Contributions and Rotation Management

## Sprint scope

Implement contribution management, member contribution visibility, rotation slot assignment and rotation order visibility.

The sprint also incorporated outstanding implementation work carried forward from Sprint 1, particularly contribution schedule generation, membership sharing and rotation foundations.

Branch: `sprint/2-contributions-rotation`

Salesforce org: `adashe-dev`

## Completed user stories

### US-402: Manage Contribution Payments

**Status: Implementation and automated testing complete**

Implemented:

- Created `ContributionPaymentService`.
- Created `ContributionPaymentController`.
- Added `ContributionPaymentServiceTest`.
- Implemented contribution payment management functionality.
- Integrated contribution payment processing with the existing contribution data model.

### US-404: View My Contributions

**Status: Implementation and automated testing complete**

Implemented:

- Created `MemberContributionController`.
- Created `MemberContributionControllerTest`.
- Created the `memberContributionView` Lightning Web Component.
- Implemented the member-facing contribution view.

### US-601: Assign Rotation Slots

**Status: Implementation and automated testing complete**

Implemented:

- Created `RotationSlotService`.
- Created `RotationSlotController`.
- Created `RotationSlotServiceTest`.
- Created `RotationSlotControllerTest`.
- Created the `rotationSlotManager` Lightning Web Component.
- Implemented rotation slot management functionality.

The implementation supports the rotation management requirements, including the relationship between savings cycles, memberships and rotation positions.

### US-602: See My Place in the Rotation Order

**Status: Implementation and automated testing complete**

Implemented:

- Created `RotationOrderController`.
- Created `RotationOrderControllerTest`.
- Created the `memberRotationView` Lightning Web Component.
- Created the `adminRotationView` Lightning Web Component.

These components provide the member-facing and administrative rotation order interfaces.

## Sprint 1 carry-over implementation

The following implementation work was carried forward from Sprint 1 and incorporated into the Sprint 2 development.

### US-401: Generate Contribution Schedule

Implemented:

- Contribution schedule generation functionality.
- Weekly and monthly contribution scheduling.
- Duplicate prevention during schedule generation.
- Integration foundations for cycle activation and contribution generation.

### Membership Sharing and Access Foundation

Implemented:

- `MembershipSharingService`.
- Membership-based sharing functionality.
- Foundations for enforcing group-level data isolation under BR-9.

**Outstanding:** Explicit verification of all group-admin and member access scenarios remains necessary.

### Interest Eligibility Rule

Confirmed and maintained the interest eligibility cutoff logic.

Business rule:

`Interest_Eligible__c`

Only contributions dated on or before the cycle's Interest Period End Date qualify for interest.

Contributions after the cutoff remain valid savings contributions but are not interest-eligible.

### Rotation Management Foundation

Extended the existing rotation implementation to support:

- Rotation slot assignment.
- Rotation order retrieval.
- Member and administrator rotation views.

## Previously completed Cycle Management implementation

The following Sprint 1 implementation remains part of the Adashe codebase and forms the foundation for subsequent development.

**US-301: Create Draft Savings Cycle**

- Cycle creation and default configuration.
- Savings date validation.
- Interest period validation.
- Required interest terms validation.

**US-302: Edit Cycle Terms While Draft**

- `Lock_Cycle_Terms_After_Activation`.
- Protection against unauthorized changes to locked cycle terms.

**US-303: Activate and Lock Savings Cycle**

- `SavingsCycleActivationService`.
- Activation validation.
- Rotation-slot checks.
- Automatic terms locking.

**US-304: Extend Interest Period**

- Controlled interest period extension.
- Date validation.
- Mandatory extension reason.

**US-305: Cycle Change Audit Logging**

- Automatic cycle term change logging.
- Change-log protection.
- Outstanding group-member read permission verification.

**US-306: Enforce Cycle Lifecycle Transitions**

- Lifecycle transition enforcement.
- Cycle transition logging.
- Enforcement of the approved cycle status sequence.

## Relevant Salesforce implementation

### Apex classes

Contribution management:

- `ContributionPaymentController`
- `ContributionPaymentService`
- `ContributionPaymentServiceTest`
- `MemberContributionController`
- `MemberContributionControllerTest`

Rotation management:

- `RotationSlotController`
- `RotationSlotService`
- `RotationSlotServiceTest`
- `RotationOrderController`
- `RotationOrderControllerTest`

Previously implemented supporting functionality:

- `SavingsCycleActivationService`
- `MembershipSharingService`
- `InterestCalculator`

### Lightning Web Components

- `adminRotationView`
- `memberContributionView`
- `memberRotationView`
- `rotationSlotManager`

## Testing and deployment

### Salesforce deployment

Deployment completed successfully on 8 December 2026.

- Components deployed: 138.
- Components successful: 138.
- Deployment errors: 0.

A source-tracking warning was observed for org metadata that was not present locally:

- Sharing reason metadata.
- `Savings_Group__c.Group_Membership_Access__c`.

These warnings did not prevent the deployment from succeeding.

### Automated Apex tests

Full Apex test execution:

- Total tests: 33.
- Passed: 33.
- Failed: 0.

### Git version control

Branch:

`sprint/2-contributions-rotation`

Commit:

`f2bf00c`

Commit summary:

- Files changed: 32.
- Insertions: 1,244.

Changes successfully committed and pushed to the remote repository.

The planning DOCX remained untracked at the time of the commit.

## Deferred and outstanding requirements

The following items remain outside the completed Sprint 2 implementation or require further verification.

- US-403: Grace-period functionality deferred pending clarification of the business requirements.
- US-305: Explicit verification of group-member read access to Cycle Change Logs.
- BR-9: Further verification of group-level data isolation across administrator and member access scenarios.
- US-401: Further verification of schedule generation integration with the complete cycle activation workflow.

## Next development task

**Sprint 3 — Wallet and Ledger Management**

Implement the wallet and ledger functionality in accordance with BR-10 to BR-13.

Primary objectives:

- Wallet creation and management.
- Wallet balance calculation from ledger entries.
- Immutable ledger entries.
- Reversal entries for transaction corrections.
- Prevention of wallet overdrafts.
- Unique transaction and ledger references.
- Wallet transaction history.

The wallet implementation will use simulated funds during Phase 1.

## Sprint 2 implementation summary

### Delivered functionality

- Contribution payment management.
- Member contribution visibility.
- Rotation slot management.
- Member rotation order visibility.
- Administrator rotation order visibility.
- Contribution schedule generation carry-over.
- Membership sharing foundation.
- Interest eligibility cutoff enforcement.

### Deployment and testing results

- 138/138 Salesforce components deployed successfully.
- 33/33 Apex tests passed.
- 0 deployment errors.
- 0 Apex test failures.

### Git status

- Branch: `sprint/2-contributions-rotation`.
- Commit: `f2bf00c`.
- 32 files committed.
- 1,244 insertions.

Sprint 2 implementation was successfully committed and pushed.
