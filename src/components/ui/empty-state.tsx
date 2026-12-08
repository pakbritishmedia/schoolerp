import * as React from "react";
import { DatabaseZap } from "lucide-react";

export function EmptyState({
  title,
  description = "Records will appear here once the PBSS database is connected.",
  action,
  compact,
  icon,
}: {
  title: string;
  description?: string;
  action?: React.ReactNode;
  compact?: boolean;
  icon?: React.ReactNode;
}) {
  return (
    <div className={`dot-grid flex flex-col items-center justify-center text-center ${compact ? "py-8" : "py-16"} px-6`}>
      <span className="relative flex h-14 w-14 items-center justify-center">
        <span className="absolute inset-0 animate-soft-ping rounded-full bg-navy-100" aria-hidden />
        <span className="relative flex h-14 w-14 items-center justify-center rounded-full bg-linear-to-br from-navy-50 to-white text-navy-600 shadow-inner ring-1 ring-navy-100">
          {icon ?? <DatabaseZap className="h-6 w-6" aria-hidden />}
        </span>
      </span>
      <p className="mt-4 text-sm font-semibold text-ink">{title}</p>
      <p className="mt-1 max-w-sm text-sm text-slate-500">{description}</p>
      {action ? <div className="mt-4">{action}</div> : null}
    </div>
  );
}
