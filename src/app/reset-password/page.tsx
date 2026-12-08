import type { Metadata } from "next";
import Link from "next/link";
import { ResetPasswordForm } from "@/components/auth/password-forms";
import { Logo } from "@/components/layout/logo";

export const metadata: Metadata = { title: "Choose a new password" };

export default function ResetPasswordPage() {
  return (
    <div className="flex min-h-screen items-center justify-center px-5 py-10">
      <div className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-6 shadow-sm sm:p-8">
        <Logo />
        <h1 className="mt-6 text-xl font-semibold text-ink">Choose a new password</h1>
        <ResetPasswordForm />
        <Link href="/login" className="mt-6 inline-block text-sm font-medium text-navy-600 hover:text-brand-600">
          Back to sign in
        </Link>
      </div>
    </div>
  );
}
