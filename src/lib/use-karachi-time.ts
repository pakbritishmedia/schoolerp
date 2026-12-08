"use client";

import * as React from "react";
import { SCHOOL_TIMEZONE } from "./utils";

const noopSubscribe = () => () => {};

/**
 * Formats "now" in Asia/Karachi on the client only (null during server render),
 * so statically generated pages never show a stale build-time date.
 * Pass `tickMs` to re-render on an interval (e.g. a clock).
 */
export function useKarachiNow(options: Intl.DateTimeFormatOptions, locale = "en-GB", tickMs?: number): string | null {
  const key = JSON.stringify(options);
  const format = React.useMemo(() => new Intl.DateTimeFormat(locale, { timeZone: SCHOOL_TIMEZONE, ...JSON.parse(key) }), [key, locale]);
  const subscribe = React.useCallback(
    (cb: () => void) => {
      if (!tickMs) return noopSubscribe();
      const id = setInterval(cb, tickMs);
      return () => clearInterval(id);
    },
    [tickMs],
  );
  return React.useSyncExternalStore(
    subscribe,
    () => format.format(new Date()),
    () => null,
  );
}

/** Today's school date as YYYY-MM-DD (Asia/Karachi), or null on the server. */
export function useKarachiToday(): string | null {
  return useKarachiNow({ year: "numeric", month: "2-digit", day: "2-digit" }, "en-CA", 60_000);
}
