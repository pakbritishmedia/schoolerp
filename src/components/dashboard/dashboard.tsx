import type { ReactNode } from "react";
import Link from "next/link";
import { Activity, ArrowRight, BarChart3, CalendarClock, ClipboardCheck, Megaphone, SlidersHorizontal } from "lucide-react";
import type { PortalDef } from "@/config/portals";
import { getModule } from "@/config/modules";
import { Card, CardHeader } from "@/components/ui/card";
import { EmptyState } from "@/components/ui/empty-state";
import { KpiCard, TONES } from "@/components/ui/kpi-card";
import { getIcon } from "@/components/ui/icon-map";
import { Select } from "@/components/ui/form";
import { DashboardHero } from "./hero";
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

const ACTION_TONES = [
  "from-navy-600 to-navy-900",
  "from-brand-500 to-brand-700",
  "from-gold-300 to-gold-700",
  "from-emerald-400 to-emerald-700",
];

export async function Dashboard({ portal, userName, connected }: { portal: PortalDef; userName?: string; connected: boolean }) {
  const stats = await loadStats();
  const staff = portal.key !== "parent" && portal.key !== "student";
  const bottom = staff
    ? [
        { title: "Pending approvals", empty: "Nothing pending", icon: <ClipboardCheck className="h-4 w-4" aria-hidden /> },
        { title: "Upcoming exams & events", empty: "No upcoming events", icon: <CalendarClock className="h-4 w-4" aria-hidden /> },
        { title: "Recent activity", empty: "No activity yet", icon: <Activity className="h-4 w-4" aria-hidden /> },
      ]
    : [
        { title: "Today's timetable", empty: "No timetable yet", icon: <CalendarClock className="h-4 w-4" aria-hidden /> },
        { title: "Announcements", empty: "No announcements", icon: <Megaphone className="h-4 w-4" aria-hidden /> },
        { title: "Upcoming exams & events", empty: "No upcoming events", icon: <CalendarClock className="h-4 w-4" aria-hidden /> },
      ];
  return (
    <div className="space-y-7">
      <DashboardHero portal={portal} userName={userName} connected={connected} />

      <div className="flex flex-col gap-3 rounded-2xl border border-slate-200/80 bg-white/80 p-3 shadow-sm backdrop-blur sm:flex-row sm:items-center sm:justify-between">
        <p className="flex items-center gap-2 px-2 text-sm font-medium text-navy-800">
          <SlidersHorizontal className="h-4 w-4 text-brand-600" aria-hidden /> Filters
        </p>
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

      <section aria-label="Key figures">
        <SectionTitle>At a glance</SectionTitle>
        <div className="stagger grid grid-cols-2 gap-3 sm:gap-4 md:grid-cols-3 xl:grid-cols-4">
          {portal.kpis.map((k, i) => (
            <KpiCard key={k.label} label={k.label} hint={k.hint} icon={k.icon} tone={TONES[i % TONES.length]} value={stats ? KPI_VALUES[k.label]?.(stats) : undefined} />
          ))}
        </div>
      </section>

      <section aria-label="Quick actions">
        <SectionTitle>Quick actions</SectionTitle>
        <div className="stagger grid grid-cols-2 gap-3 md:grid-cols-4">
          {portal.quickActions.map((slug, i) => {
            const m = getModule(slug);
            if (!m) return null;
            const Icon = getIcon(m.icon);
            return (
              <Link
                key={slug}
                href={`/${portal.key}/${slug}`}
                className="lift group relative flex flex-col gap-3 overflow-hidden rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm hover:border-navy-200"
              >
                <span className={`flex h-11 w-11 items-center justify-center rounded-xl bg-linear-to-br ${ACTION_TONES[i % ACTION_TONES.length]} text-white shadow-md transition-transform duration-300 group-hover:scale-110 group-hover:-rotate-6`}>
                  <Icon className="h-5 w-5" aria-hidden />
                </span>
                <span className="flex items-center justify-between gap-2">
                  <span className="min-w-0 truncate text-sm font-semibold text-ink">{m.navLabel ?? m.title}</span>
                  <ArrowRight className="h-4 w-4 shrink-0 text-slate-300 transition group-hover:translate-x-1 group-hover:text-brand-600" aria-hidden />
                </span>
              </Link>
            );
          })}
        </div>
      </section>

      {portal.charts.length ? (
        <section aria-label="Analytics">
          <SectionTitle>Analytics</SectionTitle>
          <div className="stagger grid gap-4 lg:grid-cols-2">
            {portal.charts.map((c) => (
              <Card key={c.title}>
                <CardHeader title={c.title} description={c.description} icon={<BarChart3 className="h-4 w-4" aria-hidden />} />
                <EmptyState compact title="No data to chart yet" description="This chart is drawn from live records once the database is connected." icon={<BarChart3 className="h-6 w-6" aria-hidden />} />
              </Card>
            ))}
          </div>
        </section>
      ) : null}

      <section className="stagger grid gap-4 lg:grid-cols-3">
        {bottom.map((b) => (
          <Card key={b.title}>
            <CardHeader title={b.title} icon={b.icon} />
            <EmptyState compact title={b.empty} icon={b.icon} />
          </Card>
        ))}
      </section>
    </div>
  );
}

function SectionTitle({ children }: { children: ReactNode }) {
  return (
    <h2 className="mb-3 flex items-center gap-2 text-sm font-bold uppercase tracking-wider text-navy-800">
      <span className="h-4 w-1 rounded-full bg-linear-to-b from-brand-600 to-gold-500" aria-hidden />
      {children}
    </h2>
  );
}
