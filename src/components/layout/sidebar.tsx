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
      active ? "bg-white/10 font-medium text-white" : "text-navy-200 hover:bg-white/5 hover:text-white",
    );

  return (
    <div className="flex h-full flex-col">
      <div className="flex h-16 items-center border-b border-white/10 px-5">
        <Logo light />
      </div>
      <div className="px-5 pt-4">
        <p className="text-[11px] font-semibold uppercase tracking-wider text-gold-500">{portalName}</p>
      </div>
      <nav className="flex-1 space-y-5 overflow-y-auto px-3 py-4" aria-label="Main">
        <Link href={base} onClick={onNavigate} className={linkClass(pathname === base)} aria-current={pathname === base ? "page" : undefined}>
          <LayoutDashboard className="h-4 w-4 shrink-0" aria-hidden />
          Dashboard
        </Link>
        {groups.map((g) => (
          <div key={g.title}>
            <p className="px-3 pb-1.5 text-[11px] font-semibold uppercase tracking-wider text-navy-300">{g.title}</p>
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
      <div className="border-t border-white/10 px-5 py-3 text-[11px] text-navy-300">PBSS School ERP · v0.1 preview</div>
    </div>
  );
}
