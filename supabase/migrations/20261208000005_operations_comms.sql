-- PBSS School ERP · 0005 transport, library, inventory, certificates, communication, integrations

-- ───────────────────────── transport ─────────────────────────
create table public.transport_vehicles (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  registration_no text not null,
  model text,
  capacity int not null check (capacity > 0),
  driver_name text,
  driver_phone text,
  driver_cnic text check (driver_cnic is null or driver_cnic ~ '^\d{5}-\d{7}-\d$'),
  gps_device_id text,                       -- future GPS integration
  is_active boolean not null default true,
  unique (campus_id, registration_no)
);

create table public.transport_routes (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  vehicle_id uuid references public.transport_vehicles(id),
  monthly_fee numeric(12,2) not null default 0 check (monthly_fee >= 0),
  unique (campus_id, name)
);

create table public.transport_stops (
  id uuid primary key default gen_random_uuid(),
  route_id uuid not null references public.transport_routes(id) on delete cascade,
  name text not null,
  sequence int not null,
  pickup_time time,
  latitude numeric(9,6),
  longitude numeric(9,6),
  unique (route_id, sequence)
);

create table public.student_transport_assignments (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  route_id uuid not null references public.transport_routes(id),
  stop_id uuid references public.transport_stops(id),
  starts_on date not null,
  ends_on date
);
create unique index student_transport_one_active on public.student_transport_assignments(student_id) where ends_on is null;

create table public.vehicle_maintenance (
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null references public.transport_vehicles(id) on delete cascade,
  serviced_on date not null,
  description text not null,
  cost numeric(12,2) check (cost >= 0),
  next_due_on date
);

-- ───────────────────────── library ─────────────────────────
create table public.library_books (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  isbn text,
  title text not null,
  author text,
  publisher text,
  category text,
  published_year int,
  created_at timestamptz not null default now()
);
create index library_books_isbn_idx on public.library_books(campus_id, isbn);

create table public.book_copies (
  id uuid primary key default gen_random_uuid(),
  book_id uuid not null references public.library_books(id) on delete cascade,
  accession_no text not null unique,
  status text not null default 'available' check (status in ('available','issued','lost','damaged','withdrawn'))
);

create table public.book_issues (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  copy_id uuid not null references public.book_copies(id),
  student_id uuid references public.students(id),
  employee_id uuid references public.employees(id),
  issued_on date not null,
  due_on date not null,
  returned_on date,
  fine_amount numeric(10,2) not null default 0 check (fine_amount >= 0),
  issued_by uuid default auth.uid() references public.profiles(id),
  check ((student_id is null) <> (employee_id is null)),
  check (due_on >= issued_on)
);
create unique index book_issues_one_open on public.book_issues(copy_id) where returned_on is null;

-- ───────────────────────── inventory ─────────────────────────
create table public.inventory_items (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  category text not null check (category in ('stationery','furniture','computers','laboratory','sports','other')),
  unit text not null default 'pcs',
  quantity numeric(12,2) not null default 0 check (quantity >= 0),
  reorder_level numeric(12,2) not null default 0,
  location text,
  is_asset boolean not null default false,
  unique (campus_id, name)
);

create table public.inventory_transactions (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.inventory_items(id),
  kind text not null check (kind in ('purchase','issue','return','damage','adjustment')),
  quantity numeric(12,2) not null check (quantity > 0),
  unit_cost numeric(12,2),
  vendor_id uuid references public.vendors(id),
  issued_to text,
  notes text,
  created_by uuid default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now()
);

create or replace function public.apply_inventory_tx() returns trigger language plpgsql as $$
begin
  update public.inventory_items set quantity = quantity + case when new.kind in ('purchase','return') then new.quantity
                                                              when new.kind = 'adjustment' then 0 else -new.quantity end
  where id = new.item_id;
  return new;
end $$;
create trigger inventory_tx_apply after insert on public.inventory_transactions for each row execute function public.apply_inventory_tx();
create trigger inventory_tx_no_delete before delete or update on public.inventory_transactions for each row execute function public.prevent_delete();

-- ───────────────────────── certificates ─────────────────────────
create table public.certificate_templates (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  kind text not null check (kind in ('student_id','teacher_id','employee_id','admission_letter','bonafide','character','leaving','transfer')),
  name text not null,
  body text not null,                       -- template with {{placeholders}}
  is_active boolean not null default true
);

create table public.certificates (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  template_id uuid not null references public.certificate_templates(id),
  serial_no text not null,
  student_id uuid references public.students(id),
  employee_id uuid references public.employees(id),
  data jsonb not null default '{}',
  storage_path text,
  issued_by uuid default auth.uid() references public.profiles(id),
  issued_at timestamptz not null default now(),
  revoked_at timestamptz,
  unique (campus_id, serial_no)
);

-- ───────────────────────── communication ─────────────────────────
create table public.calendar_events (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  title text not null,
  kind text not null default 'event' check (kind in ('event','holiday','exam','meeting')),
  starts_at timestamptz not null,
  ends_at timestamptz,
  audience text[] not null default '{all}'
);

