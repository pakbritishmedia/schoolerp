# Development checklist

_Last updated: 2026-12-08_

## Completed
- [x] Architecture, schema design, role matrix, folder structure, design system, roadmap, risks (`docs/ARCHITECTURE.md`)
- [x] Next.js 16 + TypeScript + Tailwind 4 foundation, security headers
- [x] Design system primitives (buttons, cards, forms, badges, KPI cards, tables, tabs, empty states)
- [x] App shell: responsive sidebar / mobile drawer, top bar, notifications link, profile menu
- [x] Seven portal dashboards with role-specific KPIs, quick actions and chart slots
- [x] Module screens for every department (≈60), scoped per portal
- [x] Login, password reset and profile/security screens (UI)
- [x] Client-side validation (admission, leave, password, CSV import)

- [x] Database schema: 7 migrations, ~80 tables (core/RBAC, academics, people, admissions, attendance, leave, exams, homework, fees, ledger, expenses, payroll, transport, library, inventory, certificates, notifications, sync, imports, backups)
- [x] Row level security on every table + private storage buckets with path-based policies
- [x] Workflow functions: approve admission (student ID, enrollment, parent link), attendance lock & corrections, staff check-in/out (server time), leave approval & balances, monthly voucher generation, payments (idempotent, partial, reversal), double-entry ledger posting, expense approval, absence notifications
- [x] `supabase/setup.sql` one-paste installer and `docs/SETUP.md`

## In progress
- [ ] Push to GitHub (`pakbritishmedia/pbss-school-erp`) — waiting for the empty repo
- [ ] Vercel deployment

## Pending (backend phases)
- [ ] Supabase project (owner creating it) and environment variables
- [ ] Apply `supabase/setup.sql` to the live project
- [ ] Supabase Auth: login, reset, logout-all, MFA, login history, failed-login protection
- [ ] Wire every module to real data (server components + server actions)
- [ ] PDF generation (vouchers, receipts, report cards, payslips, certificates)
- [ ] Notifications outbox: in-app, email, push
- [ ] Google Sheets sync with retry and status
- [ ] Reports with Excel/PDF export
- [ ] Backups and restore drill; production verification

## Tests
- [x] Unit: grading/results/positions, attendance %, absence streaks, timetable conflicts, voucher totals, late fines, validation schemas — 18 passing
- [x] `npm run build` (150 static pages), `tsc`, `eslint` clean
- [x] Visual check: desktop and mobile (login, dashboards, admission form, attendance marking)
- [x] Database: 53 RLS isolation & workflow checks passing on local Supabase (`npm run test:db`)

## Outstanding bugs
- None known.

## Required integrations (not configured)
Supabase, Google Sheets/Drive, email (Resend), web push (VAPID). WhatsApp is planned. See `.env.example`.

## Deployment status
Not deployed yet.
