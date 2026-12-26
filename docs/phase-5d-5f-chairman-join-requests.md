# Phase 5D–5F: Chairman Join-Request Management

## Scope
This delivery adds the chairman review/decision workflow, membership creation on approval, and targeted security/regression coverage. It does not assemble or publish Experience Builder pages.

## Decision workflow
- Chairmen see only groups where Savings_Group__c.Admin__c equals their authenticated User ID.
- Every list and decision operation independently verifies Adashe_Chairman_Dashboard and the assigned chairman relationship.
- Only Pending requests can be decided.
- Approval requires an Active group and no existing Membership__c for the member/group pair.
- Approval creates one Active Membership__c with Join_Date__c set to today.
- The existing MembershipTrigger and MembershipActivationHandler stamp Activation_Date__c and invoke ContributionScheduleService. No Phase 3 automation is replaced.
- Rejection creates no membership.
- Both decisions record Decision_At__c, Decision_By__c and optional Decision_Notes__c.
- Request_Key__c is cleared after a terminal decision, permitting a later fresh request while retaining the original request history.

## Transaction and data integrity
Membership creation and request decision occur in one Apex transaction. A failed membership insert or request update aborts the operation; a request cannot be marked Approved without its membership being created. The request row is locked during the decision and existing memberships are checked under a row lock before insertion.

## Security
The controller uses explicit SYSTEM_MODE operations only after server-side authorization. It never accepts a member ID from the browser. It does not expose wallets, ledger entries, contribution records, payouts or member financial details. The LWC is only a presentation layer; all authorization is enforced by Apex.

## Deployment
Deploy with `manifest/phase-5d-5f-chairman-join-requests.xml` and run `ChairmanJoinRequestControllerTest` using RunSpecifiedTests. Assign `Adashe_Chairman_Join_Requests` only to provisioned chairmen who already hold the chairman dashboard custom permission. Add the LWC to the chairman portal page only after all Phase 5 batches are deployed and validated.
