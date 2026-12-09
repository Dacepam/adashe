# Sprint 3 — Wallet and Ledger Management

## Sprint Overview

Sprint 3 implements wallet and ledger management for Adashe. It provides
members with wallets, supports wallet credits and debits, maintains an
immutable transaction ledger, calculates balances from ledger entries,
and supports contribution payments using wallet funds.

**Branch:** `sprint/3-wallet-ledger`

**Status:** Implementation and deployment completed.

## User Stories

| ID | User Story | Implementation |
|---|---|---|
| US-701 | Wallet creation and history | Automatic wallet creation when a Member record is created; wallet retrieval and transaction history |
| US-702 | Ledger-derived balance | Wallet balances calculated from ledger entries |
| US-703 | Transaction reversals | Reversal service posts compensating ledger entries |
| US-704 | Prevent overdrafts | Debit operations validate available balance |
| US-705 | Pay contributions from wallet | Members can pay eligible contributions using wallet funds |
| US-706 | Prevent duplicate ledger entries | Unique transaction references and duplicate checks |

## Backend Implementation

### Apex Classes

- `WalletService`
  - Creates wallets for newly created members.
  - Retrieves existing wallets.
  - Supports get-or-create wallet operations.

- `WalletLedgerService`
  - Handles wallet credits and debits.
  - Calculates balances from ledger entries.
  - Locks wallets during financial operations.
  - Prevents overdrafts.
  - Enforces transaction reference uniqueness.
  - Updates the wallet balance snapshot.

- `LedgerReversalService`
  - Reverses existing ledger entries through compensating entries.
  - Uses deterministic reversal references to prevent duplicate reversals.

- `WalletContributionPaymentService`
  - Processes contribution payments from member wallets.
  - Validates member ownership and contribution status.
  - Updates contribution payment information.

- `WalletController`
  - Provides member and administrator wallet operations.
  - Enforces platform administrator authorization.
  - Uses user-mode queries for member and administrator reads.

- `ContributionPaymentController`
  - Retains existing contribution payment operations.
  - Exposes wallet contribution payment functionality.

### Triggers

- `MemberWalletTrigger`
  - Automatically creates a wallet after a Member record is inserted.

- `LedgerEntryProtectionTrigger`
  - Prevents ledger entry updates and deletions.
  - Requires corrections to be handled through reversals.

## Data Model

### Wallet__c

Relevant fields:

- `Balance__c`
- `Status__c`
- `Member__c`
- `Member_Key__c`

### Ledger_Entry__c

Relevant fields:

- `Amount__c`
- `Balance_After__c`
- `Category__c`
- `Contribution__c`
- `Entry_Type__c`
- `Narration__c`
- `Reference__c`
- `Wallet__c`
- `Reversal_Of__c`

The ledger is the source of truth for wallet balance calculations.
The wallet balance field is maintained as a snapshot.

## Lightning Web Components

### Member Wallet

`memberWalletView`

Provides:

- Member wallet balance.
- Wallet status.
- Ledger transaction history.
- Balance refresh.

### Administrator Wallet

`adminWalletView`

Provides:

- Wallet listing.
- Member association.
- Wallet transaction history.
- Administrator wallet inspection.

Both components have metadata targets for Salesforce pages and
Experience Cloud pages.

## Security

Two permission sets were implemented:

### Adashe_Wallet_User

Provides:

- Wallet controller access.
- Contribution payment controller access.
- Read access to the wallet, ledger, and member objects and required fields.
- Member access constrained by record sharing and ownership checks.

### Adashe_Platform_Admin

Provides:

- The `Adashe_Platform_Admin` custom permission.
- Wallet administration controller access.
- Read and View All Records permissions for wallet, ledger, and member data.

`WalletController` checks the custom permission before allowing
administrator wallet operations.

Required master-detail relationship fields are not explicitly configured
as field permissions in the permission sets.

## Deployment Evidence

Target Salesforce org: `adashe-dev`

Latest security and controller deployment:

- Deployment ID: `0Affj00000cuVZZCA2`
- Status: Succeeded
- Components deployed: 4/4
- Deployment tests: 47 passed
- Deployment test failures: 0

The deployment included:

- `WalletController`
- `Adashe_Platform_Admin` custom permission
- `Adashe_Platform_Admin` permission set
- Updated `Adashe_Wallet_User` permission set

The wallet implementation, triggers, fields, and Lightning Web Components
were deployed in the preceding Sprint 3 deployment.

## Verification Results

### Automated Tests

- Previous full local test run: 53 passed, 0 failed.
- Latest deployment test run: 47 passed, 0 failed.
- Previously reported org-wide code coverage: 79%.

### Real-Org Wallet Verification

A controlled credit transaction was posted through `WalletLedgerService`.

Test reference:

`SPRINT3-VERIFY-20261209`

Results:

| Check | Result |
|---|---|
| Member linked to Salesforce user | Passed |
| Wallet retrieved | Passed |
| Wallet status | Active |
| Credit transaction created | Passed |
| Ledger entry created | `LED-000000` |
| Transaction amount | 1,000 |
| Ledger balance after transaction | 1,000 |
| Wallet balance snapshot | 1,000 |

### Controller Verification

Executed the deployed controller methods through anonymous Apex.

| Check | Result |
|---|---|
| `getMyWallet()` | Passed |
| `getMyEntries()` | Passed — 1 entry |
| `getCurrentBalance()` | Passed — 1,000 |
| `getAdminWallets()` | Passed — 3 wallets |
| `getEntriesForWallet()` | Passed — 1 entry |

### Permission Assignments

Both permission sets were successfully assigned to the development user
for combined member and administrator testing:

- `Adashe_Wallet_User`
- `Adashe_Platform_Admin`

A separate-user security isolation test remains necessary before production
release.

## Scope Notes and Follow-up

- Wallet funding is simulated for Phase 1.
- External payment gateway integration and webhook processing remain
  outside this sprint.
- The Lightning Web Components are deployed.
- Final visual verification and placement within the Experience Cloud
  site remain part of the demo integration work.
- Separate member and administrator user testing should be completed
  before production release.

## Sprint 3 Outcome

The wallet and ledger backend, transaction services, security metadata,
and Lightning Web Components have been implemented and deployed.

Automated deployment tests and real-org controller and transaction
verification have passed.
