import { cn } from "@/lib/utils";
import { DynamicIcon } from "./icon-map";

export type Tone = "navy" | "red" | "gold" | "emerald" | "violet" | "sky";
export const TONES: Tone[] = ["navy", "red", "gold", "emerald", "violet", "sky"];

const TONE: Record<Tone, { chip: string; bar: string; glow: string }> = {
  navy: { chip: "from-navy-500 to-navy-800", bar: "from-navy-500 to-navy-800", glow: "bg-navy-500/10" },
  red: { chip: "from-brand-500 to-brand-700", bar: "from-brand-500 to-brand-700", glow: "bg-brand-500/10" },
  gold: { chip: "from-gold-300 to-gold-700", bar: "from-gold-300 to-gold-700", glow: "bg-gold-500/15" },
  emerald: { chip: "from-emerald-400 to-emerald-700", bar: "from-emerald-400 to-emerald-700", glow: "bg-emerald-500/10" },
  violet: { chip: "from-violet-400 to-violet-700", bar: "from-violet-400 to-violet-700", glow: "bg-violet-500/10" },
  sky: { chip: "from-sky-400 to-sky-700", bar: "from-sky-400 to-sky-700", glow: "bg-sky-500/10" },
};

/** KPI tile. With no value it shows an em dash — never a placeholder number. */
export function KpiCard({ label, hint, icon, value, tone = "navy" }: { label: string; hint?: string; icon?: string; value?: string; tone?: Tone }) {
  const t = TONE[tone];
  return (
    <div className="lift group relative overflow-hidden rounded-2xl border border-slate-200/80 bg-white p-4 shadow-sm sm:p-5">
      <span className={cn("absolute inset-x-0 top-0 h-1 bg-linear-to-r", t.bar)} aria-hidden />
      <span className={cn("pointer-events-none absolute -bottom-10 -right-10 h-28 w-28 rounded-full transition-transform duration-500 group-hover:scale-150", t.glow)} aria-hidden />
      <div className="relative flex items-start justify-between gap-3">
        <p className="text-[11px] font-semibold uppercase tracking-wider text-slate-500">{label}</p>
        {icon ? (
          <span className={cn("flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-linear-to-br text-white shadow-md transition-transform duration-300 group-hover:-rotate-6 group-hover:scale-110", t.chip)}>
            <DynamicIcon name={icon} className="h-5 w-5" aria-hidden />
          </span>
        ) : null}
      </div>
      <p className="tabular relative mt-1 animate-pop text-2xl font-bold text-ink sm:text-3xl" aria-label={value ? undefined : `${label}: no data yet`}>
        {value ?? <span className="text-slate-300">—</span>}
      </p>
      {hint ? <p className="relative mt-1 text-xs text-slate-500">{hint}</p> : null}
    </div>
  );
}
