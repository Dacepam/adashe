# Sprint 5 — Cycle Closing, Payouts, Notifications & Reporting

## Sprint status

**Implementation deployed: yes. Final acceptance: in progress. Sprint 5 is not yet closed.**

The previously verified Salesforce baseline is:
- Deployment `0Affj00000dB0UTCA0`: 4/4 components deployed; 133 tests passed, 0 failed.
- Full `RunLocalTests` run `707fj00001SQNnD`: 147 tests passed, 0 failed, 0 skipped.
- Org-wide Apex coverage: **85%**.

These results predate the additional source changes listed below. They must not be treated as verification of those newer changes until they are deployed and tested in `adashe-dev`.

## Implemented scope

- `CycleCloseoutService`: validates cycle eligibility and outstanding contribution obligations, generates payout obligations, and closes the cycle.
- `PayoutSettlementService`: posts payout credits through `WalletLedgerService`, associates each payout with its ledger credit through the stable `PAYOUT:<Payout_Key__c>` reference, and advances the cycle to Paid Out after all payouts settle.
- `InterestCalculator`: reused for applicable savings-with-interest payout calculations.
- Rotating payout schedules require unambiguous slot/contribution date alignment.
- `CycleNotificationService` and `PayoutNotificationJob`: send native Salesforce email, suppress already-sent notifications, and record delivery errors.
- `CycleReportingService` and `CycleOperationsController`: expose cycle summaries and authorized closeout/settlement operations.
- `cycleCloseoutConsole`: provides the cycle summary and close/settle actions.
- Lifecycle trigger guards prevent direct Active → Closed and Closed → Paid Out transitions outside the authorized services.

## Batch acceptance findings

| Workstream | Current assessment | Evidence / remaining requirement |
|---|---|---|
| 1. Payout calculation and financial reconciliation | **Fix committed; org verification pending** | Reversal entries receive `Reversal_Of__c` at insertion, preserving ledger immutability. Payout-to-ledger association now uses the deterministic `PAYOUT:<Payout_Key__c>` reference, avoiding a runtime dependency on `Payout__c.Ledger_Entry__c`, which was present in retrieved metadata but absent from the target org's API schema. Tests verify payout, ledger and wallet balances including reversal. Latest source changes still require deployment and execution in `adashe-dev`. |
| 2. Cycle closeout lifecycle | **Code review passed; live acceptance pending** | Tests cover expired-cycle closeout, outstanding-contribution rejection, future-cycle rejection and idempotent payout generation. Verify real cycle states and audit logs in the org. |
| 3. Group-admin/platform-admin access | **Negative-path tests added; org execution pending** | Added `CycleOperationsAuthorizationTest` for ordinary-member denial, Group A admin denial against Group B, and platform-admin cross-group summary access. Execute with the full RunLocalTests batch before acceptance. |
| 4. Payout notifications | **Retry action committed; org verification pending** | Added `CycleOperationsController.retryPayoutNotification`, which applies the same group-admin/platform-admin authorization and delegates to the paid-only, duplicate-suppressing notification service. A controller test covers the group-admin retry path. Verify failed-send recovery, missing email, duplicate suppression and authorization in Salesforce. |
| 5. Reporting and closeout console | **Code present; UI acceptance pending** | Reporting tests cover contribution and payout totals. Verify empty, Active, Closed and Paid Out states, actual rendered values, error handling and group scoping in the deployed Lightning UI. |
| 6. Full regression and integration | **Previous baseline passed; rerun pending** | 147 tests passed and org coverage was 85% before the latest source changes. Rerun the full suite after deploying them. Separately test Member A/Member B portal isolation and group-admin isolation; Apex coverage alone is insufficient. |


## Latest deployment attempt and correction

The deployment attempt `0Affj00000dB5vaCAC` failed before Apex tests started. Salesforce rejected the retry controller method because an `@AuraEnabled` method cannot return `List<Messaging.SendEmailResult>`. The test class was reported invalid only because its dependent controller did not compile.

The controller now returns an AuraEnabled-compatible `NotificationRetryResponse` DTO containing a success flag and user-facing message. The controller test now asserts that DTO instead of trying to inspect the internal email-result type. This is a source-level correction only; the corrected classes still require deployment and test execution in `adashe-dev`.


### Follow-up deployment result and test-fixture correction

