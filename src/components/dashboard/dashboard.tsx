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

export function Dashboard({ portal }: { portal: PortalDef }) {
  const staff = portal.key !== "parent" && portal.key !== "student";
  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-4 lg:flex-row lg:items-end lg:justify-between">
        <div>
          <p className="text-sm text-slate-500">
            <Today />
          </p>
          <h1 className="mt-1 text-2xl font-semibold tracking-tight text-ink">{portal.shortName} dashboard</h1>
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

      <section aria-label="Key figures" className="grid grid-cols-2 gap-3 sm:gap-4 md:grid-cols-3 xl:grid-cols-4">
        {portal.kpis.map((k) => (
          <KpiCard key={k.label} label={k.label} hint={k.hint} icon={k.icon} />
        ))}
      </section>

      <section aria-label="Quick actions">
        <h2 className="mb-3 text-sm font-semibold text-ink">Quick actions</h2>
        <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
          {portal.quickActions.map((slug) => {
            const m = getModule(slug);
            if (!m) return null;
            const Icon = getIcon(m.icon);
            return (
              <Link
                key={slug}
                href={`/${portal.key}/${slug}`}
                className="group flex items-center gap-3 rounded-xl border border-slate-200 bg-white p-3 shadow-sm transition hover:border-navy-300 hover:shadow"
              >
                <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-brand-50 text-brand-600">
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
        <section aria-label="Analytics" className="grid gap-4 lg:grid-cols-2">
          {portal.charts.map((c) => (
            <Card key={c.title}>
              <CardHeader title={c.title} description={c.description} action={<BarChart3 className="h-4 w-4 text-slate-300" aria-hidden />} />
              <EmptyState compact title="No data to chart yet" description="This chart is drawn from live records once the database is connected." />
            </Card>
          ))}
        </section>
      ) : null}

      <section className="grid gap-4 lg:grid-cols-3">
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
