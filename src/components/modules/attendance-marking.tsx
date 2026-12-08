"use client";

import * as React from "react";
import { CheckCheck } from "lucide-react";
import { useKarachiToday } from "@/lib/use-karachi-time";
import { ATTENDANCE_STATUSES, STATUS_LABEL, STATUS_SHORT } from "@/lib/attendance";
import { Button } from "@/components/ui/button";
import { Card, CardBody } from "@/components/ui/card";
import { EmptyState } from "@/components/ui/empty-state";
import { Field, Input, Select } from "@/components/ui/form";
import { OFFLINE_REASON, OfflineHint } from "@/components/ui/offline-action";

const tone: Record<string, string> = {
  present: "bg-green-600 text-white",
  absent: "bg-brand-600 text-white",
  late: "bg-amber-500 text-white",
  leave: "bg-navy-500 text-white",
};

export function AttendanceMarking() {
  const today = useKarachiToday();
  const [picked, setPicked] = React.useState<string | null>(null);
  const date = picked ?? today ?? ""; // defaults to today's date in Asia/Karachi

  return (
    <div className="space-y-4 pb-20 sm:pb-0">
      <Card>
        <CardBody className="grid grid-cols-2 gap-3 sm:grid-cols-4">
          <Field label="Class" htmlFor="att-class">
            <Select id="att-class" defaultValue="">
              <option value="">Your classes</option>
            </Select>
          </Field>
          <Field label="Section" htmlFor="att-section">
            <Select id="att-section" defaultValue="">
              <option value="">Section</option>
            </Select>
          </Field>
          <Field label="Date" htmlFor="att-date" className="col-span-2 sm:col-span-1">
            <Input id="att-date" type="date" value={date} onChange={(e) => setPicked(e.target.value)} />
          </Field>
          <div className="col-span-2 flex items-end sm:col-span-1">
            <Button variant="secondary" className="w-full" disabled title={OFFLINE_REASON}>
              <CheckCheck className="h-4 w-4" /> Mark all present
            </Button>
          </div>
        </CardBody>
      </Card>

      <div className="flex flex-wrap items-center gap-3 text-xs text-slate-600" aria-label="Legend">
        {ATTENDANCE_STATUSES.map((s) => (
          <span key={s} className="inline-flex items-center gap-1.5">
            <span className={`inline-flex h-6 w-7 items-center justify-center rounded-md text-[11px] font-semibold ${tone[s]}`}>{STATUS_SHORT[s]}</span>
            {STATUS_LABEL[s]}
          </span>
        ))}
      </div>

      <Card>
        <EmptyState
          title="No students to mark"
          description="Your enrolled students load here once the database is connected. You'll only see the sections assigned to you."
        />
      </Card>

      <div className="fixed inset-x-0 bottom-0 z-10 flex items-center justify-between gap-3 border-t border-slate-200 bg-white px-4 py-3 sm:static sm:rounded-xl sm:border">
        <OfflineHint className="hidden sm:flex" />
        <span className="text-xs text-slate-500 sm:hidden">0 of 0 marked</span>
        <Button size="lg" disabled title={OFFLINE_REASON}>
          Submit attendance
        </Button>
      </div>
    </div>
  );
}
