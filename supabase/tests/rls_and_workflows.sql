-- PBSS School ERP · database security & workflow tests
-- Run against a local stack:  psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/rls_and_workflows.sql
-- Everything runs in one transaction and is rolled back.
\set QUIET on
begin;

create function pg_temp.ok(cond boolean, msg text) returns void language plpgsql as $$
begin if cond is not true then raise exception 'FAIL: %', msg; end if; raise notice 'ok - %', msg; end $$;
create function pg_temp.login(uid uuid) returns void language plpgsql as $$
begin perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true); end $$;
grant execute on all functions in schema pg_temp to authenticated, anon;

-- ───── fixture (as postgres) ─────
\set su   '''00000000-0000-0000-0000-000000000001'''
\set t1   '''00000000-0000-0000-0000-000000000002'''
\set t2   '''00000000-0000-0000-0000-000000000003'''
\set acc  '''00000000-0000-0000-0000-000000000004'''
\set p1   '''00000000-0000-0000-0000-000000000005'''
\set p2   '''00000000-0000-0000-0000-000000000006'''
\set s1u  '''00000000-0000-0000-0000-000000000007'''
\set adm  '''00000000-0000-0000-0000-000000000008'''

insert into auth.users(id, email, aud, role) values
  (:su,'su@test.pk','authenticated','authenticated'), (:t1,'t1@test.pk','authenticated','authenticated'),
  (:t2,'t2@test.pk','authenticated','authenticated'), (:acc,'acc@test.pk','authenticated','authenticated'),
  (:p1,'p1@test.pk','authenticated','authenticated'), (:p2,'p2@test.pk','authenticated','authenticated'),
  (:s1u,'s1@test.pk','authenticated','authenticated'), (:adm,'adm@test.pk','authenticated','authenticated');

create temp table fx as select (select id from campuses where code='MAIN') as campus;
grant select on fx to authenticated;
insert into user_roles(user_id, role_id, campus_id)
select u, (select id from roles where key = k), (select campus from fx) from (values
  (:su::uuid,'super_admin'), (:t1::uuid,'teacher'), (:t2::uuid,'teacher'), (:acc::uuid,'accounts_hr'),
  (:p1::uuid,'parent'), (:p2::uuid,'parent'), (:s1u::uuid,'student'), (:adm::uuid,'school_admin')) v(u, k);

insert into academic_years(id, campus_id, name, starts_on, ends_on, is_current, status)
values ('10000000-0000-0000-0000-000000000001', (select campus from fx), '2026-27', '2026-04-01', '2027-03-31', true, 'active');
insert into classes(id, campus_id, name) values ('20000000-0000-0000-0000-000000000001', (select campus from fx), 'Class 7');
insert into employees(id, campus_id, profile_id, employee_no, full_name, joined_on) values
  ('30000000-0000-0000-0000-000000000001', (select campus from fx), :t1, 'EMP-001', 'Teacher One', '2025-01-01'),
  ('30000000-0000-0000-0000-000000000002', (select campus from fx), :t2, 'EMP-002', 'Teacher Two', '2025-01-01');
