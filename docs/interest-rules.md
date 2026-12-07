# Interest rules

## Two periods per cycle
| Period | Meaning |
|---|---|
| Savings period | Full cycle, e.g. Jan to Dec, ending in the share-out |
| Interest period | Shorter window inside it, e.g. Jan to Oct |

Deposits on or before `Interest_Period_End__c` are interest-eligible. Later deposits are still savings and are
returned at share-out, but earn no interest (the money was not invested in that time).

## Admin-configured terms
- Interest rate
- Interest type: Simple or Compound
- Interest period end date

## Locking
- Terms are editable while the cycle is `Draft`.
- When the cycle becomes `Active`, rate, type and savings dates lock (`Terms_Locked__c = true`).
- The interest period end date can only be **extended**, never shortened, and never past the share-out date.
- Every extension is recorded in `Cycle_Change_Log__c`.
- Each membership stores a rate snapshot (`Rate_Snapshot__c`) at join time.

## Calculation
- **Simple:** `interest = eligible savings x rate`. The more a member saves before the cutoff, the more interest.
- **Compound:** each eligible deposit grows at `rate / interest period months` per month for the whole months
  remaining until the interest period end.

### Worked example (simple, 10%)
Member saves 1,000,000 before the cutoff and 1,000,000 after.
Interest = 100,000. Payout = 1,000,000 + 100,000 + 1,000,000 = 2,100,000.

## Assumptions to confirm
- Compound formula and compounding frequency (monthly assumed).
- Whether `rate` is quoted for the full interest period (assumed) or per year.
