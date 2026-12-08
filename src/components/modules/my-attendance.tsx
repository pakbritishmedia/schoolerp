import { KpiCard } from "@/components/ui/kpi-card";
import { DataTable } from "@/components/ui/data-table";
import { SchoolCalendar } from "./school-calendar";

export function MyAttendance() {
  return (
    <div className="space-y-5">
      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        <KpiCard label="Attendance %" hint="This academic year" icon="CalendarCheck" />
        <KpiCard label="Days present" tone="emerald" icon="CheckCircle2" />
        <KpiCard label="Days absent" tone="red" icon="UserX" />
        <KpiCard label="Late arrivals" tone="gold" icon="Clock" />
      </div>
      <SchoolCalendar />
      <DataTable columns={["Date", "Status", "Remarks", "Marked by"]} emptyTitle="No attendance records" />
    </div>
  );
}
