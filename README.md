# PBSS School ERP

School ERP and management system for **Pak British Schooling System (PBSS)**.
Next.js (App Router) · TypeScript · Tailwind CSS · Supabase (planned) · Vercel.

> **Status: frontend preview.** The interface for all seven portals is built. The database is **not
> connected yet**: lists and KPIs show empty states, and save/submit actions are disabled. No sample data
> is shown anywhere. See [`docs/CHECKLIST.md`](docs/CHECKLIST.md) for progress.

## Portals

| Portal | URL |
|---|---|
| Super Admin | `/super-admin` |
| Principal | `/principal` |
| School Admin | `/admin` |
| Teacher | `/teacher` |
| Accounts & HR | `/accounts` |
| Parent | `/parent` |
| Student | `/student` |

Each portal only exposes the modules its role is allowed to use (e.g. `/student/settings/roles` is a 404).
While the backend is unconnected, `/login` offers "Preview a portal" links; these are removed when
Supabase Auth is enabled.

## What works today (without a backend)

- Responsive app shell, sidebar/drawer navigation and PBSS design system
- ~60 module screens across admissions, students, academics, timetable, attendance, exams, homework,
  fees, ledger, HR, payroll, transport, library, inventory, certificates, communication, reports, audit
  and settings
- Client-side validation: admission form (CNIC/B-Form and Pakistani mobile formats, document type/size),
  leave application, password change, login
- CSV bulk-import validator with per-row errors, duplicate detection and downloadable error report
- Printable report-card template, school calendar and staff clock in Asia/Karachi time
- Tested domain logic in `src/lib`: grading/results/positions, attendance %, timetable conflict
  detection, voucher totals and late fines

## Getting started

```bash
npm install
cp .env.example .env.local   # optional for now
npm run dev                  # http://localhost:3000
```

Scripts: `npm run build`, `npm run lint`, `npm run typecheck`, `npm test`.

## Project structure

```
src/app/(portal)/[portal]/            portal layout + dashboard
src/app/(portal)/[portal]/[...module] every module screen (statically generated)
src/app/login, forgot-password        auth screens
src/components/ui                     design-system primitives
src/components/layout                 app shell, sidebar, logo
src/components/modules                purpose-built screens (forms, attendance, timetable…)
src/config/portals.ts                 portal definitions, nav, KPIs, quick actions
src/config/modules.ts                 module registry (columns, filters, actions, permission keys)
src/config/permissions.ts             default role → permission matrix
src/lib                               domain logic + validation schemas (shared with the backend later)
tests/                                vitest unit tests
docs/                                 architecture, checklist
```

## Deploying to Vercel

1. Import this GitHub repository in Vercel (framework preset: Next.js, no overrides needed).
2. No environment variables are required for the preview build.
3. When the backend is ready, add the Supabase variables from `.env.example` in
   Vercel → Project → Settings → Environment Variables. `SUPABASE_SERVICE_ROLE_KEY` must only ever be
   set there, never in code or chat.

## Next: backend

The planned schema, RLS strategy, role matrix and security model are in
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).
