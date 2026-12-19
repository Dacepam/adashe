# Phase 4 — Chairman Dashboard

## Access and provisioning

Chairman access is staff-provisioned. There is no public chairman self-registration path.

For an existing Experience Cloud user who is to administer one or more savings groups:

1. Confirm the chairman already has an active Salesforce/Experience Cloud User record. The staff onboarding process does not create a new Experience Cloud user or allocate an external-user license.
2. Use the existing Staff Group Onboarding component to select that user in the Group chairman record picker and create the group. The staff-only `createGroup` operation sets `Savings_Group__c.Admin__c`. Because assigning permission sets requires privileged setup access, a platform administrator must separately assign both `Adashe_Portal_Dashboard` and `Adashe_Chairman_Dashboard` to the selected user. The onboarding component displays this requirement after group creation.
3. For an existing group whose chairman is changed later, staff must assign the two permission sets if the new chairman does not already have them. The group-sharing trigger reconciles the group and member shares after the Admin assignment changes.
4. Verify the user can see only the groups assigned to them. A user who is also an Adashe member can switch between the member and chairman experiences.

Platform administrators retain cross-group reporting access through `Adashe_Platform_Admin`; they do not need the chairman custom permission. The portal base read permission set is still required for the dashboard's declared object and field access checks.

## Security boundaries

- `Member__c` remains Private.
- Chairman access to member records is read-only and granted through the `Group_Chairman_Access__c` sharing reason for active memberships in groups assigned to the chairman.
- Group-specific reporting authorizes the requested group on the server before reading group, membership, contribution, payment, payout, or cycle information.
- Ledger reporting uses scoped system-mode reads after chairman/group authorization. No Ledger Entry or Wallet object permission is granted to ordinary portal users by the chairman dashboard permission set.
- Membership changes and group administrator reassignment reconcile chairman member shares, including removal of stale access for former members and former chairmen.

## Reporting behavior

- Portfolio and cycle contribution totals use aggregate SOQL rather than materializing every contribution in Apex.
- Payment Activity displays wallet contribution ledger postings and reversals as separate transaction rows. Manually recorded payments are represented from their contribution records because that existing cash/manual path does not create a wallet ledger entry.
- Reversal amounts are netted from contribution collection totals. The ledger relationship to the contribution is written at insertion time for new wallet payment and reversal entries. Older immutable ledger entries without that lookup are resolved by deterministic reference in paged contribution detail. Portfolio aggregate totals and separate transaction activity rely on the new relationship; if historical wallet entries exist, a controlled one-time migration/reconciliation is required before their reversals are reflected in portfolio aggregates or displayed as separate transaction rows. Ledger history is not rewritten by dashboard reads.
- The dashboard is read-only. It does not change contribution obligations, active-cycle terms, wallet balances, or payout processing.

## Deployment note

This document describes the repository implementation. Assign the two permission sets to the provisioned chairman user and set `Savings_Group__c.Admin__c` as part of staff provisioning after deployment. Salesforce validation and org-level tests are required before production use.
