"use client";

import * as React from "react";
import { CheckCircle2, FileUp, Trash2 } from "lucide-react";
import { submitAdmission } from "@/features/admissions/actions";
import { isSupabaseConfigured } from "@/lib/supabase/env";
import { admissionSchema, GENDERS } from "@/lib/validation/admission";
import { flattenErrors, validateUpload, type FieldErrors } from "@/lib/validation/common";
import { Button } from "@/components/ui/button";
import { Card, CardBody, CardHeader } from "@/components/ui/card";
import { Field, Input, Select, Textarea } from "@/components/ui/form";
import { OfflineHint } from "@/components/ui/offline-action";

const CLASSES = ["Playgroup", "Nursery", "Prep", "Class 1", "Class 2", "Class 3", "Class 4", "Class 5", "Class 6", "Class 7", "Class 8", "Class 9", "Class 10"];
const REQUIRED_DOCS = ["Student photograph", "B-Form copy", "Father/guardian CNIC copy", "Previous school leaving certificate", "Previous result card"];

type F = { name: string; label: string; required?: boolean; type?: string; placeholder?: string; hint?: string; span?: boolean };

function TextField({ f, errors }: { f: F; errors: FieldErrors }) {
  return (
    <Field label={f.label} htmlFor={f.name} required={f.required} hint={f.hint} error={errors[f.name]} className={f.span ? "sm:col-span-2" : undefined}>
      <Input
        id={f.name}
        name={f.name}
        type={f.type ?? "text"}
        placeholder={f.placeholder}
        aria-invalid={!!errors[f.name]}
        aria-describedby={errors[f.name] ? `${f.name}-error` : undefined}
      />
    </Field>
  );
}

