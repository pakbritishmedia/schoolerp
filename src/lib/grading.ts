export interface GradeBand {
  grade: string;
  min: number; // inclusive percentage
  remark: string;
}

/** Default grading scale; configurable per campus once connected. */
export const DEFAULT_GRADE_SCALE: GradeBand[] = [
  { grade: "A+", min: 90, remark: "Outstanding" },
  { grade: "A", min: 80, remark: "Excellent" },
  { grade: "B", min: 70, remark: "Very good" },
  { grade: "C", min: 60, remark: "Good" },
  { grade: "D", min: 50, remark: "Satisfactory" },
  { grade: "E", min: 40, remark: "Needs improvement" },
  { grade: "F", min: 0, remark: "Fail" },
];

export function round2(n: number) {
  return Math.round((n + Number.EPSILON) * 100) / 100;
}

export function percentage(obtained: number, total: number) {
  if (total <= 0) return 0;
  return round2((obtained / total) * 100);
}

export function gradeFor(pct: number, scale: GradeBand[] = DEFAULT_GRADE_SCALE): GradeBand {
  const sorted = [...scale].sort((a, b) => b.min - a.min);
  return sorted.find((b) => pct >= b.min) ?? sorted[sorted.length - 1];
}

export interface SubjectMark {
  subject: string;
  obtained: number | null; // null = absent
  total: number;
  passing: number;
}

export interface StudentResult {
  obtained: number;
  total: number;
  percentage: number;
  grade: string;
  passed: boolean;
  failedSubjects: string[];
}

/** A student passes only if every subject meets its passing marks (absent counts as fail). */
export function computeResult(marks: SubjectMark[], scale?: GradeBand[]): StudentResult {
  const obtained = marks.reduce((s, m) => s + (m.obtained ?? 0), 0);
  const total = marks.reduce((s, m) => s + m.total, 0);
  const failedSubjects = marks.filter((m) => m.obtained === null || m.obtained < m.passing).map((m) => m.subject);
  const pct = percentage(obtained, total);
  return { obtained: round2(obtained), total, percentage: pct, grade: gradeFor(pct, scale).grade, passed: failedSubjects.length === 0, failedSubjects };
}

/** Competition ranking ("1224"): equal percentages share a position. */
export function assignPositions<T extends { id: string; percentage: number }>(rows: T[]): Map<string, number> {
  const sorted = [...rows].sort((a, b) => b.percentage - a.percentage);
  const positions = new Map<string, number>();
  sorted.forEach((r, i) => {
    const prev = sorted[i - 1];
    positions.set(r.id, prev && prev.percentage === r.percentage ? positions.get(prev.id)! : i + 1);
  });
  return positions;
}
