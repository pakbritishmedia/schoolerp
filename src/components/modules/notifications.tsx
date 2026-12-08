import { Card, CardBody, CardHeader } from "@/components/ui/card";
import { EmptyState } from "@/components/ui/empty-state";
import { Badge } from "@/components/ui/badge";
import { OfflineHint } from "@/components/ui/offline-action";
import { Tabs } from "@/components/ui/tabs";

const CATEGORIES = ["Student absence", "Fee reminders & receipts", "Homework", "Exam schedules", "Results", "Announcements", "Leave decisions"];
const CHANNELS = ["In-app", "Email", "Push", "WhatsApp"];

export function Notifications() {
  return (
    <div className="grid gap-5 lg:grid-cols-[1fr_24rem]">
      <div className="space-y-3">
        <Tabs tabs={["All", "Unread"]} />
        <Card>
          <EmptyState title="You're all caught up" description="Notifications will appear here once the database is connected." />
        </Card>
      </div>
      <Card>
        <CardHeader title="Delivery preferences" description="Choose how you hear about each event." />
        <CardBody className="space-y-3">
          <table className="w-full text-sm">
            <thead>
              <tr className="text-left text-[11px] uppercase tracking-wide text-slate-500">
                <th className="pb-2 font-semibold">Event</th>
                {CHANNELS.map((c) => (
                  <th key={c} className="pb-2 text-center font-semibold">
                    {c}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {CATEGORIES.map((cat) => (
                <tr key={cat}>
                  <td className="py-2 pr-2 text-ink">{cat}</td>
                  {CHANNELS.map((ch) => (
                    <td key={ch} className="py-2 text-center">
                      <input
                        type="checkbox"
                        aria-label={`${cat} via ${ch}`}
                        defaultChecked={ch === "In-app"}
                        disabled={ch === "In-app" || ch === "WhatsApp"}
                        className="h-4 w-4 rounded border-slate-300 accent-navy-700"
                      />
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
          <p className="text-xs text-slate-500">
            In-app is always on. <Badge tone="gold">WhatsApp</Badge> is planned for a later release.
          </p>
          <OfflineHint />
        </CardBody>
      </Card>
    </div>
  );
}
