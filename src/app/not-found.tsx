import Link from "next/link";
import { buttonClasses } from "@/components/ui/button";

export default function NotFound() {
  return (
    <div className="flex min-h-screen flex-col items-center justify-center gap-3 px-6 text-center">
      <p className="text-sm font-semibold text-brand-600">404</p>
      <h1 className="text-2xl font-semibold text-ink">Page not found</h1>
      <p className="max-w-sm text-sm text-slate-500">This page doesn&apos;t exist, or your role doesn&apos;t have access to it.</p>
      <Link href="/login" className={buttonClasses("primary", "md", "mt-2")}>
        Back to sign in
      </Link>
    </div>
  );
}
