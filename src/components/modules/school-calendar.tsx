"use client";

import * as React from "react";
import { ChevronLeft, ChevronRight } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { useKarachiToday } from "@/lib/use-karachi-time";

const WEEKDAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];


export function SchoolCalendar() {
  const todayIso = useKarachiToday();
  const [offsetMonths, setOffsetMonths] = React.useState(0);
  if (!todayIso) return <Card className="h-96" />;
  const [ty, tm, td] = todayIso.split("-").map(Number);
  const today = { y: ty, m: tm - 1, d: td };
  const abs = today.y * 12 + today.m + offsetMonths;
  const cursor = { y: Math.floor(abs / 12), m: ((abs % 12) + 12) % 12 };

  const first = new Date(Date.UTC(cursor.y, cursor.m, 1));
  const days = new Date(Date.UTC(cursor.y, cursor.m + 1, 0)).getUTCDate();
  const offset = (first.getUTCDay() + 6) % 7; // Monday-first
  const cells = Array.from({ length: Math.ceil((offset + days) / 7) * 7 }, (_, i) => i - offset + 1);
  const label = new Intl.DateTimeFormat("en-GB", { month: "long", year: "numeric", timeZone: "UTC" }).format(first);
  const move = (delta: number) => setOffsetMonths((o) => o + delta);

  return (
    <Card className="overflow-hidden">
      <div className="flex items-center justify-between border-b border-slate-100 px-4 py-3">
        <h2 className="text-sm font-semibold text-ink">{label}</h2>
        <div className="flex gap-1">
          <Button variant="ghost" size="sm" aria-label="Previous month" onClick={() => move(-1)}>
            <ChevronLeft className="h-4 w-4" />
          </Button>
          <Button variant="ghost" size="sm" aria-label="Next month" onClick={() => move(1)}>
            <ChevronRight className="h-4 w-4" />
          </Button>
        </div>
      </div>
      <div className="grid grid-cols-7 border-b border-slate-100 bg-slate-50 text-center text-[11px] font-semibold uppercase tracking-wide text-slate-500">
        {WEEKDAYS.map((d) => (
          <div key={d} className="py-2">
            {d}
          </div>
        ))}
      </div>
      <div className="grid grid-cols-7">
        {cells.map((day, i) => {
          const valid = day >= 1 && day <= days;
          const isToday = valid && today.y === cursor.y && today.m === cursor.m && today.d === day;
          return (
            <div key={i} className={`h-20 border-b border-r border-slate-100 p-1.5 text-xs sm:h-24 ${valid ? "" : "bg-slate-50/60"} ${i % 7 === 6 ? "text-brand-600" : ""}`}>
              {valid ? (
                <span className={`inline-flex h-6 w-6 items-center justify-center rounded-full ${isToday ? "bg-navy-700 font-semibold text-white" : ""}`}>{day}</span>
              ) : null}
            </div>
          );
        })}
      </div>
      <p className="px-4 py-3 text-xs text-slate-500">Holidays, events and exam dates appear here once the database is connected.</p>
    </Card>
  );
}
