import { FileDown, FileSpreadsheet, Printer } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card, CardHeader } from "@/components/ui/card";
import { OFFLINE_REASON } from "@/components/ui/offline-action";

const GROUPS: { title: string; reports: string[] }[] = [
  { title: "Academic", reports: ["Student performance", "Class results", "Subject performance", "Examination statistics", "Promotion report"] },
  { title: "Attendance", reports: ["Daily attendance", "Monthly attendance", "Student attendance %", "Teacher attendance", "Absentees & consecutive absences"] },
  { title: "Financial", reports: ["Fee collection", "Outstanding fees", "Daily transactions", "Monthly income & expenditure", "Class-wise fee collection", "Financial statements"] },
  { title: "HR", reports: ["Employee register", "Staff attendance", "Leave records", "Payroll summary", "Department-wise distribution"] },
];

export function ReportsCenter() {
  return (
    <div className="grid gap-5 lg:grid-cols-2">
      {GROUPS.map((g) => (
        <Card key={g.title}>
          <CardHeader title={`${g.title} reports`} description="Filter by date range, academic year, class and section" />
          <ul className="divide-y divide-slate-100">
            {g.reports.map((r) => (
              <li key={r} className="flex items-center justify-between gap-3 px-5 py-3">
                <span className="text-sm text-ink">{r}</span>
                <span className="flex gap-1">
                  <Button size="sm" variant="ghost" disabled title={OFFLINE_REASON} aria-label={`${r} as PDF`}>
                    <FileDown className="h-4 w-4" />
                  </Button>
                  <Button size="sm" variant="ghost" disabled title={OFFLINE_REASON} aria-label={`${r} as Excel`}>
                    <FileSpreadsheet className="h-4 w-4" />
                  </Button>
                  <Button size="sm" variant="ghost" disabled title={OFFLINE_REASON} aria-label={`Print ${r}`}>
                    <Printer className="h-4 w-4" />
                  </Button>
                </span>
              </li>
            ))}
          </ul>
        </Card>
      ))}
    </div>
  );
}
