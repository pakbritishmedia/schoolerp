"use client";

import { useKarachiNow } from "@/lib/use-karachi-time";

function partOfDay(hour: number) {
  if (hour < 5) return "Good evening";
  if (hour < 12) return "Good morning";
  if (hour < 17) return "Good afternoon";
  return "Good evening";
}

/** Time-of-day greeting in Asia/Karachi (client only, so static pages never show a stale greeting). */
export function Greeting({ name }: { name?: string }) {
  const hour = useKarachiNow({ hour: "numeric", hourCycle: "h23" }, "en-GB", 60_000);
  const first = name ? name.split(" ")[0] : "welcome to PBSS";
  return (
    <>
      {hour === null ? "Welcome" : partOfDay(Number(hour))}, <span className="text-gold-300">{first}</span>
    </>
  );
}

/** Live clock in Asia/Karachi. */
export function LiveClock() {
  const time = useKarachiNow({ hour: "2-digit", minute: "2-digit", second: "2-digit", hour12: true }, "en-GB", 1000);
  return <span className="tabular">{time ?? "--:--:--"}</span>;
}
