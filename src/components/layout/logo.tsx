export function Logo({ className = "", light = false }: { className?: string; light?: boolean }) {
  return (
    <div className={`flex items-center gap-2.5 ${className}`}>
      <span className="flex h-9 w-9 items-center justify-center rounded-lg bg-brand-600 text-sm font-bold tracking-tight text-white ring-2 ring-gold-500">
        PB
      </span>
      <span className="leading-tight">
        <span className={`block text-sm font-semibold ${light ? "text-white" : "text-navy-700"}`}>Pak British</span>
        <span className={`block text-[11px] ${light ? "text-navy-200" : "text-slate-500"}`}>Schooling System</span>
      </span>
    </div>
  );
}
