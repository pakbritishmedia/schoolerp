import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { Dashboard } from "@/components/dashboard/dashboard";
import { PORTALS, isPortalKey } from "@/config/portals";
import { getSessionUser } from "@/lib/auth/session";
import { isSupabaseConfigured } from "@/lib/supabase/env";

export async function generateMetadata({ params }: PageProps<"/[portal]">): Promise<Metadata> {
  const { portal } = await params;
  return { title: isPortalKey(portal) ? `${PORTALS[portal].shortName} dashboard` : "Dashboard" };
}

export default async function PortalDashboardPage({ params }: PageProps<"/[portal]">) {
  const { portal } = await params;
  if (!isPortalKey(portal)) notFound();
  const user = await getSessionUser();
  return <Dashboard portal={PORTALS[portal]} userName={user?.fullName} connected={isSupabaseConfigured} />;
}
