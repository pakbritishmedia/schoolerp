"use client";

import * as React from "react";
import { cn } from "@/lib/utils";

export function Tabs({ tabs, onChange }: { tabs: string[]; onChange?: (tab: string) => void }) {
  const [active, setActive] = React.useState(tabs[0]);
  return (
    <div role="tablist" aria-label="Views" className="-mx-1 flex gap-1 overflow-x-auto px-1 pb-1">
      {tabs.map((t) => (
        <button
          key={t}
          role="tab"
          type="button"
          aria-selected={active === t}
          onClick={() => {
            setActive(t);
            onChange?.(t);
          }}
          className={cn(
            "whitespace-nowrap rounded-lg px-3 py-1.5 text-sm font-medium transition-all duration-200",
            active === t ? "bg-navy-700 text-white shadow-sm" : "text-slate-600 hover:bg-white hover:text-navy-700",
          )}
        >
          {t}
        </button>
      ))}
    </div>
  );
}
