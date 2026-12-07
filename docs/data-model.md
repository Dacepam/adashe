# Data model

Salesforce custom objects (API names end in `__c`). The Next.js version maps these to Prisma models 1:1.

```mermaid
erDiagram
    Savings_Group ||--o{ Membership : has
    Member ||--o{ Membership : joins
    Savings_Group ||--o{ Savings_Cycle : runs
    Savings_Cycle ||--o{ Contribution : schedules
    Membership ||--o{ Contribution : owes
    Savings_Cycle ||--o{ Rotation_Slot : orders
    Membership ||--o{ Rotation_Slot : collects
    Savings_Cycle ||--o{ Payout : pays
    Membership ||--o{ Payout : receives
    Savings_Cycle ||--o{ Cycle_Change_Log : audits
    Member ||--o{ Wallet : owns
    Wallet ||--o{ Ledger_Entry : records
    Wallet ||--o{ Transaction : funded_by
    Contribution ||--o{ Ledger_Entry : paid_by
```

## Savings Group (`Savings_Group__c`)
A savings (ajo/esusu/thrift) group run by an admin.

| Field | API name | Type |
|---|---|---|
| Admin | `Admin__c` | Lookup(User) |
| Group Type | `Group_Type__c` | Picklist: Fixed Savings, Savings With Interest, Rotating |
| Contribution Amount | `Contribution_Amount__c` | Currency |
| Frequency | `Frequency__c` | Picklist: Weekly, Monthly |
| Status | `Status__c` | Picklist: Active, Inactive |
| Description | `Description__c` | LongTextArea |

Sharing: `Private`

## Member (`Member__c`)
A person who saves in one or more groups.

| Field | API name | Type |
|---|---|---|
| Email | `Email__c` | Email |
| Phone | `Phone__c` | Phone |
| User | `User__c` | Lookup(User) |

Sharing: `Private`

## Membership (`Membership__c`)
Junction: a Member's participation in a Savings Group.

| Field | API name | Type |
|---|---|---|
| Savings Group | `Savings_Group__c` | Master-Detail(Savings_Group__c) |
| Member | `Member__c` | Master-Detail(Member__c) |
| Join Date | `Join_Date__c` | Date |
| Status | `Status__c` | Picklist: Active, Suspended, Left |
| Interest Rate Snapshot | `Rate_Snapshot__c` | Percent |

Sharing: `ControlledByParent`

## Savings Cycle (`Savings_Cycle__c`)
A savings cycle with its own savings period, interest period and locked interest terms.

| Field | API name | Type |
|---|---|---|
| Savings Group | `Savings_Group__c` | Master-Detail(Savings_Group__c) |
| Savings Start Date | `Start_Date__c` | Date |
| Savings End Date (Share-out) | `End_Date__c` | Date |
| Interest Period End | `Interest_Period_End__c` | Date |
| Interest Rate | `Interest_Rate__c` | Percent |
| Interest Type | `Interest_Type__c` | Picklist: Simple, Compound |
| Compounding Periods (months) | `Compounding_Periods__c` | Number |
| Status | `Status__c` | Picklist: Draft, Active, Closed, Paid Out |
| Terms Locked | `Terms_Locked__c` | Checkbox |

Sharing: `ControlledByParent`

## Cycle Change Log (`Cycle_Change_Log__c`)
Audit trail of changes to cycle terms (e.g. interest period extensions).

| Field | API name | Type |
|---|---|---|
| Savings Cycle | `Savings_Cycle__c` | Master-Detail(Savings_Cycle__c) |
| Field Changed | `Field_Changed__c` | Text |
| Old Value | `Old_Value__c` | Text |
| New Value | `New_Value__c` | Text |
| Changed By | `Changed_By__c` | Lookup(User) |
| Reason | `Reason__c` | Text |

Sharing: `ControlledByParent`

## Contribution (`Contribution__c`)
A scheduled contribution owed by a member for a cycle period.

