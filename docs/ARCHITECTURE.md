# PBSS School ERP — Architecture & Implementation Plan

Pak British Schooling System (PBSS) · single campus at launch, multi-campus ready · English · PKR · Asia/Karachi

---

## 1. Specification analysis (summary)

The spec describes a full institutional ERP: 7 role portals over one database, ~20 functional modules,
strict data isolation (parents/students/teachers), auditable finance with a double-entry ledger, a
Google Sheets reporting mirror, and production-grade security. The hard requirements that shape the
architecture are:

| Requirement | Architectural consequence |
|---|---|
| Authorization must not rely on the frontend | Every table has RLS; server actions re-check permissions; service-role key is server-only |
| Custom roles + granular permissions | Permission keys (`module.action`) stored in DB; roles are data, not code |
| Parents/students only see their own records | RLS helper functions (`my_student_ids()`) used in every student-scoped policy |
| Teachers limited to assigned classes/subjects | `teacher_assignments` + helper `teaches_section()` used in attendance/marks/homework policies |
| Finance never hard-deleted | No DELETE grants on finance tables; reversals are new rows; triggers block updates to posted rows |
| Idempotent automation | Unique keys (e.g. `fee_vouchers(student_id, billing_month)`) + `ON CONFLICT DO NOTHING` |
| Multi-campus later | `campus_id` on every operational table, defaulted from settings; RLS scoped by user campus |
| Sheets is a mirror, not source of truth | Outbox table (`sync_queue`) + server job; app never reads from Sheets |
| Timezone correctness | All timestamps `timestamptz` (UTC); "school dates" are `date` computed in Asia/Karachi on the server |

Ambiguities resolved (configurable, documented): student ID format `PBSS-{YYYY}-{00001}`; voucher numbers
`FV-{YYYYMM}-{seq}`; receipts `RC-{YYYYMM}-{seq}`; grading scale is a table (default A+…F); attendance
is "final" after the configured lock window (default end of day + 2 days), after which only a correction
request approved by principal/admin can change it.

## 2. Overall architecture

```
Browser (React 19 / Next.js App Router, Tailwind)
   │  server components fetch with the *user's* Supabase session (RLS applies)
   │  mutations go through Server Actions  → zod validation → permission check → Supabase (user JWT)
   │  privileged jobs (user creation, sync, cron) → Route Handlers with service role, server-only
   ▼
Supabase
   ├─ Auth (email/password, password reset, MFA TOTP, session revocation)
   ├─ Postgres (schema + RLS + SECURITY DEFINER helpers + audit triggers + RPC for transactional workflows)
   ├─ Storage (private buckets: avatars, student-docs, employee-docs, homework, documents; signed URLs)
   └─ pg_cron (optional) / Vercel Cron → /api/cron/* (fee generation, late fines, sync, reminders)
Integrations (server-only adapters, each optional & env-gated)
   ├─ Google Sheets/Drive (service account) ← sync_queue outbox
   ├─ Email (Resend or SMTP)               ← notification_deliveries outbox
   ├─ Web Push (VAPID)                      ← notification_deliveries outbox
   └─ WhatsApp (interface only, future)
```

Key rules:
- **Transactional workflows run as Postgres functions** (`approve_admission`, `record_payment`,
  `generate_monthly_vouchers`, `post_journal_entry`, `process_payroll`, `submit_attendance`), so a
  multi-table operation is atomic and authorization is checked inside the DB too.
- **Portals** are route groups that share one shell, components, and data layer. The nav is built from
  the user's permission set, so custom roles automatically get the right menu.

## 3. Database schema (summary — full DDL in `supabase/migrations`)

Conventions: `uuid` PKs (`gen_random_uuid()`), `campus_id` FK, `created_at/updated_at/created_by`,
`deleted_at` for soft delete on master data, `CHECK` constraints for enums (text + check is easier to
evolve than PG enums), money as `numeric(12,2)`.

**Core / security**: `campuses`, `school_settings` (1 per campus), `profiles` (1:1 `auth.users`),
`roles`, `permissions`, `role_permissions`, `user_roles` (user, role, campus), `user_permissions`
(explicit grant/deny overrides), `departments`, `designations`, `login_history`, `audit_logs`.

**Academic**: `academic_years`, `terms`, `holidays`, `classes`, `sections` (class teacher, capacity),
`subjects`, `class_subjects` (weightage), `teacher_assignments` (employee × section × subject × year),
`periods` (bell schedule), `rooms`, `timetable_entries` (section × day × period → subject, teacher, room;
unique constraints prevent teacher/room/section double-booking).

