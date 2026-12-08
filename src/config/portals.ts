import type { LucideIcon } from "lucide-react";
import {
  ShieldCheck,
  GraduationCap,
  Building2,
  BookOpenCheck,
  UserRound,
  UsersRound,
  Landmark,
} from "lucide-react";

export const PORTAL_KEYS = [
  "super-admin",
  "principal",
  "admin",
  "teacher",
  "accounts",
  "parent",
  "student",
] as const;

export type PortalKey = (typeof PORTAL_KEYS)[number];

export interface NavSection {
  title: string;
  items: string[]; // module slugs (see config/modules.ts)
}

export interface KpiDef {
  label: string;
  hint: string; // where the figure will come from once connected
  icon: string; // lucide icon name key in components/ui/icon-map
}

export interface PortalDef {
  key: PortalKey;
  name: string;
  shortName: string;
  roleLabel: string;
  description: string;
  icon: LucideIcon;
  nav: NavSection[];
  kpis: KpiDef[];
  charts: { title: string; description: string }[];
  quickActions: string[]; // module slugs
}

export function isPortalKey(value: string): value is PortalKey {
  return (PORTAL_KEYS as readonly string[]).includes(value);
}

const commonFooter: NavSection = {
  title: "Communication",
  items: ["announcements", "notifications", "calendar"],
};

