import { Lock } from "lucide-react";

export const OFFLINE_REASON = "Available once the database is connected";

/** Explains why a save/submit button is disabled in the preview build. */
export function OfflineHint({ className = "" }: { className?: string }) {
  return (
    <p className={`flex items-center gap-1.5 text-xs text-slate-500 ${className}`}>
      <Lock className="h-3.5 w-3.5" aria-hidden />
      {OFFLINE_REASON}. Nothing you enter here is stored.
    </p>
  );
}
