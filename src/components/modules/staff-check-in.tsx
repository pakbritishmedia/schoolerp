"use client";

import { useKarachiNow } from "@/lib/use-karachi-time";
import { LogIn, LogOut } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card, CardBody, CardHeader } from "@/components/ui/card";
import { DataTable } from "@/components/ui/data-table";
import { OFFLINE_REASON } from "@/components/ui/offline-action";

export function StaffCheckIn() {
  const now = useKarachiNow({ hour: "2-digit", minute: "2-digit", second: "2-digit" }, "en-GB", 1000);
  return (
    <div className="space-y-5">
      <Card>
        <CardBody className="flex flex-col items-center gap-4 py-10 text-center">
          <p className="text-xs font-medium uppercase tracking-wide text-slate-500">Pakistan Standard Time</p>
          <p className="tabular text-5xl font-semibold text-navy-700" aria-live="off">
            {now ?? "--:--:--"}
          </p>
          <div className="flex w-full max-w-sm flex-col gap-3 sm:flex-row">
            <Button size="lg" className="flex-1" disabled title={OFFLINE_REASON}>
              <LogIn className="h-5 w-5" /> Check in
            </Button>
            <Button size="lg" variant="secondary" className="flex-1" disabled title={OFFLINE_REASON}>
              <LogOut className="h-5 w-5" /> Check out
            </Button>
          </div>
          <p className="max-w-md text-xs text-slate-500">
            The time is recorded by the server when you tap, so it can&apos;t be changed from your device. Check-in opens once the database is connected.
          </p>
        </CardBody>
      </Card>
      <Card>
        <CardHeader title="This month" />
        <div className="p-0">
          <DataTable columns={["Date", "Check-in", "Check-out", "Hours", "Status"]} emptyTitle="No attendance yet" />
        </div>
      </Card>
    </div>
  );
}
