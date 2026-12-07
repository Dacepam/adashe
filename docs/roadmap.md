# Roadmap

## Phase 1: Salesforce (portfolio)
1. [x] Data model (11 custom objects)
2. [x] Interest calculator + tests
3. [ ] Cycle lock: validation rules + Apex trigger (terms editable only in Draft; interest period extend-only)
4. [ ] Cycle Change Log written automatically on extension
5. [ ] Contribution schedule generator (from start/end date and frequency)
6. [ ] Wallet ledger service (balance = sum of entries, reference-based idempotency)
7. [ ] Rotation slot assignment
8. [ ] Lightning dashboards (member view, group admin view)
9. [ ] Experience Cloud portal for members
10. [ ] Payment gateway integration in test mode (Apex callout + REST webhook)

## Phase 2: Next.js product
Next.js + TypeScript, PostgreSQL + Prisma, Tailwind + shadcn/ui. Money stored as integer kobo.
Funds held via a licensed partner (virtual accounts / BaaS); the ledger mirrors them. Legal review before launch.