**People**: `students` (student_no unique, profile_id nullable), `student_enrollments` (student × section ×
year — history; promotions/transfers are new rows), `parents`, `parent_students`, `admissions`
(status workflow, payload JSON for submitted data), `student_documents`, `student_medical` (separate
table, stricter RLS), `disciplinary_records`, `employees` (employee_no, department, designation, salary
link), `employee_documents`.

**Attendance**: `student_attendance` (unique student × date), `student_attendance_audit`,
`attendance_corrections` (request/approve), `employee_attendance` (unique employee × date, server
timestamps for check-in/out), `leave_types`, `leave_balances`, `leave_requests`.

**Exams**: `grading_scales`, `grading_scale_bands`, `examinations`, `examination_subjects`
(exam × class × subject, total/passing marks, date), `marks` (unique exam_subject × student; status
draft/submitted/approved), `result_summaries` (materialised per exam × student, recomputed by function),
`report_card_remarks`.

**Homework**: `homework`, `homework_attachments`, `homework_submissions`.

**Finance**: `fee_heads`, `fee_structures` (class × head × amount × frequency), `student_fee_assignments`
(discounts, scholarships, transport), `fee_concessions`, `fee_vouchers` + `fee_voucher_lines`,
`payments` (unique reference per method), `payment_allocations`, `refunds`, `fine_policies`,
`accounts` (chart of accounts), `journal_entries` + `journal_entry_lines` (balanced via constraint
trigger), `vendors`, `expense_categories`, `expenses`, `budgets`, `petty_cash_transactions`.

**HR / Payroll**: `salary_components`, `employee_salary_structures`, `payroll_runs`, `payroll_items`
(payslip lines), `salary_advances`.

**Operations**: `transport_vehicles`, `transport_routes`, `transport_stops`,
`student_transport_assignments`, `vehicle_maintenance`; `library_books`, `book_copies`, `book_issues`;
`inventory_categories`, `inventory_items`, `inventory_transactions`, `assets`; `certificate_templates`,
`certificates` (serial numbers).

**Communication / platform**: `announcements` (audience: role/class/section), `notifications`,
`notification_preferences`, `notification_deliveries` (outbox, per channel), `push_subscriptions`,
`calendar_events`, `integrations`, `sync_queue`, `sync_logs`, `import_jobs`, `import_rows`,
`backup_logs`, `id_sequences` (gap-tolerant document numbering).

Relationship highlights:
```
auth.users 1─1 profiles 1─* user_roles *─1 roles *─* permissions
profiles 1─0..1 students / employees / parents
students *─* parents (parent_students)
students 1─* student_enrollments *─1 sections *─1 classes ; sections *─1 academic_years
employees 1─* teacher_assignments *─1 sections, subjects
examinations 1─* examination_subjects 1─* marks *─1 students
fee_vouchers 1─* fee_voucher_lines ; payments 1─* payment_allocations *─1 fee_vouchers
payments/expenses/payroll_runs ─► journal_entries 1─* journal_entry_lines *─1 accounts
```

## 4. Role & permission matrix

Permissions are `module.action` keys. Actions: `view`, `create`, `edit`, `delete`, `approve`, `export`.
Scope modifiers are enforced by RLS (e.g. a teacher with `attendance.create` can only insert for their
assigned sections; a parent with `students.view` only sees linked children).

| Module | Super Admin | Principal | School Admin | Teacher | Accounts & HR | Parent | Student |
|---|---|---|---|---|---|---|---|
| users / roles / permissions | full | view | view | – | – | – | – |
| settings | full | view | edit (academic) | – | edit (finance) | – | – |
| admissions | full | view, approve | full | – | view | – | – |
| students | full | view, export | full | view (own classes) | view | view (children) | view (self) |
| student medical | full | view | view, edit | view (own classes, emergency) | – | view (children) | view (self) |
| academics (years, classes, subjects) | full | view, approve | full | view | view | – | – |
| timetable | full | view | full | view (own) | – | view (children) | view (self) |
| student attendance | full | view, approve corrections | full | create/edit (own sections, before lock) | view | view (children) | view (self) |
| staff attendance | full | view | view | self check-in/out | full | – | – |
| examinations & marks | full | view, approve, publish | full | enter marks (own subjects) | – | view published | view published (self) |
| homework | full | view | view | full (own) | – | view (children) | view, submit (self) |
| fees & payments | full | view | view | – | full (no hard delete) | view (children) | view (self) |
| accounts / ledger / expenses | full | view | – | – | full | – | – |
| HR / employees | full | view | view, edit (non-salary) | view (self) | full | – | – |
| leave | full | approve | approve (staff) | apply | approve, full | – | – |
| payroll | full | view | – | view (own payslips) | full | – | – |
| transport / library / inventory | full | view | full | library borrow | inventory, transport fees | view (children) | view (self) |
| certificates & ID cards | full | approve | create | – | receipts/payslips | – | – |
| announcements & notifications | full | create | create | create (own classes) | create (finance) | read | read |
| reports | all | all | academic, admin | own classes | finance, HR | – | – |
| audit logs | view | view | – | – | – | – | – |
| integrations / backups | full | – | – | – | – | – | – |

