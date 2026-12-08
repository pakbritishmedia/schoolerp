import * as React from "react";
import { DatabaseZap } from "lucide-react";

export function EmptyState({
  title,
  description = "Records will appear here once the PBSS database is connected.",
  action,
  compact,
}: {
  title: string;
  description?: string;
  action?: React.ReactNode;
  compact?: boolean;
}) {
  return (
    <div className={`flex flex-col items-center justify-center text-center ${compact ? "py-8" : "py-14"} px-6`}>
      <span className="flex h-12 w-12 items-center justify-center rounded-full bg-navy-50 text-navy-500">
        <DatabaseZap className="h-6 w-6" aria-hidden />
      </span>
      <p className="mt-3 text-sm font-semibold text-ink">{title}</p>
      <p className="mt-1 max-w-sm text-sm text-slate-500">{description}</p>
      {action ? <div className="mt-4">{action}</div> : null}
    </div>
  );
}
