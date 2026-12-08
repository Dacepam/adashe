# Sprint 1 Progress — Cycle Management

## Sprint scope

Implement and validate the initial Savings Cycle management requirements.

Branch: `sprint/1-cycle-management`

Salesforce org: `adashe-dev`

## Completed user stories

### US-301: Create Draft Savings Cycle

**Status: Implementation and testing complete**

Implemented:

- Configured `Status__c` to default to Draft.
- Confirmed `Terms_Locked__c` defaults to false.
- Added validation to require Savings End Date to be later than Savings Start Date.
- Added validation to prevent Interest Period End Date from exceeding Savings End Date.
- Added validation requiring Interest Rate, Interest Type, and Interest Period End Date for Savings With Interest cycles.
- Allowed Rotating cycles to be created without interest terms.

Validation rules:

1. `Valid_Savings_Dates`
2. `Valid_Interest_Period_End`
3. `Required_Interest_Terms`

Acceptance tests performed:

| Test | Expected result | Result |
|---|---|---|
| End date earlier than start date | Reject | Passed |
| End date equal to start date | Reject | Passed |
| Interest period end after savings end | Reject | Passed |
| Missing interest terms for Savings With Interest | Reject | Passed |
| Valid Savings With Interest cycle | Create successfully | Passed |
| Valid Rotating cycle without interest terms | Create successfully | Passed |
| New cycle default status | Draft | Passed |
| New cycle default terms lock | False | Passed |

### US-302: Edit Cycle Terms While Draft

**Status: Implementation and testing complete**

Implemented:

Created and deployed the validation rule:

`Lock_Cycle_Terms_After_Activation`

The rule prevents changes to the following fields whenever the cycle status is not Draft:

- `Interest_Rate__c`
- `Interest_Type__c`
- `Start_Date__c`
- `End_Date__c`

`Interest_Period_End__c` is deliberately excluded because its extension rules belong to US-304.

Acceptance tests performed:

| Test | Expected result | Result |
|---|---|---|
| Edit interest rate while Draft | Allow | Passed |
| Edit savings end date while Active | Reject | Passed |
| Edit interest rate while Active | Reject | Passed |
| Edit interest type while Active | Reject | Passed |
| Edit savings start date while Active | Reject | Passed |
| Edit interest period end while Active | Not blocked by US-302 | Passed |
| Validation rule active in Salesforce | True | Passed |

The validation rule was verified through the Salesforce Tooling API.

**Testing note:** Active status and terms locking were set manually on temporary test records to test US-302. This was not the production activation workflow. US-303 will implement the proper activation process.

## Current implementation boundaries

The following requirements are not yet complete:

- US-303: Proper cycle activation and term locking.
- US-304: Controlled interest-period extension, including later-date validation and mandatory reason.
- US-305: Automatic Cycle Change Log creation.
- US-306: Cycle lifecycle transition enforcement.
- Apex trigger or equivalent automation for requirements not covered by the current validation rules.

## Relevant Salesforce metadata

Object:

`Savings_Cycle__c`

Validation rules:

- `Valid_Savings_Dates.validationRule-meta.xml`
- `Valid_Interest_Period_End.validationRule-meta.xml`
- `Required_Interest_Terms.validationRule-meta.xml`
- `Lock_Cycle_Terms_After_Activation.validationRule-meta.xml`

Field configuration:

- `Status__c` — Draft is the default value.
- `Terms_Locked__c` — defaults to false.

## Next development task

**US-303: Activate and Lock Savings Cycle**

Implement the proper Draft-to-Active activation process, ensure terms are locked during activation, and enforce the required activation conditions.

## Sprint 1 Implementation and Test Results

### Completed implementation
- US-301: Cycle creation and term validation.
- US-302: Cycle terms locked after activation.
- US-303: Cycle activation service, including validation and rotation-slot checks.
- US-304: Interest period extension with date validation.
- US-305: Cycle term change audit logging and change-log protection.
- US-306: Cycle lifecycle transition enforcement and logging.

### Automated tests
Full Apex test suite executed successfully on 8 December 2026.

- SavingsCycleActivationServiceTest: 7 passed.
- SavingsCycleAutomationTest: 10 passed.
- InterestCalculatorTest: 3 passed.
- Total: 20 passed, 0 failed.

### Outstanding acceptance criterion
US-305 group-member read access to cycle change logs still requires explicit permission configuration and verification. Master-detail sharing is configured, but this does not by itself confirm that group members have the required object-level read access.
