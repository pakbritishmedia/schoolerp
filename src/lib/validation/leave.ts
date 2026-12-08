import { z } from "zod";
import { isoDate } from "./common";

export const LEAVE_TYPES = ["Casual", "Sick", "Annual", "Emergency", "Unpaid"] as const;

export const leaveSchema = z
  .object({
    type: z.enum(LEAVE_TYPES, { message: "Select a leave type" }),
    from: isoDate("Start date"),
    to: isoDate("End date"),
    halfDay: z.boolean().default(false),
    reason: z.string().trim().min(5, "Give a short reason (at least 5 characters)").max(500),
  })
  .refine((d) => d.to >= d.from, { path: ["to"], message: "End date can't be before the start date" });

/** Calendar days in an inclusive YYYY-MM-DD range (working-day rules are applied server-side). */
export function leaveDays(from: string, to: string, halfDay = false): number {
  const days = Math.floor((Date.parse(to) - Date.parse(from)) / 86_400_000) + 1;
  if (!Number.isFinite(days) || days < 1) return 0;
  return halfDay && days === 1 ? 0.5 : days;
}
