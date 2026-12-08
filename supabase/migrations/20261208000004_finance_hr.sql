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