export function AdmissionForm() {
  const [errors, setErrors] = React.useState<FieldErrors>({});
  const [docs, setDocs] = React.useState<Record<string, { name: string; error?: string }>>({});
  const [validated, setValidated] = React.useState(false);
  const [saving, setSaving] = React.useState(false);
  const [saved, setSaved] = React.useState<string | null>(null);
  const [serverError, setServerError] = React.useState<string | null>(null);

  async function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const form = e.currentTarget;
    const data = Object.fromEntries([...new FormData(form).entries()].filter(([, v]) => typeof v === "string"));
    const parsed = admissionSchema.safeParse(data);
    if (!parsed.success) {
      const errs = flattenErrors(parsed.error);
      setErrors(errs);
      setValidated(false);
      const first = Object.keys(errs)[0];
      document.getElementById(first)?.focus();
      return;
    }
    setErrors({});
    setValidated(true);
    setServerError(null);
    if (!isSupabaseConfigured) return;
    setSaving(true);
    const res = await submitAdmission(data);
    setSaving(false);
    if (res.ok) {
      setSaved(res.applicationNo);
      form.reset();
      setDocs({});
      setValidated(false);
    } else {
      setServerError(res.error);
      if (res.fieldErrors) setErrors(res.fieldErrors);
    }
  }

  return (
    <form onSubmit={onSubmit} noValidate className="space-y-5">
      <Card>
        <CardHeader title="Student details" />
        <CardBody className="grid gap-4 sm:grid-cols-2">
          <TextField errors={errors} f={{ name: "fullName", label: "Student full name", required: true, span: true }} />
          <TextField errors={errors} f={{ name: "dateOfBirth", label: "Date of birth", required: true, type: "date" }} />
          <Field label="Gender" htmlFor="gender" required error={errors.gender}>
            <Select id="gender" name="gender" defaultValue="">
              <option value="" disabled>
                Select
              </option>
              {GENDERS.map((g) => (
                <option key={g}>{g}</option>
              ))}
            </Select>
          </Field>
          <Field label="Nationality" htmlFor="nationality" required error={errors.nationality}>
            <Input id="nationality" name="nationality" defaultValue="Pakistani" />
          </Field>
          <TextField errors={errors} f={{ name: "bForm", label: "B-Form / CNIC number", placeholder: "12345-1234567-1", hint: "Optional for very young children" }} />
          <Field label="Profile photograph" htmlFor="photo" hint="JPG, PNG or WEBP, up to 5 MB">
            <Input id="photo" type="file" accept="image/jpeg,image/png,image/webp" className="py-1.5" />
          </Field>
        </CardBody>
      </Card>

      <Card>
        <CardHeader title="Admission & previous schooling" />
        <CardBody className="grid gap-4 sm:grid-cols-2">
          <Field label="Admission class" htmlFor="admissionClass" required error={errors.admissionClass}>
            <Select id="admissionClass" name="admissionClass" defaultValue="">
              <option value="" disabled>
                Select class
              </option>
              {CLASSES.map((c) => (
                <option key={c}>{c}</option>
              ))}
            </Select>
          </Field>
          <Field label="Preferred section" htmlFor="preferredSection" hint="Final section is assigned on approval">
            <Select id="preferredSection" name="preferredSection" defaultValue="">
              <option value="">No preference</option>
              {["A", "B", "C", "D"].map((s) => (
                <option key={s}>{s}</option>
              ))}
            </Select>
          </Field>
          <TextField errors={errors} f={{ name: "admissionDate", label: "Admission date", required: true, type: "date" }} />
          <TextField errors={errors} f={{ name: "previousSchool", label: "Previous school" }} />
          <TextField errors={errors} f={{ name: "previousClass", label: "Last class attended" }} />
          <TextField errors={errors} f={{ name: "previousResult", label: "Previous academic record", placeholder: "e.g. 82%, Grade A" }} />
        </CardBody>
      </Card>

      <Card>
        <CardHeader title="Address & medical" description="Medical information is visible only to authorised staff." />
        <CardBody className="grid gap-4 sm:grid-cols-2">
          <TextField errors={errors} f={{ name: "address", label: "Residential address", required: true, span: true }} />
          <TextField errors={errors} f={{ name: "city", label: "City", required: true }} />
          <Field label="Blood group" htmlFor="bloodGroup">
            <Select id="bloodGroup" name="bloodGroup" defaultValue="">
              <option value="">Unknown</option>
              {["A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"].map((b) => (
                <option key={b}>{b}</option>
              ))}
            </Select>
          </Field>
          <Field label="Medical conditions / allergies" htmlFor="medicalNotes" className="sm:col-span-2">
            <Textarea id="medicalNotes" name="medicalNotes" placeholder="Leave blank if none" />
          </Field>
        </CardBody>
      </Card>

      <Card>
        <CardHeader title="Parents & guardian" description="A parent portal account is created and linked when the application is approved." />
        <CardBody className="grid gap-4 sm:grid-cols-2">
          <TextField errors={errors} f={{ name: "fatherName", label: "Father name", required: true }} />
          <TextField errors={errors} f={{ name: "fatherCnic", label: "Father CNIC", placeholder: "12345-1234567-1" }} />
          <TextField errors={errors} f={{ name: "motherName", label: "Mother name", required: true }} />
          <TextField errors={errors} f={{ name: "guardianName", label: "Guardian name", hint: "If different from parents" }} />
          <TextField errors={errors} f={{ name: "guardianRelation", label: "Guardian relation" }} />
          <TextField errors={errors} f={{ name: "guardianPhone", label: "Guardian contact number", required: true, type: "tel", placeholder: "0300-1234567" }} />
          <TextField errors={errors} f={{ name: "parentEmail", label: "Parent email", type: "email", hint: "Used for portal login and notifications" }} />
          <TextField errors={errors} f={{ name: "emergencyName", label: "Emergency contact name", required: true }} />
          <TextField errors={errors} f={{ name: "emergencyPhone", label: "Emergency contact number", required: true, type: "tel", placeholder: "0300-1234567" }} />
        </CardBody>
      </Card>

      <Card>
        <CardHeader title="Required documents" description="PDF, JPG, PNG or WEBP, up to 5 MB each." />
        <CardBody>
          <ul className="divide-y divide-slate-100">
            {REQUIRED_DOCS.map((doc) => {
              const id = `doc-${doc.toLowerCase().replace(/[^a-z]+/g, "-")}`;
              const state = docs[doc];
              return (
                <li key={doc} className="flex flex-col gap-2 py-3 sm:flex-row sm:items-center sm:justify-between">
                  <div>
                    <p className="text-sm font-medium text-ink">{doc}</p>
                    {state?.error ? (
                      <p className="text-xs text-red-700" role="alert">
                        {state.error}
                      </p>
                    ) : state ? (
                      <p className="flex items-center gap-1 text-xs text-green-700">
                        <CheckCircle2 className="h-3.5 w-3.5" /> {state.name}
                      </p>
                    ) : null}
                  </div>
                  <div className="flex items-center gap-2">
                    <label htmlFor={id} className="inline-flex h-8 cursor-pointer items-center gap-1.5 rounded-lg border border-slate-300 bg-white px-3 text-xs font-medium hover:bg-slate-50">
                      <FileUp className="h-3.5 w-3.5" /> Choose file
                    </label>
                    <input
                      id={id}
                      type="file"
                      className="sr-only"
                      accept="application/pdf,image/jpeg,image/png,image/webp"
                      onChange={(e) => {
                        const file = e.target.files?.[0];
                        if (!file) return;
                        setDocs((d) => ({ ...d, [doc]: { name: file.name, error: validateUpload(file) ?? undefined } }));
                      }}
                    />
                    {state ? (
                      <Button variant="ghost" size="sm" aria-label={`Remove ${doc}`} onClick={() =>
                          setDocs((d) => {
                            const next = { ...d };
                            delete next[doc];
                            return next;
                          })
                        }>
                        <Trash2 className="h-3.5 w-3.5" />
                      </Button>
                    ) : null}
                  </div>
                </li>
              );
            })}
          </ul>
        </CardBody>
      </Card>

      <div className="sticky bottom-0 -mx-4 flex flex-col gap-3 border-t border-slate-200 bg-white/95 px-4 py-3 backdrop-blur sm:mx-0 sm:flex-row sm:items-center sm:justify-between sm:rounded-xl sm:border">
        {saved ? (
          <p className="flex items-center gap-1.5 text-sm text-green-700" role="status">
            <CheckCircle2 className="h-4 w-4" /> Application {saved} submitted. It now appears under Admissions → New.
          </p>
        ) : serverError ? (
          <p className="text-sm text-red-700" role="alert">
            {serverError}
          </p>
        ) : validated && !isSupabaseConfigured ? (
          <p className="flex items-center gap-1.5 text-sm text-green-700" role="status">
            <CheckCircle2 className="h-4 w-4" /> All fields are valid. Submission will be saved once the database is connected.
          </p>
        ) : Object.keys(errors).length ? (
          <p className="text-sm text-red-700" role="alert">
            Please fix {Object.keys(errors).length} field{Object.keys(errors).length > 1 ? "s" : ""} highlighted above.
          </p>
        ) : isSupabaseConfigured ? (
          <p className="text-xs text-slate-500">Documents are uploaded after the application is saved.</p>
        ) : (
          <OfflineHint />
        )}
        <Button type="submit" disabled={saving}>
          {saving ? "Submitting…" : isSupabaseConfigured ? "Submit application" : "Check & submit application"}
        </Button>
      </div>
    </form>
  );
}
