/** Re-mounts on every navigation inside a portal, so each screen eases in. */
export default function PortalTemplate({ children }: { children: React.ReactNode }) {
  return <div className="animate-fade-up">{children}</div>;
}
