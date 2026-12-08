import type { ModuleDef } from "@/config/modules";
import type { PortalKey } from "@/config/portals";
import { PageHeader } from "@/components/ui/page-header";
import { TableScreen } from "./table-screen";
import { AdmissionForm } from "./admission-form";
import { StudentImport } from "./student-import";
import { Timetable } from "./timetable";
import { AttendanceMarking } from "./attendance-marking";
import { MarksEntry } from "./marks-entry";
import { ReportCard } from "./report-card";
import { Certificates } from "./certificates";
import { Notifications } from "./notifications";
import { SchoolCalendar } from "./school-calendar";
import { ReportsCenter } from "./reports-center";
import { SchoolSettings } from "./school-settings";
import { RolesMatrix } from "./roles-matrix";
import { Integrations } from "./integrations";
import { StaffCheckIn } from "./staff-check-in";
import { LeaveApplication } from "./leave-application";
import { MyChildren } from "./my-children";
import { MyAttendance } from "./my-attendance";
import { Profile } from "./profile";

type ScreenProps = { portal: PortalKey };

const SCREENS: Record<string, (props: ScreenProps) => React.ReactNode> = {
  AdmissionForm,
  StudentImport,
  Timetable,
  AttendanceMarking,
  MarksEntry,
  ReportCard,
  Certificates,
  Notifications,
  SchoolCalendar,
  ReportsCenter,
  SchoolSettings,
  RolesMatrix,
  Integrations,
  StaffCheckIn,
  LeaveApplication,
  MyChildren,
  MyAttendance,
  Profile,
};

export function ModuleScreen({ portal, module }: { portal: PortalKey; module: ModuleDef }) {
  if (module.kind === "table") return <TableScreen portal={portal} module={module} />;
  const Screen = SCREENS[module.component];
  return (
    <div className="space-y-5">
      <PageHeader title={module.title} description={module.description} icon={module.icon} />
      {Screen ? <Screen portal={portal} /> : null}
    </div>
  );
}
