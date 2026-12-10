# Sprint 5 — Cycle Closing, Payouts, Notifications & Reporting

## Sprint Status

**Core implementation: deployed successfully to `adashe-dev`.** The project owner confirmed that all **215 components deployed successfully**, with **119 tests passed and 0 failed**.

A subsequent fresh org-wide coverage run completed with **130 tests passed, 0 failed, 0 skipped**, and **82% Org-Wide Apex Code Coverage** (Test Run ID: `707fj00001SRQKP`). This is the verified pre-augmentation baseline. The coverage run refreshed Salesforce's coverage records; it did not itself change Apex source.

Additional focused Apex tests have now been added to this GitHub branch for the previously weakly covered controller and notification paths. **These newly added tests have not yet been deployed or executed in Salesforce.** The 82% result must therefore be treated as the last verified org result, not as a measured result for the newly augmented branch.

## Objectives

1. Implement controlled savings-cycle closing.
2. Calculate and process member payouts.
3. Enforce payout idempotency and ledger integrity.
4. Notify members and administrators about relevant cycle and payout events.
5. Provide accurate cycle and group financial reporting.

## Existing Architecture Reused

- `Savings_Cycle__c` lifecycle: Draft, Active, Closed, Paid Out.
- `Payout__c` records linked to a savings cycle and membership.
- `Rotation_Slot__c` determines rotating-group payout order and dates.
- `InterestCalculator` calculates simple and compound interest.
- `WalletLedgerService` posts immutable, reference-idempotent wallet credits/debits.
- `LedgerReversalService` corrects ledger postings through reversals.
- `SavingsCycleActivationService` validates activation and generates contribution schedules.

## Implemented Workstreams

### 1. Cycle Closing

- Added `CycleCloseoutService.closeCycle(Id)`.
- Closeout requires an Active cycle whose end date has passed.
- Every contribution must be Paid or Waived; paid contributions must have a positive paid amount and payment date.
- A cycle with no contribution obligations, invalid membership links, or incomplete obligations is rejected.
- The cycle is locked during closeout; payout obligations are inserted and the lifecycle transition to Closed is performed in the same transaction.
- The lifecycle trigger requires the closeout service for Active → Closed and payout settlement for Closed → Paid Out.

### 2. Payout Calculation and Settlement

- Non-rotating fixed-savings payouts use each member's paid contributions as principal.
- Savings With Interest payouts reuse `InterestCalculator`, including the existing Simple/Compound and interest-cutoff behavior.
- Rotating payouts use the configured slot recipient and the contribution pool for the exact matching `Due_Date__c = Payout_Date__c`. Ambiguous or incomplete schedules are rejected.
- Added unique external ID `Payout_Key__c` and lookup `Ledger_Entry__c` to Payout.
- `PayoutSettlementService` credits the member wallet only through `WalletLedgerService.postEntry`, links the resulting ledger entry, and marks the payout Paid in one transaction.
- The cycle moves to Paid Out only after every payout is Paid. Stable payout and ledger references protect retries from duplicate credits.

### 3. Notifications

- Payout email notification is queued after successful settlement.
- `Notification_Sent__c` prevents duplicate sends; `Notification_Error__c` records missing addresses and delivery/queue exceptions.
- Notification delivery uses Salesforce native email; no paid external service or real-money gateway is involved.
- Notification delivery failures do not reverse an already settled wallet payout.

### 4. Reporting and UI

- Added `CycleReportingService.getCycleSummary` for contribution, outstanding-obligation and payout totals.
- Added `CycleOperationsController` to authorize closeout and settlement for the owning group administrator or a platform administrator.
- Added the `cycleCloseoutConsole` Lightning Web Component for Savings Cycle record pages. It displays the financial summary and provides close-cycle and settle-payout actions.
- Added Apex class access for the controller and reporting service to the existing Adashe platform-admin and wallet-user permission sets. Authorization remains enforced server-side.

## Deployment and Verification Evidence

### Confirmed successful deployment

- Salesforce org: `adashe-dev`
- Deployment result: **215/215 components successful**
- Deployment test result: **119 passed, 0 failed**

The first deployment test run had one outdated lifecycle test that attempted direct Active → Closed and Closed → Paid Out updates. `SavingsCycleAutomationTest.validLifecycleTransitionsAreAllowedAndLogged` was corrected to set the same narrowly scoped handler guard flags used by the closeout and settlement services, resetting them in `finally` blocks. Audit-log assertions remain in place; production lifecycle enforcement was not weakened.

### Fresh full local test and coverage run

- Command: `sf apex run test --test-level RunLocalTests --code-coverage --wait 60 --target-org adashe-dev --result-format human`
- Test Run ID: `707fj00001SRQKP`
- Tests: **130 passed, 0 failed, 0 skipped**
- Org-Wide Apex Code Coverage: **82%**
- Execution time: 20.225 seconds (test execution); 25.780 seconds total.

### Latest verification after targeted coverage additions

