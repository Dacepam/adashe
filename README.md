# Adashe

A savings-group (ajo / esusu / thrift) management platform. Groups register, members join one or more groups,
contribute on a schedule, and earn interest under rules the group admin sets.

**Phase 1 (this repo):** Salesforce native app, built with custom objects, Apex and Lightning.
**Phase 2:** Next.js + PostgreSQL product version (same data model, see `docs/data-model.md`).

## Problem
Groups track contributions in a notebook. Payments are disputed, and receipts pile up with one person.
This app records every contribution against a member and a group, in one place.

## Features (planned)
- Multiple groups per member, and multiple members per group
- Group types: fixed savings, savings with interest, rotating payout
- Savings cycle with a separate, shorter interest period
- Admin-set interest rate and type (simple or compound), locked once the cycle is active
- Interest period can be extended (never shortened) with an audit trail
- Member wallet backed by an immutable ledger
- Interest calculator with unit tests

## Docs
- [Data model](docs/data-model.md)
- [Interest rules](docs/interest-rules.md)
- [Roadmap](docs/roadmap.md)

## Setup
Requires the [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli).

```bash
# Option A: Developer Edition org
sf org login web --alias adashe-dev
sf project deploy start --source-dir force-app --target-org adashe-dev
sf org assign permset --name Adashe_Admin --target-org adashe-dev
sf apex run test --target-org adashe-dev --result-format human

# Option B: scratch org
sf org create scratch --definition-file config/project-scratch-def.json --alias adashe-scratch --set-default
sf project deploy start
sf org assign permset --name Adashe_Admin
```

Then open the org, launch the **Adashe** app from the App Launcher.

## Status
Data model and interest calculator drafted. Next: cycle lock triggers/validation, contribution schedule generator,
wallet ledger service, Experience Cloud member portal, payment-gateway integration (test mode).
