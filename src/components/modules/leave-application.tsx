"use client";

import * as React from "react";
import { CheckCircle2 } from "lucide-react";
import { LEAVE_TYPES, leaveDays, leaveSchema } from "@/lib/validation/leave";
import { flattenErrors, type FieldErrors } from "@/lib/validation/common";
import { Button } from "@/components/ui/button";
import { Card, CardBody, CardHeader } from "@/components/ui/card";
import { DataTable } from "@/components/ui/data-table";
import { Field, Input, Select, Textarea } from "@/components/ui/form";
import { KpiCard, TONES } from "@/components/ui/kpi-card";
import { OfflineHint } from "@/components/ui/offline-action";

export function LeaveApplication() {
  const [errors, setErrors] = React.useState<FieldErrors>({});
  const [from, setFrom] = React.useState("");
  const [to, setTo] = React.useState("");
  const [halfDay, setHalfDay] = React.useState(false);
  const [ok, setOk] = React.useState(false);
  const days = from && to ? leaveDays(from, to, halfDay) : 0;

  function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const fd = new FormData(e.currentTarget);
    const parsed = leaveSchema.safeParse({ type: fd.get("type"), from, to, halfDay, reason: fd.get("reason") });
    if (!parsed.success) {
      setErrors(flattenErrors(parsed.error));
      setOk(false);
      return;
    }
    setErrors({});
    setOk(true);
  }

  return (
    <div className="space-y-5">
      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        {LEAVE_TYPES.slice(0, 4).map((t, i) => (
          <KpiCard key={t} tone={TONES[i % TONES.length]} label={`${t} balance`} hint="Days remaining" />
        ))}
      </div>
      <Card>
        <CardHeader title="Apply for leave" description="Your request goes to your supervisor. You'll be notified of the decision." />
        <CardBody>
          <form onSubmit={onSubmit} noValidate className="grid gap-4 sm:grid-cols-2">
            <Field label="Leave type" htmlFor="type" required error={errors.type}>
              <Select id="type" name="type" defaultValue="">
                <option value="" disabled>
                  Select
                </option>
                {LEAVE_TYPES.map((t) => (
                  <option key={t}>{t}</option>
                ))}
              </Select>
            </Field>
            <div className="flex items-end">
              <label className="inline-flex items-center gap-2 text-sm">
                <input type="checkbox" checked={halfDay} onChange={(e) => setHalfDay(e.target.checked)} className="h-4 w-4 accent-navy-700" /> Half day
              </label>
            </div>
            <Field label="From" htmlFor="from" required error={errors.from}>
              <Input id="from" type="date" value={from} onChange={(e) => setFrom(e.target.value)} />
            </Field>
            <Field label="To" htmlFor="to" required error={errors.to} hint={days ? `${days} day${days === 1 ? "" : "s"}` : undefined}>
              <Input id="to" type="date" value={to} min={from || undefined} onChange={(e) => setTo(e.target.value)} />
            </Field>
            <Field label="Reason" htmlFor="reason" required error={errors.reason} className="sm:col-span-2">
              <Textarea id="reason" name="reason" />
            </Field>
            <div className="flex flex-col gap-3 sm:col-span-2 sm:flex-row sm:items-center sm:justify-between">
              {ok ? (
                <p className="flex items-center gap-1.5 text-sm text-green-700" role="status">
                  <CheckCircle2 className="h-4 w-4" /> Request is valid. It will be sent once the database is connected.
                </p>
              ) : (
                <OfflineHint />
              )}
              <Button type="submit">Check & submit</Button>
            </div>
          </form>
        </CardBody>
      </Card>
      <DataTable columns={["Type", "From", "To", "Days", "Status", "Decided by"]} emptyTitle="No leave requests" />
    </div>
  );
}
