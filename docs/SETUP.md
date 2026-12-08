# Supabase setup & first admin

## 1. Create the database
1. Create a new Supabase project (region: Mumbai `ap-south-1` is closest to Pakistan).
2. Open **SQL Editor → New query**, paste the whole of [`supabase/setup.sql`](../supabase/setup.sql) and click **Run**.
   It creates all tables, security rules (RLS), workflow functions, private storage buckets, the default
   campus ("Main Campus"), roles and permissions, chart of accounts, leave types, grading scale and bell schedule.
   Run it **once** on an empty project.
   - Alternative with the CLI: `npx supabase link --project-ref <ref>` then `npx supabase db push`.
3. **Authentication → Providers → Email**: keep enabled; turn off "Allow new users to sign up"
   (accounts are created by the school, not self-registration).
4. **Authentication → URL configuration**: set Site URL to your Vercel URL and add
   `https://<your-domain>/reset-password` to redirect URLs.

## 2. Create the first Super Admin
1. **Authentication → Users → Add user** with the principal/owner email and a strong password.
2. In SQL Editor run (replace the email):
   ```sql
   insert into public.user_roles(user_id, role_id, campus_id)
   select u.id, r.id, c.id
   from auth.users u, public.roles r, public.campuses c
   where u.email = 'owner@example.com' and r.key = 'super_admin' and c.code = 'MAIN';
   update public.profiles set full_name = 'Owner Name' where email = 'owner@example.com';
   ```
3. All other users are then created from **Settings → Users** inside the app.

## 3. Environment variables (Vercel → Project → Settings → Environment Variables)
| Variable | Where to find it | Exposed to browser? |
|---|---|---|
| `NEXT_PUBLIC_SUPABASE_URL` | Supabase → Settings → API → Project URL | yes (safe) |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | Supabase → Settings → API → publishable/anon key | yes (safe, RLS applies) |
| `SUPABASE_SERVICE_ROLE_KEY` | Supabase → Settings → API → service_role/secret key | **never** — server only |

Never paste the service-role key into chat, code, or any `NEXT_PUBLIC_` variable.

## 4. Verify security locally (developers)
```bash
npx supabase start          # needs Docker
npm run test:db             # 53 RLS & workflow checks, all in a rolled-back transaction
```

## Backups
- Free plan: no automatic backups. Schedule a nightly `pg_dump` (e.g. GitHub Action with the DB
  connection string as a secret) to private storage, and export storage buckets weekly. Record each run
  in `backup_logs`. Test a restore into a scratch project every term.
- Pro plan: daily backups are automatic; PITR optional.
- Google Sheets sync is a reporting mirror, **not** a backup.
