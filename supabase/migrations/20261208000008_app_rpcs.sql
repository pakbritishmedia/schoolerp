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
