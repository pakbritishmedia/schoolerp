import { Button } from "@/components/ui/button";
import { Card, CardBody } from "@/components/ui/card";
import { DataTable } from "@/components/ui/data-table";
import { Field, Select } from "@/components/ui/form";
import { OFFLINE_REASON, OfflineHint } from "@/components/ui/offline-action";

export function MarksEntry() {
  return (
    <div className="space-y-4">
      <Card>
        <CardBody className="grid gap-3 sm:grid-cols-4">
          {["Examination", "Class", "Section", "Subject"].map((l) => (
            <Field key={l} label={l} htmlFor={`marks-${l}`}>
              <Select id={`marks-${l}`} defaultValue="">
                <option value="">Select {l.toLowerCase()}</option>
              </Select>
            </Field>
          ))}
        </CardBody>
      </Card>
      <DataTable columns={["Roll #", "Student ID", "Student", "Marks obtained", "Total", "Absent", "Remarks"]} emptyTitle="Select an exam and subject" />
      <div className="flex flex-col gap-3 rounded-xl border border-slate-200 bg-white px-4 py-3 sm:flex-row sm:items-center sm:justify-between">
        <OfflineHint />
        <div className="flex gap-2">
          <Button variant="secondary" disabled title={OFFLINE_REASON}>
            Save draft
          </Button>
          <Button disabled title={OFFLINE_REASON}>
            Submit for approval
          </Button>
        </div>
      </div>
    </div>
  );
}
