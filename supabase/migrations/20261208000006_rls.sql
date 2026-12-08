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
