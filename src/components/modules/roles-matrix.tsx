"use client";

import * as React from "react";
import { ACTIONS, DEFAULT_MATRIX, PERMISSION_MODULES, ROLES, type RoleName } from "@/config/permissions";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardHeader } from "@/components/ui/card";
import { OFFLINE_REASON, OfflineHint } from "@/components/ui/offline-action";
import { cn } from "@/lib/utils";

export function RolesMatrix() {
  const [role, setRole] = React.useState<RoleName>("Principal");
  const grants = DEFAULT_MATRIX[role];
  return (
    <div className="grid gap-5 lg:grid-cols-[16rem_1fr]">
      <Card className="h-fit">
        <CardHeader title="Roles" action={<Button size="sm" variant="secondary" disabled title={OFFLINE_REASON}>New role</Button>} />
        <ul className="p-2">
          {ROLES.map((r) => (
            <li key={r}>
              <button
                type="button"
                onClick={() => setRole(r)}
                aria-pressed={role === r}
                className={cn("flex w-full items-center justify-between rounded-lg px-3 py-2 text-left text-sm", role === r ? "bg-navy-700 text-white" : "hover:bg-slate-50")}
              >
                {r}
                <Badge tone={role === r ? "gold" : "neutral"}>System</Badge>
              </button>
            </li>
          ))}
        </ul>
      </Card>
      <Card className="overflow-hidden">
        <CardHeader title={`${role} permissions`} description="Defaults seeded into the database. Enforced on the server and by row-level security, not just in the menu." />
        <div className="overflow-x-auto">
          <table className="min-w-full text-sm">
            <thead className="bg-slate-50">
              <tr>
                <th className="px-4 py-2 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">Module</th>
                {ACTIONS.map((a) => (
                  <th key={a} className="px-3 py-2 text-center text-xs font-semibold uppercase tracking-wide text-slate-500">
                    {a}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {PERMISSION_MODULES.map((m) => {
                const g = grants[m];
                return (
                  <tr key={m}>
                    <td className="whitespace-nowrap px-4 py-2 text-ink">{m}</td>
                    {g === "own" || g === "self" ? (
                      <td colSpan={ACTIONS.length} className="px-3 py-2 text-center">
                        <Badge tone="info">{g === "own" ? "Assigned classes / linked children only" : "Own record only"}</Badge>
                      </td>
                    ) : (
                      ACTIONS.map((a) => {
                        const on = g === "all" || (Array.isArray(g) && g.includes(a));
                        return (
                          <td key={a} className="px-3 py-2 text-center">
                            <input type="checkbox" checked={on} readOnly disabled aria-label={`${m} ${a}`} className="h-4 w-4 accent-navy-700" />
                          </td>
                        );
                      })
                    )}
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
        <div className="border-t border-slate-100 px-4 py-3">
          <OfflineHint />
        </div>
      </Card>
    </div>
  );
}
