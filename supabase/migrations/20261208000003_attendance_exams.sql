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
