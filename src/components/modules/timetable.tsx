"use client";

import * as React from "react";
import { Coffee } from "lucide-react";
import { DEFAULT_PERIODS, SCHOOL_DAYS } from "@/lib/timetable";
import type { PortalKey } from "@/config/portals";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Select } from "@/components/ui/form";
import { OFFLINE_REASON } from "@/components/ui/offline-action";
import { Tabs } from "@/components/ui/tabs";

export function Timetable({ portal }: { portal: PortalKey }) {
  const selfService = portal === "student" || portal === "parent" || portal === "teacher";
  const [view, setView] = React.useState("Class-wise");
  return (
    <div className="space-y-4">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        {selfService ? <span /> : <Tabs tabs={["Class-wise", "Teacher-wise", "Room-wise"]} onChange={setView} />}
        <div className="flex gap-2">
          {!selfService ? (
            <Select aria-label={view === "Teacher-wise" ? "Teacher" : view === "Room-wise" ? "Room" : "Class and section"} defaultValue="" className="sm:w-56">
              <option value="">{view === "Teacher-wise" ? "Select teacher" : view === "Room-wise" ? "Select room" : "Select class & section"}</option>
            </Select>
          ) : null}
          {portal === "admin" || portal === "super-admin" ? (
            <Button disabled title={OFFLINE_REASON}>
              Edit timetable
            </Button>
          ) : null}
        </div>
      </div>

      <Card className="overflow-hidden">
        <div className="overflow-x-auto">
          <table className="min-w-[56rem] w-full border-collapse text-sm">
            <thead>
              <tr className="bg-slate-50">
                <th scope="col" className="w-28 border-b border-slate-200 px-3 py-2 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">
                  Period
                </th>
                {SCHOOL_DAYS.map((d) => (
                  <th key={d} scope="col" className="border-b border-l border-slate-200 px-3 py-2 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">
                    {d}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {DEFAULT_PERIODS.map((p) =>
                p.isBreak ? (
                  <tr key={p.label} className="bg-gold-100/60">
                    <th scope="row" className="border-b border-slate-200 px-3 py-2 text-left text-xs font-medium text-gold-700">
                      {p.start}–{p.end}
                    </th>
                    <td colSpan={SCHOOL_DAYS.length} className="border-b border-l border-slate-200 px-3 py-2 text-xs font-medium text-gold-700">
                      <span className="inline-flex items-center gap-1.5">
                        <Coffee className="h-3.5 w-3.5" /> Break
                      </span>
                    </td>
                  </tr>
                ) : (
                  <tr key={p.label}>
                    <th scope="row" className="border-b border-slate-200 px-3 py-3 text-left align-top">
                      <span className="block text-xs font-semibold text-ink">{p.label}</span>
                      <span className="tabular block text-[11px] text-slate-500">
                        {p.start}–{p.end}
                      </span>
                    </th>
                    {SCHOOL_DAYS.map((d) => (
                      <td key={d} className="h-16 border-b border-l border-slate-200 px-2 py-2 align-top">
                        <span className="sr-only">No class scheduled</span>
                      </td>
                    ))}
                  </tr>
                ),
              )}
            </tbody>
          </table>
        </div>
        <p className="border-t border-slate-100 px-4 py-3 text-xs text-slate-500">
          Default bell schedule shown (configurable in School settings). Lessons appear once the database is connected. The editor blocks a teacher, room or
          section from being booked twice in the same period.
        </p>
      </Card>
    </div>
  );
}
