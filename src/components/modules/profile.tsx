"use client";

import * as React from "react";
import { ShieldCheck, Smartphone } from "lucide-react";
import { signOut } from "@/lib/auth/actions";
import { changePasswordSchema } from "@/lib/validation/password";
import { flattenErrors, type FieldErrors } from "@/lib/validation/common";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardBody, CardHeader } from "@/components/ui/card";
import { DataTable } from "@/components/ui/data-table";
import { Field, Input } from "@/components/ui/form";
import { OFFLINE_REASON, OfflineHint } from "@/components/ui/offline-action";

export function Profile() {
  const [errors, setErrors] = React.useState<FieldErrors>({});
  const [ok, setOk] = React.useState(false);

  function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const parsed = changePasswordSchema.safeParse(Object.fromEntries(new FormData(e.currentTarget)));
    if (!parsed.success) {
      setErrors(flattenErrors(parsed.error));
      setOk(false);
    } else {
      setErrors({});
      setOk(true);
    }
  }

  return (
    <div className="grid gap-5 lg:grid-cols-2">
      <Card>
        <CardHeader title="Change password" description="At least 10 characters with upper and lower case letters and a number." />
        <CardBody>
          <form onSubmit={onSubmit} noValidate className="space-y-4">
            <Field label="Current password" htmlFor="current" error={errors.current}>
              <Input id="current" name="current" type="password" autoComplete="current-password" />
            </Field>
            <Field label="New password" htmlFor="next" error={errors.next}>
              <Input id="next" name="next" type="password" autoComplete="new-password" />
            </Field>
            <Field label="Confirm new password" htmlFor="confirm" error={errors.confirm}>
              <Input id="confirm" name="confirm" type="password" autoComplete="new-password" />
            </Field>
            {ok ? <p className="text-sm text-green-700">Looks good. Password changes are enabled once sign-in is connected.</p> : <OfflineHint />}
            <Button type="submit">Update password</Button>
          </form>
        </CardBody>
      </Card>
      <div className="space-y-5">
        <Card>
          <CardHeader title="Two-factor authentication" action={<Badge tone="neutral">Off</Badge>} />
          <CardBody className="flex items-start gap-3">
            <ShieldCheck className="mt-0.5 h-5 w-5 text-navy-500" />
            <div className="flex-1 text-sm text-slate-600">Use an authenticator app for a one-time code at sign-in.</div>
            <Button variant="secondary" size="sm" disabled title={OFFLINE_REASON}>
              Set up
            </Button>
          </CardBody>
        </Card>
        <Card>
          <CardHeader
            title="Active sessions"
            action={
              <form action={signOut}>
                <input type="hidden" name="scope" value="global" />
                <Button type="submit" variant="danger" size="sm">
                  Sign out all devices
                </Button>
              </form>
            }
          />
          <CardBody className="flex items-center gap-3 text-sm text-slate-500">
            <Smartphone className="h-5 w-5" /> Sessions appear once sign-in is connected.
          </CardBody>
        </Card>
      </div>
      <div className="lg:col-span-2">
        <h2 className="mb-2 text-sm font-semibold text-ink">Login history</h2>
        <DataTable columns={["Time", "Device", "Browser", "IP address", "Result"]} emptyTitle="No sign-ins recorded" />
      </div>
    </div>
  );
}
