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
