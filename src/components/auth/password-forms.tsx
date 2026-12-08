"use client";

import * as React from "react";
import { requestPasswordReset, updatePassword, type ActionState } from "@/lib/auth/actions";
import { Button } from "@/components/ui/button";
import { Field, Input } from "@/components/ui/form";

function Feedback({ state }: { state: ActionState }) {
  if (state.error)
    return (
      <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">
        {state.error}
      </p>
    );
  if (state.message)
    return (
      <p role="status" className="rounded-lg bg-green-50 px-3 py-2 text-sm text-green-700">
        {state.message}
      </p>
    );
  return null;
}

export function ForgotPasswordForm({ connected }: { connected: boolean }) {
  const [state, action, pending] = React.useActionState<ActionState, FormData>(requestPasswordReset, {});
  return (
    <form action={action} className="mt-6 space-y-4">
      <Field label="Email" htmlFor="email">
        <Input id="email" name="email" type="email" autoComplete="email" required />
      </Field>
      <Feedback state={state} />
      {!connected ? <p className="text-xs text-slate-500">Password reset becomes available once the database is connected.</p> : null}
      <Button type="submit" className="w-full" disabled={!connected || pending}>
        {pending ? "Sending…" : "Send reset link"}
      </Button>
    </form>
  );
}

export function ResetPasswordForm() {
  const [state, action, pending] = React.useActionState<ActionState, FormData>(updatePassword, {});
  return (
    <form action={action} className="mt-6 space-y-4">
      <Field label="New password" htmlFor="next" hint="At least 10 characters with upper and lower case letters and a number">
        <Input id="next" name="next" type="password" autoComplete="new-password" required />
      </Field>
      <Field label="Confirm new password" htmlFor="confirm">
        <Input id="confirm" name="confirm" type="password" autoComplete="new-password" required />
      </Field>
      <Feedback state={state} />
      <Button type="submit" className="w-full" disabled={pending}>
        {pending ? "Saving…" : "Set new password"}
      </Button>
    </form>
  );
}
