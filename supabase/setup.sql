-- PBSS School ERP · complete database setup (generated from supabase/migrations)
-- Run once in the Supabase SQL editor of a NEW, empty project.

-- ==== 20261208000001_core.sql ====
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


-- ==== 20261208000002_academics_people.sql ====
-- PBSS School ERP · 0002 academics, people, admissions

create table public.academic_years (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,                      -- e.g. 2026-27
  starts_on date not null,
  ends_on date not null,
  is_current boolean not null default false,
  status text not null default 'planned' check (status in ('planned','active','archived')),
  created_at timestamptz not null default now(),
  check (ends_on > starts_on),
  unique (campus_id, name)
);
create unique index academic_years_one_current on public.academic_years(campus_id) where is_current;

create table public.terms (
  id uuid primary key default gen_random_uuid(),
  academic_year_id uuid not null references public.academic_years(id) on delete cascade,
  name text not null,
  starts_on date not null,
  ends_on date not null,
  check (ends_on >= starts_on),
  unique (academic_year_id, name)
);

create table public.holidays (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  starts_on date not null,
  ends_on date not null,
  check (ends_on >= starts_on)
);

create table public.classes (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  sort_order int not null default 0,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  unique (campus_id, name)
);

create table public.rooms (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  capacity int check (capacity > 0),
  unique (campus_id, name)
);

-- ───────────────────────── employees (needed by sections/teachers) ─────────────────────────
create table public.employees (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  profile_id uuid unique references public.profiles(id) on delete set null,
  employee_no text not null,
  full_name text not null,
  photo_path text,
  cnic text check (cnic is null or cnic ~ '^\d{5}-\d{7}-\d$'),
  phone text,
  email citext,
  address text,
  department_id uuid references public.departments(id),
  designation_id uuid references public.designations(id),
  employment_type text not null default 'permanent' check (employment_type in ('permanent','contract','visiting','probation')),
  joined_on date not null,
  left_on date,
  qualifications text,
  experience_years numeric(4,1) check (experience_years >= 0),
  emergency_contact_name text,
  emergency_contact_phone text,
  supervisor_id uuid references public.employees(id),
  status text not null default 'active' check (status in ('active','on_leave','resigned','terminated')),
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (campus_id, employee_no),
  unique (campus_id, cnic)
);
create trigger employees_updated before update on public.employees for each row execute function public.set_updated_at();
create trigger audit_employees after insert or update or delete on public.employees for each row execute function public.audit_row();

