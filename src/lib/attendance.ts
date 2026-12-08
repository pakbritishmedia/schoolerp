export const ATTENDANCE_STATUSES = ["present", "absent", "late", "leave"] as const;
export type AttendanceStatus = (typeof ATTENDANCE_STATUSES)[number];

export const STATUS_LABEL: Record<AttendanceStatus, string> = { present: "Present", absent: "Absent", late: "Late", leave: "Leave" };
export const STATUS_SHORT: Record<AttendanceStatus, string> = { present: "P", absent: "A", late: "L", leave: "Lv" };

export interface AttendanceSummary {
  present: number;
  absent: number;
  late: number;
  leave: number;
  marked: number;
  /** Late counts as attended; leave is excluded from the denominator. */
  percentage: number;
}

export function summarize(statuses: AttendanceStatus[]): AttendanceSummary {
  const c = { present: 0, absent: 0, late: 0, leave: 0 };
  for (const s of statuses) c[s]++;
  const counted = c.present + c.late + c.absent;
  return { ...c, marked: statuses.length, percentage: counted ? Math.round(((c.present + c.late) / counted) * 10000) / 100 : 0 };
}

/** Longest run of consecutive absences in date order (used by the consecutive-absence report). */
export function longestAbsenceStreak(days: { date: string; status: AttendanceStatus }[]): number {
  let best = 0;
  let run = 0;
  for (const d of [...days].sort((a, b) => a.date.localeCompare(b.date))) {
    if (d.status === "absent") best = Math.max(best, ++run);
    else if (d.status !== "leave") run = 0;
  }
  return best;
}