export const PORTALS: Record<PortalKey, PortalDef> = {
  "super-admin": {
    key: "super-admin",
    name: "Super Admin Portal",
    shortName: "Super Admin",
    roleLabel: "Super Administrator",
    description: "Complete centralized control of users, permissions, settings, integrations and every department.",
    icon: ShieldCheck,
    nav: [
      {
        title: "Students & Academics",
        items: ["admissions", "students", "parents", "academics/years", "academics/classes", "academics/subjects", "timetable"],
      },
      {
        title: "Attendance & Exams",
        items: ["attendance/students", "attendance/corrections", "attendance/staff", "exams", "exams/results", "exams/report-cards", "homework"],
      },
      {
        title: "Finance",
        items: ["finance/fee-structures", "finance/vouchers", "finance/payments", "finance/defaulters", "finance/expenses", "finance/ledger", "finance/vendors"],
      },
      { title: "Human Resources", items: ["hr/employees", "hr/leave", "hr/payroll"] },
      { title: "Departments", items: ["transport", "library", "inventory", "certificates"] },
      commonFooter,
      { title: "Insights", items: ["reports", "audit"] },
      {
        title: "System",
        items: ["settings/school", "settings/users", "settings/roles", "settings/integrations", "settings/backups"],
      },
    ],
    kpis: [
      { label: "Total students", hint: "Active enrollments", icon: "GraduationCap" },
      { label: "Total teachers", hint: "Active teaching staff", icon: "BookOpenCheck" },
      { label: "Total employees", hint: "All active staff", icon: "Briefcase" },
      { label: "Total parents", hint: "Linked parent accounts", icon: "UsersRound" },
      { label: "Student attendance today", hint: "Present ÷ marked", icon: "CalendarCheck" },
      { label: "Staff attendance today", hint: "Checked in ÷ scheduled", icon: "Clock" },
      { label: "Fee collected this month", hint: "Sum of payments (PKR)", icon: "Wallet" },
      { label: "Outstanding fees", hint: "Unpaid voucher balance (PKR)", icon: "AlertTriangle" },
      { label: "Expenses this month", hint: "Approved expenses (PKR)", icon: "Receipt" },
      { label: "Net position", hint: "Income − expenditure (PKR)", icon: "TrendingUp" },
      { label: "Pending approvals", hint: "Admissions, leave, corrections", icon: "Inbox" },
      { label: "Total classes", hint: "Classes × sections this year", icon: "School" },
    ],
    charts: [
      { title: "Student enrollment", description: "Enrollments per month for the selected academic year" },
      { title: "Monthly attendance", description: "Student and staff attendance rate by month" },
      { title: "Fee collection trend", description: "Collected vs billed per month (PKR)" },
      { title: "Income vs expenditure", description: "Monthly income and expenses (PKR)" },
      { title: "Class-wise distribution", description: "Students per class and section" },
      { title: "Academic performance", description: "Average percentage per class for the latest exam" },
    ],
    quickActions: ["admissions/new", "settings/users", "settings/roles", "reports"],
  },
  principal: {
    key: "principal",
    name: "Principal Portal",
    shortName: "Principal",
    roleLabel: "Principal",
    description: "Academic and administrative oversight, approvals and school performance.",
    icon: GraduationCap,
    nav: [
      { title: "Oversight", items: ["students", "admissions", "academics/classes", "timetable"] },
      {
        title: "Academics",
        items: ["attendance/students", "attendance/corrections", "attendance/staff", "exams", "exams/results", "exams/report-cards", "homework"],
      },
      { title: "Staff", items: ["hr/employees", "hr/leave"] },
      { title: "Finance overview", items: ["finance/vouchers", "finance/defaulters"] },
      commonFooter,
      { title: "Insights", items: ["reports", "audit"] },
    ],
    kpis: [
      { label: "Students present today", hint: "Present ÷ enrolled", icon: "CalendarCheck" },
      { label: "Teachers present today", hint: "Checked in ÷ scheduled", icon: "Clock" },
      { label: "Pending approvals", hint: "Corrections, leave, results", icon: "Inbox" },
      { label: "Upcoming examinations", hint: "Next 30 days", icon: "ClipboardList" },
      { label: "Average result", hint: "Latest published exam", icon: "Award" },
      { label: "Fee collection rate", hint: "Collected ÷ billed this month", icon: "Wallet" },
    ],
    charts: [
      { title: "Attendance by class", description: "Today's attendance rate per class" },
      { title: "Results by subject", description: "Average percentage per subject, latest exam" },
      { title: "Teacher attendance", description: "Monthly staff attendance rate" },
      { title: "Department performance", description: "Key metrics by department" },
    ],
    quickActions: ["attendance/corrections", "hr/leave", "exams/results", "announcements"],
  },
  admin: {
    key: "admin",
    name: "School Admin Portal",
    shortName: "School Admin",
    roleLabel: "School Administrator",
    description: "Admissions, student and staff records, classes, timetables and daily operations.",
    icon: Building2,
    nav: [
      { title: "Admissions", items: ["admissions", "admissions/new"] },
      { title: "Students", items: ["students", "students/import", "parents"] },
      {
        title: "Academics",
        items: ["academics/years", "academics/classes", "academics/subjects", "timetable"],
      },
      { title: "Attendance & Exams", items: ["attendance/students", "attendance/corrections", "exams", "exams/results"] },
      { title: "Staff", items: ["hr/employees", "attendance/staff"] },
      { title: "Departments", items: ["transport", "library", "inventory", "certificates"] },
      commonFooter,
      { title: "Insights", items: ["reports"] },
    ],
    kpis: [
      { label: "New applications", hint: "Submitted, awaiting review", icon: "FileInput" },
      { label: "Approved this month", hint: "Admissions approved", icon: "CheckCircle2" },
      { label: "Active students", hint: "Current enrollments", icon: "GraduationCap" },
      { label: "Classes & sections", hint: "This academic year", icon: "School" },
      { label: "Absent today", hint: "Students marked absent", icon: "UserX" },
      { label: "Open seats", hint: "Capacity − enrolled", icon: "Armchair" },
    ],
    charts: [
      { title: "Admissions pipeline", description: "Applications by status" },
      { title: "Class-wise distribution", description: "Students per class and section" },
    ],
    quickActions: ["admissions/new", "students", "timetable", "announcements"],
  },
  teacher: {
    key: "teacher",
    name: "Teacher Portal",
    shortName: "Teacher",
    roleLabel: "Teacher",
    description: "Assigned classes, attendance, homework, marks entry and student progress.",
    icon: BookOpenCheck,
    nav: [
      { title: "My classes", items: ["my/classes", "timetable"] },
      { title: "Daily work", items: ["attendance/mark", "homework", "exams/marks"] },
      { title: "Reports", items: ["attendance/students", "exams/results"] },
      { title: "Me", items: ["my/check-in", "my/leave", "my/payslips", "me"] },
      commonFooter,
    ],
    kpis: [
      { label: "Classes today", hint: "From your timetable", icon: "CalendarDays" },
      { label: "Attendance pending", hint: "Sections not yet marked today", icon: "ClipboardCheck" },
      { label: "Submissions to review", hint: "Unmarked homework submissions", icon: "Inbox" },
      { label: "Marks pending", hint: "Exam subjects in draft", icon: "PenLine" },
    ],
    charts: [{ title: "Class attendance", description: "Attendance rate of your sections this month" }],
    quickActions: ["attendance/mark", "homework", "exams/marks", "my/check-in"],
  },
  accounts: {
    key: "accounts",
    name: "Accounts & HR Portal",
    shortName: "Accounts & HR",
    roleLabel: "Accounts & HR Officer",
    description: "Fees, payments, expenses, the general ledger, employees, leave and payroll.",
    icon: Landmark,
    nav: [
      {
        title: "Fees",
        items: ["finance/fee-structures", "finance/vouchers", "finance/payments", "finance/defaulters"],
      },
      { title: "Accounts", items: ["finance/expenses", "finance/ledger", "finance/vendors"] },
      { title: "Human Resources", items: ["hr/employees", "attendance/staff", "hr/leave", "hr/payroll"] },
      { title: "Assets", items: ["inventory", "transport"] },
      commonFooter,
      { title: "Insights", items: ["reports"] },
    ],
    kpis: [
      { label: "Collected today", hint: "Payments received today (PKR)", icon: "Wallet" },
      { label: "Collected this month", hint: "Payments this month (PKR)", icon: "Banknote" },
      { label: "Outstanding", hint: "Unpaid balances (PKR)", icon: "AlertTriangle" },
      { label: "Defaulters", hint: "Students past due", icon: "UserX" },
      { label: "Expenses this month", hint: "Approved expenses (PKR)", icon: "Receipt" },
      { label: "Payroll status", hint: "Current month run", icon: "BadgeDollarSign" },
    ],
    charts: [
      { title: "Fee collection trend", description: "Daily collection for the month (PKR)" },
      { title: "Income vs expenditure", description: "Monthly comparison (PKR)" },
      { title: "Outstanding by class", description: "Unpaid balance per class (PKR)" },
    ],
    quickActions: ["finance/payments", "finance/vouchers", "finance/expenses", "hr/payroll"],
  },
  parent: {
    key: "parent",
    name: "Parent Portal",
    shortName: "Parent",
    roleLabel: "Parent / Guardian",
    description: "Your children's attendance, results, homework, timetable and fees.",
    icon: UsersRound,
    nav: [
      { title: "My children", items: ["my/children", "my/attendance", "my/results", "my/homework", "my/timetable"] },
      { title: "Fees", items: ["my/fees"] },
      commonFooter,
      { title: "Account", items: ["me"] },
    ],
    kpis: [
      { label: "Attendance this month", hint: "Per child", icon: "CalendarCheck" },
      { label: "Homework due", hint: "Open assignments", icon: "NotebookPen" },
      { label: "Latest result", hint: "Most recent published exam", icon: "Award" },
      { label: "Fee due", hint: "Unpaid vouchers (PKR)", icon: "Wallet" },
    ],
    charts: [],
    quickActions: ["my/attendance", "my/results", "my/fees", "my/homework"],
  },
  student: {
    key: "student",
    name: "Student Portal",
    shortName: "Student",
    roleLabel: "Student",
    description: "Your timetable, attendance, homework, results and announcements.",
    icon: UserRound,
    nav: [
      { title: "Today", items: ["my/timetable", "my/homework"] },
      { title: "Progress", items: ["my/attendance", "my/results", "my/materials"] },
      { title: "Fees", items: ["my/fees"] },
      commonFooter,
      { title: "Account", items: ["me"] },
    ],
    kpis: [
      { label: "Attendance", hint: "This academic year", icon: "CalendarCheck" },
      { label: "Homework due", hint: "Not yet submitted", icon: "NotebookPen" },
      { label: "Latest result", hint: "Most recent exam", icon: "Award" },
      { label: "Next exam", hint: "From the exam schedule", icon: "ClipboardList" },
    ],
    charts: [],
    quickActions: ["my/timetable", "my/homework", "my/results", "my/fees"],
  },
};

export function portalModuleSlugs(portal: PortalKey): string[] {
  const slugs = new Set<string>();
  for (const section of PORTALS[portal].nav) section.items.forEach((s) => slugs.add(s));
  PORTALS[portal].quickActions.forEach((s) => slugs.add(s));
  slugs.add("notifications");
  slugs.add("me");
  return [...slugs];
}
