import { DynamicIcon } from "./icon-map";

/** KPI tile. With no value it shows an em dash — never a placeholder number. */
export function KpiCard({ label, hint, icon, value }: { label: string; hint?: string; icon?: string; value?: string }) {
  return (
    <div className="lift group relative overflow-hidden rounded-xl border border-slate-200 bg-white p-4 shadow-sm">
      <span className="absolute inset-x-0 top-0 h-1 bg-linear-to-r from-navy-700 via-navy-500 to-brand-600 opacity-80 transition-opacity group-hover:opacity-100" aria-hidden />
      <div className="flex items-start justify-between gap-3">
        <p className="text-xs font-medium uppercase tracking-wide text-slate-500">{label}</p>
        {icon ? (
          <span className="flex h-8 w-8 items-center justify-center rounded-lg bg-navy-50 text-navy-700 transition-colors group-hover:bg-navy-700 group-hover:text-white">
            <DynamicIcon name={icon} className="h-4 w-4" aria-hidden />
          </span>
        ) : null}
      </div>
      <p className="tabular mt-2 text-2xl font-semibold text-ink" aria-label={value ? undefined : `${label}: no data yet`}>
        {value ?? <span className="text-slate-300">—</span>}
      </p>
      {hint ? <p className="mt-1 text-xs text-slate-500">{hint}</p> : null}
    </div>
  );
}
