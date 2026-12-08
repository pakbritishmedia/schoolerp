import { EmptyState } from "./empty-state";

/**
 * Data table shell. Rows are supplied by the server once the backend is connected;
 * until then the table shows its empty state. On small screens it scrolls horizontally.
 */
export function DataTable({
  columns,
  rows = [],
  emptyTitle,
  emptyDescription,
  caption,
}: {
  columns: string[];
  rows?: React.ReactNode[][];
  emptyTitle: string;
  emptyDescription?: string;
  caption?: string;
}) {
  return (
    <div className="overflow-hidden rounded-xl border border-slate-200 bg-white shadow-sm">
      <div className="overflow-x-auto">
        <table className="min-w-full divide-y divide-slate-200 text-sm">
          {caption ? <caption className="sr-only">{caption}</caption> : null}
          <thead className="bg-navy-50/70">
            <tr>
              {columns.map((c) => (
                <th key={c} scope="col" className="whitespace-nowrap px-4 py-3 text-left text-xs font-semibold uppercase tracking-wide text-slate-500">
                  {c}
                </th>
              ))}
            </tr>
          </thead>
          <tbody className="divide-y divide-slate-100">
            {rows.map((r, i) => (
              <tr key={i} className="animate-fade-in transition-colors hover:bg-navy-50/60">
                {r.map((cell, j) => (
                  <td key={j} className="whitespace-nowrap px-4 py-3 text-ink">
                    {cell}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {rows.length === 0 ? <EmptyState title={emptyTitle} description={emptyDescription} /> : null}
    </div>
  );
}
