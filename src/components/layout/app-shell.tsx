"use client";

import * as React from "react";
import Image from "next/image";
import Link from "next/link";
import { Bell, Menu, Search, X, LogOut, UserCircle } from "lucide-react";
import { signOut } from "@/lib/auth/actions";
import { SidebarNav } from "./sidebar";
import type { NavGroup } from "./nav-types";

export function AppShell({
  portal,
  portalName,
  roleLabel,
  userName,
  connected,
  groups,
  notice,
  children,
}: {
  portal: string;
  portalName: string;
  roleLabel: string;
  userName: string;
  connected: boolean;
  groups: NavGroup[];
  notice?: React.ReactNode;
  children: React.ReactNode;
}) {
  const [open, setOpen] = React.useState(false);
  const [menu, setMenu] = React.useState(false);

  React.useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && setOpen(false);
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [open]);

  return (
    <div className="min-h-screen">
      {/* Desktop sidebar */}
      <aside className="fixed inset-y-0 left-0 z-30 hidden w-64 bg-linear-to-b from-navy-700 via-navy-800 to-navy-900 lg:block">
        <SidebarNav portal={portal} portalName={portalName} groups={groups} />
      </aside>

      {/* Mobile drawer */}
      {open ? (
        <div className="fixed inset-0 z-40 lg:hidden" role="dialog" aria-modal="true" aria-label="Navigation">
          <button type="button" className="absolute inset-0 bg-navy-900/60" aria-label="Close menu" onClick={() => setOpen(false)} />
          <aside className="absolute inset-y-0 left-0 w-72 max-w-[85vw] animate-[fade-in_0.2s_ease-out] bg-linear-to-b from-navy-700 via-navy-800 to-navy-900 shadow-xl">
            <button
              type="button"
              onClick={() => setOpen(false)}
              className="absolute right-3 top-4 rounded-lg p-1.5 text-navy-200 hover:bg-white/10"
              aria-label="Close menu"
            >
              <X className="h-5 w-5" />
            </button>
            <SidebarNav portal={portal} portalName={portalName} groups={groups} onNavigate={() => setOpen(false)} />
          </aside>
        </div>
      ) : null}

      <div className="lg:pl-64">
        <header className="sticky top-0 z-20 border-b border-slate-200 bg-white/95 backdrop-blur">
          <div className="flex h-16 items-center gap-3 px-4 sm:px-6">
            <button
              type="button"
              className="rounded-lg p-2 text-ink hover:bg-slate-100 lg:hidden"
              onClick={() => setOpen(true)}
              aria-label="Open menu"
            >
              <Menu className="h-5 w-5" />
            </button>
            <Link href={`/${portal}`} className="flex items-center gap-2 lg:hidden" aria-label="Dashboard">
              <Image src="/brand/emblem.png" alt="" width={32} height={32} />
              <span className="text-sm font-extrabold tracking-wide text-brand-600 sm:hidden">PBSS</span>
            </Link>
            <form role="search" className="relative hidden max-w-md flex-1 sm:block" onSubmit={(e) => e.preventDefault()}>
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" aria-hidden />
              <input
                type="search"
                placeholder="Search students, staff, vouchers…"
                aria-label="Search"
                className="h-10 w-full rounded-full border border-slate-200 bg-slate-50 pl-9 pr-3 text-sm placeholder:text-slate-400 focus:border-navy-500 focus:bg-white focus:outline-none focus:ring-2 focus:ring-navy-100"
              />
            </form>
            <div className="ml-auto flex items-center gap-1">
              <span
                className={`mr-1 hidden items-center gap-1.5 rounded-full px-2.5 py-1 text-xs font-semibold md:inline-flex ${connected ? "bg-emerald-50 text-emerald-700 ring-1 ring-emerald-200" : "bg-gold-100 text-gold-700 ring-1 ring-gold-300"}`}
              >
                <span className={`h-1.5 w-1.5 rounded-full ${connected ? "animate-pulse bg-emerald-500" : "bg-gold-500"}`} aria-hidden />
                {connected ? "Live" : "Preview"}
              </span>
              <Link
                href={`/${portal}/notifications`}
                className="relative rounded-lg p-2 text-slate-600 hover:bg-slate-100 hover:text-ink"
                aria-label="Notifications"
              >
                <Bell className="h-5 w-5" />
              </Link>
              <div className="relative">
                <button
                  type="button"
                  onClick={() => setMenu((m) => !m)}
                  className="flex items-center gap-2 rounded-lg p-1.5 hover:bg-slate-100"
                  aria-haspopup="menu"
                  aria-expanded={menu}
                >
                  <span className="flex h-9 w-9 items-center justify-center rounded-full bg-linear-to-br from-navy-600 to-navy-900 text-xs font-bold text-gold-300 shadow-md ring-2 ring-gold-500/60" aria-hidden>
                    {initials(userName)}
                  </span>
                  <span className="hidden text-left sm:block">
                    <span className="block text-sm font-medium leading-tight text-ink">{userName}</span>
                    <span className="block text-xs leading-tight text-slate-500">{roleLabel}</span>
                  </span>
                </button>
                {menu ? (
                  <div role="menu" className="absolute right-0 mt-2 w-56 animate-fade-up rounded-xl border border-slate-200 bg-white p-1 shadow-xl" onMouseLeave={() => setMenu(false)}>
                    <Link role="menuitem" href={`/${portal}/me`} className="flex items-center gap-2 rounded-lg px-3 py-2 text-sm hover:bg-slate-50" onClick={() => setMenu(false)}>
                      <UserCircle className="h-4 w-4" /> Profile & security
                    </Link>
                    {connected ? (
                      <form action={signOut}>
                        <button role="menuitem" type="submit" className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-sm hover:bg-slate-50">
                          <LogOut className="h-4 w-4" /> Sign out
                        </button>
                      </form>
                    ) : (
                      <Link role="menuitem" href="/login" className="flex items-center gap-2 rounded-lg px-3 py-2 text-sm hover:bg-slate-50">
                        <LogOut className="h-4 w-4" /> Switch portal
                      </Link>
                    )}
                  </div>
                ) : null}
              </div>
            </div>
          </div>
          <div className="brand-rule h-1" aria-hidden />
          {notice}
        </header>
        <main className="mx-auto max-w-7xl px-4 py-6 sm:px-6 lg:py-8">{children}</main>
      </div>
    </div>
  );
}

function initials(name: string) {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  return (parts[0]?.[0] ?? "U").toUpperCase() + (parts[1]?.[0] ?? "").toUpperCase();
}
