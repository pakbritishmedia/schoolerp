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
    <div className="flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between">
      <div className="flex items-start gap-3">
        {icon ? (
          <span className="mt-0.5 hidden h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-linear-to-br from-navy-600 to-navy-800 text-gold-300 shadow-md sm:flex">
            <DynamicIcon name={icon} className="h-5 w-5" aria-hidden />
          </span>
        ) : null}
        <div>
          <h1 className="text-xl font-bold tracking-tight text-navy-800 sm:text-2xl">{title}</h1>
          {description ? <p className="mt-1 max-w-2xl text-sm text-slate-500">{description}</p> : null}
        </div>
      </div>
      {actions ? <div className="flex flex-wrap gap-2">{actions}</div> : null}
    </div>
  );
}
