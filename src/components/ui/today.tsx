"use client";

import { useKarachiNow } from "@/lib/use-karachi-time";

/** Today's date in Asia/Karachi, rendered on the client so static pages never show a stale date. */
export function Today() {
  const text = useKarachiNow({ weekday: "long", day: "numeric", month: "long", year: "numeric" }, "en-GB", 60_000);
  return <span>{text ?? " "}</span>;
}
