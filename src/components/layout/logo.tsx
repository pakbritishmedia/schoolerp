import Image from "next/image";

export function Logo({ className = "", light = false, size = 40 }: { className?: string; light?: boolean; size?: number }) {
  return (
    <div className={`flex items-center gap-2.5 ${className}`}>
      <span className={`flex shrink-0 items-center justify-center rounded-xl ${light ? "bg-white p-1 shadow-sm" : ""}`}>
        <Image src="/brand/emblem.png" alt="Pak British Schooling System emblem" width={size} height={size} priority />
      </span>
      <span className="leading-tight">
        <span className={`block text-sm font-extrabold tracking-wide ${light ? "text-white" : "text-brand-600"}`}>PAK BRITISH</span>
        <span className={`block text-[11px] font-medium italic ${light ? "text-navy-100" : "text-navy-700"}`}>Schooling System</span>
      </span>
    </div>
  );
}
