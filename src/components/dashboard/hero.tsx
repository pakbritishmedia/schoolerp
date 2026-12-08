import Image from "next/image";
import { CalendarDays, Clock3, Wifi, WifiOff } from "lucide-react";
import type { PortalDef } from "@/config/portals";
import { Today } from "@/components/ui/today";
import { Greeting, LiveClock } from "./greeting";

/** Dashboard welcome banner in PBSS colours: greeting, date, Karachi clock and connection state. */
export function DashboardHero({ portal, userName, connected }: { portal: PortalDef; userName?: string; connected: boolean }) {
  const Icon = portal.icon;
  return (
    <section className="hero-surface relative overflow-hidden rounded-2xl p-6 text-white shadow-xl shadow-navy-900/20 sm:p-8">
      <div className="pointer-events-none absolute -right-20 -top-24 h-72 w-72 animate-blob rounded-full bg-brand-600/30 blur-3xl" aria-hidden />
      <div className="pointer-events-none absolute -bottom-28 left-1/3 h-72 w-72 animate-blob rounded-full bg-gold-500/25 blur-3xl [animation-delay:-4s]" aria-hidden />
      <Image
        src="/brand/emblem.png"
        alt=""
        width={260}
        height={258}
        className="pointer-events-none absolute right-[30%] top-1/2 hidden -translate-y-1/2 opacity-[0.07] xl:block"
        aria-hidden
      />
      <div className="relative flex flex-col gap-6 lg:flex-row lg:items-end lg:justify-between">
        <div className="max-w-2xl animate-fade-up">
          <span className="inline-flex items-center gap-2 rounded-full bg-white/10 px-3 py-1 text-xs font-semibold uppercase tracking-wider text-gold-300 ring-1 ring-white/15 backdrop-blur">
            <Icon className="h-3.5 w-3.5" aria-hidden />
            {portal.name}
          </span>
          <h1 className="mt-4 text-2xl font-extrabold tracking-tight sm:text-3xl lg:text-4xl">
            <Greeting name={userName} />
          </h1>
          <p className="mt-2 text-sm text-navy-100 sm:text-base">{portal.description}</p>
          <div className="brand-rule mt-5 h-1 w-32 rounded-full" aria-hidden />
        </div>
        <div className="relative flex flex-wrap gap-2 text-sm lg:flex-col lg:items-end">
          <span className="glass-chip">
            <CalendarDays className="h-4 w-4 text-gold-300" aria-hidden />
            <Today />
          </span>
          <span className="glass-chip">
            <Clock3 className="h-4 w-4 text-gold-300" aria-hidden />
            <LiveClock />
            <span className="text-navy-200">PKT</span>
          </span>
          <span className="glass-chip">
            {connected ? (
              <>
                <span className="relative flex h-2 w-2">
                  <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-emerald-400 opacity-75" />
                  <span className="relative inline-flex h-2 w-2 rounded-full bg-emerald-400" />
                </span>
                <Wifi className="h-4 w-4 text-emerald-300" aria-hidden /> Live data
              </>
            ) : (
              <>
                <WifiOff className="h-4 w-4 text-gold-300" aria-hidden /> Preview mode, no database yet
              </>
            )}
          </span>
        </div>
      </div>
    </section>
  );
}
