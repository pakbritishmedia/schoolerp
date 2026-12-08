/**
 * Default role → permission matrix (mirrors docs/ARCHITECTURE.md §4).
 * This is configuration that seeds the database; Super Admin can edit roles at runtime.
 */
export const ACTIONS = ["view", "create", "edit", "delete", "approve", "export"] as const;
export type Action = (typeof ACTIONS)[number];

export const PERMISSION_MODULES = [
  "Users & roles",
  "Settings",
  "Admissions",
  "Students",
  "Medical records",
  "Academics",
  "Timetable",
  "Student attendance",
  "Staff attendance",
  "Exams & marks",
  "Homework",
  "Fees & payments",
  "Accounts & ledger",
  "Employees",
  "Leave",
  "Payroll",
  "Transport",
  "Library",
  "Inventory",
  "Certificates",
  "Announcements",
  "Reports",
  "Audit log",
  "Integrations & backups",
] as const;

export const ROLES = ["Super Admin", "Principal", "School Admin", "Teacher", "Accounts & HR", "Parent", "Student"] as const;
export type RoleName = (typeof ROLES)[number];

type Grant = Action[] | "all" | "self" | "own";
const all: Grant = "all";
const v: Action[] = ["view"];
const ve: Action[] = ["view", "export"];
const crud: Action[] = ["view", "create", "edit", "export"];

/** "own" = limited to assigned classes/children; "self" = only the user's own record. */
export const DEFAULT_MATRIX: Record<RoleName, Partial<Record<(typeof PERMISSION_MODULES)[number], Grant>>> = {
  "Super Admin": Object.fromEntries(PERMISSION_MODULES.map((m) => [m, all])),
  Principal: {
    "Users & roles": v, Settings: v, Admissions: ["view", "approve"], Students: ve, "Medical records": v, Academics: ["view", "approve"],
    Timetable: v, "Student attendance": ["view", "approve", "export"], "Staff attendance": ve, "Exams & marks": ["view", "approve", "export"],
    Homework: v, "Fees & payments": ve, "Accounts & ledger": ve, Employees: ve, Leave: ["view", "approve"], Payroll: v, Transport: v,
    Library: v, Inventory: v, Certificates: ["view", "approve"], Announcements: crud, Reports: ve, "Audit log": v,
  },
  "School Admin": {
    "Users & roles": v, Settings: ["view", "edit"], Admissions: [...crud, "approve"], Students: [...crud, "delete"], "Medical records": ["view", "edit"],
    Academics: crud, Timetable: crud, "Student attendance": ["view", "edit", "approve", "export"], "Staff attendance": v, "Exams & marks": crud,
    Homework: v, Employees: ["view", "edit"], Leave: ["view", "approve"], Transport: crud, Library: crud, Inventory: crud, Certificates: crud,
    Announcements: crud, Reports: ve,
  },
  Teacher: {
    Students: "own", "Medical records": "own", Academics: v, Timetable: "own", "Student attendance": "own", "Staff attendance": "self",
    "Exams & marks": "own", Homework: "own", Employees: "self", Leave: "self", Payroll: "self", Library: v, Announcements: "own", Reports: "own",
  },
  "Accounts & HR": {
    Settings: ["view", "edit"], Admissions: v, Students: v, "Staff attendance": [...crud, "approve"], "Fees & payments": [...crud, "approve"],
    "Accounts & ledger": [...crud, "approve"], Employees: crud, Leave: [...crud, "approve"], Payroll: [...crud, "approve"], Transport: ["view", "edit"],
    Inventory: crud, Certificates: ["view", "create"], Announcements: ["view", "create"], Reports: ve,
  },
  Parent: {
    Students: "own", "Medical records": "own", Timetable: "own", "Student attendance": "own", "Exams & marks": "own", Homework: "own",
    "Fees & payments": "own", Transport: "own", Library: "own", Announcements: v,
  },
  Student: {
    Students: "self", "Medical records": "self", Timetable: "self", "Student attendance": "self", "Exams & marks": "self", Homework: "self",
    "Fees & payments": "self", Transport: "self", Library: "self", Announcements: v,
  },
};
