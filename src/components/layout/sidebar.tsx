"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { LayoutDashboard } from "lucide-react";
import { getIcon } from "@/components/ui/icon-map";
import { cn } from "@/lib/utils";
import { Logo } from "./logo";
import type { NavGroup } from "./nav-types";

export function SidebarNav({
  portal,
  portalName,
  groups,
  onNavigate,
}: {
  portal: string;
  portalName: string;
  groups: NavGroup[];
  onNavigate?: () => void;
}) {
  const pathname = usePathname();
  const base = `/${portal}`;

  const linkClass = (active: boolean) =>
    cn(
      "flex items-center gap-3 rounded-lg px-3 py-2 text-sm transition-colors",
      "relative transition-all duration-200",
      active
        ? "bg-linear-to-r from-white/20 to-white/5 font-semibold text-white shadow-lg shadow-navy-900/30 ring-1 ring-white/15 before:absolute before:inset-y-1.5 before:left-0 before:w-1 before:rounded-full before:bg-gold-500"
        : "text-navy-100/80 hover:translate-x-1 hover:bg-white/10 hover:text-white",
    );

  return (
    <div className="relative flex h-full flex-col overflow-hidden">
      <div className="pointer-events-none absolute -bottom-24 -left-24 h-72 w-72 rounded-full bg-brand-600/20 blur-3xl" aria-hidden />
      <div className="pointer-events-none absolute -right-24 top-1/3 h-60 w-60 rounded-full bg-gold-500/10 blur-3xl" aria-hidden />
      <div className="relative flex h-16 items-center border-b border-white/10 px-5">
        <Logo light />
      </div>
      <div className="px-5 pt-4">
        <div className="relative px-0"><p className="inline-flex items-center gap-1.5 rounded-full bg-linear-to-r from-brand-600 to-brand-700 ring-1 ring-white/20 px-2.5 py-1 text-[10px] font-bold uppercase tracking-wider text-white shadow"><span className="h-1.5 w-1.5 animate-pulse rounded-full bg-gold-300" aria-hidden />{portalName}</p></div>
      </div>
      <nav className="sidebar-scroll relative flex-1 space-y-5 overflow-y-auto px-3 py-4" aria-label="Main">
        <Link href={base} onClick={onNavigate} className={linkClass(pathname === base)} aria-current={pathname === base ? "page" : undefined}>
          <LayoutDashboard className="h-4 w-4 shrink-0" aria-hidden />
          Dashboard
        </Link>
        {groups.map((g) => (
          <div key={g.title}>
            <p className="px-3 pb-1.5 text-[11px] font-semibold uppercase tracking-wider text-gold-300/90">{g.title}</p>
            <ul className="space-y-0.5">
              {g.items.map((item) => {
                const href = `${base}/${item.slug}`;
                const active = pathname === href;
                const Icon = getIcon(item.icon);
                return (
                  <li key={item.slug}>
                    <Link href={href} onClick={onNavigate} className={linkClass(active)} aria-current={active ? "page" : undefined}>
                      <Icon className="h-4 w-4 shrink-0" aria-hidden />
                      <span className="truncate">{item.label}</span>
                    </Link>
                  </li>
                );
              })}
            </ul>
          </div>
        ))}
      </nav>
      <div className="relative border-t border-white/10 px-5 py-3 text-[11px] italic text-navy-200">Simplifying Academics · PBSS ERP v0.1</div>
    </div>
  );
}
