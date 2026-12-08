import { describe, expect, it } from "vitest";
import { detectConflicts } from "@/lib/timetable";

describe("timetable conflicts", () => {
  it("flags the same teacher in two sections in one period", () => {
    const c = detectConflicts([
      { id: "1", day: "Monday", period: 1, sectionId: "7A", subjectId: "math", teacherId: "t1" },
      { id: "2", day: "Monday", period: 1, sectionId: "7B", subjectId: "math", teacherId: "t1" },
    ]);
    expect(c).toEqual([{ type: "teacher", day: "Monday", period: 1, resourceId: "t1", entryIds: ["1", "2"] }]);
  });
  it("flags room and section double bookings, but not different periods", () => {
    const c = detectConflicts([
      { id: "1", day: "Tuesday", period: 2, sectionId: "7A", subjectId: "sci", teacherId: "t1", roomId: "lab" },
      { id: "2", day: "Tuesday", period: 2, sectionId: "7A", subjectId: "eng", teacherId: "t2", roomId: "lab" },
      { id: "3", day: "Tuesday", period: 3, sectionId: "7A", subjectId: "eng", teacherId: "t1", roomId: "lab" },
    ]);
    expect(c.map((x) => x.type).sort()).toEqual(["room", "section"]);
  });
});
