import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { Dashboard } from "@/components/dashboard/dashboard";
import { PORTALS, isPortalKey } from "@/config/portals";

export async function generateMetadata({ params }: PageProps<"/[portal]">): Promise<Metadata> {
  const { portal } = await params;
  return { title: isPortalKey(portal) ? `${PORTALS[portal].shortName} dashboard` : "Dashboard" };
}

export default async function PortalDashboardPage({ params }: PageProps<"/[portal]">) {
  const { portal } = await params;
  if (!isPortalKey(portal)) notFound();
  return <Dashboard portal={PORTALS[portal]} />;
}
