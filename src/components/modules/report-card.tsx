"use client";

import { Printer } from "lucide-react";
import { DEFAULT_GRADE_SCALE } from "@/lib/grading";
import { Button } from "@/components/ui/button";
import { Card, CardBody } from "@/components/ui/card";
import { Field, Select } from "@/components/ui/form";
import { OFFLINE_REASON } from "@/components/ui/offline-action";
import { Logo } from "@/components/layout/logo";

const Blank = ({ label }: { label: string }) => (
  <div>
    <p className="text-[10px] uppercase tracking-wide text-slate-500">{label}</p>
    <p className="mt-0.5 h-5 border-b border-dashed border-slate-300" />
  </div>
);

export function ReportCard() {
  return (
    <div className="space-y-4">
      <Card className="print:hidden">
        <CardBody className="grid gap-3 sm:grid-cols-4">
          {["Examination", "Class", "Section", "Student"].map((l) => (
            <Field key={l} label={l} htmlFor={`rc-${l}`}>
              <Select id={`rc-${l}`} defaultValue="">
                <option value="">{l === "Student" ? "All students (bulk)" : `Select ${l.toLowerCase()}`}</option>
              </Select>
            </Field>
          ))}
          <div className="flex gap-2 sm:col-span-4 sm:justify-end">
            <Button variant="secondary" onClick={() => window.print()}>
              <Printer className="h-4 w-4" /> Print blank template
            </Button>
            <Button disabled title={OFFLINE_REASON}>
              Generate PDFs
            </Button>
          </div>
        </CardBody>
      </Card>

      <p className="text-xs text-slate-500 print:hidden">Template preview — fields fill from published results once the database is connected.</p>

      <article className="mx-auto max-w-3xl rounded-xl border border-slate-200 bg-white p-6 shadow-sm print:border-0 print:shadow-none sm:p-8">
        <header className="flex items-start justify-between border-b-4 border-navy-700 pb-4">
          <Logo />
          <div className="text-right">
            <p className="text-lg font-semibold text-navy-700">Progress Report</p>
            <p className="text-xs text-slate-500">Examination ____________</p>
          </div>
        </header>
        <section className="mt-5 grid grid-cols-[1fr_auto] gap-6">
          <div className="grid grid-cols-2 gap-4">
            <Blank label="Student name" />
            <Blank label="Student ID" />
            <Blank label="Class & section" />
            <Blank label="Academic year" />
          </div>
          <div className="flex h-28 w-24 items-center justify-center rounded-lg border border-dashed border-slate-300 text-[10px] text-slate-400">Photo</div>
        </section>
        <table className="mt-6 w-full text-sm">
          <thead>
            <tr className="bg-navy-700 text-left text-xs text-white">
              {["Subject", "Total", "Obtained", "%", "Grade"].map((h) => (
                <th key={h} className="px-3 py-2 font-medium">
                  {h}
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {Array.from({ length: 6 }).map((_, i) => (
              <tr key={i} className="border-b border-slate-100">
                {Array.from({ length: 5 }).map((__, j) => (
                  <td key={j} className="h-8 px-3" />
                ))}
              </tr>
            ))}
            <tr className="bg-slate-50 font-semibold">
              <td className="px-3 py-2">Total</td>
              <td colSpan={4} />
            </tr>
          </tbody>
        </table>
        <section className="mt-5 grid gap-4 sm:grid-cols-3">
          <Blank label="Percentage" />
          <Blank label="Grade / result" />
          <Blank label="Attendance" />
        </section>
        <section className="mt-5 grid gap-4 sm:grid-cols-2">
          <Blank label="Class teacher remarks" />
          <Blank label="Principal remarks" />
        </section>
        <footer className="mt-6 border-t border-slate-200 pt-3 text-[10px] text-slate-500">
          Grading: {DEFAULT_GRADE_SCALE.map((b) => `${b.grade} ≥ ${b.min}%`).join(" · ")}
        </footer>
      </article>
    </div>
  );
}
