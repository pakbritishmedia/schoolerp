import { Database, Sheet, HardDrive, Mail, BellRing, MessageCircle } from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { Card } from "@/components/ui/card";

const ITEMS = [
  { name: "Supabase", icon: Database, purpose: "Primary database, authentication and file storage", env: ["NEXT_PUBLIC_SUPABASE_URL", "NEXT_PUBLIC_SUPABASE_ANON_KEY", "SUPABASE_SERVICE_ROLE_KEY"] },
  { name: "Google Sheets", icon: Sheet, purpose: "Reporting mirror with 21 tabs, retry and sync log", env: ["GOOGLE_SERVICE_ACCOUNT_EMAIL", "GOOGLE_PRIVATE_KEY", "GOOGLE_SHEETS_SPREADSHEET_ID"] },
  { name: "Google Drive", icon: HardDrive, purpose: "Optional export of generated documents", env: ["GOOGLE_DRIVE_FOLDER_ID"] },
  { name: "Email", icon: Mail, purpose: "Absence alerts, fee reminders, receipts, password resets", env: ["RESEND_API_KEY", "EMAIL_FROM"] },
  { name: "Browser push", icon: BellRing, purpose: "Device notifications for staff and parents", env: ["NEXT_PUBLIC_VAPID_PUBLIC_KEY", "VAPID_PRIVATE_KEY"] },
  { name: "WhatsApp", icon: MessageCircle, purpose: "Planned for a future release", env: ["WHATSAPP_TOKEN", "WHATSAPP_PHONE_NUMBER_ID"], future: true },
];

export function Integrations() {
  return (
    <div className="space-y-4">
      <p className="text-sm text-slate-500">
        Each integration switches on when its server-side environment variables are set in Vercel. Secrets are never sent to the browser.
      </p>
      <div className="grid gap-4 md:grid-cols-2">
        {ITEMS.map((i) => (
          <Card key={i.name} className="p-5">
            <div className="flex items-start justify-between gap-3">
              <div className="flex items-center gap-3">
                <span className="flex h-10 w-10 items-center justify-center rounded-lg bg-navy-50 text-navy-700">
                  <i.icon className="h-5 w-5" aria-hidden />
                </span>
                <div>
                  <p className="text-sm font-semibold text-ink">{i.name}</p>
                  <p className="text-xs text-slate-500">{i.purpose}</p>
                </div>
              </div>
              <Badge tone={i.future ? "gold" : "warning"}>{i.future ? "Planned" : "Not configured"}</Badge>
            </div>
            <div className="mt-4">
              <p className="text-[11px] font-semibold uppercase tracking-wide text-slate-500">Required environment variables</p>
              <ul className="mt-1.5 flex flex-wrap gap-1.5">
                {i.env.map((e) => (
                  <li key={e}>
                    <code className="rounded bg-slate-100 px-1.5 py-0.5 text-[11px] text-slate-700">{e}</code>
                  </li>
                ))}
              </ul>
            </div>
          </Card>
        ))}
      </div>
    </div>
  );
}