Hard rules regardless of custom permissions: only Super Admin can change role/permission tables
(enforced in RLS, so Accounts can never escalate); audit logs are insert-only via triggers.

## 5. Folder structure

```
pbss-school-erp/
├─ supabase/
│  ├─ config.jsonc
│  ├─ migrations/            0001_core.sql … (ordered, idempotent where possible)
│  ├─ seed.sql               roles, permissions, demo campus/settings (no real PII)
│  └─ tests/                 pgTAP-style RLS tests (sql)
├─ src/
│  ├─ app/
│  │  ├─ (auth)/login, forgot-password, reset-password
│  │  ├─ (app)/                       authenticated shell (sidebar + topbar)
│  │  │  ├─ dashboard/                role-aware dashboard (7 portal dashboards)
│  │  │  ├─ admissions/ students/ parents/ academics/ timetable/
│  │  │  ├─ attendance/ exams/ homework/
│  │  │  ├─ finance/ (fees, vouchers, payments, accounts, expenses)
│  │  │  ├─ hr/ (employees, leave, payroll, staff-attendance)
│  │  │  ├─ transport/ library/ inventory/ certificates/
│  │  │  ├─ announcements/ notifications/ reports/ audit/
│  │  │  ├─ settings/ (school, users, roles, integrations, sync, backups)
│  │  │  └─ me/ (profile, security, sessions, preferences)
│  │  ├─ api/ (cron/*, sync/*, pdf/*, export/*)  server-only route handlers
│  │  └─ apply/ (public admission application form)
│  ├─ components/ ui/ (design system primitives) layout/ charts/ data-table/ forms/
│  ├─ features/<module>/ (actions.ts, queries.ts, schemas.ts, components/)
│  ├─ lib/
│  │  ├─ supabase/ (server.ts, client.ts, admin.ts, proxy.ts)
│  │  ├─ auth/ (session.ts, permissions.ts, guards.ts)
│  │  ├─ integrations/ (google-sheets.ts, email.ts, push.ts, whatsapp.ts)
│  │  ├─ pdf/ validation/ utils/ (dates.ts tz helpers, money.ts PKR)
│  ├─ types/database.ts (generated by `supabase gen types`)
│  └─ proxy.ts (session refresh + route protection)
├─ tests/ (vitest unit tests; e2e later)
└─ docs/ (ARCHITECTURE, SETUP, DEPLOYMENT, SECURITY, BACKUP, TESTING, CHECKLIST)
```

## 6. UI/UX design system

- **Colours** (Tailwind tokens): `navy #172B4D` (primary, sidebar), `brand #B51F32` (CTA accents,
  destructive), `gold #D5B36A` (highlights, badges), `surface #F3F5F8` (app background), `ink #202938`
  (text), white cards. Status: success `#15803D`, warning `#B45309`, danger `#B91C1C`, info `#1D4ED8`.
- **Type**: Inter (UI), tabular numerals for money/marks; scale 12/14/16/20/24/30.
- **Shape**: cards `rounded-xl`, `shadow-sm`, 1px `border-slate-200`; 4px spacing grid; 24px page gutters
  (16px mobile).
- **Layout**: fixed navy sidebar (collapsible; becomes a drawer on < 1024px), top bar with search,
  notifications bell, profile menu. Mobile bottom-sheet actions for teachers/parents.
- **Components**: Button, Input, Select, Textarea, Checkbox, Badge/StatusPill, Card, KpiCard, DataTable
  (server-side search/filter/paginate, empty/loading/error states), Dialog, Drawer, Tabs, Toast,
  EmptyState, PageHeader, Charts (Recharts, brand palette).
- **Mobile**: attendance marking is a one-thumb list with large P/A/L/Lv toggles and a sticky submit bar;
  parent portal uses card stacks per child, not tables.
- Motion limited to 150–200ms fades/slides; respects `prefers-reduced-motion`.

## 7. Development roadmap

