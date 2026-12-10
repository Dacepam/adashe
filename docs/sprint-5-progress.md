# Sprint 5 — Cycle Closing, Payouts, Notifications & Reporting

## Sprint Status
Implementation committed to the Sprint 5 branch; pending Salesforce org deployment and mandatory test execution.

## Objectives
1. Implement controlled savings-cycle closing.
2. Calculate and process member payouts.
3. Enforce payout idempotency and ledger integrity.
4. Notify members and administrators about relevant cycle and payout events.
5. Provide accurate cycle and group financial reporting.

## Existing Architecture to Reuse
- `Savings_Cycle__c` lifecycle: Draft, Active, Closed, Paid Out.
- `Payout__c` records linked to a savings cycle and membership.
- `Rotation_Slot__c` determines rotating-group payout order and dates.
- `InterestCalculator` calculates simple and compound interest.
- `WalletLedgerService` posts immutable, reference-idempotent wallet credits/debits.
- `LedgerReversalService` corrects ledger postings through reversals.
- `SavingsCycleActivationService` validates activation and generates contribution schedules.

## Planned Workstreams

### 1. Cycle Closing
- Define closing eligibility for each group type.
- Validate cycle status, dates, contributions and outstanding obligations.
- Calculate final cycle financial positions.
- Prevent invalid, concurrent or duplicate closure.
- Preserve audit history and explicit lifecycle transitions.

### 2. Payout Management
- Calculate principal and interest due to each eligible member.
- Support rotating and non-rotating group payout rules.
- Create and track `Payout__c` records.
- Post wallet credits through `WalletLedgerService`, never by directly changing wallet balances.
- Enforce deterministic idempotency references and prevent duplicate payout processing.
- Support failure handling and reconciliation without mutating posted ledger entries.

### 3. Notifications
- Notify members of cycle closing and payout status.
- Notify administrators of actionable failures or incomplete obligations.
- Avoid duplicate notifications and keep delivery failures observable.
- Reuse native Salesforce capabilities where suitable; no paid external API dependency.

### 4. Reporting
- Cycle financial summaries.
- Member contribution and payout summaries.
- Outstanding contribution and obligation reports.
- Group-level operational reporting.
- Ensure reports respect member, group-admin and platform-admin access boundaries.

## Technical Constraints
- The ledger remains the source of truth for wallet balances.
- No direct wallet balance manipulation.
- Ledger entries remain immutable; corrections use reversals.
- Financial operations must be idempotent and safe against concurrent requests.
- No real-money gateway integration in this sprint.
- Preserve group and member data isolation.
- Use the repository's existing Salesforce API version and metadata conventions.

## Acceptance Criteria
- Cycle closing rejects cycles that are not eligible to close.
- Closing is safe to retry and cannot create duplicate payout obligations.
- Payout calculations are deterministic and covered for supported group types.
- Payout records and ledger credits reconcile exactly.
- Duplicate processing does not create duplicate ledger entries or wallet credits.
- Failed payout processing can be safely retried or reconciled.
- Notifications are generated once per qualifying event and failures are observable.
- Reports return correct totals and enforce access scope.
- Apex tests pass and org-wide coverage remains at least 75%.
- Deployment metadata is complete and documented.

## Dependencies and Open Design Decisions
- Confirm actual deployed `Payout__c` fields, picklist values and validation rules.
- Inspect current cycle lifecycle enforcement before adding a close transition.
- Confirm how principal, interest and rotating pot amounts are defined in existing product rules.
- Confirm whether payout credits should be wallet-only in this simulated phase.
- Define notification channels and templates using available Salesforce metadata.
- Keep Sprint 4's separate-user portal security acceptance tracked as outstanding; do not mark it complete from Apex coverage alone.

## Implementation Sequence
1. Inspect payout, cycle, rotation, contribution, interest and ledger metadata/services.
2. Finalize cycle-closing and payout rules against the existing data model.
3. Implement cycle-closing service and lifecycle enforcement.
4. Implement payout calculation, persistence and ledger integration.
5. Implement notification orchestration and templates.
6. Implement reporting services/controllers and UI where justified.
7. Add focused tests, update documentation, and prepare deployment handoff.

## Deployment and Verification
Salesforce org deployment and mandatory org tests will be run by the project owner. This branch will contain source, metadata, tests and deployment notes; deployment status will only be marked successful after org results are supplied.


## Repository Inspection Findings

Initial inspection of the Sprint 4 source confirms:

- The cycle lifecycle already defines Draft → Active → Closed → Paid Out.
- `SavingsCycleTriggerHandler` currently validates the transition sequence, but Active → Closed and Closed → Paid Out are not yet restricted to dedicated service operations. Sprint 5 will enforce service-controlled transitions.
- `Payout__c` already contains Principal, Interest, Total, Status and Paid Date, with cycle master-detail and membership lookup relationships.
- `Payout__c` currently has no deterministic unique payout key or direct ledger-entry relationship. Sprint 5 will add idempotency and ledger traceability fields.
- `Rotation_Slot__c` provides each rotating member's position and payout date.
- `Contribution__c` records scheduled due dates, actual paid dates, paid amounts and interest eligibility.
- `InterestCalculator` and `interest-rules.md` define the existing simple/compound interest behavior. The implementation will reuse these rules rather than introduce a second formula.
- `WalletLedgerService` already serializes wallet postings, prevents overdrafts, and supports unique-reference idempotency. Payout credits will use this service.

### Design Guardrails

