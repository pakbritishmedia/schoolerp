import { z } from "zod";
import { isoDate, optionalCnic, optionalEmail, pkMobile, requiredText } from "./common";

export const STUDENT_IMPORT_COLUMNS = [
  "full_name",
  "date_of_birth",
  "gender",
  "b_form",
  "class",
  "section",
  "admission_date",
  "father_name",
  "mother_name",
  "guardian_phone",
  "parent_email",
  "address",
] as const;

export const studentImportRowSchema = z.object({
  full_name: requiredText("full_name"),
  date_of_birth: isoDate("date_of_birth"),
  gender: z.enum(["Male", "Female"], { message: "gender must be Male or Female" }),
  b_form: optionalCnic,
  class: requiredText("class", 40),
  section: z.string().trim().max(10).optional().default(""),
  admission_date: isoDate("admission_date"),
  father_name: requiredText("father_name"),
  mother_name: z.string().trim().max(120).optional().default(""),
  guardian_phone: pkMobile,
  parent_email: optionalEmail,
  address: z.string().trim().max(300).optional().default(""),
});

export interface ImportRowResult {
  row: number; // 1-based data row (excluding header)
  data: Record<string, string>;
  errors: string[];
}

/** Validates parsed CSV rows and flags duplicate B-Form numbers inside the file. */
export function validateStudentRows(rows: Record<string, string>[]): ImportRowResult[] {
  const seenBForm = new Map<string, number>();
  return rows.map((data, i) => {
    const errors: string[] = [];
    const parsed = studentImportRowSchema.safeParse(data);
    if (!parsed.success) errors.push(...parsed.error.issues.map((iss) => iss.message));
    const bForm = (data.b_form ?? "").trim();
    if (bForm) {
      const prev = seenBForm.get(bForm);
      if (prev) errors.push(`Duplicate b_form (also on row ${prev})`);
      else seenBForm.set(bForm, i + 1);
    }
    return { row: i + 1, data, errors };
  });
}

export function missingColumns(headers: string[]): string[] {
  const required = ["full_name", "date_of_birth", "gender", "class", "admission_date", "father_name", "guardian_phone"];
  return required.filter((c) => !headers.includes(c));
}
