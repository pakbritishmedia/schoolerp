import { Info } from "lucide-react";

export function BackendNotice() {
  return (
    <div role="status" className="flex items-start gap-2 border-b border-gold-300 bg-gold-100 px-4 py-2 text-xs text-navy-800 sm:items-center sm:px-6">
      <Info className="mt-0.5 h-4 w-4 shrink-0 text-gold-700 sm:mt-0" aria-hidden />
      <p>
        <strong className="font-semibold">Preview build.</strong> The database is not connected yet, so lists and figures are empty and
        saving is disabled. No sample data is shown.
      </p>
    </div>
  );
}
