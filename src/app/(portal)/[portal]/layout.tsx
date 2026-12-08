import { notFound } from "next/navigation";
import { AppShell } from "@/components/layout/app-shell";
import type { NavGroup } from "@/components/layout/nav-types";
import { BackendNotice } from "@/components/ui/backend-notice";
import { MODULES } from "@/config/modules";
import { PORTALS, PORTAL_KEYS, isPortalKey } from "@/config/portals";
import { requirePortal } from "@/lib/auth/session";
import { isSupabaseConfigured } from "@/lib/supabase/env";

export const dynamicParams = false;

export function generateStaticParams() {
  return PORTAL_KEYS.map((portal) => ({ portal }));
}

export default async function PortalLayout({ children, params }: LayoutProps<"/[portal]">) {
  const { portal } = await params;
  if (!isPortalKey(portal)) notFound();
  const user = await requirePortal(portal);
  const def = PORTALS[portal];

  const groups: NavGroup[] = def.nav.map((section) => ({
    title: section.title,
    items: section.items
      .map((slug) => MODULES[slug])
      .filter(Boolean)
      .map((m) => ({ slug: m.slug, label: m.navLabel ?? m.title, icon: m.icon })),
  }));

  return (
    <AppShell
      portal={portal}
      portalName={def.name}
      roleLabel={def.roleLabel}
      userName={user?.fullName ?? "Preview user"}
      connected={isSupabaseConfigured}
      groups={groups}
      notice={isSupabaseConfigured ? undefined : <BackendNotice />}
    >
      {children}
    </AppShell>
  );
}
