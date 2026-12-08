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
