import type { Metadata } from "next";
import Link from "next/link";
import { ArrowLeft } from "lucide-react";
import { ForgotPasswordForm } from "@/components/auth/password-forms";
import { Logo } from "@/components/layout/logo";
import { isSupabaseConfigured } from "@/lib/supabase/env";

export const metadata: Metadata = { title: "Reset password" };

export default async function ForgotPasswordPage({ searchParams }: PageProps<"/forgot-password">) {
  const { error } = await searchParams;
  return (
    <div className="flex min-h-screen items-center justify-center px-5 py-10">
      <div className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-6 shadow-sm sm:p-8">
        <Logo />
        <h1 className="mt-6 text-xl font-semibold text-ink">Reset your password</h1>
        <p className="mt-1 text-sm text-slate-500">Enter the email on your account and we&apos;ll send a secure reset link.</p>
        {error === "expired" ? <p className="mt-4 rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">That link has expired. Request a new one.</p> : null}
        <ForgotPasswordForm connected={isSupabaseConfigured} />
        <Link href="/login" className="mt-6 inline-flex items-center gap-1.5 text-sm font-medium text-navy-600 hover:text-brand-600">
          <ArrowLeft className="h-4 w-4" /> Back to sign in
        </Link>
      </div>
    </div>
  );
}