insert into sections(id, campus_id, class_id, academic_year_id, name, capacity) values
  ('40000000-0000-0000-0000-00000000000a', (select campus from fx), '20000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'A', 2),
  ('40000000-0000-0000-0000-00000000000b', (select campus from fx), '20000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'B', 30);
insert into subjects(id, campus_id, code, name) values ('50000000-0000-0000-0000-000000000001', (select campus from fx), 'MATH', 'Mathematics');
insert into teacher_assignments(employee_id, section_id, subject_id) values
  ('30000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-00000000000a', '50000000-0000-0000-0000-000000000001'),
  ('30000000-0000-0000-0000-000000000002', '40000000-0000-0000-0000-00000000000b', '50000000-0000-0000-0000-000000000001');
insert into fee_heads(id, campus_id, name, kind, frequency) values ('60000000-0000-0000-0000-000000000001', (select campus from fx), 'Tuition', 'tuition', 'monthly');
insert into fee_structures(campus_id, academic_year_id, class_id, fee_head_id, amount)
values ((select campus from fx), '10000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', '60000000-0000-0000-0000-000000000001', 8000);

-- Two admissions submitted; school admin approves them (workflow creates students, parents, enrollments).
insert into admissions(id, campus_id, application_no, applicant_name, payload) values
  ('70000000-0000-0000-0000-000000000001', (select campus from fx), 'APP-1', 'Ali Khan',
   '{"fullName":"Ali Khan","dateOfBirth":"2014-05-01","gender":"Male","admissionDate":"2026-04-05","address":"Lahore","city":"Lahore","fatherName":"Imran Khan","fatherCnic":"35202-1111111-1","guardianPhone":"03001111111","emergencyName":"Imran","emergencyPhone":"03001111111","bloodGroup":"B+","medicalNotes":"Asthma"}'),
  ('70000000-0000-0000-0000-000000000002', (select campus from fx), 'APP-2', 'Sara Ahmed',
   '{"fullName":"Sara Ahmed","dateOfBirth":"2014-07-01","gender":"Female","admissionDate":"2026-04-05","address":"Lahore","city":"Lahore","fatherName":"Ahmed Raza","fatherCnic":"35202-2222222-2","guardianPhone":"03002222222","emergencyName":"Ahmed","emergencyPhone":"03002222222"}');

-- ───── admission workflow ─────
set local role authenticated;
select pg_temp.login(:t1);
do $$ begin perform approve_admission('70000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-00000000000a'); raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: teacher approved an admission'; end if; end $$;
select pg_temp.ok(true, 'teacher cannot approve admissions');

select pg_temp.login(:adm);
create temp table ids as select
  approve_admission('70000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-00000000000a') as s1,
  approve_admission('70000000-0000-0000-0000-000000000002', '40000000-0000-0000-0000-00000000000b') as s2;
select pg_temp.ok((select approve_admission('70000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-00000000000a')) = (select s1 from ids), 'approve_admission is idempotent');
select pg_temp.ok((select student_no from students where id = (select s1 from ids)) ~ '^PBSS-\d{4}-00001$', 'student ID generated as PBSS-YYYY-00001');
select pg_temp.ok((select count(*) from student_enrollments where student_id = (select s1 from ids) and is_current) = 1, 'enrollment created');
select pg_temp.ok((select count(*) from parent_students where student_id = (select s1 from ids)) = 1, 'parent linked');
reset role;

-- link portal accounts (as postgres)
update parents set profile_id = :p1 where cnic = '35202-1111111-1';
update parents set profile_id = :p2 where cnic = '35202-2222222-2';
update students set profile_id = :s1u where id = (select s1 from ids);
grant select on ids to authenticated;

-- ───── family isolation ─────
set local role authenticated;
select pg_temp.login(:p1);
select pg_temp.ok((select count(*) from students) = 1 and (select id from students) = (select s1 from ids), 'parent sees only own child');
select pg_temp.ok((select count(*) from parents) = 1, 'parent sees only own parent record');
select pg_temp.ok((select count(*) from employees) = 0, 'parent cannot see employees');
select pg_temp.ok((select count(*) from audit_logs) = 0, 'parent cannot read audit log');
select pg_temp.login(:s1u);
select pg_temp.ok((select count(*) from students) = 1 and (select id from students) = (select s1 from ids), 'student sees only self');
select pg_temp.ok((select count(*) from admissions) = 0, 'student cannot see admissions');
reset role; set local role anon;
do $$ begin perform 1 from students; raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: anon read students'; end if; end $$;
reset role;
select pg_temp.ok(true, 'anonymous users cannot read students');

-- ───── teacher scope: attendance ─────
set local role authenticated;
select pg_temp.login(:t1);
select pg_temp.ok((select count(*) from students) = 1, 'teacher sees only students in assigned sections');
insert into student_attendance(campus_id, student_id, section_id, attendance_date, status)
values ((select campus from fx), (select s1 from ids), '40000000-0000-0000-0000-00000000000a', school_today(), 'absent');
select pg_temp.ok(true, 'teacher marks attendance for own section');
do $$ begin
  insert into student_attendance(campus_id, student_id, section_id, attendance_date, status)
  values ((select campus from fx), (select s2 from ids), '40000000-0000-0000-0000-00000000000b', school_today(), 'present');
  raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: teacher marked another section'; end if; end $$;
select pg_temp.ok(true, 'teacher cannot mark attendance for an unassigned section');
do $$ begin
  insert into student_attendance(campus_id, student_id, section_id, attendance_date, status)
  values ((select campus from fx), (select s1 from ids), '40000000-0000-0000-0000-00000000000a', school_today(), 'present');
  raise exception 'SHOULD_FAIL';
exception when unique_violation then null; end $$;
select pg_temp.ok(true, 'duplicate attendance for the same day is rejected');
do $$ begin
  insert into student_attendance(campus_id, student_id, section_id, attendance_date, status)
  values ((select campus from fx), (select s1 from ids), '40000000-0000-0000-0000-00000000000a', school_today() + 1, 'present');
  raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: future attendance allowed'; end if; end $$;
select pg_temp.ok(true, 'future-dated attendance is rejected');
update student_attendance set status = 'late' where student_id = (select s1 from ids);
select pg_temp.ok((select marked_by from student_attendance where student_id = (select s1 from ids)) = '00000000-0000-0000-0000-000000000002', 'original marker preserved on edit');
reset role;
select pg_temp.ok((select count(*) from student_attendance_history) = 1, 'attendance change history recorded');
select pg_temp.ok((select count(*) from notifications where user_id = :p1 and category = 'student_absence') = 1, 'parent notified of absence');
select pg_temp.ok((select count(*) from notifications where user_id = :p2) = 0, 'other parent not notified');

-- locked attendance (older than lock window) needs an approved correction
insert into student_attendance(campus_id, student_id, section_id, attendance_date, status)
values ((select campus from fx), (select s1 from ids), '40000000-0000-0000-0000-00000000000a', school_today() - 10, 'present');
set local role authenticated;
select pg_temp.login(:t1);
do $$ begin
  update student_attendance set status = 'absent' where attendance_date = school_today() - 10; raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: locked attendance edited'; end if; end $$;
select pg_temp.ok(true, 'locked attendance cannot be edited directly');
insert into attendance_corrections(campus_id, attendance_id, requested_status, reason)
select campus_id, id, 'absent', 'Marked wrongly' from student_attendance where attendance_date = school_today() - 10;
select pg_temp.login(:adm);
select decide_attendance_correction((select id from attendance_corrections limit 1), true);
select pg_temp.ok((select status from student_attendance where attendance_date = school_today() - 10) = 'absent', 'approved correction updates locked attendance');

-- ───── marks ─────
reset role;
insert into examinations(id, campus_id, academic_year_id, name, exam_type, status)
values ('80000000-0000-0000-0000-000000000001', (select campus from fx), '10000000-0000-0000-0000-000000000001', 'Midterm', 'midterm', 'marks_entry');
insert into examination_subjects(id, examination_id, class_id, subject_id, total_marks, passing_marks)
values ('81000000-0000-0000-0000-000000000001', '80000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', '50000000-0000-0000-0000-000000000001', 100, 33);
set local role authenticated;
select pg_temp.login(:t1);
insert into marks(examination_subject_id, student_id, section_id, obtained, status)
values ('81000000-0000-0000-0000-000000000001', (select s1 from ids), '40000000-0000-0000-0000-00000000000a', 72, 'submitted');
select pg_temp.ok(true, 'teacher enters marks for own subject/section');
do $$ begin
  insert into marks(examination_subject_id, student_id, section_id, obtained) values ('81000000-0000-0000-0000-000000000001', (select s2 from ids), '40000000-0000-0000-0000-00000000000b', 50);
  raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: teacher entered marks for another section'; end if; end $$;
select pg_temp.ok(true, 'teacher cannot enter marks for an unassigned section');
do $$ begin update marks set status = 'approved'; raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: teacher approved marks'; end if; end $$;
select pg_temp.ok(true, 'teacher cannot approve marks');
do $$ begin update marks set obtained = 150; raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: marks above total'; end if; end $$;
select pg_temp.ok(true, 'marks above total are rejected');
select pg_temp.login(:p1);
select pg_temp.ok((select count(*) from marks) = 0, 'parent cannot see unpublished marks');
reset role;
update examinations set status = 'published';
set local role authenticated;
select pg_temp.login(:p1);
select pg_temp.ok((select percentage from exam_results) = 72.00, 'parent sees published result (72%)');
select pg_temp.login(:p2);
select pg_temp.ok((select count(*) from exam_results) = 0, 'other parent cannot see that result');

-- ───── privilege escalation ─────
select pg_temp.login(:acc);
do $$ begin insert into user_roles(user_id, role_id, campus_id) values ('00000000-0000-0000-0000-000000000004', (select id from roles where key='super_admin'), (select campus from fx));
  raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: accounts escalated to super admin'; end if; end $$;
select pg_temp.ok(true, 'accounts cannot grant themselves super admin');
do $$ begin insert into role_permissions(role_id, permission_key) values ((select id from roles where key='accounts_hr'), 'roles.manage');
  raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: accounts changed role permissions'; end if; end $$;
select pg_temp.ok(true, 'accounts cannot change role permissions');
select pg_temp.ok((select count(*) from student_medical) = 0, 'accounts cannot read medical records');
select pg_temp.login(:t1);
select pg_temp.ok((select count(*) from fee_vouchers) = 0 and (select count(*) from payments) = 0, 'teacher cannot see finance data');
update profiles set full_name = 'T One' where id = auth.uid();
do $$ begin update profiles set is_active = true, locked_until = null where id = auth.uid() and false is false; 
  update profiles set default_campus_id = gen_random_uuid() where id = auth.uid(); raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: user changed protected profile field'; end if; end $$;
select pg_temp.ok(true, 'users cannot change protected profile fields');

-- ───── fees, payments, ledger ─────
select pg_temp.login(:acc);
select pg_temp.ok(generate_monthly_vouchers((select campus from fx), date_trunc('month', school_today())::date) = 2, 'vouchers generated for 2 students');
select pg_temp.ok(generate_monthly_vouchers((select campus from fx), date_trunc('month', school_today())::date) = 0, 'voucher generation is idempotent');
create temp table pay as select id as voucher from fee_vouchers where student_id = (select s1 from ids);
select pg_temp.ok((select payable_amount from fee_vouchers where id = (select voucher from pay)) = 8000, 'voucher payable is PKR 8,000');
select record_payment((select voucher from pay), 3000, 'cash', null, school_today(), '90000000-0000-0000-0000-000000000001');
select record_payment((select voucher from pay), 3000, 'cash', null, school_today(), '90000000-0000-0000-0000-000000000001');
select pg_temp.ok((select count(*) from payments) = 1, 'duplicate payment submission is ignored');
select pg_temp.ok((select status from fee_vouchers where id = (select voucher from pay)) = 'partial', 'partial payment status');
do $$ begin perform record_payment((select voucher from pay), 9000, 'cash', null, school_today(), gen_random_uuid()); raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: overpayment accepted'; end if; end $$;
select pg_temp.ok(true, 'overpayment is rejected');
select record_payment((select voucher from pay), 5000, 'bank_transfer', 'TRX-778', school_today(), gen_random_uuid());
do $$ begin perform record_payment((select voucher from pay), 1, 'bank_transfer', 'TRX-778', school_today(), gen_random_uuid()); raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: reused bank reference'; end if; end $$;
select pg_temp.ok(true, 'reused transaction reference is rejected');
select pg_temp.ok((select status from fee_vouchers where id = (select voucher from pay)) = 'paid', 'voucher paid in full');
select pg_temp.ok((select sum(debit) = sum(credit) and sum(debit) = 8000 from journal_entry_lines), 'ledger balanced at PKR 8,000');
delete from payments;   -- no delete policy: silently affects 0 rows
reset role;
do $$ begin delete from payments; raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: payment deleted by owner'; end if; end $$;
select pg_temp.ok((select count(*) from payments) = 2, 'payments cannot be deleted (RLS and trigger)');
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-000000000004');
select reverse_payment((select id from payments where reference = 'TRX-778'), 'Bounced');
select pg_temp.ok((select status from fee_vouchers where id = (select voucher from pay)) = 'partial', 'reversal reopens the voucher');
select pg_temp.ok((select sum(debit) - sum(credit) from journal_entry_lines) = 0, 'ledger still balanced after reversal');
select pg_temp.login(:p2);
select pg_temp.ok((select count(*) from fee_vouchers) = 1 and (select count(*) from payments) = 0, 'parent sees only own child''s vouchers and payments');

-- ───── staff check-in & leave ─────
select pg_temp.login(:t1);
select (staff_check('in')).id is not null;
do $$ begin perform staff_check('in'); raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: double check-in'; end if; end $$;
select pg_temp.ok((select count(*) from employee_attendance) = 1, 'single server-timestamped check-in per day');
insert into leave_requests(campus_id, employee_id, leave_type_id, starts_on, ends_on, days, reason)
values ((select campus from fx), my_employee_id(), (select id from leave_types where name='Sick'), school_today() + 3, school_today() + 4, 2, 'Medical appointment');
do $$ begin perform decide_leave((select id from leave_requests limit 1), true); raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: self-approved leave'; end if; end $$;
select pg_temp.ok(true, 'teacher cannot approve own leave');
select pg_temp.login(:acc);
select decide_leave((select id from leave_requests limit 1), true, 'Get well soon');
select pg_temp.ok((select used from leave_balances) = 2, 'approved leave updates balance');

-- ───── audit ─────
reset role;
select pg_temp.ok((select count(*) from audit_logs where module = 'payments') >= 2, 'payments are audited');
do $$ begin delete from audit_logs; raise exception 'SHOULD_FAIL';
exception when others then if sqlerrm = 'SHOULD_FAIL' then raise exception 'FAIL: audit log deleted'; end if; end $$;
select pg_temp.ok(true, 'audit log cannot be deleted, even by the database owner');

\echo 'ALL TESTS PASSED'
rollback;
