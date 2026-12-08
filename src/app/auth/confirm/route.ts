import { NextResponse, type NextRequest } from "next/server";
import type { EmailOtpType } from "@supabase/supabase-js";
import { createClient } from "@/lib/supabase/server";

/** Exchanges the token from a password-reset / invite email for a session, then continues. */
export async function GET(request: NextRequest) {
  const { searchParams, origin } = request.nextUrl;
  const tokenHash = searchParams.get("token_hash");
  const type = searchParams.get("type") as EmailOtpType | null;
  const code = searchParams.get("code");
  const nextParam = searchParams.get("next") ?? "/login";
  const next = nextParam.startsWith("/") && !nextParam.startsWith("//") ? nextParam : "/login";
  const supabase = await createClient();
  const { error } = tokenHash && type ? await supabase.auth.verifyOtp({ type, token_hash: tokenHash }) : code ? await supabase.auth.exchangeCodeForSession(code) : { error: new Error("missing token") };
  return NextResponse.redirect(new URL(error ? "/forgot-password?error=expired" : next, origin));
}
