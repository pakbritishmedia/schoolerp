/* eslint-disable @typescript-eslint/no-explicit-any -- rows are untyped until `supabase gen types` runs against the live project */
import "server-only";
import type { SupabaseClient } from "@supabase/supabase-js";
import { formatPKR, formatSchoolDate } from "@/lib/utils";

/**
 * Server-side list loaders. Each runs as the signed-in user, so RLS decides which rows come back
 * (e.g. a teacher only gets students in their sections). Columns match config/modules.ts.
 */
export interface LoadedTable {
  rows: string[][];
  kpis?: Record<string, string>;
}
type Loader = (db: SupabaseClient) => Promise<LoadedTable>;

const d = (v: string | null | undefined) => (v ? formatSchoolDate(new Date(v)) : "—");
const cap = (v: string | null | undefined) => (v ? v.charAt(0).toUpperCase() + v.slice(1).replace(/_/g, " ") : "—");
const one = <T,>(v: T | T[] | null | undefined): T | undefined => (Array.isArray(v) ? v[0] : (v ?? undefined));
const n = (v: number | null | undefined) => (v ?? 0).toLocaleString("en-PK");

async function count(db: SupabaseClient, table: string, build?: (q: any) => any): Promise<number> {
  let q = db.from(table).select("*", { count: "exact", head: true });
  if (build) q = build(q);
  const { count: c } = await q;
  return c ?? 0;
}

