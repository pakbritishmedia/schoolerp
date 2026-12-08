import Link from "next/link";
import { ArrowRight, BarChart3 } from "lucide-react";
import type { PortalDef } from "@/config/portals";
import { getModule } from "@/config/modules";
import { Card, CardHeader } from "@/components/ui/card";
import { EmptyState } from "@/components/ui/empty-state";
import { KpiCard } from "@/components/ui/kpi-card";
import { getIcon } from "@/components/ui/icon-map";
import { Select } from "@/components/ui/form";
import { Today } from "@/components/ui/today";
import { isSupabaseConfigured } from "@/lib/supabase/env";
import { createClient } from "@/lib/supabase/server";
import { formatPKR } from "@/lib/utils";

type Stats = Record<string, number | undefined>;
const num = (v?: number) => (v === undefined ? undefined : Number(v).toLocaleString("en-PK"));
const pkr = (v?: number) => (v === undefined ? undefined : formatPKR(Number(v)));
const pct = (a?: number, b?: number) => (a === undefined || !b ? undefined : `${Math.round((Number(a) / Number(b)) * 100)}%`);

/** Maps KPI labels to figures from dashboard_stats(); figures the user may not see stay undefined (shown as —). */
const KPI_VALUES: Record<string, (s: Stats) => string | undefined> = {
  "Total students": (s) => num(s.students),
  "Active students": (s) => num(s.students),
  "Total teachers": (s) => num(s.teachers),
  "Total employees": (s) => num(s.employees),
  "Total parents": (s) => num(s.parents),
  "Total classes": (s) => num(s.classes),
  "Classes & sections": (s) => num(s.classes),
  "Student attendance today": (s) => pct(s.att_present, s.att_marked),
  "Students present today": (s) => pct(s.att_present, s.att_marked),
  "Absent today": (s) => num(s.att_absent),
  "Staff attendance today": (s) => pct(s.staff_in, s.employees),
  "Teachers present today": (s) => num(s.staff_in),
  "Fee collected this month": (s) => pkr(s.collected_month),
  "Collected this month": (s) => pkr(s.collected_month),
  "Collected today": (s) => pkr(s.collected_today),
  "Outstanding fees": (s) => pkr(s.outstanding),
  Outstanding: (s) => pkr(s.outstanding),
  Defaulters: (s) => num(s.defaulters),
  "Expenses this month": (s) => pkr(s.expenses_month),
  "Net position": (s) => (s.collected_month === undefined || s.expenses_month === undefined ? undefined : formatPKR(Number(s.collected_month) - Number(s.expenses_month))),
  "Pending approvals": (s) => num(s.pending_approvals),
  "New applications": (s) => num(s.admissions_new),
  "Approved this month": (s) => num(s.admissions_approved_month),
  "Fee collection rate": (s) => pct(s.collected_month, s.billed_month),
};

async function loadStats(): Promise<Stats | null> {
  if (!isSupabaseConfigured) return null;
  try {
    const { data } = await (await createClient()).rpc("dashboard_stats");
    return (data as Stats) ?? null;
  } catch {
    return null;
  }
}

export async function Dashboard({ portal }: { portal: PortalDef }) {
  const stats = await loadStats();
  const staff = portal.key !== "parent" && portal.key !== "student";
  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-4 lg:flex-row lg:items-end lg:justify-between">
        <div>
          <p className="text-sm text-slate-500">
            <Today />
          </p>
          <h1 className="mt-1 text-2xl font-bold tracking-tight text-navy-800">
            {portal.shortName} <span className="text-brand-600">dashboard</span>
          </h1>
          <p className="mt-1 max-w-2xl text-sm text-slate-500">{portal.description}</p>
        </div>
        {staff ? (
          <div className="grid grid-cols-2 gap-2 sm:flex">
            <Select aria-label="Academic year" defaultValue="" disabled className="sm:w-44">
              <option value="">Academic year</option>
            </Select>
            <Select aria-label="Class" defaultValue="" disabled className="sm:w-36">
              <option value="">All classes</option>
            </Select>
            <Select aria-label="Period" defaultValue="month" disabled className="col-span-2 sm:col-span-1 sm:w-36">
              <option value="month">This month</option>
            </Select>
          </div>
        ) : (
          <Select aria-label="Child" defaultValue="" disabled className="sm:w-56">
            <option value="">{portal.key === "parent" ? "Select child" : "My profile"}</option>
          </Select>
        )}
      </div>

      <section aria-label="Key figures" className="stagger grid grid-cols-2 gap-3 sm:gap-4 md:grid-cols-3 xl:grid-cols-4">
        {portal.kpis.map((k) => (
          <KpiCard key={k.label} label={k.label} hint={k.hint} icon={k.icon} value={stats ? KPI_VALUES[k.label]?.(stats) : undefined} />
        ))}
      </section>

      <section aria-label="Quick actions">
        <h2 className="mb-3 text-sm font-semibold text-ink">Quick actions</h2>
        <div className="stagger grid grid-cols-2 gap-3 md:grid-cols-4">
          {portal.quickActions.map((slug) => {
            const m = getModule(slug);
            if (!m) return null;
            const Icon = getIcon(m.icon);
            return (
              <Link
                key={slug}
                href={`/${portal.key}/${slug}`}
                className="lift group flex items-center gap-3 rounded-xl border border-slate-200 bg-white p-3 shadow-sm hover:border-navy-300"
              >
                <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-brand-50 text-brand-600 transition-colors group-hover:bg-brand-600 group-hover:text-white">
                  <Icon className="h-4 w-4" aria-hidden />
                </span>
                <span className="min-w-0 flex-1 truncate text-sm font-medium text-ink">{m.navLabel ?? m.title}</span>
                <ArrowRight className="h-4 w-4 shrink-0 text-slate-300 transition group-hover:translate-x-0.5 group-hover:text-navy-500" aria-hidden />
              </Link>
            );
          })}
        </div>
      </section>

      {portal.charts.length ? (
        <section aria-label="Analytics" className="stagger grid gap-4 lg:grid-cols-2">
          {portal.charts.map((c) => (
            <Card key={c.title}>
              <CardHeader title={c.title} description={c.description} action={<BarChart3 className="h-4 w-4 text-slate-300" aria-hidden />} />
              <EmptyState compact title="No data to chart yet" description="This chart is drawn from live records once the database is connected." />
            </Card>
          ))}
        </section>
      ) : null}

      <section className="stagger grid gap-4 lg:grid-cols-3">
        {staff ? (
          <>
            <Card>
              <CardHeader title="Pending approvals" />
              <EmptyState compact title="Nothing pending" />
            </Card>
            <Card>
              <CardHeader title="Upcoming exams & events" />
              <EmptyState compact title="No upcoming events" />
            </Card>
            <Card>
              <CardHeader title="Recent activity" />
              <EmptyState compact title="No activity yet" />
            </Card>
          </>
        ) : (
          <>
            <Card>
              <CardHeader title="Today's timetable" />
              <EmptyState compact title="No timetable yet" />
            </Card>
            <Card>
              <CardHeader title="Announcements" />
              <EmptyState compact title="No announcements" />
            </Card>
            <Card>
              <CardHeader title="Upcoming exams & events" />
              <EmptyState compact title="No upcoming events" />
            </Card>
          </>
        )}
      </section>
    </div>
  );
}
