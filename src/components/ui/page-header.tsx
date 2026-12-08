import * as React from "react";
import { DynamicIcon } from "./icon-map";

export function PageHeader({
  title,
  description,
  icon,
  actions,
}: {
  title: string;
  description?: string;
  icon?: string;
  actions?: React.ReactNode;
}) {
  return (
    <div className="relative overflow-hidden rounded-2xl border border-slate-200/80 bg-white p-5 shadow-sm sm:p-6">
      <span className="pointer-events-none absolute -right-16 -top-16 h-48 w-48 rounded-full bg-navy-50" aria-hidden />
      <span className="pointer-events-none absolute -right-4 -top-20 h-40 w-40 rounded-full bg-brand-50/70" aria-hidden />
      <div className="relative flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div className="flex items-center gap-4">
          {icon ? (
            <span className="hidden h-12 w-12 shrink-0 items-center justify-center rounded-2xl bg-linear-to-br from-navy-600 to-navy-900 text-gold-300 shadow-lg shadow-navy-900/20 sm:flex">
              <DynamicIcon name={icon} className="h-6 w-6" aria-hidden />
            </span>
          ) : null}
          <div>
            <h1 className="text-xl font-extrabold tracking-tight text-navy-800 sm:text-2xl">{title}</h1>
            {description ? <p className="mt-1 max-w-2xl text-sm text-slate-500">{description}</p> : null}
            <div className="brand-rule mt-3 h-1 w-16 rounded-full" aria-hidden />
          </div>
        </div>
        {actions ? <div className="flex flex-wrap gap-2">{actions}</div> : null}
      </div>
    </div>
  );
}