export const LOADERS: Record<string, Loader> = {
  students: async (db) => {
    const { data } = await db
      .from("students")
      .select("student_no, full_name, status, student_enrollments(is_current, sections(name, classes(name))), parent_students(is_primary, parents(full_name, phone))")
      .is("deleted_at", null)
      .order("student_no")
      .limit(500);
    const rows = (data ?? []).map((s: any) => {
      const en = (s.student_enrollments ?? []).find((e: any) => e.is_current);
      const sec = one(en?.sections) as any;
      const par = one((s.parent_students ?? []).find((p: any) => p.is_primary)?.parents ?? s.parent_students?.[0]?.parents) as any;
      return [s.student_no, s.full_name, one<any>(sec?.classes)?.name ?? "—", sec?.name ?? "—", par?.full_name ?? "—", par?.phone ?? "—", cap(s.status)];
    });
    const [active, boys, girls] = await Promise.all([
      count(db, "students", (q) => q.eq("status", "active").is("deleted_at", null)),
      count(db, "students", (q) => q.eq("status", "active").eq("gender", "male").is("deleted_at", null)),
      count(db, "students", (q) => q.eq("status", "active").eq("gender", "female").is("deleted_at", null)),
    ]);
    const monthStart = new Date(new Date().getFullYear(), new Date().getMonth(), 1).toISOString().slice(0, 10);
    const fresh = await count(db, "students", (q) => q.gte("admission_date", monthStart));
    return { rows, kpis: { "Active students": n(active), "New this month": n(fresh), Boys: n(boys), Girls: n(girls) } };
  },

  admissions: async (db) => {
    const { data } = await db.from("admissions").select("application_no, applicant_name, payload, status, created_at").order("created_at", { ascending: false }).limit(500);
    const rows = (data ?? []).map((a: any) => [a.application_no, a.applicant_name, a.payload?.admissionClass ?? "—", a.payload?.fatherName ?? "—", d(a.created_at), cap(a.status)]);
    const by = (s: string) => (data ?? []).filter((a: any) => a.status === s).length;
    return { rows, kpis: { "New applications": n(by("submitted")), "Under review": n(by("under_review")), "Approved this month": n(by("approved")), "Rejected this month": n(by("rejected")) } };
  },

  parents: async (db) => {
    const { data } = await db.from("parents").select("full_name, cnic, phone, email, profile_id, parent_students(student_id)").order("full_name").limit(500);
    return { rows: (data ?? []).map((p: any) => [p.full_name, p.cnic ?? "—", p.phone, p.email ?? "—", String(p.parent_students?.length ?? 0), p.profile_id ? "Active" : "None"]) };
  },

  "academics/years": async (db) => {
    const { data } = await db.from("academic_years").select("name, starts_on, ends_on, status, terms(id)").order("starts_on", { ascending: false });
    return { rows: (data ?? []).map((y: any) => [y.name, d(y.starts_on), d(y.ends_on), String(y.terms?.length ?? 0), "—", cap(y.status)]) };
  },

  "academics/classes": async (db) => {
    const { data } = await db
      .from("sections")
      .select("name, capacity, classes(name, sort_order), employees(full_name), rooms(name), student_enrollments(is_current)")
      .limit(500);
    const rows = (data ?? [])
      .sort((a: any, b: any) => (one<any>(a.classes)?.sort_order ?? 0) - (one<any>(b.classes)?.sort_order ?? 0) || a.name.localeCompare(b.name))
      .map((s: any) => [one<any>(s.classes)?.name ?? "—", s.name, one<any>(s.employees)?.full_name ?? "—", one<any>(s.rooms)?.name ?? "—", String(s.capacity), String((s.student_enrollments ?? []).filter((e: any) => e.is_current).length)]);
    return { rows };
  },

  "academics/subjects": async (db) => {
    const { data } = await db.from("subjects").select("code, name").is("deleted_at", null).order("code");
    return { rows: (data ?? []).map((s: any) => [s.code, s.name, "—", "—", "—"]) };
  },

  "hr/employees": async (db) => {
    const { data } = await db.from("employees").select("employee_no, full_name, employment_type, joined_on, status, departments(name), designations(name, is_teaching)").is("deleted_at", null).order("employee_no").limit(500);
    const list = data ?? [];
    return {
      rows: list.map((e: any) => [e.employee_no, e.full_name, one<any>(e.departments)?.name ?? "—", one<any>(e.designations)?.name ?? "—", cap(e.employment_type), d(e.joined_on), cap(e.status)]),
      kpis: {
        "Active employees": n(list.filter((e: any) => e.status === "active").length),
        Teachers: n(list.filter((e: any) => one<any>(e.designations)?.is_teaching).length),
        "Non-teaching": n(list.filter((e: any) => !one<any>(e.designations)?.is_teaching).length),
        "Joined this year": n(list.filter((e: any) => e.joined_on?.startsWith(String(new Date().getFullYear()))).length),
      },
    };
  },

  "finance/vouchers": async (db) => {
    const { data } = await db.from("fee_vouchers").select("voucher_no, billing_month, payable_amount, paid_amount, due_date, status, students(full_name), sections(name, classes(name))").order("created_at", { ascending: false }).limit(500);
    const list = data ?? [];
    const sum = (f: (v: any) => number) => formatPKR(list.reduce((s, v) => s + f(v), 0));
    return {
      rows: list.map((v: any) => {
        const sec = one<any>(v.sections);
        return [v.voucher_no, one<any>(v.students)?.full_name ?? "—", [one<any>(sec?.classes)?.name, sec?.name].filter(Boolean).join(" ") || "—", formatSchoolDate(new Date(v.billing_month), { month: "short", year: "numeric" }), formatPKR(Number(v.payable_amount)), formatPKR(Number(v.paid_amount)), d(v.due_date), cap(v.status)];
      }),
      kpis: {
        "Billed this month": sum((v) => Number(v.payable_amount)),
        Collected: sum((v) => Number(v.paid_amount)),
        Outstanding: sum((v) => (["unpaid", "partial"].includes(v.status) ? Number(v.payable_amount) - Number(v.paid_amount) : 0)),
        "Overdue vouchers": n(list.filter((v: any) => ["unpaid", "partial"].includes(v.status) && v.due_date < new Date().toISOString().slice(0, 10)).length),
      },
    };
  },

  "finance/payments": async (db) => {
    const { data } = await db.from("payments").select("receipt_no, amount, method, reference, paid_on, is_reversal, students(full_name), payment_allocations(fee_vouchers(voucher_no)), profiles:received_by(full_name)").order("created_at", { ascending: false }).limit(500);
    return {
      rows: (data ?? []).map((p: any) => [p.receipt_no, one<any>(one<any>(p.payment_allocations)?.fee_vouchers)?.voucher_no ?? "—", one<any>(p.students)?.full_name ?? "—", (p.is_reversal ? "−" : "") + formatPKR(Number(p.amount)), cap(p.method), p.reference ?? "—", d(p.paid_on), one<any>(p.profiles)?.full_name ?? "—"]),
    };
  },

  audit: async (db) => {
    const { data } = await db.from("audit_logs").select("created_at, user_id, action, module, record_id, changes").order("id", { ascending: false }).limit(300);
    return {
      rows: (data ?? []).map((a: any) => [formatSchoolDate(new Date(a.created_at), { dateStyle: "medium", timeStyle: "short" }), a.user_id?.slice(0, 8) ?? "system", cap(a.action), a.module, a.record_id?.slice(0, 8) ?? "—", Object.keys(a.changes ?? {}).slice(0, 4).join(", ")]),
    };
  },

  "settings/users": async (db) => {
    const { data } = await db.from("profiles").select("full_name, email, username, is_active, last_login_at, user_roles(roles(name))").order("full_name").limit(500);
    return {
      rows: (data ?? []).map((u: any) => [u.full_name || "—", u.email ?? u.username ?? "—", (u.user_roles ?? []).map((r: any) => one<any>(r.roles)?.name).filter(Boolean).join(", ") || "—", "—", d(u.last_login_at), "—", u.is_active ? "Active" : "Deactivated"]),
    };
  },
};