- Deployment ID: `0Affj00000dB0UTCA0`
- Deployment result: **4/4 components deployed; 133 tests passed, 0 failed**
- Full test Run ID: `707fj00001SQNnD`
- Full test result: **147 passed, 0 failed, 0 skipped**
- Org-Wide Apex Code Coverage: **85%**
- Test execution time: 22.706 seconds; total run time: 32.123 seconds.

The deployment's 133-test count is the deployment verification result; the subsequent full local-test coverage run is the source of the 147-test and 85% figures.

Selected class coverage from that run:

| Apex class | Coverage |
|---|---:|
| CycleCloseoutService | 89% |
| CycleReportingService | 85% |
| PayoutSettlementService | 68% |
| PayoutNotificationJob | 45% |
| CycleNotificationService | 34% |
| CycleOperationsController | 0% |
| SavingsCycleTriggerHandler | 84% |
| WalletLedgerService | 80% |

The org-wide result is above Salesforce's 75% deployment threshold. However, the class-level figures identified specific missing branches; org-wide coverage alone does not demonstrate that every controller and notification path is adequately tested.

## Additional Coverage Improvements Committed to This Branch

Added the following focused test classes after the 130-test / 82% baseline:

- `CycleOperationsControllerTest`: exercises group-admin closeout, summary retrieval, single-payout settlement, bulk settlement, and null-ID rejection for controller operations.
- `CycleNotificationServiceTest`: exercises successful email notification, duplicate suppression, missing-member-email recording, unpaid-payout rejection, and null-ID rejection.
- `PayoutNotificationJobTest`: exercises successful queueable notification delivery and containment of an exception when the payout record no longer exists.

These tests target the previously uncovered controller and notification classes. They have now been deployed successfully and verified in the Salesforce org. The deployment included four Apex test classes (three newly created test classes and the expanded settlement test class) and completed with **133 tests passed, 0 failed**.

A subsequent full `RunLocalTests` coverage run verified the expanded suite:

- Test Run ID: `707fj00001SQNnD`
- Tests: **147 passed, 0 failed, 0 skipped**
- Pass rate: **100%**
- Org-Wide Apex Code Coverage: **85%**

Updated class-level coverage from that run:

| Apex class | Previous baseline | Latest |
|---|---:|---:|
| PayoutSettlementService | 68% | **89%** |
| CycleReportingService | 85% | **95%** |
| PayoutNotificationJob | 45% | **100%** |
| CycleOperationsController | 0% | **85%** |
| CycleNotificationService | 34% | **83%** |

The added tests therefore raised org-wide coverage from 82% to 85%, while materially improving each of the targeted Sprint 5 classes.

## Remaining Coverage Work

After the new tests have been deployed and run, review the fresh class-level coverage again. Prioritize meaningful untested branches in:

- `PayoutSettlementService` (previously 68%): invalid payout states/amounts/keys, cycle-state guard, and empty/bulk settlement behavior.
- `CycleReportingService` (previously 85%): authorization denial and payout-total combinations.
- `CycleCloseoutService` (previously 89%): unsupported group type and malformed rotating-slot/schedule cases, where practical.

Do not add tests solely to inflate a percentage. Tests should assert business rules, access boundaries, idempotency, and failure handling.

## Technical Constraints and Acceptance Criteria

- The ledger remains the source of truth for wallet balances; no direct wallet balance manipulation.
- Ledger entries remain immutable; corrections use reversals.
- Financial operations must be idempotent and safe against concurrent requests.
- No real-money gateway integration or external payment webhook is included in Sprint 5.
- Cycle closing rejects ineligible cycles and does not create duplicate payout obligations.
- Payout records and ledger credits reconcile exactly; duplicate processing creates no duplicate credits.
- Failed payout processing can be safely retried or reconciled.
- Notification failures remain observable and do not undo settled payouts.
- Reports enforce member, group-admin and platform-admin access boundaries.
- Org-wide Apex coverage remains at least 75%; meaningful class-level branches must also be tested.

## Remaining Acceptance / Operational Risks

- Rotating cycles require contribution due dates to align exactly with configured rotation payout dates. Existing cycle schedules must be checked before closeout.
- Email delivery depends on Salesforce org email deliverability and valid member email addresses. Missing/failed delivery is recorded; retry behavior must be validated against the deployed implementation.
- Sprint 4 separate-user portal data-isolation acceptance remains a separate outstanding item. Apex coverage does not replace Member A/Member B and group-admin isolation tests.
- No real-money gateway, external payment webhook or bank transfer is part of Sprint 5.

## Next Actions

1. Deploy the newly added test classes from this branch to `adashe-dev`.
2. Run the full `RunLocalTests` suite with `--code-coverage`.
3. Confirm all tests pass and record the new test count and org-wide coverage here.
4. Review the new class-level coverage for the controller and notification classes, then address remaining meaningful branches.
5. Complete the operational UI and access checks before marking Sprint 5 fully accepted.
