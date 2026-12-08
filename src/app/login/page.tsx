import type { Metadata } from "next";
import Link from "next/link";
import { ArrowRight } from "lucide-react";
import { LoginForm } from "@/components/auth/login-form";
import { Logo } from "@/components/layout/logo";
import { PORTALS, PORTAL_KEYS } from "@/config/portals";
import { isSupabaseConfigured } from "@/lib/supabase/env";

export const metadata: Metadata = { title: "Sign in" };

export default async function LoginPage({ searchParams }: PageProps<"/login">) {
  const { next, error } = await searchParams;
  const nextPath = typeof next === "string" ? next : undefined;
  return (
    <div className="grid min-h-screen lg:grid-cols-[1.1fr_1fr]">
      <section className="relative hidden overflow-hidden bg-navy-700 p-12 text-white lg:flex lg:flex-col lg:justify-between">
        <div className="absolute -right-24 -top-24 h-96 w-96 rounded-full bg-brand-600/20 blur-3xl" aria-hidden />
        <div className="absolute -bottom-32 -left-16 h-96 w-96 rounded-full bg-gold-500/10 blur-3xl" aria-hidden />
        <Logo light />
        <div className="relative max-w-md">
          <p className="text-sm font-semibold uppercase tracking-widest text-gold-500">PBSS School ERP</p>
          <h1 className="mt-3 text-4xl font-semibold leading-tight">One place to run the whole school.</h1>
          <p className="mt-4 text-navy-200">
            Admissions, attendance, examinations, fees, HR and payroll, with dedicated portals for management, teachers, parents and students.
          </p>
        </div>
        <p className="relative text-xs text-navy-300">© Pak British Schooling System</p>
      </section>

      <section className="flex flex-col justify-center px-5 py-10 sm:px-10">
        <div className="mx-auto w-full max-w-md">
          <Logo className="lg:hidden" />
          <h2 className="mt-8 text-2xl font-semibold text-ink lg:mt-0">Sign in</h2>
          <p className="mt-1 text-sm text-slate-500">Use the account provided by the school office.</p>
          <div className="mt-6">
            {error === "no-role" ? (
              <p role="alert" className="mb-4 rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">
                Your account has no role yet. Ask the school office to assign one.
              </p>
            ) : null}
            <LoginForm connected={isSupabaseConfigured} next={nextPath} />
          </div>

          {isSupabaseConfigured ? null : (
          <div className="mt-10">
            <div className="flex items-center gap-3">
              <span className="h-px flex-1 bg-slate-200" />
              <span className="text-xs font-medium uppercase tracking-wide text-slate-500">Preview a portal</span>
              <span className="h-px flex-1 bg-slate-200" />
            </div>
            <p className="mt-2 text-center text-xs text-slate-500">Preview build: browse the interface without signing in. No data is shown.</p>
            <ul className="mt-4 grid grid-cols-1 gap-2 sm:grid-cols-2">
              {PORTAL_KEYS.map((k) => {
                const p = PORTALS[k];
                return (
                  <li key={k}>
                    <Link
                      href={`/${k}`}
                      className="group flex items-center gap-3 rounded-xl border border-slate-200 bg-white px-3 py-2.5 text-sm shadow-sm transition hover:border-navy-300"
                    >
                      <span className="flex h-8 w-8 items-center justify-center rounded-lg bg-navy-50 text-navy-700">
                        <p.icon className="h-4 w-4" aria-hidden />
                      </span>
                      <span className="flex-1 font-medium text-ink">{p.shortName}</span>
                      <ArrowRight className="h-4 w-4 text-slate-300 group-hover:text-navy-500" aria-hidden />
                    </Link>
                  </li>
                );
              })}
            </ul>
          </div>
          )}
        </div>
      </section>
    </div>
  );
}