| Phase | Scope | Exit criteria |
|---|---|---|
| 1 Foundation | Next.js, TS, Tailwind tokens, Supabase clients, auth (login/reset/logout-all), proxy route protection, app shell | Can log in/out against local Supabase; protected routes redirect |
| 2 Core architecture | Full schema migrations, RBAC tables + helper functions, RLS on all tables, seed roles/permissions, nav from permissions, 7 portal dashboards (real queries), audit triggers | RLS isolation tests pass; each seeded role sees its dashboard |
| 3 Students & academics | Academic years/terms, classes/sections/subjects, admissions workflow → student, parents, student profile, timetable w/ conflict detection, bulk import | Admission → student → enrollment → parent link E2E |
| 4 Attendance & exams | Student attendance (bulk, lock, corrections), staff check-in/out, reports, exams, marks, results, report-card PDF | Duplicate prevention + teacher scope tests; result calc unit tests |
| 5 Finance & HR | Fee structures, voucher generation, payments, fines, discounts, ledger, expenses, employees, leave, payroll, payslips | Ledger balances; idempotent voucher generation; payroll calc tests |
| 6 Departments | Homework, transport, library, inventory, certificates/ID cards, announcements | CRUD + RLS tests per module |
| 7 Integrations & reporting | Notification outbox (in-app, email, push), Sheets sync w/ retry, reports center, Excel/PDF export, audit viewer | Sync works with creds or reports "not configured" honestly |
| 8 Production | Security review, perf indexes, backups docs, Vercel deploy, prod verification | Checklist complete |

## 8. Module dependencies

```
Core (campuses, settings, profiles, RBAC, audit) ─┬─► Academics (years, classes, sections, subjects)
                                                  │        └─► Admissions ─► Students/Parents ─► Enrollments
                                                  │                                   ├─► Attendance ─► Reports
                                                  │                                   ├─► Exams/Marks ─► Results ─► Report cards
                                                  │                                   ├─► Homework
                                                  │                                   ├─► Fees ─► Payments ─► Ledger
                                                  │                                   └─► Transport / Library
                                                  └─► Employees ─► Teacher assignments ─► Timetable
                                                           ├─► Staff attendance ─► Leave ─► Payroll ─► Ledger
                                                           └─► Inventory/Assets
Notifications outbox ◄─ (attendance, results, fees, leave, homework)   Sheets sync ◄─ (all, via sync_queue)
```

## 9. Security risks & mitigations

| Risk | Mitigation |
|---|---|
| Cross-family data leak (parent sees another child) | RLS via `my_student_ids()`; signed URLs only for docs of permitted students; automated isolation tests |
| Teacher edits marks/attendance outside assignment | RLS `WITH CHECK teaches_section()`; lock windows; audit trail table |
| Privilege escalation (accounts edits roles) | `roles/permissions/user_roles` writable only when `is_super_admin()`; changes audited |
| Service-role key leak | Only in server env (`SUPABASE_SERVICE_ROLE_KEY`), imported from `server-only` module; never `NEXT_PUBLIC_` |
| Financial tampering / deletion | No DELETE policies; triggers block UPDATE of posted/finalised rows; reversals; unique payment refs |
| Broken auth/session theft | Supabase httpOnly cookies refreshed in proxy; `getUser()` (server-verified) not `getSession()`; logout-all = `signOut({scope:'global'})`; MFA optional |
| Brute-force login | Supabase auth rate limits + app-level failed-login counter and temporary lock; login history |
| XSS | React escaping; no `dangerouslySetInnerHTML` for user data; CSP headers |
| CSRF | Server Actions are POST with origin checks (Next built-in); cookies `SameSite=Lax` |
| SQL injection | Supabase query builder / parameterised RPC only; no string-built SQL |
| Malicious uploads | MIME + size allow-list validated server-side and by bucket policy; private buckets |
| Medical data exposure | Separate `student_medical` table with narrower policy; never synced to Sheets |
| Sheets leak of PII | Sync column allow-lists per tab; excludes CNIC, medical, contacts where not needed |
| Duplicate automation | Unique constraints + idempotent functions; job run log |
| Timezone bugs | `timestamptz` storage; `school_today()` SQL helper uses settings timezone |
| Data loss | Supabase daily backups (paid) or scheduled `pg_dump` via GitHub Action to private storage on free tier; storage bucket export; restore drill documented |

## 10. Implementation plan

Work proceeds phase by phase in this repository; each phase ends with migrations applied to a local
Supabase stack, RLS/unit tests passing, `npm run build` green, and `docs/CHECKLIST.md` updated.
Integrations that need credentials (Google, email, push) are built behind adapters that report
"Not configured" in Settings until their env vars are present.
