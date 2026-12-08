"use client";

import * as React from "react";
import Link from "next/link";
import { z } from "zod";
import { Eye, EyeOff, Info } from "lucide-react";
import { flattenErrors, type FieldErrors } from "@/lib/validation/common";
import { Button } from "@/components/ui/button";
import { Field, Input } from "@/components/ui/form";

const loginSchema = z.object({
  identifier: z.string().trim().min(3, "Enter your email or username"),
  password: z.string().min(1, "Enter your password"),
});

export function LoginForm() {
  const [errors, setErrors] = React.useState<FieldErrors>({});
  const [show, setShow] = React.useState(false);
  const [notice, setNotice] = React.useState(false);

  function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const parsed = loginSchema.safeParse(Object.fromEntries(new FormData(e.currentTarget)));
    if (!parsed.success) {
      setErrors(flattenErrors(parsed.error));
      setNotice(false);
      return;
    }
    setErrors({});
    setNotice(true);
  }

  return (
    <form onSubmit={onSubmit} noValidate className="space-y-4">
      <Field label="Email or username" htmlFor="identifier" error={errors.identifier}>
        <Input id="identifier" name="identifier" autoComplete="username" autoFocus />
      </Field>
      <Field label="Password" htmlFor="password" error={errors.password}>
        <div className="relative">
          <Input id="password" name="password" type={show ? "text" : "password"} autoComplete="current-password" className="pr-10" />
          <button
            type="button"
            onClick={() => setShow((s) => !s)}
            className="absolute inset-y-0 right-0 flex w-10 items-center justify-center text-slate-400 hover:text-ink"
            aria-label={show ? "Hide password" : "Show password"}
          >
            {show ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
          </button>
        </div>
      </Field>
      <div className="flex items-center justify-between text-sm">
        <label className="inline-flex items-center gap-2 text-slate-600">
          <input type="checkbox" name="remember" className="h-4 w-4 accent-navy-700" /> Keep me signed in
        </label>
        <Link href="/forgot-password" className="font-medium text-navy-600 hover:text-brand-600">
          Forgot password?
        </Link>
      </div>
      {notice ? (
        <p role="status" className="flex items-start gap-2 rounded-lg bg-gold-100 px-3 py-2 text-xs text-navy-800">
          <Info className="mt-0.5 h-4 w-4 shrink-0 text-gold-700" />
          Sign-in isn&apos;t connected yet. Accounts are created once the PBSS database is set up. Use a portal preview below for now.
        </p>
      ) : null}
      <Button type="submit" size="lg" className="w-full">
        Sign in
      </Button>
    </form>
  );
}
