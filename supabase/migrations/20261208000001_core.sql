-- PBSS School ERP · 0001 core: campuses, settings, profiles, RBAC, audit, helpers
create extension if not exists pgcrypto;
create extension if not exists citext;

-- ───────────────────────── generic helpers ─────────────────────────
create or replace function public.set_updated_at() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;

-- ───────────────────────── campuses & settings ─────────────────────────
create table public.campuses (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code ~ '^[A-Z0-9-]{2,12}$'),
  name text not null,
  address text,
  phone text,
  email citext,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.school_settings (
  campus_id uuid primary key references public.campuses(id) on delete cascade,
  school_name text not null default 'Pak British Schooling System',
  logo_path text,
  website text,
  timezone text not null default 'Asia/Karachi',
  currency char(3) not null default 'PKR',
  working_days smallint[] not null default '{1,2,3,4,5,6}', -- ISO weekday 1=Mon
  opens_at time not null default '08:00',
  closes_at time not null default '13:40',
  staff_late_after_minutes int not null default 10 check (staff_late_after_minutes between 0 and 240),
  attendance_lock_days int not null default 2 check (attendance_lock_days between 0 and 60),
  fee_due_day int not null default 10 check (fee_due_day between 1 and 28),
  late_fine_per_day numeric(12,2) not null default 0 check (late_fine_per_day >= 0),
  late_fine_cap numeric(12,2) not null default 0 check (late_fine_cap >= 0),
  student_id_prefix text not null default 'PBSS',
  updated_at timestamptz not null default now()
);

create table public.departments (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  created_at timestamptz not null default now(),
  unique (campus_id, name)
);

create table public.designations (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  is_teaching boolean not null default false,
  created_at timestamptz not null default now(),
  unique (campus_id, name)
);

-- ───────────────────────── identity ─────────────────────────
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  username citext unique check (username is null or username ~ '^[a-z0-9._-]{3,40}$'),
  email citext,
  phone text,
  avatar_path text,
  default_campus_id uuid references public.campuses(id),
  is_active boolean not null default true,
  failed_login_count int not null default 0,
  locked_until timestamptz,
  last_login_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger profiles_updated before update on public.profiles for each row execute function public.set_updated_at();

create table public.roles (
  id uuid primary key default gen_random_uuid(),
  key text not null unique check (key ~ '^[a-z0-9_]{2,40}$'),
  name text not null,
  description text,
  portal text not null check (portal in ('super-admin','principal','admin','teacher','accounts','parent','student')),
  is_system boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.permissions (
  key text primary key check (key ~ '^[a-z_]+\.(view|create|edit|delete|approve|export|manage|own)$'),
  module text not null,
  action text not null,
  description text
);

create table public.role_permissions (
  role_id uuid not null references public.roles(id) on delete cascade,
  permission_key text not null references public.permissions(key) on delete cascade,
  primary key (role_id, permission_key)
);

create table public.user_roles (
  user_id uuid not null references public.profiles(id) on delete cascade,
  role_id uuid not null references public.roles(id) on delete restrict,
  campus_id uuid not null references public.campuses(id),
  department_id uuid references public.departments(id),
  created_at timestamptz not null default now(),
  created_by uuid references public.profiles(id),
  primary key (user_id, role_id, campus_id)
);
create index user_roles_user_idx on public.user_roles(user_id);

-- explicit per-user overrides (grant=true adds, grant=false revokes)
create table public.user_permissions (
  user_id uuid not null references public.profiles(id) on delete cascade,
  permission_key text not null references public.permissions(key) on delete cascade,
  campus_id uuid not null references public.campuses(id),
  granted boolean not null,
  created_at timestamptz not null default now(),
  primary key (user_id, permission_key, campus_id)
);

create table public.login_history (
  id bigint generated always as identity primary key,
  user_id uuid references public.profiles(id) on delete set null,
  identifier citext,
  succeeded boolean not null,
  ip inet,
  user_agent text,
  created_at timestamptz not null default now()
);
create index login_history_user_idx on public.login_history(user_id, created_at desc);

-- ───────────────────────── audit ─────────────────────────
create table public.audit_logs (
  id bigint generated always as identity primary key,
  campus_id uuid,
  user_id uuid,
  action text not null,           -- insert | update | delete | login | approve | ...
  module text not null,           -- table or logical module
  record_id text,
  changes jsonb,
  created_at timestamptz not null default now()
);
create index audit_logs_module_idx on public.audit_logs(module, created_at desc);
create index audit_logs_record_idx on public.audit_logs(record_id);

-- Generic row audit trigger: stores old/new diff. SECURITY DEFINER so ordinary users can't write audit rows directly.
create or replace function public.audit_row() returns trigger language plpgsql security definer set search_path = public as $$
declare
  rec jsonb;
  old_rec jsonb;
  diff jsonb;
begin
  if tg_op = 'DELETE' then rec := to_jsonb(old); else rec := to_jsonb(new); end if;
  if tg_op = 'UPDATE' then
    old_rec := to_jsonb(old);
    select jsonb_object_agg(k, jsonb_build_object('from', old_rec->k, 'to', rec->k)) into diff
      from jsonb_object_keys(rec) k where (rec->k) is distinct from (old_rec->k) and k <> 'updated_at';
    if diff is null then return new; end if;
  elsif tg_op = 'INSERT' then diff := rec;
  else diff := to_jsonb(old);
  end if;
  insert into public.audit_logs(campus_id, user_id, action, module, record_id, changes)
  values (nullif(rec->>'campus_id','')::uuid, auth.uid(), lower(tg_op), tg_table_name, coalesce(rec->>'id', rec->>'student_id'), diff);
  return coalesce(new, old);
end $$;

-- Block physical deletes on records that must be kept (finance, audit).
create or replace function public.prevent_delete() returns trigger language plpgsql as $$
begin raise exception '% records cannot be deleted; use a reversal or cancellation instead', tg_table_name using errcode = '42501'; end $$;

create trigger audit_logs_no_delete before delete or update on public.audit_logs for each row execute function public.prevent_delete();

-- ───────────────────────── document numbering ─────────────────────────
create table public.id_sequences (
  campus_id uuid not null references public.campuses(id),
  scope text not null,          -- e.g. student:2026, voucher:202612
  last_value bigint not null default 0,
  primary key (campus_id, scope)
);

create or replace function public.next_sequence(p_campus uuid, p_scope text) returns bigint
language plpgsql security definer set search_path = public as $$
declare v bigint;
begin
  insert into public.id_sequences(campus_id, scope, last_value) values (p_campus, p_scope, 1)
  on conflict (campus_id, scope) do update set last_value = id_sequences.last_value + 1
  returning last_value into v;
  return v;
end $$;
revoke all on function public.next_sequence(uuid, text) from public, anon, authenticated;

-- ───────────────────────── authorization helpers ─────────────────────────
-- All helpers are SECURITY DEFINER + STABLE so RLS policies can call them without recursion.
create or replace function public.is_super_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.user_roles ur join public.roles r on r.id = ur.role_id
    join public.profiles p on p.id = ur.user_id
    where ur.user_id = auth.uid() and r.key = 'super_admin' and p.is_active
  );