| Field | API name | Type |
|---|---|---|
| Savings Cycle | `Savings_Cycle__c` | Master-Detail(Savings_Cycle__c) |
| Membership | `Membership__c` | Lookup(Membership__c) |
| Due Date | `Due_Date__c` | Date |
| Paid Date | `Paid_Date__c` | Date |
| Amount Due | `Amount_Due__c` | Currency |
| Amount Paid | `Amount_Paid__c` | Currency |
| Status | `Status__c` | Picklist: Pending, Paid, Late, Waived |
| Interest Eligible | `Interest_Eligible__c` | Checkbox |

Sharing: `ControlledByParent`

## Rotation Slot (`Rotation_Slot__c`)
Who collects the pot in which period (rotating groups).

| Field | API name | Type |
|---|---|---|
| Savings Cycle | `Savings_Cycle__c` | Master-Detail(Savings_Cycle__c) |
| Membership | `Membership__c` | Lookup(Membership__c) |
| Position | `Position__c` | Number |
| Payout Date | `Payout_Date__c` | Date |

Sharing: `ControlledByParent`

## Wallet (`Wallet__c`)
A member's in-app savings wallet. Balance is derived from Ledger Entries.

| Field | API name | Type |
|---|---|---|
| Member | `Member__c` | Master-Detail(Member__c) |
| Balance | `Balance__c` | Currency |
| Status | `Status__c` | Picklist: Active, Frozen, Closed |

Sharing: `ControlledByParent`

## Ledger Entry (`Ledger_Entry__c`)
Immutable wallet movement. Every credit or debit is one entry.

| Field | API name | Type |
|---|---|---|
| Wallet | `Wallet__c` | Master-Detail(Wallet__c) |
| Entry Type | `Entry_Type__c` | Picklist: Credit, Debit |
| Category | `Category__c` | Picklist: Top-up, Contribution, Payout, Interest, Fee, Reversal |
| Amount | `Amount__c` | Currency |
| Balance After | `Balance_After__c` | Currency |
| Reference | `Reference__c` | Text |
| Contribution | `Contribution__c` | Lookup(Contribution__c) |
| Narration | `Narration__c` | LongTextArea |

Sharing: `ControlledByParent`

## Transaction (`Transaction__c`)
Raw payment-gateway record (top-ups). Stores webhook result for reconciliation.

| Field | API name | Type |
|---|---|---|
| Wallet | `Wallet__c` | Lookup(Wallet__c) |
| Amount | `Amount__c` | Currency |
| Gateway | `Gateway__c` | Picklist: Paystack, Flutterwave, Monnify, Simulated |
| Status | `Status__c` | Picklist: Pending, Successful, Failed, Reversed |
| Gateway Reference | `Gateway_Reference__c` | Text |
| Webhook Payload | `Webhook_Payload__c` | LongTextArea |

Sharing: `Private`

## Payout (`Payout__c`)
Share-out or rotation payout to a member.

| Field | API name | Type |
|---|---|---|
| Savings Cycle | `Savings_Cycle__c` | Master-Detail(Savings_Cycle__c) |
| Membership | `Membership__c` | Lookup(Membership__c) |
| Principal | `Principal__c` | Currency |
| Interest | `Interest__c` | Currency |
| Total | `Total__c` | Currency |
| Status | `Status__c` | Picklist: Pending, Paid, Failed |
| Paid Date | `Paid_Date__c` | Date |

Sharing: `ControlledByParent`

## Design notes
- Wallet balance is derived from Ledger Entries; entries are never edited, only reversed with a new entry.
- `Ledger_Entry__c.Reference__c` and `Transaction__c.Gateway_Reference__c` are unique external IDs to make webhooks idempotent.
- Money fields are Currency(18,2) in Salesforce. The Next.js version stores integer kobo.
- Group admins see only their group's data; members see only their own. Record sharing rules come with the portal work.
