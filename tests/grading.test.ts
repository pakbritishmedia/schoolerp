import { describe, expect, it } from "vitest";
import { assignPositions, computeResult, gradeFor, percentage } from "@/lib/grading";

describe("grading", () => {
  it("calculates percentage with 2dp and guards zero totals", () => {
    expect(percentage(437, 500)).toBe(87.4);
    expect(percentage(1, 3)).toBe(33.33);
    expect(percentage(10, 0)).toBe(0);
  });
  it("maps percentages to grade bands at boundaries", () => {
    expect(gradeFor(90).grade).toBe("A+");
    expect(gradeFor(89.99).grade).toBe("A");
    expect(gradeFor(40).grade).toBe("E");
    expect(gradeFor(39.99).grade).toBe("F");
  });
  it("fails a student who misses passing marks in any subject, even with a high total", () => {
    const r = computeResult([
      { subject: "Maths", obtained: 100, total: 100, passing: 33 },
      { subject: "English", obtained: 30, total: 100, passing: 33 },
    ]);
    expect(r.percentage).toBe(65);
    expect(r.passed).toBe(false);
    expect(r.failedSubjects).toEqual(["English"]);
  });
  it("treats absent as fail", () => {
    expect(computeResult([{ subject: "Urdu", obtained: null, total: 50, passing: 17 }]).passed).toBe(false);
  });
  it("assigns shared positions for ties (1,2,2,4)", () => {
    const p = assignPositions([
      { id: "a", percentage: 90 },
      { id: "b", percentage: 85 },
      { id: "c", percentage: 85 },
      { id: "d", percentage: 70 },
    ]);
    expect([p.get("a"), p.get("b"), p.get("c"), p.get("d")]).toEqual([1, 2, 2, 4]);
  });
});
