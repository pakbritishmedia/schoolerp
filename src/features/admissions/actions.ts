"use server";

import { revalidatePath } from "next/cache";
import { admissionSchema } from "@/lib/validation/admission";
import { flattenErrors, type FieldErrors } from "@/lib/validation/common";
import { isSupabaseConfigured } from "@/lib/supabase/env";
import { createClient } from "@/lib/supabase/server";

export type SubmitAdmissionResult = { ok: true; applicationNo: string } | { ok: false; error: string; fieldErrors?: FieldErrors };

/** Validates again on the server (never trust the browser), then saves through the submit_admission RPC (permission-checked in the DB). */
export async function submitAdmission(input: Record<string, unknown>): Promise<SubmitAdmissionResult> {
  if (!isSupabaseConfigured) return { ok: false, error: "The database is not connected yet." };
  const parsed = admissionSchema.safeParse(input);
  if (!parsed.success) return { ok: false, error: "Some fields are invalid.", fieldErrors: flattenErrors(parsed.error) };
  const supabase = await createClient();
  const { data: id, error } = await supabase.rpc("submit_admission", { p_payload: parsed.data });
  if (error || !id) {
    return { ok: false, error: error?.code === "42501" ? "You don't have permission to submit admissions." : "Couldn't save the application. Please try again." };
  }
  const { data } = await supabase.from("admissions").select("application_no").eq("id", id).single();
  revalidatePath("/[portal]/admissions", "page");
  return { ok: true, applicationNo: data?.application_no ?? "" };
}
