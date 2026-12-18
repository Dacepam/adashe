# Phase 3 — Contribution Automation

## Current validation status

Cycle activation captures the group type, contribution frequency and amount on the cycle. Scheduling uses the captured frequency and amount. Active cycle terms and the corresponding group settings are locked against changes. Existing contributions are retained by their cycle, membership and due date, including records without a schedule key.

Existing active cycles without snapshots require a separately verified data migration before scheduling can resume. Current group values cannot establish historical terms. The current backend prevents direct snapshot edits, so a migration procedure needs separate design and approval.

The scoped check-only validation `0Affj00000eQZXlCAO` ran 14 tests with zero failures. It failed the 75% coverage requirement for `MembershipActivationHandler` at 51.351%. This validation did not include the complete Phase 3 manifest or the full local test suite.

## Correction batch

The previous validation `0Affj00000eQKVVCA4` failed with 49 component errors. The activation field now uses `inlineHelpText`, and the audit components are named `MembershipAuditHandler` and `MembershipAuditTrigger`. The manifest lists the activation field and all four audit fields.

The backfill Flow groups metadata elements by type and uses a collection choice set based on the eligible membership collection. It checks the Apex result before displaying success. Rejected requests display the returned message, and exceptions follow the fault path. Contribution creation remains in Apex.

The scheduler now gathers candidates across cycles before querying existing keys and inserting missing contributions. A duplicate is tolerated only when the intended schedule key exists and the error does not identify another field. Other failures roll back the insert batch and propagate.

The existing test classes now include multiple groups and cycles, date boundaries, pending preservation, inactive cycle exclusion, backfill rollback, future dates, duplicate IDs and activation-date preservation. Weekly and monthly fixtures no longer depend on a fixed year.

These corrections have received local static checks only. Apex tests and Salesforce validation remain outstanding. In particular, Flow schema acceptance, runtime rollback, mixed DML and transaction limits still require verification in Salesforce.

## Implementation

`Membership__c.Activation_Date__c` records the start of the current active membership period. The Membership trigger stamps it on active insertion and on transitions from a non-active status to Active. Reactivation replaces the prior value with the date of the new activation. Unrelated updates preserve it.

The field is system-managed: ordinary callers cannot set or alter it. A caller holding the `Adashe_Platform_Admin` custom permission may supply a verified date for controlled legacy backfill. This exception is intended for documented administrative correction only. Existing active rows with no verified date are intentionally not backfilled automatically; an administrator must review source records and assign only evidence-supported dates.

`ContributionScheduleService.generateForCycle` retains cycle-activation behavior. `generateForMemberships` schedules only supplied, active memberships with an activation date, and only active cycles whose group matches those memberships. Both call the same schedule routine. The first due date is the earliest frequency interval anchored at cycle start that is on or after activation. Cycle end bounds generation.

The existing unique `Schedule_Key__c` remains the idempotency key (`cycle|membership|due-date`). Existing records are never updated: this preserves paid contributions and existing unpaid obligations. Duplicate-key races are tolerated; other insert errors roll back generated rows and propagate, causing the membership transaction to fail.

## Security and operation

Trigger automation runs in the established trusted system context because contribution CRUD is not granted to all users who can activate memberships. Scope is constrained by querying the supplied persisted membership IDs, requiring Active status and non-null activation date, and selecting cycles by those membership group IDs. No client-provided cycle IDs are accepted on the activation path. Platform-admin custom permission gates activation-date override/backfill.

Phase 2 onboarding continues inserting memberships as Active and continues setting `Join_Date__c`; the before trigger supplies the actual activation date. No historical contributions are generated for cycles that are not Active. Legacy active memberships lacking a verified activation date are skipped.

## Tests and limitations

`ContributionScheduleServiceTest` currently covers weekly/monthly cycle-anchored generation, cycle activation rollback on invalid frequency, activation after cycle activation, scoped generation, schedule-key/amount/status assertions, missing-date exclusion, and same-transaction reactivation/idempotency. The existing monthly idempotency case checks paid contribution preservation. `MembershipActivationBackfillActionTest` covers authorized backfill and audit values, missing ID/date/reason, inactive membership, unauthorized invocation, overwrite rejection, two requests in one call, audit update/delete rejection, and audit insert failure rollback.

The `Membership Activation Date Backfill` Screen Flow retrieves Active Memberships missing activation dates, collects the selected membership, verified date and evidence reason, and calls `MembershipActivationBackfillAction`. The Flow does not create Contributions. Apex independently checks `Adashe_Platform_Admin`; valid writes create an immutable `Membership_Activation_Audit__c` row and update the membership in one transaction. The membership trigger recognizes a null-to-verified-date transition and invokes the shared membership scheduler.

Salesforce Apex tests were not run. The added tests exercise weekly and monthly boundaries, multiple active cycles and groups, pending preservation, inactive cycle exclusion and scheduling failure rollback. Reactivation across actual calendar days remains a runtime verification consideration. The audit-insert rollback test uses an overlength reason to induce DML failure and must be confirmed in org execution. The audit object and fields, activation-date field, Apex classes and triggers, and Flow belong in the same deployment. Existing legacy data requires reviewed, evidence-based backfill.