- Non-rotating cycles will calculate each member's principal from their paid contributions and calculate interest using the existing interest rules.
- Rotating cycles will use the configured rotation slot as the payout recipient and require a clear contribution-period-to-slot mapping before a pot amount can be finalized. The service must reject ambiguous or incomplete schedules rather than guess.
- Payout generation and ledger settlement will be separate operations: closing creates pending payout obligations; settlement posts the wallet credit and marks the payout paid in one transaction.
- A stable payout key and stable ledger reference will protect retries from duplicate payout creation or credit.


## Implementation Committed

### Cycle Closeout
- Added `CycleCloseoutService.closeCycle(Id)`.
- Closeout requires an Active cycle whose end date has passed.
- Every contribution must be Paid or Waived; paid contributions must have a positive paid amount and payment date.
- A cycle with no contribution obligations, invalid membership links, or incomplete obligations is rejected.
- The cycle is locked during closeout; payout obligations are inserted and the lifecycle transition to Closed is performed in the same transaction.
- The lifecycle trigger now requires the closeout service for Active → Closed and payout settlement for Closed → Paid Out.

### Payout Calculation and Settlement
- Non-rotating fixed-savings payouts use the member's paid contributions as principal.
- Savings With Interest payouts reuse `InterestCalculator`, including the existing Simple/Compound and interest-cutoff behavior.
- Rotating payouts use the configured slot recipient and the contribution pool for the exact matching `Due_Date__c = Payout_Date__c`. The service rejects a slot with no matching paid pool and rejects incomplete or duplicate membership assignments; it does not invent a period mapping.
- Added unique external ID `Payout_Key__c` and lookup `Ledger_Entry__c` to Payout.
- `PayoutSettlementService` credits the member wallet only through `WalletLedgerService.postEntry`, links the resulting ledger entry, and marks the payout Paid in one transaction.
- The cycle moves to Paid Out only after every payout is Paid. Stable payout and ledger references protect retries from duplicate credits.

### Notifications
- Payout email notification is queued after successful settlement.
- `Notification_Sent__c` prevents duplicate sends; `Notification_Error__c` records missing addresses and delivery/queue exceptions.
- Group administrators and platform administrators can request a notification retry through `CycleOperationsController.retryPayoutNotification`.
- Notification delivery uses Salesforce native email; no paid external service or real-money gateway is involved.

### Reporting and UI
- Added `CycleReportingService.getCycleSummary` for contribution, outstanding-obligation and payout totals.
- Added `CycleOperationsController` to authorize closeout and settlement for the owning group administrator or a platform administrator.
- Added the `cycleCloseoutConsole` Lightning Web Component for Savings Cycle record pages. It displays the financial summary and provides close-cycle and settle-payout actions.
- Added Apex class access for the controller and reporting service to the existing Adashe platform-admin and wallet-user permission sets. Authorization remains enforced server-side.

### Added Automated Tests (Not Yet Run in the Salesforce Org)
- `CycleCloseoutServiceTest`: successful closeout, idempotent closeout, outstanding contribution rejection and future end-date rejection.
- `PayoutSettlementServiceTest`: wallet ledger credit, payout completion, cycle Paid Out transition, duplicate-settlement protection and notification error visibility.
- `CycleReportingServiceTest`: group-admin financial summary and null-cycle validation.
- `CyclePayoutCalculationTest`: rotating contribution-pool mapping and Savings With Interest calculation.

## Deployment Handoff

**Current deployment status: Not deployed.** Source changes are committed to this branch, but Salesforce compilation, org-level tests, permission verification and UI validation have not been run from the Adashe org.

After pulling this branch locally:
1. Deploy the Sprint 5 metadata to `adashe-dev` with `RunLocalTests`.
2. Resolve any org-specific compilation or validation errors before treating the sprint as accepted.
3. Run the four new Sprint 5 test classes plus the mandatory local test suite.
4. Verify a fixed-savings closeout, an interest-bearing closeout, a rotating closeout with due dates aligned to payout dates, duplicate settlement, and the notification retry path.
5. Add the `Cycle Closeout Console` to a Savings Cycle Lightning record page and verify group-admin/platform-admin access.

The implementation deliberately does not claim that the new tests have passed. Deployment and acceptance remain pending until the Salesforce CLI results are reviewed.

## Remaining Acceptance / Operational Risks
- Rotating cycles require contribution due dates to align exactly with configured rotation payout dates. Existing cycle schedules must be checked before using closeout.
- Email delivery depends on Salesforce org email deliverability and valid member email addresses. Missing/failed delivery is recorded and can be retried; it does not reverse a wallet credit.
- Sprint 4 separate-user portal data-isolation acceptance remains a separate outstanding item.
- No real-money gateway, external payment webhook or bank transfer is part of Sprint 5.


## Deployment Fix — Lifecycle Test and Sharing Metadata

The first org deployment compiled all 215 components. The mandatory test run reported 118/119 passing. The sole failure was `SavingsCycleAutomationTest.validLifecycleTransitionsAreAllowedAndLogged`, which still attempted direct Active → Closed and Closed → Paid Out updates after Sprint 5 introduced service-only lifecycle guards.

The test now sets the same narrowly scoped handler guard flags used by `CycleCloseoutService` and `PayoutSettlementService`, resets them in `finally` blocks, and continues to assert both lifecycle audit entries. This updates the test to the new lifecycle contract; it does not weaken the production trigger enforcement.

Also added the three portal sharing-reason metadata files reported as missing from the local source during deployment:
- `Member__c.Portal_Member_Access`
- `Savings_Group__c.Group_Admin_Access`
- `Savings_Group__c.Group_Membership_Access`

**Next verification:** rerun the full `RunLocalTests` deployment. This change has not yet been tested in the org; successful deployment remains unconfirmed until the next Salesforce result is reviewed.