create table public.employee_documents (
  id uuid primary key default gen_random_uuid(),
  employee_id uuid not null references public.employees(id) on delete cascade,
  title text not null,
  storage_path text not null,
  uploaded_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table public.sections (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  class_id uuid not null references public.classes(id),
  academic_year_id uuid not null references public.academic_years(id),
  name text not null,
  class_teacher_id uuid references public.employees(id),
  room_id uuid references public.rooms(id),
  capacity int not null default 35 check (capacity between 1 and 200),
  created_at timestamptz not null default now(),
  unique (class_id, academic_year_id, name)
);

create table public.subjects (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  code text not null check (code ~ '^[A-Z0-9-]{2,12}$'),
  name text not null,
  deleted_at timestamptz,
  unique (campus_id, code)
);

create table public.class_subjects (
  class_id uuid not null references public.classes(id) on delete cascade,
  subject_id uuid not null references public.subjects(id) on delete cascade,
  academic_year_id uuid not null references public.academic_years(id),
  weightage numeric(5,2) not null default 100 check (weightage > 0 and weightage <= 100),
  primary key (class_id, subject_id, academic_year_id)
);

create table public.teacher_assignments (
  id uuid primary key default gen_random_uuid(),
  employee_id uuid not null references public.employees(id),
  section_id uuid not null references public.sections(id) on delete cascade,
  subject_id uuid not null references public.subjects(id),
  created_at timestamptz not null default now(),
  unique (section_id, subject_id, employee_id)
);
create index teacher_assignments_emp_idx on public.teacher_assignments(employee_id);

create table public.periods (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  number smallint not null,
  label text not null,
  starts_at time not null,
  ends_at time not null,
  is_break boolean not null default false,
  check (ends_at > starts_at),
  unique (campus_id, number, is_break)
);

-- Unique indexes make double-booking impossible at the database level.
create table public.timetable_entries (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  academic_year_id uuid not null references public.academic_years(id),
  section_id uuid not null references public.sections(id) on delete cascade,
  weekday smallint not null check (weekday between 1 and 7),
  period_id uuid not null references public.periods(id),
  subject_id uuid not null references public.subjects(id),
  employee_id uuid not null references public.employees(id),
  room_id uuid references public.rooms(id),
  unique (section_id, weekday, period_id),
  unique (academic_year_id, employee_id, weekday, period_id)
);
create unique index timetable_room_unique on public.timetable_entries(academic_year_id, room_id, weekday, period_id) where room_id is not null;

-- ───────────────────────── students & parents ─────────────────────────
create table public.students (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  profile_id uuid unique references public.profiles(id) on delete set null,
  student_no text not null,                        -- PBSS-2026-00001
  full_name text not null,
  photo_path text,
  date_of_birth date not null check (date_of_birth > '1990-01-01'),
  gender text not null check (gender in ('male','female')),
  nationality text not null default 'Pakistani',
  b_form text check (b_form is null or b_form ~ '^\d{5}-\d{7}-\d$'),
  address text,
  city text,
  admission_date date not null,
  previous_school text,
  previous_record text,
  status text not null default 'active' check (status in ('active','withdrawn','graduated','transferred','suspended')),
  admission_id uuid,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (campus_id, student_no),
  unique (campus_id, b_form)
);
create index students_name_idx on public.students using gin (to_tsvector('simple', full_name));
create trigger students_updated before update on public.students for each row execute function public.set_updated_at();
create trigger audit_students after insert or update or delete on public.students for each row execute function public.audit_row();

-- Enrollment history: promotions/transfers create new rows; at most one current row per student.
create table public.student_enrollments (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  section_id uuid not null references public.sections(id),
  academic_year_id uuid not null references public.academic_years(id),
  roll_no int,
  starts_on date not null,
  ends_on date,
  is_current boolean not null default true,
  reason text not null default 'admission' check (reason in ('admission','promotion','transfer','repeat')),
  created_at timestamptz not null default now(),
  unique (student_id, academic_year_id, section_id)
);
create unique index student_enrollments_one_current on public.student_enrollments(student_id) where is_current;
create index student_enrollments_section_idx on public.student_enrollments(section_id) where is_current;

create table public.student_medical (
  student_id uuid primary key references public.students(id) on delete cascade,
  blood_group text check (blood_group in ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
  conditions text,
  allergies text,
  emergency_contact_name text,
  emergency_contact_phone text,
  updated_at timestamptz not null default now()
);

create table public.student_documents (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  title text not null,
  storage_path text not null,
  mime_type text not null check (mime_type in ('application/pdf','image/jpeg','image/png','image/webp')),
  size_bytes int not null check (size_bytes between 1 and 5242880),
  uploaded_by uuid references public.profiles(id),
  archived_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.disciplinary_records (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  occurred_on date not null,
  description text not null,
  action_taken text,
  recorded_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table public.parents (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  profile_id uuid unique references public.profiles(id) on delete set null,
  full_name text not null,
  cnic text check (cnic is null or cnic ~ '^\d{5}-\d{7}-\d$'),
  phone text not null,
  email citext,
  occupation text,
  address text,
  created_at timestamptz not null default now(),
  unique (campus_id, cnic)
);

create table public.parent_students (
  parent_id uuid not null references public.parents(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  relation text not null check (relation in ('father','mother','guardian')),
  is_primary boolean not null default false,
  primary key (parent_id, student_id)
);
create index parent_students_student_idx on public.parent_students(student_id);

-- ───────────────────────── admissions ─────────────────────────
create table public.admissions (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  application_no text not null,
  applicant_name text not null,
  applying_class_id uuid references public.classes(id),
  payload jsonb not null,                 -- validated form data (see src/lib/validation/admission.ts)
  status text not null default 'submitted' check (status in ('submitted','under_review','returned','approved','rejected')),
  review_notes text,
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  student_id uuid references public.students(id),
  submitted_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (campus_id, application_no)
);
create index admissions_status_idx on public.admissions(campus_id, status, created_at desc);
create trigger admissions_updated before update on public.admissions for each row execute function public.set_updated_at();
create trigger audit_admissions after insert or update on public.admissions for each row execute function public.audit_row();
alter table public.students add constraint students_admission_fk foreign key (admission_id) references public.admissions(id);

-- ───────────────────────── scope helpers ─────────────────────────
create or replace function public.my_employee_id() returns uuid
language sql stable security definer set search_path = public as $$
  select id from public.employees where profile_id = auth.uid() and deleted_at is null limit 1;
$$;

-- Students the current user may see as self (student) or as a linked parent.
create or replace function public.my_student_ids() returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct sid), '{}') from (
    select s.id as sid from public.students s where s.profile_id = auth.uid()
    union
    select ps.student_id from public.parent_students ps join public.parents p on p.id = ps.parent_id where p.profile_id = auth.uid()
  ) x;
$$;

create or replace function public.teaches_section(p_section uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.teacher_assignments ta where ta.section_id = p_section and ta.employee_id = public.my_employee_id())
      or exists (select 1 from public.sections s where s.id = p_section and s.class_teacher_id = public.my_employee_id());
$$;

create or replace function public.teaches_student(p_student uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.student_enrollments e where e.student_id = p_student and e.is_current and public.teaches_section(e.section_id));
$$;

-- ───────────────────────── workflow: approve admission ─────────────────────────
-- Atomically: create student (+ID), enrollment, medical row, parents + links; mark admission approved. Idempotent.
create or replace function public.approve_admission(p_admission uuid, p_section uuid)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  a public.admissions;
  sec public.sections;
  st_id uuid;
  par_id uuid;
  seq bigint;
  yr text;
  prefix text;
  p jsonb;
begin
  select * into a from public.admissions where id = p_admission for update;
  if not found then raise exception 'Admission not found'; end if;
  if not public.has_permission('admissions.approve', a.campus_id) then raise exception 'Not allowed' using errcode = '42501'; end if;
  if a.status = 'approved' then return a.student_id; end if;
  if a.status = 'rejected' then raise exception 'Rejected applications cannot be approved'; end if;

  select * into sec from public.sections where id = p_section and campus_id = a.campus_id;
  if not found then raise exception 'Section not found in this campus'; end if;
  if (select count(*) from public.student_enrollments where section_id = p_section and is_current) >= sec.capacity then
    raise exception 'Section % is full', sec.name;
  end if;

  p := a.payload;
  yr := to_char(public.school_today(a.campus_id), 'YYYY');
  select student_id_prefix into prefix from public.school_settings where campus_id = a.campus_id;
  seq := public.next_sequence(a.campus_id, 'student:' || yr);

  insert into public.students(campus_id, student_no, full_name, date_of_birth, gender, nationality, b_form, address, city,
                              admission_date, previous_school, previous_record, admission_id)
  values (a.campus_id, coalesce(prefix,'PBSS') || '-' || yr || '-' || lpad(seq::text, 5, '0'), p->>'fullName', (p->>'dateOfBirth')::date,
          lower(p->>'gender'), coalesce(nullif(p->>'nationality',''),'Pakistani'), nullif(p->>'bForm',''), p->>'address', p->>'city',
          (p->>'admissionDate')::date, nullif(p->>'previousSchool',''), nullif(p->>'previousResult',''), a.id)
  returning id into st_id;

  insert into public.student_enrollments(student_id, section_id, academic_year_id, starts_on, reason)
  values (st_id, sec.id, sec.academic_year_id, (p->>'admissionDate')::date, 'admission');

  insert into public.student_medical(student_id, blood_group, conditions, emergency_contact_name, emergency_contact_phone)
  values (st_id, nullif(p->>'bloodGroup',''), nullif(p->>'medicalNotes',''), p->>'emergencyName', p->>'emergencyPhone');

  -- Father/guardian record: reuse by CNIC when present (siblings share a parent account).
  select id into par_id from public.parents where campus_id = a.campus_id and cnic = nullif(p->>'fatherCnic','');
  if par_id is null then
    insert into public.parents(campus_id, full_name, cnic, phone, email)
    values (a.campus_id, p->>'fatherName', nullif(p->>'fatherCnic',''), p->>'guardianPhone', nullif(p->>'parentEmail',''))
    returning id into par_id;
  end if;
  insert into public.parent_students(parent_id, student_id, relation, is_primary) values (par_id, st_id, 'father', true)
  on conflict do nothing;

  update public.admissions set status = 'approved', student_id = st_id, reviewed_by = auth.uid(), reviewed_at = now() where id = a.id;
  return st_id;
end $$;


-- ==== 20261208000003_attendance_exams.sql ====
-- PBSS School ERP · 0003 attendance, leave, examinations, homework

-- ───────────────────────── student attendance ─────────────────────────
create table public.student_attendance (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  student_id uuid not null references public.students(id) on delete cascade,
  section_id uuid not null references public.sections(id),
  attendance_date date not null,
  status text not null check (status in ('present','absent','late','leave')),
  remarks text,
  marked_by uuid references public.profiles(id) default auth.uid(),
  marked_at timestamptz not null default now(),
  updated_by uuid references public.profiles(id),
  updated_at timestamptz not null default now(),
  unique (student_id, attendance_date)                 -- no duplicate records
);
create index student_attendance_section_date_idx on public.student_attendance(section_id, attendance_date);

create table public.student_attendance_history (
  id bigint generated always as identity primary key,
  attendance_id uuid not null references public.student_attendance(id) on delete cascade,
  old_status text,
  new_status text not null,
  changed_by uuid,
  changed_at timestamptz not null default now(),
  reason text
);

-- Enforce lock window and history on change. Corrections after the lock go through attendance_corrections.
create or replace function public.guard_student_attendance() returns trigger language plpgsql security definer set search_path = public as $$
declare lock_days int;
begin
  select attendance_lock_days into lock_days from public.school_settings where campus_id = new.campus_id;
  if new.attendance_date > public.school_today(new.campus_id) then
    raise exception 'Attendance cannot be marked for a future date';
  end if;
  if tg_op = 'UPDATE' then
    if old.status is distinct from new.status then
      if old.attendance_date < public.school_today(new.campus_id) - coalesce(lock_days, 2)
         and current_setting('pbss.correction_approved', true) is distinct from 'on' then
        raise exception 'Attendance for % is locked; submit a correction request', old.attendance_date using errcode = '42501';
      end if;
      insert into public.student_attendance_history(attendance_id, old_status, new_status, changed_by)
      values (old.id, old.status, new.status, auth.uid());
    end if;
    new.updated_by := auth.uid();
    new.updated_at := now();
    new.marked_by := old.marked_by;    -- original marker can't be rewritten
    new.marked_at := old.marked_at;
  else
    new.marked_at := now();            -- server timestamp
    new.marked_by := coalesce(auth.uid(), new.marked_by);
  end if;
  return new;
end $$;
create trigger student_attendance_guard before insert or update on public.student_attendance for each row execute function public.guard_student_attendance();

create table public.attendance_corrections (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  attendance_id uuid not null references public.student_attendance(id) on delete cascade,
  requested_status text not null check (requested_status in ('present','absent','late','leave')),
  reason text not null,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  requested_by uuid not null default auth.uid() references public.profiles(id),
  decided_by uuid references public.profiles(id),
  decided_at timestamptz,
  created_at timestamptz not null default now()
);

create or replace function public.decide_attendance_correction(p_id uuid, p_approve boolean) returns void
language plpgsql security definer set search_path = public as $$
declare c public.attendance_corrections;
begin
  select * into c from public.attendance_corrections where id = p_id for update;
  if not found or c.status <> 'pending' then raise exception 'Correction not pending'; end if;
  if not public.has_permission('attendance.approve', c.campus_id) then raise exception 'Not allowed' using errcode = '42501'; end if;
  if p_approve then
    perform set_config('pbss.correction_approved', 'on', true);
    update public.student_attendance set status = c.requested_status where id = c.attendance_id;
  end if;
  update public.attendance_corrections set status = case when p_approve then 'approved' else 'rejected' end, decided_by = auth.uid(), decided_at = now() where id = p_id;
end $$;

-- ───────────────────────── staff attendance ─────────────────────────
create table public.employee_attendance (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  employee_id uuid not null references public.employees(id) on delete cascade,
  attendance_date date not null,
  check_in_at timestamptz,
  check_out_at timestamptz,
  status text not null default 'present' check (status in ('present','late','half_day','leave','absent')),
  early_departure boolean not null default false,
  source text not null default 'web' check (source in ('web','biometric','manual')),
  device_id text,                                     -- biometric integration later
  remarks text,
  recorded_by uuid references public.profiles(id),
  unique (employee_id, attendance_date),
  check (check_out_at is null or check_in_at is null or check_out_at > check_in_at)
);

create or replace function public.minutes_worked(a public.employee_attendance) returns int language sql immutable as $$
  select case when a.check_in_at is not null and a.check_out_at is not null then (extract(epoch from a.check_out_at - a.check_in_at) / 60)::int end;
$$;

-- Self check-in/out uses the server clock only.
create or replace function public.staff_check(p_action text) returns public.employee_attendance
language plpgsql security definer set search_path = public as $$
declare
  emp public.employees;
  s public.school_settings;
  today date;
  local_time time;
  row public.employee_attendance;
begin
  select * into emp from public.employees where profile_id = auth.uid() and status = 'active' and deleted_at is null;
  if not found then raise exception 'No active employee record for this account'; end if;
  select * into s from public.school_settings where campus_id = emp.campus_id;
  today := public.school_today(emp.campus_id);
  local_time := (now() at time zone coalesce(s.timezone, 'Asia/Karachi'))::time;
  if p_action = 'in' then
    insert into public.employee_attendance(campus_id, employee_id, attendance_date, check_in_at, status, recorded_by)
    values (emp.campus_id, emp.id, today, now(),
            case when local_time > coalesce(s.opens_at, '08:00') + make_interval(mins => coalesce(s.staff_late_after_minutes, 10)) then 'late' else 'present' end,
            auth.uid())
    on conflict (employee_id, attendance_date) do nothing
    returning * into row;
    if row.id is null then raise exception 'Already checked in today'; end if;
  elsif p_action = 'out' then
    update public.employee_attendance set check_out_at = now(), early_departure = local_time < coalesce(s.closes_at, '13:40')
    where employee_id = emp.id and attendance_date = today and check_out_at is null
    returning * into row;
    if row.id is null then raise exception 'Check in first, or you have already checked out'; end if;
  else
    raise exception 'Unknown action';
  end if;
  return row;
end $$;

-- ───────────────────────── leave ─────────────────────────
create table public.leave_types (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  annual_quota numeric(5,1) not null default 0 check (annual_quota >= 0),
  is_paid boolean not null default true,
  unique (campus_id, name)
);

create table public.leave_balances (
  employee_id uuid not null references public.employees(id) on delete cascade,
  leave_type_id uuid not null references public.leave_types(id),
  year int not null,
  entitled numeric(5,1) not null default 0,
  used numeric(5,1) not null default 0 check (used >= 0),
  primary key (employee_id, leave_type_id, year)
);

create table public.leave_requests (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  employee_id uuid not null references public.employees(id) on delete cascade,
  leave_type_id uuid not null references public.leave_types(id),
  starts_on date not null,
  ends_on date not null,
  half_day boolean not null default false,
  days numeric(5,1) not null check (days > 0),
  reason text not null,
  status text not null default 'pending' check (status in ('pending','approved','rejected','cancelled')),
  decided_by uuid references public.profiles(id),
  decided_at timestamptz,
  decision_note text,
  created_at timestamptz not null default now(),
  check (ends_on >= starts_on)
);
create trigger audit_leave_requests after insert or update on public.leave_requests for each row execute function public.audit_row();

create or replace function public.decide_leave(p_id uuid, p_approve boolean, p_note text default null) returns void
language plpgsql security definer set search_path = public as $$
declare r public.leave_requests;
begin
  select * into r from public.leave_requests where id = p_id for update;
  if not found or r.status <> 'pending' then raise exception 'Leave request is not pending'; end if;
  if not (public.has_permission('leave.approve', r.campus_id)
          or exists (select 1 from public.employees e where e.id = r.employee_id and e.supervisor_id = public.my_employee_id())) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  if r.employee_id = public.my_employee_id() then raise exception 'You cannot approve your own leave'; end if;
  update public.leave_requests set status = case when p_approve then 'approved' else 'rejected' end,
         decided_by = auth.uid(), decided_at = now(), decision_note = p_note where id = p_id;
  if p_approve then
    insert into public.leave_balances(employee_id, leave_type_id, year, used)
    values (r.employee_id, r.leave_type_id, extract(year from r.starts_on)::int, r.days)
    on conflict (employee_id, leave_type_id, year) do update set used = leave_balances.used + excluded.used;
  end if;
end $$;

-- ───────────────────────── examinations ─────────────────────────
create table public.grading_scales (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  is_default boolean not null default false,
  unique (campus_id, name)
);
create unique index grading_scales_one_default on public.grading_scales(campus_id) where is_default;

create table public.grading_scale_bands (
  scale_id uuid not null references public.grading_scales(id) on delete cascade,
  grade text not null,
  min_percentage numeric(5,2) not null check (min_percentage between 0 and 100),
  remark text,
  primary key (scale_id, grade),
  unique (scale_id, min_percentage)
);

create table public.examinations (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  academic_year_id uuid not null references public.academic_years(id),
  term_id uuid references public.terms(id),
  name text not null,
  exam_type text not null check (exam_type in ('midterm','final','monthly','class_test','subject','practical')),
  grading_scale_id uuid references public.grading_scales(id),
  starts_on date,
  ends_on date,
  rank_students boolean not null default true,
  status text not null default 'draft' check (status in ('draft','scheduled','marks_entry','published','archived')),
  published_at timestamptz,
  published_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  unique (academic_year_id, name)
);

create table public.examination_subjects (
  id uuid primary key default gen_random_uuid(),
  examination_id uuid not null references public.examinations(id) on delete cascade,
  class_id uuid not null references public.classes(id),
  subject_id uuid not null references public.subjects(id),
  exam_date date,
  total_marks numeric(6,2) not null check (total_marks > 0),
  passing_marks numeric(6,2) not null check (passing_marks >= 0),
  check (passing_marks <= total_marks),
  unique (examination_id, class_id, subject_id)
);

create table public.marks (
  id uuid primary key default gen_random_uuid(),
  examination_subject_id uuid not null references public.examination_subjects(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  section_id uuid not null references public.sections(id),
  obtained numeric(6,2) check (obtained >= 0),
  is_absent boolean not null default false,
  remarks text,
  status text not null default 'draft' check (status in ('draft','submitted','approved')),
  entered_by uuid references public.profiles(id) default auth.uid(),
  approved_by uuid references public.profiles(id),
  updated_at timestamptz not null default now(),
  unique (examination_subject_id, student_id),
  check (not (is_absent and obtained is not null))
);
create trigger marks_updated before update on public.marks for each row execute function public.set_updated_at();
create trigger audit_marks after insert or update or delete on public.marks for each row execute function public.audit_row();

create or replace function public.guard_marks() returns trigger language plpgsql as $$
declare tot numeric;
begin
  select total_marks into tot from public.examination_subjects where id = new.examination_subject_id;
  if new.obtained is not null and new.obtained > tot then raise exception 'Marks (%) exceed total (%)', new.obtained, tot; end if;
  if tg_op = 'UPDATE' and old.status = 'approved' and not public.has_permission('marks.approve') then
    raise exception 'Approved marks can only be changed by an authorised approver' using errcode = '42501';
  end if;
  if new.status = 'approved' and (tg_op = 'INSERT' or old.status <> 'approved') then
    if not public.has_permission('marks.approve') then raise exception 'Not allowed to approve marks' using errcode = '42501'; end if;
    new.approved_by := auth.uid();
  end if;
  return new;
end $$;
create trigger marks_guard before insert or update on public.marks for each row execute function public.guard_marks();

-- Per-student results for an exam (computed on read; materialise later if needed).
create or replace view public.exam_results with (security_invoker = true) as
select
  es.examination_id,
  m.student_id,
  m.section_id,
  sum(coalesce(m.obtained, 0)) as obtained,
  sum(es.total_marks) as total,
  round(100 * sum(coalesce(m.obtained, 0)) / nullif(sum(es.total_marks), 0), 2) as percentage,
  bool_and(not m.is_absent and m.obtained >= es.passing_marks) as passed,
  count(*) as subjects
from public.marks m
join public.examination_subjects es on es.id = m.examination_subject_id
group by es.examination_id, m.student_id, m.section_id;

create table public.report_card_remarks (
  examination_id uuid not null references public.examinations(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  teacher_remarks text,
  principal_remarks text,
  updated_at timestamptz not null default now(),
  primary key (examination_id, student_id)
);

-- ───────────────────────── homework ─────────────────────────
create table public.homework (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  section_id uuid not null references public.sections(id) on delete cascade,
  subject_id uuid not null references public.subjects(id),
  title text not null,
  description text,
  assigned_on date not null default current_date,
  due_at timestamptz not null,
  max_marks numeric(6,2) check (max_marks > 0),
  created_by uuid not null default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now()
);

create table public.homework_attachments (
  id uuid primary key default gen_random_uuid(),
  homework_id uuid not null references public.homework(id) on delete cascade,
  storage_path text not null,
  file_name text not null,
  mime_type text not null,
  size_bytes int not null check (size_bytes between 1 and 10485760)
);

create table public.homework_submissions (
  id uuid primary key default gen_random_uuid(),
  homework_id uuid not null references public.homework(id) on delete cascade,
  student_id uuid not null references public.students(id) on delete cascade,
  content text,
  storage_path text,
  submitted_at timestamptz not null default now(),
  is_late boolean not null default false,
  marks numeric(6,2),
  feedback text,
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  unique (homework_id, student_id)
);


-- ==== 20261208000004_finance_hr.sql ====
-- PBSS School ERP · 0004 fees, payments, general ledger, expenses, payroll
-- Finance rows are never physically deleted (prevent_delete); corrections are reversals.

-- ───────────────────────── chart of accounts & ledger ─────────────────────────
create table public.accounts (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  code text not null,
  name text not null,
  type text not null check (type in ('asset','liability','equity','income','expense')),
  parent_id uuid references public.accounts(id),
  is_active boolean not null default true,
  unique (campus_id, code)
);

create table public.journal_entries (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  entry_no text not null,
  entry_date date not null,
  description text not null,
  source_type text not null default 'manual' check (source_type in ('manual','payment','refund','expense','payroll','reversal','voucher')),
  source_id uuid,
  reverses_id uuid references public.journal_entries(id),
  created_by uuid default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now(),
  unique (campus_id, entry_no),
  unique (source_type, source_id)          -- one posting per source document (idempotent)
);

create table public.journal_entry_lines (
  id bigint generated always as identity primary key,
  journal_entry_id uuid not null references public.journal_entries(id),
  account_id uuid not null references public.accounts(id),
  debit numeric(14,2) not null default 0 check (debit >= 0),
  credit numeric(14,2) not null default 0 check (credit >= 0),
  memo text,
  check ((debit = 0) <> (credit = 0))
);
create index jel_entry_idx on public.journal_entry_lines(journal_entry_id);
create index jel_account_idx on public.journal_entry_lines(account_id);

-- Every journal entry must balance; checked at commit so lines can be inserted one by one.
create or replace function public.check_journal_balanced() returns trigger language plpgsql as $$
declare d numeric; c numeric; eid uuid := coalesce(new.journal_entry_id, old.journal_entry_id);
begin
  select coalesce(sum(debit),0), coalesce(sum(credit),0) into d, c from public.journal_entry_lines where journal_entry_id = eid;
  if d <> c or d = 0 then raise exception 'Journal entry % is not balanced (debit %, credit %)', eid, d, c; end if;
  return null;
end $$;
create constraint trigger journal_balanced after insert or update on public.journal_entry_lines
  deferrable initially deferred for each row execute function public.check_journal_balanced();
create trigger journal_entries_no_delete before delete or update on public.journal_entries for each row execute function public.prevent_delete();
create trigger journal_lines_no_delete before delete or update on public.journal_entry_lines for each row execute function public.prevent_delete();

create or replace function public.account_id(p_campus uuid, p_code text) returns uuid language sql stable as $$
  select id from public.accounts where campus_id = p_campus and code = p_code;
$$;

-- Posts a two-line entry. Internal: called by finance workflows only.
create or replace function public.post_simple_entry(p_campus uuid, p_date date, p_desc text, p_source text, p_source_id uuid,
                                                   p_debit_code text, p_credit_code text, p_amount numeric)
returns uuid language plpgsql security definer set search_path = public as $$
declare eid uuid; seq bigint;
begin
  if p_amount <= 0 then raise exception 'Amount must be positive'; end if;
  seq := public.next_sequence(p_campus, 'je:' || to_char(p_date, 'YYYYMM'));
  insert into public.journal_entries(campus_id, entry_no, entry_date, description, source_type, source_id)
  values (p_campus, 'JE-' || to_char(p_date, 'YYYYMM') || '-' || lpad(seq::text, 5, '0'), p_date, p_desc, p_source, p_source_id)
  on conflict (source_type, source_id) do nothing
  returning id into eid;
  if eid is null then return null; end if; -- already posted
  insert into public.journal_entry_lines(journal_entry_id, account_id, debit) values (eid, public.account_id(p_campus, p_debit_code), p_amount);
  insert into public.journal_entry_lines(journal_entry_id, account_id, credit) values (eid, public.account_id(p_campus, p_credit_code), p_amount);
  return eid;
end $$;
revoke all on function public.post_simple_entry(uuid, date, text, text, uuid, text, text, numeric) from public, anon, authenticated;

-- ───────────────────────── fee setup ─────────────────────────
create table public.fee_heads (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  kind text not null check (kind in ('admission','tuition','annual','examination','transport','other')),
  frequency text not null check (frequency in ('one_time','monthly','annual','per_exam')),
  discountable boolean not null default true,
  income_account_code text not null default '4100',
  unique (campus_id, name)
);

create table public.fee_structures (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  academic_year_id uuid not null references public.academic_years(id),
  class_id uuid not null references public.classes(id),
  fee_head_id uuid not null references public.fee_heads(id),
  amount numeric(12,2) not null check (amount >= 0),
  billing_months smallint[] ,                 -- for annual heads: months to bill (1-12)
  unique (academic_year_id, class_id, fee_head_id)
);

create table public.student_fee_assignments (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  academic_year_id uuid not null references public.academic_years(id),
  discount_type text check (discount_type in ('scholarship','sibling','staff_child','concession','other')),
  discount_percent numeric(5,2) not null default 0 check (discount_percent between 0 and 100),
  fixed_discount numeric(12,2) not null default 0 check (fixed_discount >= 0),
  transport_fee numeric(12,2) not null default 0 check (transport_fee >= 0),
  approved_by uuid references public.profiles(id),
  notes text,
  unique (student_id, academic_year_id)
);

-- ───────────────────────── vouchers ─────────────────────────
create table public.fee_vouchers (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  voucher_no text not null,
  student_id uuid not null references public.students(id),
  section_id uuid references public.sections(id),
  billing_month date not null check (extract(day from billing_month) = 1),
  issue_date date not null,
  due_date date not null,
  gross_amount numeric(12,2) not null check (gross_amount >= 0),
  discount_amount numeric(12,2) not null default 0 check (discount_amount >= 0),
  arrears_amount numeric(12,2) not null default 0,
  fine_amount numeric(12,2) not null default 0 check (fine_amount >= 0),
  payable_amount numeric(12,2) not null check (payable_amount >= 0),
  paid_amount numeric(12,2) not null default 0 check (paid_amount >= 0),
  status text not null default 'unpaid' check (status in ('unpaid','partial','paid','carried_forward','cancelled')),
  cancelled_reason text,
  created_by uuid default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now(),
  unique (campus_id, voucher_no),
  unique (student_id, billing_month)             -- recurring generation is idempotent
);
create index fee_vouchers_status_idx on public.fee_vouchers(campus_id, status, due_date);
create trigger fee_vouchers_no_delete before delete on public.fee_vouchers for each row execute function public.prevent_delete();
create trigger audit_fee_vouchers after insert or update on public.fee_vouchers for each row execute function public.audit_row();

create table public.fee_voucher_lines (
  id bigint generated always as identity primary key,
  voucher_id uuid not null references public.fee_vouchers(id),
  fee_head_id uuid references public.fee_heads(id),
  description text not null,
  amount numeric(12,2) not null
);

-- Generates vouchers for all current enrollments for a month. Safe to re-run (skips existing).
create or replace function public.generate_monthly_vouchers(p_campus uuid, p_month date) returns int
language plpgsql security definer set search_path = public as $$
declare
  s public.school_settings;
  m date := date_trunc('month', p_month)::date;
  e record;
  v_id uuid;
  gross numeric; disc numeric; arrears numeric; payable numeric;
  created int := 0;
  seq bigint;
begin
  if not public.has_permission('fees.create', p_campus) then raise exception 'Not allowed' using errcode = '42501'; end if;
  select * into s from public.school_settings where campus_id = p_campus;
  for e in
    select st.id as student_id, en.section_id, sec.class_id, en.academic_year_id
    from public.students st
    join public.student_enrollments en on en.student_id = st.id and en.is_current
    join public.sections sec on sec.id = en.section_id
    where st.campus_id = p_campus and st.status = 'active' and st.deleted_at is null
      and not exists (select 1 from public.fee_vouchers fv where fv.student_id = st.id and fv.billing_month = m)
  loop
    select coalesce(sum(fs.amount), 0) into gross
    from public.fee_structures fs join public.fee_heads fh on fh.id = fs.fee_head_id
    where fs.class_id = e.class_id and fs.academic_year_id = e.academic_year_id
      and (fh.frequency = 'monthly' or (fh.frequency = 'annual' and extract(month from m)::smallint = any(coalesce(fs.billing_months, '{}'))));
    select coalesce(sum(fs.amount * coalesce(a.discount_percent,0) / 100), 0) + coalesce(max(a.fixed_discount), 0) into disc
    from public.fee_structures fs join public.fee_heads fh on fh.id = fs.fee_head_id and fh.discountable and fh.frequency = 'monthly'
    left join public.student_fee_assignments a on a.student_id = e.student_id and a.academic_year_id = e.academic_year_id
    where fs.class_id = e.class_id and fs.academic_year_id = e.academic_year_id;
    gross := gross + coalesce((select transport_fee from public.student_fee_assignments where student_id = e.student_id and academic_year_id = e.academic_year_id), 0);
    disc := least(round(disc, 2), gross);
    select coalesce(sum(payable_amount - paid_amount), 0) into arrears from public.fee_vouchers
      where student_id = e.student_id and status in ('unpaid','partial') and billing_month < m;
    payable := greatest(0, gross - disc + arrears);
    if gross = 0 and arrears = 0 then continue; end if;
    seq := public.next_sequence(p_campus, 'voucher:' || to_char(m, 'YYYYMM'));
    insert into public.fee_vouchers(campus_id, voucher_no, student_id, section_id, billing_month, issue_date, due_date,
                                    gross_amount, discount_amount, arrears_amount, payable_amount)
    values (p_campus, 'FV-' || to_char(m, 'YYYYMM') || '-' || lpad(seq::text, 5, '0'), e.student_id, e.section_id, m,
            public.school_today(p_campus), (m + (coalesce(s.fee_due_day, 10) - 1)), gross, disc, arrears, payable)
    on conflict (student_id, billing_month) do nothing
    returning id into v_id;
    if v_id is not null then
      insert into public.fee_voucher_lines(voucher_id, fee_head_id, description, amount)
      select v_id, fh.id, fh.name, fs.amount
      from public.fee_structures fs join public.fee_heads fh on fh.id = fs.fee_head_id
      where fs.class_id = e.class_id and fs.academic_year_id = e.academic_year_id
        and (fh.frequency = 'monthly' or (fh.frequency = 'annual' and extract(month from m)::smallint = any(coalesce(fs.billing_months, '{}'))));
      if arrears > 0 then insert into public.fee_voucher_lines(voucher_id, description, amount) values (v_id, 'Previous balance', arrears); end if;
      if disc > 0 then insert into public.fee_voucher_lines(voucher_id, description, amount) values (v_id, 'Discount', -disc); end if;
      -- Arrears are carried onto this voucher; close older open vouchers so they aren't counted twice.
      update public.fee_vouchers set status = 'carried_forward', cancelled_reason = 'Balance carried to ' || to_char(m, 'Mon YYYY')
        where student_id = e.student_id and status in ('unpaid','partial') and billing_month < m;
      created := created + 1;
    end if;
  end loop;
  return created;
end $$;

-- ───────────────────────── payments ─────────────────────────
create table public.payments (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  receipt_no text not null,
  student_id uuid not null references public.students(id),
  amount numeric(12,2) not null check (amount > 0),
  method text not null check (method in ('cash','bank_transfer','online','cheque','other')),
  reference text,
  paid_on date not null,
  received_by uuid not null default auth.uid() references public.profiles(id),
  idempotency_key uuid not null unique,      -- client-generated; double submits are ignored
  reversed_by_id uuid references public.payments(id),
  is_reversal boolean not null default false,
  notes text,
  created_at timestamptz not null default now(),
  unique (campus_id, receipt_no)
);
create unique index payments_reference_unique on public.payments(campus_id, method, reference) where reference is not null and not is_reversal;
create trigger payments_no_delete before delete on public.payments for each row execute function public.prevent_delete();
create trigger audit_payments after insert or update on public.payments for each row execute function public.audit_row();

create table public.payment_allocations (
  payment_id uuid not null references public.payments(id),
  voucher_id uuid not null references public.fee_vouchers(id),
  amount numeric(12,2) not null,
  primary key (payment_id, voucher_id)
);

create or replace function public.refresh_voucher_status(p_voucher uuid) returns void language sql as $$
  update public.fee_vouchers v set
    paid_amount = coalesce((select sum(amount) from public.payment_allocations where voucher_id = v.id), 0),
    status = case when v.status in ('cancelled','carried_forward') then v.status
                  when coalesce((select sum(amount) from public.payment_allocations where voucher_id = v.id), 0) >= v.payable_amount then 'paid'
                  when coalesce((select sum(amount) from public.payment_allocations where voucher_id = v.id), 0) > 0 then 'partial'
                  else 'unpaid' end
  where v.id = p_voucher;
$$;

-- Records a payment against a voucher, allocates it, updates status and posts Dr Cash/Bank, Cr Fee receivable.
create or replace function public.record_payment(p_voucher uuid, p_amount numeric, p_method text, p_reference text,
                                                 p_paid_on date, p_idempotency_key uuid, p_notes text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare v public.fee_vouchers; pid uuid; seq bigint;
begin
  select id into pid from public.payments where idempotency_key = p_idempotency_key;
  if pid is not null then return pid; end if;
  select * into v from public.fee_vouchers where id = p_voucher for update;
  if not found then raise exception 'Voucher not found'; end if;
  if not public.has_permission('payments.create', v.campus_id) then raise exception 'Not allowed' using errcode = '42501'; end if;
  if v.status in ('paid','cancelled','carried_forward') then raise exception 'Voucher is %', replace(v.status, '_', ' '); end if;
  if p_amount > v.payable_amount - v.paid_amount then raise exception 'Amount exceeds the balance due (%)', v.payable_amount - v.paid_amount; end if;
  if p_paid_on > public.school_today(v.campus_id) then raise exception 'Payment date cannot be in the future'; end if;
  seq := public.next_sequence(v.campus_id, 'receipt:' || to_char(p_paid_on, 'YYYYMM'));
  insert into public.payments(campus_id, receipt_no, student_id, amount, method, reference, paid_on, idempotency_key, notes)
  values (v.campus_id, 'RC-' || to_char(p_paid_on, 'YYYYMM') || '-' || lpad(seq::text, 5, '0'), v.student_id, p_amount, p_method,
          nullif(trim(p_reference), ''), p_paid_on, p_idempotency_key, p_notes)
  returning id into pid;
  insert into public.payment_allocations(payment_id, voucher_id, amount) values (pid, v.id, p_amount);
  perform public.refresh_voucher_status(v.id);
  perform public.post_simple_entry(v.campus_id, p_paid_on, 'Fee received ' || v.voucher_no, 'payment', pid,
                                   case when p_method = 'cash' then '1100' else '1200' end, '4100', p_amount);
  return pid;
end $$;

-- Reverses a payment with an equal negative payment and a reversing journal entry. Nothing is deleted.
create or replace function public.reverse_payment(p_payment uuid, p_reason text) returns uuid
language plpgsql security definer set search_path = public as $$
declare p public.payments; rid uuid; seq bigint;
begin
  select * into p from public.payments where id = p_payment for update;
  if not found or p.is_reversal or p.reversed_by_id is not null then raise exception 'Payment cannot be reversed'; end if;
  if not public.has_permission('payments.approve', p.campus_id) then raise exception 'Not allowed' using errcode = '42501'; end if;
  seq := public.next_sequence(p.campus_id, 'receipt:' || to_char(public.school_today(p.campus_id), 'YYYYMM'));
  insert into public.payments(campus_id, receipt_no, student_id, amount, method, reference, paid_on, idempotency_key, is_reversal, notes)
  values (p.campus_id, 'RV-' || to_char(public.school_today(p.campus_id), 'YYYYMM') || '-' || lpad(seq::text, 5, '0'), p.student_id, p.amount,
          p.method, null, public.school_today(p.campus_id), gen_random_uuid(), true, p_reason)
  returning id into rid;
  update public.payments set reversed_by_id = rid where id = p.id;
  insert into public.payment_allocations(payment_id, voucher_id, amount)
  select rid, voucher_id, -amount from public.payment_allocations where payment_id = p.id;
  perform public.refresh_voucher_status(voucher_id) from public.payment_allocations where payment_id = p.id;
  perform public.post_simple_entry(p.campus_id, public.school_today(p.campus_id), 'Reversal of ' || p.receipt_no, 'reversal', rid,
                                   '4100', case when p.method = 'cash' then '1100' else '1200' end, p.amount);
  return rid;
end $$;

-- ───────────────────────── expenses ─────────────────────────
create table public.vendors (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  contact_person text,
  phone text,
  email citext,
  ntn text,
  address text,
  is_active boolean not null default true,
  unique (campus_id, name)
);

create table public.expense_categories (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  account_code text not null default '5100',
  unique (campus_id, name)
);

create table public.expenses (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  category_id uuid not null references public.expense_categories(id),
  vendor_id uuid references public.vendors(id),
  expense_date date not null,
  description text not null,
  amount numeric(12,2) not null check (amount > 0),
  paid_via text not null check (paid_via in ('cash','bank','petty_cash')),
  reference text,
  receipt_path text,
  status text not null default 'pending' check (status in ('pending','approved','rejected','void')),
  created_by uuid default auth.uid() references public.profiles(id),
  approved_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);
create trigger expenses_no_delete before delete on public.expenses for each row execute function public.prevent_delete();
create trigger audit_expenses after insert or update on public.expenses for each row execute function public.audit_row();

create table public.budgets (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  academic_year_id uuid not null references public.academic_years(id),
  category_id uuid not null references public.expense_categories(id),
  amount numeric(14,2) not null check (amount >= 0),
  unique (academic_year_id, category_id)
);

create or replace function public.approve_expense(p_id uuid) returns void language plpgsql security definer set search_path = public as $$
declare e public.expenses; code text;
begin
  select * into e from public.expenses where id = p_id for update;
  if not found or e.status <> 'pending' then raise exception 'Expense is not pending'; end if;
  if not public.has_permission('expenses.approve', e.campus_id) then raise exception 'Not allowed' using errcode = '42501'; end if;
  if e.created_by = auth.uid() and not public.is_super_admin() then raise exception 'You cannot approve your own expense'; end if;
  select account_code into code from public.expense_categories where id = e.category_id;
  update public.expenses set status = 'approved', approved_by = auth.uid() where id = p_id;
  perform public.post_simple_entry(e.campus_id, e.expense_date, e.description, 'expense', e.id, code,
                                   case e.paid_via when 'cash' then '1100' when 'petty_cash' then '1150' else '1200' end, e.amount);
end $$;

-- ───────────────────────── payroll ─────────────────────────
create table public.salary_components (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  name text not null,
  kind text not null check (kind in ('earning','deduction')),
  is_taxable boolean not null default true,
  unique (campus_id, name)
);

create table public.employee_salary_structures (
  id uuid primary key default gen_random_uuid(),
  employee_id uuid not null references public.employees(id) on delete cascade,
  effective_from date not null,
  basic_salary numeric(12,2) not null check (basic_salary >= 0),
  components jsonb not null default '[]',    -- [{component_id, amount}]
  unique (employee_id, effective_from)
);

create table public.salary_advances (
  id uuid primary key default gen_random_uuid(),
  employee_id uuid not null references public.employees(id),
  amount numeric(12,2) not null check (amount > 0),
  given_on date not null,
  monthly_installment numeric(12,2) not null check (monthly_installment > 0),
  recovered numeric(12,2) not null default 0 check (recovered >= 0),
  approved_by uuid references public.profiles(id)
);

create table public.payroll_runs (
  id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campuses(id),
  pay_month date not null check (extract(day from pay_month) = 1),
  status text not null default 'draft' check (status in ('draft','approved','paid')),
  processed_by uuid default auth.uid() references public.profiles(id),
  approved_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  unique (campus_id, pay_month)
);

create table public.payroll_items (
  id uuid primary key default gen_random_uuid(),
  payroll_run_id uuid not null references public.payroll_runs(id),
  employee_id uuid not null references public.employees(id),
  basic numeric(12,2) not null,
  allowances numeric(12,2) not null default 0,
  bonuses numeric(12,2) not null default 0,
  overtime numeric(12,2) not null default 0,
  deductions numeric(12,2) not null default 0,
  unpaid_leave_deduction numeric(12,2) not null default 0,
  advance_recovery numeric(12,2) not null default 0,
  gross numeric(12,2) generated always as (basic + allowances + bonuses + overtime) stored,
  net numeric(12,2) generated always as (basic + allowances + bonuses + overtime - deductions - unpaid_leave_deduction - advance_recovery) stored,
  breakdown jsonb not null default '[]',
  unique (payroll_run_id, employee_id)
);
create trigger payroll_items_no_delete before delete on public.payroll_items for each row execute function public.prevent_delete();
create trigger audit_payroll_items after insert or update on public.payroll_items for each row execute function public.audit_row();


-- ==== 20261208000005_operations_comms.sql ====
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


-- ==== 20261208000006_rls.sql ====
-- PBSS School ERP · 0006 row level security
-- Principle: deny by default. Staff access comes from permission keys (module.action) scoped to campus.
-- Self-service access (students, parents, teachers, employees) comes from scope helpers.

-- 1. Enable RLS everywhere and remove anonymous access.
do $$
declare t record;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t.tablename);
    execute format('revoke all on public.%I from anon', t.tablename);
  end loop;
end $$;
revoke execute on all functions in schema public from anon;

-- 2. Generic permission-based policies.
create or replace function public._module_policies(p_table text, p_module text, p_allow_insert boolean default true,
                                                   p_allow_update boolean default true, p_allow_delete boolean default true)
returns void language plpgsql as $$
declare
  has_campus boolean := exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = p_table and column_name = 'campus_id');
  scope text := case when has_campus then ' and (campus_id = any(public.user_campus_ids()) or public.is_super_admin())' else '' end;
begin
  execute format('create policy %I on public.%I for select to authenticated using (public.has_permission(%L)%s)', 'staff_view', p_table, p_module || '.view', scope);
  if p_allow_insert then
    execute format('create policy %I on public.%I for insert to authenticated with check (public.has_permission(%L)%s)', 'staff_create', p_table, p_module || '.create', scope);
  end if;
  if p_allow_update then
    execute format('create policy %I on public.%I for update to authenticated using (public.has_permission(%L)%s) with check (public.has_permission(%L)%s)', 'staff_edit', p_table, p_module || '.edit', scope, p_module || '.edit', scope);
  end if;
  if p_allow_delete then
    execute format('create policy %I on public.%I for delete to authenticated using (public.has_permission(%L)%s)', 'staff_delete', p_table, p_module || '.delete', scope);
  end if;
end $$;

select public._module_policies(t, m) from (values
  ('campuses','settings'), ('school_settings','settings'), ('departments','settings'), ('designations','settings'),
  ('academic_years','academics'), ('terms','academics'), ('holidays','academics'), ('classes','academics'), ('rooms','academics'),
  ('sections','academics'), ('subjects','academics'), ('class_subjects','academics'), ('teacher_assignments','academics'), ('periods','academics'),
  ('timetable_entries','timetable'),
  ('employees','employees'), ('employee_documents','employees'),
  ('students','students'), ('student_enrollments','students'), ('student_documents','students'), ('disciplinary_records','students'),
  ('student_medical','medical'),
  ('parents','parents'), ('parent_students','parents'),
  ('admissions','admissions'),
  ('attendance_corrections','attendance'),
  ('leave_types','leave'), ('leave_balances','leave'), ('leave_requests','leave'),
  ('grading_scales','exams'), ('grading_scale_bands','exams'), ('examinations','exams'), ('examination_subjects','exams'),
  ('marks','marks'), ('report_card_remarks','marks'),
  ('homework','homework'), ('homework_attachments','homework'), ('homework_submissions','homework'),
  ('accounts','ledger'),
  ('fee_heads','fees'), ('fee_structures','fees'), ('student_fee_assignments','fees'),
  ('vendors','expenses'), ('expense_categories','expenses'), ('budgets','expenses'),
  ('salary_components','payroll'), ('employee_salary_structures','payroll'), ('salary_advances','payroll'),
  ('transport_vehicles','transport'), ('transport_routes','transport'), ('transport_stops','transport'),
  ('student_transport_assignments','transport'), ('vehicle_maintenance','transport'),
  ('library_books','library'), ('book_copies','library'), ('book_issues','library'),
  ('inventory_items','inventory'),
  ('certificate_templates','certificates'), ('certificates','certificates'),
  ('calendar_events','announcements'), ('announcements','announcements'),
  ('import_jobs','students')
) as x(t, m);

-- Append-only / workflow-only tables: view via permission, writes only through SECURITY DEFINER functions.
select public._module_policies(t, m, ins, upd, false) from (values
  ('student_attendance','attendance', true, true),
  ('employee_attendance','staff_attendance', true, true),
  ('fee_vouchers','fees', true, true),
  ('fee_voucher_lines','fees', true, false),
  ('payments','payments', false, false),
  ('payment_allocations','payments', false, false),
  ('journal_entries','ledger', false, false),
  ('journal_entry_lines','ledger', false, false),
  ('expenses','expenses', true, true),
  ('payroll_runs','payroll', true, true),
  ('payroll_items','payroll', true, true),
  ('inventory_transactions','inventory', true, false),
  ('student_attendance_history','attendance', false, false)
) as x(t, m, ins, upd);

-- 3. Reference data every campus member can read (needed by all portals).
do $$
declare t text;
begin
  foreach t in array array['academic_years','terms','holidays','classes','rooms','sections','subjects','class_subjects','periods',
                           'timetable_entries','examinations','examination_subjects','grading_scales','calendar_events','leave_types','school_settings','campuses'] loop
    execute format('create policy member_read on public.%I for select to authenticated using (%s)', t,
      case when t = 'campuses' then 'id = any(public.user_campus_ids())'
           when exists (select 1 from information_schema.columns where table_schema='public' and table_name=t and column_name='campus_id') then 'campus_id = any(public.user_campus_ids())'
           else 'true' end);
  end loop;
end $$;
create policy member_read on public.grading_scale_bands for select to authenticated using (exists (select 1 from public.grading_scales g where g.id = scale_id and g.campus_id = any(public.user_campus_ids())));

-- 4. Identity & RBAC. Only Super Admin can change roles/permissions, regardless of other grants.
create policy own_profile_read on public.profiles for select to authenticated using (id = auth.uid() or public.has_permission('users.view'));
create policy own_profile_update on public.profiles for update to authenticated using (id = auth.uid() or public.has_permission('users.edit')) with check (id = auth.uid() or public.has_permission('users.edit'));

create policy read_roles on public.roles for select to authenticated using (true);
create policy read_permissions on public.permissions for select to authenticated using (true);
create policy read_role_permissions on public.role_permissions for select to authenticated using (true);
create policy read_user_roles on public.user_roles for select to authenticated using (user_id = auth.uid() or public.has_permission('users.view'));
create policy read_user_permissions on public.user_permissions for select to authenticated using (user_id = auth.uid() or public.has_permission('users.view'));
do $$
declare t text;
begin
  foreach t in array array['roles','permissions','role_permissions','user_roles','user_permissions'] loop
    execute format('create policy super_admin_write on public.%I for all to authenticated using (public.is_super_admin()) with check (public.is_super_admin())', t);
  end loop;
end $$;

create policy audit_read on public.audit_logs for select to authenticated using (public.has_permission('audit.view'));
create policy login_history_read on public.login_history for select to authenticated using (user_id = auth.uid() or public.has_permission('audit.view'));

-- 5. Student / parent self-service (read-only, own family only).
create policy family_read on public.students for select to authenticated using (id = any(public.my_student_ids()));
create policy family_read on public.student_enrollments for select to authenticated using (student_id = any(public.my_student_ids()));
create policy family_read on public.student_medical for select to authenticated using (student_id = any(public.my_student_ids()));
create policy family_read on public.student_documents for select to authenticated using (student_id = any(public.my_student_ids()) and archived_at is null);
create policy family_read on public.parents for select to authenticated using (profile_id = auth.uid());
create policy family_read on public.parent_students for select to authenticated using (student_id = any(public.my_student_ids()));
create policy family_read on public.student_attendance for select to authenticated using (student_id = any(public.my_student_ids()));
create policy family_read on public.marks for select to authenticated using (
  student_id = any(public.my_student_ids())
  and exists (select 1 from public.examination_subjects es join public.examinations e on e.id = es.examination_id
              where es.id = examination_subject_id and e.status = 'published'));
create policy family_read on public.report_card_remarks for select to authenticated using (
  student_id = any(public.my_student_ids()) and exists (select 1 from public.examinations e where e.id = examination_id and e.status = 'published'));
create policy family_read on public.homework for select to authenticated using (
  exists (select 1 from public.student_enrollments en where en.section_id = homework.section_id and en.is_current and en.student_id = any(public.my_student_ids())));
create policy family_read on public.homework_attachments for select to authenticated using (
  exists (select 1 from public.homework h join public.student_enrollments en on en.section_id = h.section_id and en.is_current
          where h.id = homework_id and en.student_id = any(public.my_student_ids())));
create policy family_read on public.homework_submissions for select to authenticated using (student_id = any(public.my_student_ids()));
create policy student_submit on public.homework_submissions for insert to authenticated with check (
  exists (select 1 from public.students s where s.id = student_id and s.profile_id = auth.uid())
  and exists (select 1 from public.homework h join public.student_enrollments en on en.section_id = h.section_id and en.is_current
              where h.id = homework_id and en.student_id = homework_submissions.student_id)
  and marks is null and feedback is null and reviewed_by is null);
create policy student_resubmit on public.homework_submissions for update to authenticated
  using (exists (select 1 from public.students s where s.id = student_id and s.profile_id = auth.uid()) and reviewed_at is null)
  with check (exists (select 1 from public.students s where s.id = student_id and s.profile_id = auth.uid()) and marks is null and feedback is null and reviewed_by is null);
create policy family_read on public.fee_vouchers for select to authenticated using (student_id = any(public.my_student_ids()));
create policy family_read on public.fee_voucher_lines for select to authenticated using (exists (select 1 from public.fee_vouchers v where v.id = voucher_id and v.student_id = any(public.my_student_ids())));
create policy family_read on public.payments for select to authenticated using (student_id = any(public.my_student_ids()));
create policy family_read on public.payment_allocations for select to authenticated using (exists (select 1 from public.payments p where p.id = payment_id and p.student_id = any(public.my_student_ids())));
create policy family_read on public.student_transport_assignments for select to authenticated using (student_id = any(public.my_student_ids()));
create policy family_read on public.book_issues for select to authenticated using (student_id = any(public.my_student_ids()) or employee_id = public.my_employee_id());
create policy family_read on public.certificates for select to authenticated using (student_id = any(public.my_student_ids()) or employee_id = public.my_employee_id());

-- 6. Teachers: only their assigned sections.
create policy teacher_read on public.students for select to authenticated using (public.teaches_student(id));
create policy teacher_read on public.student_enrollments for select to authenticated using (public.teaches_section(section_id));
create policy teacher_read on public.student_medical for select to authenticated using (public.teaches_student(student_id));
create policy teacher_read on public.parents for select to authenticated using (
  exists (select 1 from public.parent_students ps where ps.parent_id = id and public.teaches_student(ps.student_id)));
create policy teacher_read on public.parent_students for select to authenticated using (public.teaches_student(student_id));
create policy teacher_read on public.student_attendance for select to authenticated using (public.teaches_section(section_id));
create policy teacher_mark on public.student_attendance for insert to authenticated with check (
  public.has_permission('attendance.own') and public.teaches_section(section_id)
  and exists (select 1 from public.student_enrollments en where en.student_id = student_attendance.student_id and en.section_id = student_attendance.section_id and en.is_current));
create policy teacher_update on public.student_attendance for update to authenticated
  using (public.has_permission('attendance.own') and public.teaches_section(section_id))
  with check (public.has_permission('attendance.own') and public.teaches_section(section_id));
create policy teacher_request on public.attendance_corrections for insert to authenticated with check (
  requested_by = auth.uid() and status = 'pending'
  and exists (select 1 from public.student_attendance a where a.id = attendance_id and public.teaches_section(a.section_id)));
create policy own_requests on public.attendance_corrections for select to authenticated using (requested_by = auth.uid());

-- Teachers enter marks only for subjects they teach in that section, and never approve them.
create or replace function public.teaches_subject_in_section(p_exam_subject uuid, p_section uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.examination_subjects es join public.teacher_assignments ta on ta.subject_id = es.subject_id
                 join public.sections s on s.id = ta.section_id and s.class_id = es.class_id
                 where es.id = p_exam_subject and ta.section_id = p_section and ta.employee_id = public.my_employee_id());
$$;
create policy teacher_read on public.marks for select to authenticated using (public.teaches_subject_in_section(examination_subject_id, section_id));
create policy teacher_enter on public.marks for insert to authenticated with check (
  public.has_permission('marks.own') and public.teaches_subject_in_section(examination_subject_id, section_id) and status in ('draft','submitted')
  and exists (select 1 from public.student_enrollments en where en.student_id = marks.student_id and en.section_id = marks.section_id and en.is_current));
create policy teacher_edit on public.marks for update to authenticated
  using (public.has_permission('marks.own') and public.teaches_subject_in_section(examination_subject_id, section_id) and status <> 'approved')
  with check (public.teaches_subject_in_section(examination_subject_id, section_id) and status in ('draft','submitted'));

create policy teacher_manage on public.homework for all to authenticated
  using (public.has_permission('homework.own') and public.teaches_section(section_id))
  with check (public.has_permission('homework.own') and public.teaches_section(section_id) and created_by = auth.uid());
create policy teacher_manage on public.homework_attachments for all to authenticated
  using (exists (select 1 from public.homework h where h.id = homework_id and public.teaches_section(h.section_id)))
  with check (exists (select 1 from public.homework h where h.id = homework_id and public.teaches_section(h.section_id)));
create policy teacher_review on public.homework_submissions for select to authenticated using (
  exists (select 1 from public.homework h where h.id = homework_id and public.teaches_section(h.section_id)));
create policy teacher_grade on public.homework_submissions for update to authenticated
  using (exists (select 1 from public.homework h where h.id = homework_id and public.teaches_section(h.section_id)))
  with check (exists (select 1 from public.homework h where h.id = homework_id and public.teaches_section(h.section_id)));

-- 7. Employees: own HR records.
create policy own_record on public.employees for select to authenticated using (profile_id = auth.uid());
create policy own_record on public.employee_attendance for select to authenticated using (employee_id = public.my_employee_id());
create policy own_record on public.leave_balances for select to authenticated using (employee_id = public.my_employee_id());
create policy own_record on public.leave_requests for select to authenticated using (employee_id = public.my_employee_id());
create policy own_apply on public.leave_requests for insert to authenticated with check (
  employee_id = public.my_employee_id() and status = 'pending' and decided_by is null);
create policy supervisor_read on public.leave_requests for select to authenticated using (
  exists (select 1 from public.employees e where e.id = employee_id and e.supervisor_id = public.my_employee_id()));
create policy own_record on public.payroll_items for select to authenticated using (
  employee_id = public.my_employee_id() and exists (select 1 from public.payroll_runs r where r.id = payroll_run_id and r.status in ('approved','paid')));
create policy own_record on public.teacher_assignments for select to authenticated using (employee_id = public.my_employee_id());

-- 8. Communication.
create policy audience_read on public.announcements for select to authenticated using (
  campus_id = any(public.user_campus_ids()) and publish_at <= now()
  and (audience_roles = '{}' or exists (select 1 from public.user_roles ur join public.roles r on r.id = ur.role_id where ur.user_id = auth.uid() and r.key = any(audience_roles)))
  and (section_ids = '{}' or public.is_super_admin()
       or exists (select 1 from public.student_enrollments en where en.is_current and en.section_id = any(section_ids) and en.student_id = any(public.my_student_ids()))
       or exists (select 1 from unnest(section_ids) s where public.teaches_section(s))));
create policy teacher_announce on public.announcements for insert to authenticated with check (
  public.has_permission('announcements.create') or (section_ids <> '{}' and (select bool_and(public.teaches_section(s)) from unnest(section_ids) s)));
create policy own_notifications on public.notifications for select to authenticated using (user_id = auth.uid());
create policy own_notifications_read on public.notifications for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy own_prefs on public.notification_preferences for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy own_push on public.push_subscriptions for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
-- notifications may only have read_at changed by the owner
create or replace function public.guard_notification_update() returns trigger language plpgsql as $$
begin
  if (new.user_id, new.category, new.title, new.body, new.link, new.dedupe_key, new.created_at)
     is distinct from (old.user_id, old.category, old.title, old.body, old.link, old.dedupe_key, old.created_at) then
    raise exception 'Only read status can be changed' using errcode = '42501';
  end if;
  return new;
end $$;
create trigger notifications_guard before update on public.notifications for each row execute function public.guard_notification_update();

-- 9. Integrations, sync, backups: Super Admin only.
do $$
declare t text;
begin
  foreach t in array array['integrations','sync_queue','sync_logs','backup_logs'] loop
    execute format('create policy admin_only on public.%I for all to authenticated using (public.has_permission(''integrations.manage'')) with check (public.has_permission(''integrations.manage''))', t);
  end loop;
end $$;

drop function public._module_policies(text, text, boolean, boolean, boolean);

-- 10. Function execution grants: workflow RPCs callable by signed-in users (they check permissions inside).
grant execute on function public.approve_admission(uuid, uuid), public.decide_attendance_correction(uuid, boolean),
  public.staff_check(text), public.decide_leave(uuid, boolean, text), public.generate_monthly_vouchers(uuid, date),
  public.record_payment(uuid, numeric, text, text, date, uuid, text), public.reverse_payment(uuid, text),
  public.approve_expense(uuid), public.has_permission(text, uuid), public.is_super_admin(), public.school_today(uuid)
to authenticated;
revoke execute on function public.next_sequence(uuid, text), public.post_simple_entry(uuid, date, text, text, uuid, text, text, numeric),
  public.notify_user(uuid, text, text, text, text, text) from authenticated;
grant select on public.exam_results to authenticated;


-- ==== 20261208000007_seed_reference.sql ====
-- PBSS School ERP · 0007 reference data: permissions, system roles, default campus, chart of accounts, storage
-- Idempotent: safe to re-run.

insert into public.permissions(key, module, action)
select m || '.' || a, m, a
from unnest(array['users','settings','admissions','students','medical','parents','academics','timetable','attendance','staff_attendance',
                  'exams','marks','results','homework','fees','payments','ledger','expenses','employees','leave','payroll','transport',
                  'library','inventory','certificates','announcements','calendar','reports','audit']) m
cross join unnest(array['view','create','edit','delete','approve','export']) a
on conflict do nothing;
insert into public.permissions(key, module, action) values
  ('roles.manage','roles','manage'), ('integrations.manage','integrations','manage'), ('backups.manage','backups','manage'),
  -- "own" = limited to the user's assigned sections (teachers); enforced by scope helpers in RLS
  ('attendance.own','attendance','own'), ('marks.own','marks','own'), ('homework.own','homework','own')
on conflict do nothing;

insert into public.roles(key, name, portal, is_system, description) values
  ('super_admin','Super Admin','super-admin',true,'Complete system access'),
  ('principal','Principal','principal',true,'Academic and administrative oversight'),
  ('school_admin','School Admin','admin',true,'Admissions, records, classes and daily operations'),
  ('teacher','Teacher','teacher',true,'Assigned classes and subjects only'),
  ('accounts_hr','Accounts & HR','accounts',true,'Finance, HR and payroll'),
  ('parent','Parent','parent',true,'Linked children only'),
  ('student','Student','student',true,'Own records only')
on conflict (key) do nothing;

-- Default grants (super_admin bypasses checks via is_super_admin()). Mirrors src/config/permissions.ts.
with grants(role_key, module, actions) as (values
  ('principal','users','{view}'), ('principal','settings','{view}'), ('principal','admissions','{view,approve}'),
  ('principal','students','{view,export}'), ('principal','medical','{view}'), ('principal','parents','{view}'),
  ('principal','academics','{view,approve}'), ('principal','timetable','{view}'), ('principal','attendance','{view,approve,export}'),
  ('principal','staff_attendance','{view,export}'), ('principal','exams','{view,approve,export}'), ('principal','marks','{view,approve}'),
  ('principal','results','{view,approve,export}'), ('principal','homework','{view}'), ('principal','fees','{view,export}'),
  ('principal','payments','{view,export}'), ('principal','ledger','{view,export}'), ('principal','expenses','{view}'),
  ('principal','employees','{view,export}'), ('principal','leave','{view,approve}'), ('principal','payroll','{view}'),
  ('principal','transport','{view}'), ('principal','library','{view}'), ('principal','inventory','{view}'),
  ('principal','certificates','{view,approve}'), ('principal','announcements','{view,create,edit}'), ('principal','calendar','{view,create,edit}'),
  ('principal','reports','{view,export}'), ('principal','audit','{view}'),

  ('school_admin','users','{view}'), ('school_admin','settings','{view,edit}'), ('school_admin','admissions','{view,create,edit,approve,export}'),
  ('school_admin','students','{view,create,edit,delete,export}'), ('school_admin','medical','{view,create,edit}'), ('school_admin','parents','{view,create,edit,export}'),
  ('school_admin','academics','{view,create,edit,delete}'), ('school_admin','timetable','{view,create,edit,delete}'),
  ('school_admin','attendance','{view,edit,approve,export}'), ('school_admin','staff_attendance','{view}'),
  ('school_admin','exams','{view,create,edit}'), ('school_admin','marks','{view}'), ('school_admin','results','{view,export}'),
  ('school_admin','homework','{view}'), ('school_admin','employees','{view,edit}'), ('school_admin','leave','{view,approve}'),
  ('school_admin','transport','{view,create,edit}'), ('school_admin','library','{view,create,edit}'), ('school_admin','inventory','{view,create,edit}'),
  ('school_admin','certificates','{view,create}'), ('school_admin','announcements','{view,create,edit}'), ('school_admin','calendar','{view,create,edit}'),
  ('school_admin','reports','{view,export}'),

  ('teacher','academics','{view}'), ('teacher','timetable','{view}'), ('teacher','attendance','{own}'), ('teacher','marks','{own}'),
  ('teacher','homework','{own}'), ('teacher','library','{view}'), ('teacher','calendar','{view}'),

  ('accounts_hr','settings','{view,edit}'), ('accounts_hr','admissions','{view}'), ('accounts_hr','students','{view}'), ('accounts_hr','parents','{view}'),
  ('accounts_hr','staff_attendance','{view,create,edit,approve,export}'), ('accounts_hr','fees','{view,create,edit,approve,export}'),
  ('accounts_hr','payments','{view,create,approve,export}'), ('accounts_hr','ledger','{view,create,approve,export}'),
  ('accounts_hr','expenses','{view,create,edit,approve,export}'), ('accounts_hr','employees','{view,create,edit,export}'),
  ('accounts_hr','leave','{view,create,edit,approve}'), ('accounts_hr','payroll','{view,create,edit,approve,export}'),
  ('accounts_hr','transport','{view,edit}'), ('accounts_hr','inventory','{view,create,edit}'), ('accounts_hr','certificates','{view,create}'),
  ('accounts_hr','announcements','{view,create}'), ('accounts_hr','calendar','{view}'), ('accounts_hr','reports','{view,export}'),

  ('parent','calendar','{view}'), ('student','calendar','{view}')
)
insert into public.role_permissions(role_id, permission_key)
select r.id, g.module || '.' || a from grants g join public.roles r on r.key = g.role_key cross join unnest(g.actions::text[]) a
on conflict do nothing;

-- Default campus for the single-campus launch.
insert into public.campuses(code, name) values ('MAIN', 'Main Campus') on conflict (code) do nothing;
insert into public.school_settings(campus_id) select id from public.campuses where code = 'MAIN' on conflict do nothing;

-- Chart of accounts (codes referenced by finance functions).
insert into public.accounts(campus_id, code, name, type)
select c.id, a.code, a.name, a.type from public.campuses c cross join (values
  ('1100','Cash in hand','asset'), ('1150','Petty cash','asset'), ('1200','Bank','asset'), ('1300','Fee receivable','asset'),
  ('2100','Salaries payable','liability'), ('2200','Advance fees received','liability'), ('3100','Retained surplus','equity'),
  ('4100','Fee income','income'), ('4200','Other income','income'),
  ('5100','General expenses','expense'), ('5200','Salaries expense','expense'), ('5300','Utilities','expense'), ('5400','Maintenance','expense')
) as a(code, name, type)
where c.code = 'MAIN' on conflict do nothing;

insert into public.leave_types(campus_id, name, annual_quota, is_paid)
select c.id, l.name, l.quota, l.paid from public.campuses c cross join (values
  ('Casual', 10, true), ('Sick', 8, true), ('Annual', 14, true), ('Emergency', 3, true), ('Unpaid', 0, false)
) as l(name, quota, paid) where c.code = 'MAIN' on conflict do nothing;

insert into public.grading_scales(campus_id, name, is_default) select id, 'Standard', true from public.campuses where code = 'MAIN' on conflict do nothing;
insert into public.grading_scale_bands(scale_id, grade, min_percentage, remark)
select g.id, b.grade, b.minp, b.remark from public.grading_scales g cross join (values
  ('A+', 90, 'Outstanding'), ('A', 80, 'Excellent'), ('B', 70, 'Very good'), ('C', 60, 'Good'),
  ('D', 50, 'Satisfactory'), ('E', 40, 'Needs improvement'), ('F', 0, 'Fail')
) as b(grade, minp, remark) where g.name = 'Standard' on conflict do nothing;

insert into public.periods(campus_id, number, label, starts_at, ends_at, is_break)
select c.id, p.n, p.label, p.s::time, p.e::time, p.brk from public.campuses c cross join (values
  (1,'Period 1','08:00','08:40',false), (2,'Period 2','08:40','09:20',false), (3,'Period 3','09:20','10:00',false),
  (4,'Period 4','10:00','10:40',false), (0,'Break','10:40','11:00',true), (5,'Period 5','11:00','11:40',false),
  (6,'Period 6','11:40','12:20',false), (7,'Period 7','12:20','13:00',false), (8,'Period 8','13:00','13:40',false)
) as p(n, label, s, e, brk) where c.code = 'MAIN' on conflict do nothing;

insert into public.integrations(key) values ('google_sheets'), ('google_drive'), ('email'), ('push'), ('whatsapp') on conflict do nothing;

-- ───────────────────────── storage: private buckets ─────────────────────────
insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types) values
  ('avatars', 'avatars', false, 1048576, array['image/jpeg','image/png','image/webp']),
  ('student-docs', 'student-docs', false, 5242880, array['application/pdf','image/jpeg','image/png','image/webp']),
  ('employee-docs', 'employee-docs', false, 5242880, array['application/pdf','image/jpeg','image/png','image/webp']),
  ('homework', 'homework', false, 10485760, array['application/pdf','image/jpeg','image/png','image/webp']),
  ('documents', 'documents', false, 10485760, array['application/pdf','image/png','image/svg+xml'])
on conflict (id) do nothing;

-- Paths: student-docs/<student_id>/..., homework/<homework_id>/..., homework/<homework_id>/submissions/<student_id>/...,
--        employee-docs/<employee_id>/..., avatars/<user_id>/...
create or replace function public.path_uuid(p_name text, p_index int) returns uuid language sql immutable as $$
  select case when split_part(p_name, '/', p_index) ~ '^[0-9a-f-]{36}$' then split_part(p_name, '/', p_index)::uuid end;
$$;

create policy "avatars own" on storage.objects for all to authenticated
  using (bucket_id = 'avatars' and public.path_uuid(name, 1) = auth.uid())
  with check (bucket_id = 'avatars' and public.path_uuid(name, 1) = auth.uid());
create policy "avatars staff read" on storage.objects for select to authenticated using (bucket_id = 'avatars' and public.has_permission('users.view'));

create policy "student docs read" on storage.objects for select to authenticated using (
  bucket_id = 'student-docs' and (public.has_permission('students.view') or public.path_uuid(name, 1) = any(public.my_student_ids())));
create policy "student docs write" on storage.objects for insert to authenticated with check (
  bucket_id = 'student-docs' and (public.has_permission('students.create') or public.has_permission('admissions.create')));

create policy "employee docs read" on storage.objects for select to authenticated using (
  bucket_id = 'employee-docs' and (public.has_permission('employees.view') or public.path_uuid(name, 1) = public.my_employee_id()));
create policy "employee docs write" on storage.objects for insert to authenticated with check (bucket_id = 'employee-docs' and public.has_permission('employees.create'));

create policy "homework read" on storage.objects for select to authenticated using (
  bucket_id = 'homework' and exists (
    select 1 from public.homework h where h.id = public.path_uuid(name, 1)
      and (public.teaches_section(h.section_id) or public.has_permission('homework.view')
           or (split_part(name, '/', 2) <> 'submissions' and exists (select 1 from public.student_enrollments en where en.section_id = h.section_id and en.is_current and en.student_id = any(public.my_student_ids())))
           or (split_part(name, '/', 2) = 'submissions' and public.path_uuid(name, 3) = any(public.my_student_ids())))));
create policy "homework teacher write" on storage.objects for insert to authenticated with check (
  bucket_id = 'homework' and split_part(name, '/', 2) <> 'submissions'
  and exists (select 1 from public.homework h where h.id = public.path_uuid(name, 1) and public.teaches_section(h.section_id)));
create policy "homework student submit" on storage.objects for insert to authenticated with check (
  bucket_id = 'homework' and split_part(name, '/', 2) = 'submissions'
  and exists (select 1 from public.students s where s.id = public.path_uuid(name, 3) and s.profile_id = auth.uid()));

create policy "documents staff" on storage.objects for all to authenticated
  using (bucket_id = 'documents' and public.has_permission('certificates.view'))
  with check (bucket_id = 'documents' and public.has_permission('certificates.create'));


-- ==== 20261208000008_app_rpcs.sql ====
-- PBSS School ERP · 0008 application RPCs: admission submission/review, dashboard statistics

create or replace function public.submit_admission(p_payload jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  campus uuid := (public.user_campus_ids())[1];
  seq bigint;
  aid uuid;
  cls uuid;
begin
  if campus is null or not public.has_permission('admissions.create', campus) then raise exception 'Not allowed' using errcode = '42501'; end if;
  if coalesce(trim(p_payload->>'fullName'), '') = '' or coalesce(p_payload->>'dateOfBirth', '') = '' then raise exception 'Incomplete application'; end if;
  select id into cls from public.classes where campus_id = campus and name = p_payload->>'admissionClass' and deleted_at is null;
  seq := public.next_sequence(campus, 'application:' || to_char(public.school_today(campus), 'YYYY'));
  insert into public.admissions(campus_id, application_no, applicant_name, applying_class_id, payload, submitted_by)
  values (campus, 'APP-' || to_char(public.school_today(campus), 'YYYY') || '-' || lpad(seq::text, 5, '0'), trim(p_payload->>'fullName'), cls, p_payload, auth.uid())
  returning id into aid;
  return aid;
end $$;

create or replace function public.review_admission(p_admission uuid, p_status text, p_notes text) returns void
language plpgsql security definer set search_path = public as $$
declare a public.admissions;
begin
  if p_status not in ('under_review','returned','rejected') then raise exception 'Use approve_admission to approve'; end if;
  select * into a from public.admissions where id = p_admission for update;
  if not found then raise exception 'Admission not found'; end if;
  if not public.has_permission('admissions.approve', a.campus_id) then raise exception 'Not allowed' using errcode = '42501'; end if;
  if a.status in ('approved','rejected') then raise exception 'Application is already %', a.status; end if;
  update public.admissions set status = p_status, review_notes = p_notes, reviewed_by = auth.uid(), reviewed_at = now() where id = a.id;
end $$;

-- Dashboard figures. Each figure is only computed when the caller may see that module; otherwise null.
create or replace function public.dashboard_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  campus uuid := (public.user_campus_ids())[1];
  today date := public.school_today(campus);
  m date := date_trunc('month', today)::date;
  r jsonb := '{}';
begin
  if campus is null then return r; end if;
  if public.has_permission('students.view', campus) then
    r := r || jsonb_build_object(
      'students', (select count(*) from students where campus_id = campus and status = 'active' and deleted_at is null),
      'parents', (select count(*) from parents where campus_id = campus),
      'classes', (select count(*) from sections s join academic_years y on y.id = s.academic_year_id and y.is_current where s.campus_id = campus),
      'new_this_month', (select count(*) from students where campus_id = campus and admission_date >= m));
  end if;
  if public.has_permission('employees.view', campus) then
    r := r || jsonb_build_object(
      'employees', (select count(*) from employees where campus_id = campus and status = 'active' and deleted_at is null),
      'teachers', (select count(*) from employees e join designations d on d.id = e.designation_id and d.is_teaching where e.campus_id = campus and e.status = 'active'));
  end if;
  if public.has_permission('attendance.view', campus) then
    r := r || jsonb_build_object(
      'att_marked', (select count(*) from student_attendance where campus_id = campus and attendance_date = today),
      'att_present', (select count(*) from student_attendance where campus_id = campus and attendance_date = today and status in ('present','late')),
      'att_absent', (select count(*) from student_attendance where campus_id = campus and attendance_date = today and status = 'absent'));
  end if;
  if public.has_permission('staff_attendance.view', campus) then
    r := r || jsonb_build_object('staff_in', (select count(*) from employee_attendance where campus_id = campus and attendance_date = today and check_in_at is not null));
  end if;
  if public.has_permission('payments.view', campus) then
    r := r || jsonb_build_object(
      'collected_today', (select coalesce(sum(case when is_reversal then -amount else amount end), 0) from payments where campus_id = campus and paid_on = today),
      'collected_month', (select coalesce(sum(case when is_reversal then -amount else amount end), 0) from payments where campus_id = campus and paid_on >= m));
  end if;
  if public.has_permission('fees.view', campus) then
    r := r || jsonb_build_object(
      'outstanding', (select coalesce(sum(payable_amount - paid_amount), 0) from fee_vouchers where campus_id = campus and status in ('unpaid','partial')),
      'billed_month', (select coalesce(sum(payable_amount), 0) from fee_vouchers where campus_id = campus and billing_month = m),
      'defaulters', (select count(distinct student_id) from fee_vouchers where campus_id = campus and status in ('unpaid','partial') and due_date < today));
  end if;
  if public.has_permission('expenses.view', campus) then
    r := r || jsonb_build_object('expenses_month', (select coalesce(sum(amount), 0) from expenses where campus_id = campus and status = 'approved' and expense_date >= m));
  end if;
  if public.has_permission('admissions.view', campus) then
    r := r || jsonb_build_object(
      'admissions_new', (select count(*) from admissions where campus_id = campus and status = 'submitted'),
      'admissions_approved_month', (select count(*) from admissions where campus_id = campus and status = 'approved' and reviewed_at >= m));
  end if;
  r := r || jsonb_build_object('pending_approvals',
      (case when public.has_permission('admissions.approve', campus) then (select count(*) from admissions where campus_id = campus and status in ('submitted','under_review')) else 0 end)
    + (case when public.has_permission('attendance.approve', campus) then (select count(*) from attendance_corrections where campus_id = campus and status = 'pending') else 0 end)
    + (case when public.has_permission('leave.approve', campus) then (select count(*) from leave_requests where campus_id = campus and status = 'pending') else 0 end));
  return r;
end $$;

grant execute on function public.submit_admission(jsonb), public.review_admission(uuid, text, text), public.dashboard_stats() to authenticated;
revoke execute on function public.submit_admission(jsonb), public.review_admission(uuid, text, text), public.dashboard_stats() from anon;