$$;

create or replace function public.user_campus_ids() returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct ur.campus_id), '{}')
  from public.user_roles ur join public.profiles p on p.id = ur.user_id
  where ur.user_id = auth.uid() and p.is_active;
$$;

create or replace function public.has_permission(p_key text, p_campus uuid default null) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_super_admin() or (
    exists (select 1 from public.profiles where id = auth.uid() and is_active)
    and not exists (
      select 1 from public.user_permissions up
      where up.user_id = auth.uid() and up.permission_key = p_key and not up.granted
        and (p_campus is null or up.campus_id = p_campus)
    )
    and (
      exists (
        select 1 from public.user_roles ur
        join public.role_permissions rp on rp.role_id = ur.role_id
        where ur.user_id = auth.uid() and rp.permission_key = p_key
          and (p_campus is null or ur.campus_id = p_campus)
      )
      or exists (
        select 1 from public.user_permissions up
        where up.user_id = auth.uid() and up.permission_key = p_key and up.granted
          and (p_campus is null or up.campus_id = p_campus)
      )
    )
  );
$$;

create or replace function public.has_role(p_role_key text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.user_roles ur join public.roles r on r.id = ur.role_id where ur.user_id = auth.uid() and r.key = p_role_key);
$$;

-- "Today" for the school (Asia/Karachi by default), never the client's clock.
create or replace function public.school_today(p_campus uuid default null) returns date
language sql stable as $$
  select (now() at time zone coalesce((select timezone from public.school_settings where campus_id = p_campus), 'Asia/Karachi'))::date;
$$;

-- Create a profile for every new auth user.
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles(id, email, full_name)
  values (new.id, new.email, coalesce(new.raw_user_meta_data->>'full_name', ''))
  on conflict (id) do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();

-- Users may only change harmless fields on their own profile.
create or replace function public.guard_profile_update() returns trigger language plpgsql as $$
begin
  if auth.uid() = old.id and not public.has_permission('users.edit') then
    if new.is_active is distinct from old.is_active or new.failed_login_count is distinct from old.failed_login_count
       or new.locked_until is distinct from old.locked_until or new.default_campus_id is distinct from old.default_campus_id
       or new.email is distinct from old.email or new.username is distinct from old.username then
      raise exception 'You can only update your name, phone and photo' using errcode = '42501';
    end if;
  end if;
  return new;
end $$;
create trigger profiles_guard before update on public.profiles for each row execute function public.guard_profile_update();

create trigger audit_user_roles after insert or update or delete on public.user_roles for each row execute function public.audit_row();
create trigger audit_role_permissions after insert or update or delete on public.role_permissions for each row execute function public.audit_row();
create trigger audit_user_permissions after insert or update or delete on public.user_permissions for each row execute function public.audit_row();
create trigger audit_school_settings after insert or update on public.school_settings for each row execute function public.audit_row();
