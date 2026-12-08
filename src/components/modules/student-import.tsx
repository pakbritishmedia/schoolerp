"use client";

import * as React from "react";
import Papa from "papaparse";
import { AlertCircle, CheckCircle2, Download, Upload } from "lucide-react";
import { STUDENT_IMPORT_COLUMNS, missingColumns, validateStudentRows, type ImportRowResult } from "@/lib/validation/student-import";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardBody, CardHeader } from "@/components/ui/card";
import { OFFLINE_REASON, OfflineHint } from "@/components/ui/offline-action";

function download(name: string, content: string) {
  const url = URL.createObjectURL(new Blob([content], { type: "text/csv;charset=utf-8" }));
  const a = document.createElement("a");
  a.href = url;
  a.download = name;
  a.click();
  URL.revokeObjectURL(url);
}

export function StudentImport() {
  const [results, setResults] = React.useState<ImportRowResult[] | null>(null);
  const [fileError, setFileError] = React.useState<string | null>(null);
  const [fileName, setFileName] = React.useState<string | null>(null);

  function onFile(file: File) {
    setFileName(file.name);
    setResults(null);
    if (file.size > 5 * 1024 * 1024) return setFileError("The file is larger than 5 MB.");
    Papa.parse<Record<string, string>>(file, {
      header: true,
      skipEmptyLines: "greedy",
      transformHeader: (h) => h.trim().toLowerCase().replace(/\s+/g, "_"),
      complete: (res) => {
        const missing = missingColumns(res.meta.fields ?? []);
        if (missing.length) return setFileError(`Missing required columns: ${missing.join(", ")}`);
        if (res.data.length === 0) return setFileError("The file has no data rows.");
        if (res.data.length > 2000) return setFileError("Import at most 2,000 rows at a time.");
        setFileError(null);
        setResults(validateStudentRows(res.data));
      },
      error: (err) => setFileError(err.message),
    });
  }

  const invalid = results?.filter((r) => r.errors.length) ?? [];
  const valid = (results?.length ?? 0) - invalid.length;

  return (
    <div className="space-y-5">
      <Card>
        <CardHeader
          title="1. Prepare your file"
          description="CSV with a header row. Dates as YYYY-MM-DD. Download the template to get the exact columns."
          action={
            <Button variant="secondary" size="sm" onClick={() => download("pbss-student-import-template.csv", STUDENT_IMPORT_COLUMNS.join(",") + "\n")}>
              <Download className="h-3.5 w-3.5" /> Template
            </Button>
          }
        />
        <CardBody>
          <label
            htmlFor="import-file"
            className="flex cursor-pointer flex-col items-center justify-center gap-2 rounded-xl border-2 border-dashed border-slate-300 px-6 py-10 text-center hover:border-navy-400 hover:bg-navy-50/40"
          >
            <Upload className="h-6 w-6 text-navy-500" />
            <span className="text-sm font-medium text-ink">{fileName ?? "Choose a CSV file to validate"}</span>
            <span className="text-xs text-slate-500">The file is checked in your browser; nothing is uploaded.</span>
          </label>
          <input id="import-file" type="file" accept=".csv,text/csv" className="sr-only" onChange={(e) => e.target.files?.[0] && onFile(e.target.files[0])} />
          {fileError ? (
            <p className="mt-3 flex items-center gap-1.5 text-sm text-red-700" role="alert">
              <AlertCircle className="h-4 w-4" /> {fileError}
            </p>
          ) : null}
        </CardBody>
      </Card>

      {results ? (
        <Card>
          <CardHeader
            title="2. Review validation"
            description={`${results.length} rows checked`}
            action={
              <div className="flex gap-2">
                <Badge tone="success">{valid} valid</Badge>
                <Badge tone={invalid.length ? "danger" : "neutral"}>{invalid.length} with errors</Badge>
              </div>
            }
          />
          <div className="max-h-[28rem] overflow-auto">
            <table className="min-w-full divide-y divide-slate-200 text-sm">
              <thead className="sticky top-0 bg-slate-50">
                <tr>
                  {["Row", "Name", "Class", "Guardian phone", "Result"].map((h) => (
                    <th key={h} className="px-4 py-2 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">
                      {h}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {results.map((r) => (
                  <tr key={r.row} className={r.errors.length ? "bg-red-50/50" : undefined}>
                    <td className="tabular px-4 py-2 text-slate-500">{r.row}</td>
                    <td className="px-4 py-2">{r.data.full_name}</td>
                    <td className="px-4 py-2">{[r.data.class, r.data.section].filter(Boolean).join(" ")}</td>
                    <td className="px-4 py-2">{r.data.guardian_phone}</td>
                    <td className="px-4 py-2">
                      {r.errors.length ? (
                        <span className="text-xs text-red-700">{r.errors.join("; ")}</span>
                      ) : (
                        <span className="flex items-center gap-1 text-xs text-green-700">
                          <CheckCircle2 className="h-3.5 w-3.5" /> Ready
                        </span>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <div className="flex flex-col gap-3 border-t border-slate-100 px-5 py-4 sm:flex-row sm:items-center sm:justify-between">
            <OfflineHint />
            <div className="flex gap-2">
              {invalid.length ? (
                <Button
                  variant="secondary"
                  onClick={() =>
                    download(
                      "pbss-import-errors.csv",
                      Papa.unparse(invalid.map((r) => ({ row: r.row, ...r.data, errors: r.errors.join("; ") }))),
                    )
                  }
                >
                  <Download className="h-4 w-4" /> Error report
                </Button>
              ) : null}
              <Button disabled title={OFFLINE_REASON}>
                Import {valid} valid rows
              </Button>
            </div>
          </div>
        </Card>
      ) : null}
    </div>
  );
}