Deployment `0Affj00000dBB8ACAW` compiled and deployed all 53 components, then ran 134 tests: 133 passed and `CycleOperationsControllerTest.groupAdminCanRetryPaidPayoutNotification` failed. The test member had no `Email__c`, so the notification service correctly followed its missing-email path instead of the success path expected by that test. The controller test fixture now supplies `controller-test@example.com`. The separate `CycleNotificationServiceTest.missingEmailIsRecordedWithoutSending` test continues to cover the missing-email behavior. This fixture correction still requires a fresh Salesforce deployment/test run.

## Latest source changes on this branch

The following changes have been committed to the Sprint 5 branch but have **not yet been confirmed deployed or executed in Salesforce**:

- `WalletLedgerService.cls`: added an overload that accepts the original ledger-entry ID for reversal postings and writes `Reversal_Of__c` when inserting the reversal. Existing six-argument callers retain their original signature and behavior.
- `LedgerReversalService.cls`: passes the original entry ID to the ledger posting operation.
- `WalletLedgerServiceTest.cls`: asserts the reversal lookup points to the original immutable entry.
- `CycleOperationsController.cls`: added an authorized payout-notification retry endpoint.
- `CycleOperationsControllerTest.cls`: added a group-admin retry-path test and asserts successful delivery.

The new retry endpoint does not settle the payout again. It checks authorization against the payout's savings group and delegates to the notification service, which only sends for Paid payouts and suppresses notifications already marked sent.

## Required remaining acceptance work

1. Deploy the latest branch changes to `adashe-dev` and run the focused tests for ledger reversal and notification retry.
2. Add/execute negative authorization tests: ordinary member denied, group admin denied for another group, and platform admin allowed across groups.
3. Reconcile each payout's `Total__c` to its linked payout ledger credit and verify the derived wallet balance before and after a reversal.
4. Exercise notification failure recovery, missing email, duplicate retry suppression and authorization.
5. Verify the closeout console in Salesforce for Active, Closed, Paid Out, empty and incomplete cycles.
6. Run full `RunLocalTests --code-coverage` after all changes and record the resulting test count and coverage.
7. Execute separate-user portal isolation checks for Member A/Member B and group-admin boundaries.

## Technical constraints

- The ledger is the financial source of truth; do not directly manipulate wallet balances.
- Ledger entries are immutable. Corrections must be new reversal entries linked to the original entry.
- Financial postings must be idempotent and safe against concurrent requests.
- Payout settlement must not create duplicate credits.
- Notification failures must not undo a successful payout settlement.
- Sprint 5 does not include real-money payment gateway integration or external payment webhooks.
- Do not mark Sprint 5 complete based only on deployment success or org-wide Apex coverage.

## Definition of done

Sprint 5 can be marked complete only when all six workstreams have evidence-backed PASS results, the latest source is deployed, the full regression suite passes, and the remaining authorization and portal-isolation acceptance checks are successful.


## Payout reversal schema correction

The target org repeatedly returned `No such column 'Ledger_Entry__c' on entity 'Payout__c'` from both SOQL and Apex tests, even though Metadata API retrieval returned an unmanaged lookup field definition. Repeated deployment attempts reported the field as unchanged and did not make it available through the org API schema.

To remove this fragile dependency, the implementation now uses the existing stable association:
- Settlement posts the payout credit with ledger reference `PAYOUT:<Payout_Key__c>`.
- Reversal resolves the related payout by extracting that key from the original ledger entry's `Reference__c`.
- Reversal updates a matching Paid payout to Reversed; non-payout ledger entries are unaffected.
- The deterministic reversal reference and `Reversal_Of__c` linkage remain unchanged.
- Settlement and reversal tests locate the ledger entry through its stable reference and continue to assert wallet snapshot/ledger-derived balance reconciliation.

This is a source correction committed to the Sprint 5 branch. It is **not yet deployed or verified in Salesforce**. The optional `Payout__c.Ledger_Entry__c` field metadata is retained for now but is no longer required by settlement, reversal, or these tests.


## Authorization test batch added

Added `CycleOperationsAuthorizationTest` and its metadata to the Sprint 5 branch. The class adds three focused boundary tests:
- Ordinary non-admin user is denied cycle closeout and cycle summary.
- An administrator of one savings group is denied closeout and summary access for another group's cycle.
- A user assigned the `Adashe_Platform_Admin` permission set can read another group's cycle summary.

These tests are committed to the branch but have not yet been compiled or executed in `adashe-dev`. They are intended to run in the same full `RunLocalTests` deployment batch as the existing Sprint 5 regression suite.
