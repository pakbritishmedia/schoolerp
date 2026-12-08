"use server";

import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { z } from "zod";
import { createAdminClient, hasServiceRole } from "@/lib/supabase/admin";
import { isSupabaseConfigured } from "@/lib/supabase/env";
import { createClient } from "@/lib/supabase/server";
import { passwordSchema } from "@/lib/validation/password";
import { getSessionUser, homePortal } from "./session";

export interface ActionState {
  error?: string;
  message?: string;
}

const MAX_FAILED = 5;
const LOCK_MINUTES = 15;

const signInSchema = z.object({
  identifier: z.string().trim().min(3).max(120),
  password: z.string().min(1).max(200),
  next: z.string().optional(),
});

function safeNext(next?: string) {
  return next && next.startsWith("/") && !next.startsWith("//") ? next : null;
}

export async function signIn(_prev: ActionState, formData: FormData): Promise<ActionState> {
  if (!isSupabaseConfigured) return { error: "Sign-in isn't connected yet." };
  const parsed = signInSchema.safeParse(Object.fromEntries(formData));
  if (!parsed.success) return { error: "Enter your email or username and password." };
  const { identifier, password } = parsed.data;
  const h = await headers();
  const ip = h.get("x-forwarded-for")?.split(",")[0]?.trim() ?? null;
  const ua = h.get("user-agent");

  const admin = hasServiceRole() ? createAdminClient() : null;
  let email = identifier.toLowerCase();
  let profile: { id: string; is_active: boolean; failed_login_count: number; locked_until: string | null } | null = null;
  if (admin) {
    const col = identifier.includes("@") ? "email" : "username";
    const { data } = await admin.from("profiles").select("id, email, is_active, failed_login_count, locked_until").eq(col, email).maybeSingle();
    if (data) {
      profile = data;
      email = data.email ?? email;
      if (data.locked_until && new Date(data.locked_until) > new Date()) {
        return { error: `Too many failed attempts. Try again after ${LOCK_MINUTES} minutes or reset your password.` };
      }
    }
  }

  const supabase = await createClient();
  const { data, error } = await supabase.auth.signInWithPassword({ email, password });

  if (error || !data.user) {
    if (admin) {
      await admin.from("login_history").insert({ user_id: profile?.id ?? null, identifier, succeeded: false, ip, user_agent: ua });
      if (profile) {
        const failed = profile.failed_login_count + 1;
        await admin
          .from("profiles")
          .update({ failed_login_count: failed, locked_until: failed >= MAX_FAILED ? new Date(Date.now() + LOCK_MINUTES * 60_000).toISOString() : null })
          .eq("id", profile.id);
      }
    }
    return { error: "Email/username or password is incorrect." }; // never reveal which one
  }

  if (profile && !profile.is_active) {
    await supabase.auth.signOut();
    return { error: "This account is deactivated. Contact the school office." };
  }
  if (admin) {
    await admin.from("login_history").insert({ user_id: data.user.id, identifier, succeeded: true, ip, user_agent: ua });
    await admin.from("profiles").update({ failed_login_count: 0, locked_until: null, last_login_at: new Date().toISOString() }).eq("id", data.user.id);
  }

  const user = await getSessionUser();
  const home = user ? homePortal(user) : null;
  if (!home) {
    await supabase.auth.signOut();
    return { error: "Your account has no role yet. Ask the school office to assign one." };
  }
  redirect(safeNext(parsed.data.next) ?? `/${home}`);
}

export async function signOut(formData: FormData) {
  if (isSupabaseConfigured) {
    const supabase = await createClient();
    await supabase.auth.signOut({ scope: formData.get("scope") === "global" ? "global" : "local" });
  }
  redirect("/login");
}

export async function requestPasswordReset(_prev: ActionState, formData: FormData): Promise<ActionState> {
  if (!isSupabaseConfigured) return { error: "Password reset isn't connected yet." };
  const email = z.email().safeParse(String(formData.get("email") ?? "").trim());
  if (!email.success) return { error: "Enter a valid email address." };
  const supabase = await createClient();
  const origin = process.env.NEXT_PUBLIC_APP_URL ?? (await headers()).get("origin") ?? "";
  await supabase.auth.resetPasswordForEmail(email.data, { redirectTo: `${origin}/auth/confirm?next=/reset-password` });
  // Same message whether or not the account exists.
  return { message: "If an account exists for that email, a reset link is on its way." };
}

export async function updatePassword(_prev: ActionState, formData: FormData): Promise<ActionState> {
  if (!isSupabaseConfigured) return { error: "Not connected yet." };
  const parsed = z
    .object({ next: passwordSchema, confirm: z.string() })
    .refine((d) => d.next === d.confirm, { message: "Passwords don't match" })
    .safeParse(Object.fromEntries(formData));
  if (!parsed.success) return { error: parsed.error.issues[0]?.message ?? "Invalid password" };
  const supabase = await createClient();
  const { error } = await supabase.auth.updateUser({ password: parsed.data.next });
  if (error) return { error: "Your reset link has expired. Request a new one." };
  return { message: "Password updated. You can now sign in." };
}
