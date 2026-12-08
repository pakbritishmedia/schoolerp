import { describe, expect, it } from "vitest";
import { longestAbsenceStreak, summarize } from "@/lib/attendance";

describe("attendance", () => {
  it("counts late as attended and excludes leave from the denominator", () => {
    const s = summarize(["present", "late", "absent", "leave"]);
    expect(s).toMatchObject({ present: 1, late: 1, absent: 1, leave: 1, marked: 4 });
    expect(s.percentage).toBe(66.67);
  });
  it("returns 0% when nothing countable was marked", () => {
    expect(summarize(["leave"]).percentage).toBe(0);
  });
  it("finds the longest consecutive absence run; leave does not break it", () => {
    expect(
      longestAbsenceStreak([
        { date: "2026-12-03", status: "absent" },
        { date: "2026-12-01", status: "absent" },
        { date: "2026-12-02", status: "leave" },
        { date: "2026-12-04", status: "present" },
        { date: "2026-12-05", status: "absent" },
      ]),
    ).toBe(2);
  });
});