create table public.announcements (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  title text not null,
  body text not null,
  audience_roles text[] not null default '{}',     -- empty = everyone
  section_ids uuid[] not null default '{}',        -- empty = all sections
  channels text[] not null default '{in_app}',
  publish_at timestamptz not null default now(),
  created_by uuid default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now()
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  category text not null,
  title text not null,
  body text,
  link text,
  dedupe_key text,                                 -- prevents duplicates on retried automations
  read_at timestamptz,
  created_at timestamptz not null default now(),
  unique (user_id, dedupe_key)
);
create index notifications_user_idx on public.notifications(user_id, created_at desc);

create table public.notification_preferences (
  user_id uuid not null references public.profiles(id) on delete cascade,
  category text not null,
  channel text not null check (channel in ('email','push','whatsapp')),
  enabled boolean not null default true,
  primary key (user_id, category, channel)
);

create table public.push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  endpoint text not null unique,
  p256dh text not null,
  auth text not null,
  created_at timestamptz not null default now()
);

-- Outbox processed by a server job; external channels are optional and never block the app.
create table public.notification_deliveries (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null references public.notifications(id) on delete cascade,
  channel text not null check (channel in ('email','push','whatsapp')),
  status text not null default 'pending' check (status in ('pending','sent','failed','skipped')),
  attempts int not null default 0,
  last_error text,
  next_attempt_at timestamptz not null default now(),
  sent_at timestamptz,
  unique (notification_id, channel)
);

create or replace function public.notify_user(p_user uuid, p_category text, p_title text, p_body text, p_link text, p_dedupe text)
returns uuid language plpgsql security definer set search_path = public as $$
declare nid uuid;
begin
  insert into public.notifications(user_id, category, title, body, link, dedupe_key)
  values (p_user, p_category, p_title, p_body, p_link, p_dedupe)
  on conflict (user_id, dedupe_key) do nothing
  returning id into nid;
  if nid is not null then
    insert into public.notification_deliveries(notification_id, channel)
    select nid, c from unnest(array['email','push']) c
    where coalesce((select enabled from public.notification_preferences where user_id = p_user and category = p_category and channel = c), true);
  end if;
  return nid;
end $$;
revoke all on function public.notify_user(uuid, text, text, text, text, text) from public, anon, authenticated;

-- Automation: notify linked parents when a student is marked absent (idempotent per student/day).
create or replace function public.on_student_absent() returns trigger language plpgsql security definer set search_path = public as $$
declare par record; sname text;
begin
  if new.status = 'absent' and (tg_op = 'INSERT' or old.status is distinct from 'absent') then
    select full_name into sname from public.students where id = new.student_id;
    for par in select p.profile_id from public.parent_students ps join public.parents p on p.id = ps.parent_id
               where ps.student_id = new.student_id and p.profile_id is not null loop
      perform public.notify_user(par.profile_id, 'student_absence', sname || ' was marked absent',
        'Marked absent on ' || to_char(new.attendance_date, 'DD Mon YYYY') || '.', '/parent/my/attendance',
        'absent:' || new.student_id || ':' || new.attendance_date);
    end loop;
  end if;
  return new;
end $$;
create trigger student_attendance_absent_notify after insert or update of status on public.student_attendance
  for each row execute function public.on_student_absent();

-- ───────────────────────── integrations, sync, imports, backups ─────────────────────────
create table public.integrations (
  key text primary key check (key in ('google_sheets','google_drive','email','push','whatsapp')),
  is_enabled boolean not null default false,
  settings jsonb not null default '{}',            -- non-secret settings only; secrets live in env vars
  last_checked_at timestamptz,
  last_status text
);

create table public.sync_queue (
  id bigint generated always as identity primary key,
  target text not null default 'google_sheets',
  tab text not null,
  record_id text not null,
  op text not null check (op in ('upsert','delete')),
  status text not null default 'pending' check (status in ('pending','done','failed')),
  attempts int not null default 0,
  last_error text,
  enqueued_at timestamptz not null default now(),
  processed_at timestamptz,
  unique (target, tab, record_id, status)
);

create table public.sync_logs (
  id bigint generated always as identity primary key,
  target text not null,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  rows_ok int not null default 0,
  rows_failed int not null default 0,
  triggered_by text not null default 'schedule' check (triggered_by in ('schedule','manual','retry')),
  error text
);

create table public.import_jobs (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  kind text not null check (kind in ('students','employees','parents','attendance','fees')),
  file_name text not null,
  status text not null default 'validated' check (status in ('validated','committed','failed')),
  total_rows int not null,
  valid_rows int not null,
  errors jsonb not null default '[]',
  created_by uuid default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now(),
  committed_at timestamptz
);

create table public.backup_logs (
  id bigint generated always as identity primary key,
  kind text not null check (kind in ('database','storage','restore_test')),
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  size_bytes bigint,
  location text,
  status text not null default 'running' check (status in ('running','succeeded','failed')),
  notes text
);
