import Link from "next/link";
import type { TableModule } from "@/config/modules";
import { portalModuleSlugs, type PortalKey } from "@/config/portals";
import { Button, buttonClasses } from "@/components/ui/button";
import { DataTable } from "@/components/ui/data-table";
import { Input, Select } from "@/components/ui/form";
import { getIcon } from "@/components/ui/icon-map";
import { KpiCard, TONES } from "@/components/ui/kpi-card";
import { OFFLINE_REASON } from "@/components/ui/offline-action";
import { PageHeader } from "@/components/ui/page-header";
import { Tabs } from "@/components/ui/tabs";
import { LOADERS, type LoadedTable } from "@/features/loaders";
import { isSupabaseConfigured } from "@/lib/supabase/env";
import { createClient } from "@/lib/supabase/server";

export async function TableScreen({ portal, module }: { portal: PortalKey; module: TableModule }) {
  const loader = LOADERS[module.slug] as (typeof LOADERS)[string] | undefined;
  let loaded: LoadedTable | null = null;
  let loadError = false;
  if (isSupabaseConfigured && loader) {
    try {
      loaded = await loader(await createClient());
    } catch {
      loadError = true;
    }
  }
  const emptyDescription = !isSupabaseConfigured
    ? undefined
    : loadError
      ? "Couldn't load records. Refresh the page; if it keeps happening, contact the administrator."
      : loader
        ? "Nothing has been recorded here yet."
        : "This list is not connected to the database yet. It is scheduled in the next build phase.";
  const allowed = portalModuleSlugs(portal);
  const actions = (module.actions ?? []).map((a) => {
    const Icon = getIcon(a.icon);
    const variant = a.kind === "primary" ? "primary" : "secondary";
    if (a.href && allowed.includes(a.href)) {
      return (
        <Link key={a.label} href={`/${portal}/${a.href}`} className={buttonClasses(variant)}>
          <Icon className="h-4 w-4" aria-hidden />
          {a.label}
        </Link>
      );
    }
    if (a.href) return null; // role can't reach the target screen
    return (
      <Button key={a.label} variant={variant} disabled title={OFFLINE_REASON}>
        <Icon className="h-4 w-4" aria-hidden />
        {a.label}
      </Button>
    );
  });

  return (
    <div className="space-y-5">
      <PageHeader title={module.title} description={module.description} icon={module.icon} actions={actions.length ? actions : undefined} />

      {module.kpis?.length ? (
        <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
          {module.kpis.map((k, i) => (
            <KpiCard key={k} label={k} tone={TONES[i % TONES.length]} value={loaded?.kpis?.[k]} />
          ))}
        </div>
      ) : null}

      {module.tabs?.length ? <Tabs tabs={module.tabs} /> : null}

      {module.filters?.length ? (
        <form className="grid grid-cols-1 gap-3 rounded-xl border border-slate-200 bg-white p-4 shadow-sm sm:grid-cols-2 lg:grid-cols-4" aria-label="Filters">
          {module.filters.map((f) => {
            const id = `f-${f.label.toLowerCase().replace(/[^a-z0-9]+/g, "-")}`;
            const isSelect = f.type === "select" || (!f.type && f.options);
            return (
              <div key={f.label} className="space-y-1">
                <label htmlFor={id} className="text-xs font-medium text-slate-600">
                  {f.label}
                </label>
                {isSelect ? (
                  <Select id={id} defaultValue="">
                    <option value="">All</option>
                    {f.options?.map((o) => (
                      <option key={o}>{o}</option>
                    ))}
                  </Select>
                ) : (
                  <Input id={id} type={f.type === "date" ? "date" : f.type === "month" ? "month" : "search"} />
                )}
              </div>
            );
          })}
        </form>
      ) : null}

      <DataTable columns={module.columns} rows={loaded?.rows} emptyTitle={module.emptyTitle} emptyDescription={emptyDescription} caption={module.title} />
    </div>
  );
}
