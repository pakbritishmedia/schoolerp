import { IdCard, FileText } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DataTable } from "@/components/ui/data-table";
import { OFFLINE_REASON } from "@/components/ui/offline-action";

const TEMPLATES = [
  { name: "Student ID card", card: true },
  { name: "Teacher ID card", card: true },
  { name: "Employee ID card", card: true },
  { name: "Admission letter" },
  { name: "Bonafide certificate" },
  { name: "Character certificate" },
  { name: "School leaving certificate" },
  { name: "Transfer certificate" },
];

export function Certificates() {
  return (
    <div className="space-y-5">
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
        {TEMPLATES.map((t) => {
          const Icon = t.card ? IdCard : FileText;
          return (
            <Card key={t.name} className="flex flex-col p-4">
              <span className="flex h-10 w-10 items-center justify-center rounded-lg bg-navy-50 text-navy-700">
                <Icon className="h-5 w-5" aria-hidden />
              </span>
              <p className="mt-3 text-sm font-semibold text-ink">{t.name}</p>
              <p className="mt-1 flex-1 text-xs text-slate-500">PBSS-branded template · PDF</p>
              <Button size="sm" variant="secondary" className="mt-3" disabled title={OFFLINE_REASON}>
                Generate
              </Button>
            </Card>
          );
        })}
      </div>
      <DataTable columns={["Serial #", "Document", "Issued to", "Issued on", "Issued by", "Download"]} emptyTitle="No documents issued" />
    </div>
  );
}
