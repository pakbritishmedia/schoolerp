import { z } from "zod";

/** Pakistani CNIC / B-Form: 12345-1234567-1 */
export const CNIC_REGEX = /^\d{5}-\d{7}-\d$/;
/** Pakistani mobile: 03001234567, 0300-1234567, +923001234567 */
export const PK_MOBILE_REGEX = /^(?:\+92|0)3\d{2}-?\d{7}$/;

export const cnic = z.string().trim().regex(CNIC_REGEX, "Use the format 12345-1234567-1");
export const optionalCnic = z.union([z.literal(""), cnic]).optional();
export const pkMobile = z.string().trim().regex(PK_MOBILE_REGEX, "Use a Pakistani mobile number, e.g. 0300-1234567");
export const optionalEmail = z.union([z.literal(""), z.email("Enter a valid email address")]).optional();
export const requiredText = (label: string, max = 120) =>
  z.string().trim().min(1, `${label} is required`).max(max, `${label} must be ${max} characters or fewer`);

export const isoDate = (label: string) =>
  z
    .string()
    .min(1, `${label} is required`)
    .refine((v) => !Number.isNaN(Date.parse(v)), `${label} is not a valid date`);

export const ALLOWED_UPLOAD_TYPES = ["application/pdf", "image/jpeg", "image/png", "image/webp"] as const;
export const MAX_UPLOAD_BYTES = 5 * 1024 * 1024;

export function validateUpload(file: File): string | null {
  if (!(ALLOWED_UPLOAD_TYPES as readonly string[]).includes(file.type)) return "Only PDF, JPG, PNG or WEBP files are allowed";
  if (file.size > MAX_UPLOAD_BYTES) return "Files must be 5 MB or smaller";
  return null;
}

export type FieldErrors = Record<string, string>;

export function flattenErrors(error: z.ZodError): FieldErrors {
  const out: FieldErrors = {};
  for (const issue of error.issues) {
    const key = issue.path.join(".");
    if (!out[key]) out[key] = issue.message;
  }
  return out;
}
