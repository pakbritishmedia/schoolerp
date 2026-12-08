import { Button } from "@/components/ui/button";
import { Card, CardBody, CardHeader } from "@/components/ui/card";
import { Field, Input, Select, Textarea } from "@/components/ui/form";
import { OFFLINE_REASON, OfflineHint } from "@/components/ui/offline-action";

const DAYS = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];

export function SchoolSettings() {
  return (
    <form className="space-y-5">
      <Card>
        <CardHeader title="School profile" />
        <CardBody className="grid gap-4 sm:grid-cols-2">
          <Field label="School name" htmlFor="s-name" required>
            <Input id="s-name" defaultValue="Pak British Schooling System" />
          </Field>
          <Field label="Campus name" htmlFor="s-campus" required>
            <Input id="s-campus" placeholder="e.g. Main Campus" />
          </Field>
          <Field label="School logo" htmlFor="s-logo" hint="PNG or SVG, square, up to 1 MB">
            <Input id="s-logo" type="file" accept="image/png,image/svg+xml" className="py-1.5" />
          </Field>
          <Field label="Phone" htmlFor="s-phone">
            <Input id="s-phone" type="tel" />
          </Field>
          <Field label="Email" htmlFor="s-email">
            <Input id="s-email" type="email" />
          </Field>
          <Field label="Website" htmlFor="s-web">
            <Input id="s-web" type="url" />
          </Field>
          <Field label="Address" htmlFor="s-address" className="sm:col-span-2">
            <Textarea id="s-address" />
          </Field>
        </CardBody>
      </Card>
      <Card>
        <CardHeader title="Regional & timings" />
        <CardBody className="grid gap-4 sm:grid-cols-3">
          <Field label="Timezone" htmlFor="s-tz">
            <Select id="s-tz" defaultValue="Asia/Karachi">
              <option>Asia/Karachi</option>
            </Select>
          </Field>
          <Field label="Currency" htmlFor="s-cur">
            <Select id="s-cur" defaultValue="PKR">
              <option value="PKR">Pakistani Rupee (PKR)</option>
            </Select>
          </Field>
          <Field label="Week starts" htmlFor="s-week">
            <Select id="s-week" defaultValue="Monday">
              <option>Monday</option>
            </Select>
          </Field>
          <Field label="School opens" htmlFor="s-open">
            <Input id="s-open" type="time" defaultValue="08:00" />
          </Field>
          <Field label="School closes" htmlFor="s-close">
            <Input id="s-close" type="time" defaultValue="13:40" />
          </Field>
          <Field label="Staff late after" htmlFor="s-late" hint="Minutes after opening">
            <Input id="s-late" type="number" min={0} defaultValue={10} />
          </Field>
          <fieldset className="sm:col-span-3">
            <legend className="text-sm font-medium text-ink">Working days</legend>
            <div className="mt-2 flex flex-wrap gap-2">
              {DAYS.map((d) => (
                <label key={d} className="inline-flex items-center gap-2 rounded-lg border border-slate-200 px-3 py-1.5 text-sm">
                  <input type="checkbox" defaultChecked={d !== "Sunday"} className="h-4 w-4 accent-navy-700" />
                  {d}
                </label>
              ))}
            </div>
          </fieldset>
        </CardBody>
      </Card>
      <Card>
        <CardHeader title="Policies" />
        <CardBody className="grid gap-4 sm:grid-cols-3">
          <Field label="Attendance lock after" htmlFor="s-lock" hint="Days after which corrections need approval">
            <Input id="s-lock" type="number" min={0} defaultValue={2} />
          </Field>
          <Field label="Fee due day" htmlFor="s-due" hint="Day of month">
            <Input id="s-due" type="number" min={1} max={28} defaultValue={10} />
          </Field>
          <Field label="Late fine per day (PKR)" htmlFor="s-fine">
            <Input id="s-fine" type="number" min={0} defaultValue={0} />
          </Field>
        </CardBody>
      </Card>
      <div className="flex flex-col gap-3 rounded-xl border border-slate-200 bg-white px-4 py-3 sm:flex-row sm:items-center sm:justify-between">
        <OfflineHint />
        <Button disabled title={OFFLINE_REASON}>
          Save settings
        </Button>
      </div>
    </form>
  );
}
