export const SCHOOL_DAYS = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"] as const;

export interface PeriodDef {
  number: number;
  label: string;
  start: string; // HH:mm, Asia/Karachi local time
  end: string;
  isBreak?: boolean;
}

/** Default bell schedule; configurable in School settings once connected. */
export const DEFAULT_PERIODS: PeriodDef[] = [
  { number: 1, label: "Period 1", start: "08:00", end: "08:40" },
  { number: 2, label: "Period 2", start: "08:40", end: "09:20" },
  { number: 3, label: "Period 3", start: "09:20", end: "10:00" },
  { number: 4, label: "Period 4", start: "10:00", end: "10:40" },
  { number: 0, label: "Break", start: "10:40", end: "11:00", isBreak: true },
  { number: 5, label: "Period 5", start: "11:00", end: "11:40" },
  { number: 6, label: "Period 6", start: "11:40", end: "12:20" },
  { number: 7, label: "Period 7", start: "12:20", end: "13:00" },
  { number: 8, label: "Period 8", start: "13:00", end: "13:40" },
];

export interface TimetableEntry {
  id: string;
  day: string;
  period: number;
  sectionId: string;
  subjectId: string;
  teacherId: string;
  roomId?: string | null;
}

export interface Conflict {
  type: "teacher" | "room" | "section";
  day: string;
  period: number;
  resourceId: string;
  entryIds: string[];
}

/**
 * Finds double bookings: the same teacher, room or section in two places in one slot.
 * The database enforces the same rule with unique indexes; this gives instant feedback in the editor.
 */
export function detectConflicts(entries: TimetableEntry[]): Conflict[] {
  const buckets = new Map<string, string[]>();
  const add = (type: Conflict["type"], e: TimetableEntry, resourceId: string) => {
    const key = `${type}|${e.day}|${e.period}|${resourceId}`;
    buckets.set(key, [...(buckets.get(key) ?? []), e.id]);
  };
  for (const e of entries) {
    add("teacher", e, e.teacherId);
    add("section", e, e.sectionId);
    if (e.roomId) add("room", e, e.roomId);
  }
  const conflicts: Conflict[] = [];
  for (const [key, ids] of buckets) {
    if (ids.length < 2) continue;
    const [type, day, period, resourceId] = key.split("|");
    conflicts.push({ type: type as Conflict["type"], day, period: Number(period), resourceId, entryIds: ids });
  }
  return conflicts;
}
