# Roadmap

## Phase 1: Salesforce (portfolio)

1. [x] Data model (11 custom objects)
2. [x] Interest calculator + tests
3. [x] Cycle creation validation (US-301)
4. [x] Cycle term locking while Draft / after activation (US-302)
5. [x] Cycle activation and term locking automation (US-303)
6. [x] Interest period extension controls (US-304)
7. [x] Automatic Cycle Change Log on term changes (US-305)
8. [x] Cycle lifecycle transition enforcement (US-306)
9. [ ] Contribution schedule generator (from start/end date and frequency)
10. [ ] Wallet ledger service (balance = sum of entries, reference-based idempotency)
11. [ ] Rotation slot assignment
12. [ ] Lightning dashboards (member view, group admin view)
13. [ ] Experience Cloud portal for members
14. [ ] Payment gateway integration in test mode (Apex callout + REST webhook)

## Phase 2: Next.js product

Next.js + TypeScript, PostgreSQL + Prisma, Tailwind + shadcn/ui. Money stored as integer kobo.

Funds held via a licensed partner (virtual accounts / BaaS); the ledger mirrors them. Legal review before launch.
