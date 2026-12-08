import "server-only";
import { cache } from "react";
import { redirect } from "next/navigation";
import type { PortalKey } from "@/config/portals";
import { isSupabaseConfigured } from "@/lib/supabase/env";
import { createClient } from "@/lib/supabase/server";

export interface SessionUser {
  id: string;
  email: string | null;
  fullName: string;
  roles: { key: string; name: string; portal: PortalKey; campusId: string }[];
  isSuperAdmin: boolean;
}

/** Server-verified user (getUser hits Supabase Auth; never trust getSession on the server). Null in preview mode. */
export const getSessionUser = cache(async (): Promise<SessionUser | null> => {
  if (!isSupabaseConfigured) return null;
  const supabase = await createClient();
  const { data } = await supabase.auth.getUser();
  if (!data.user) return null;
  const [{ data: profile }, { data: roles }] = await Promise.all([
    supabase.from("profiles").select("full_name, is_active").eq("id", data.user.id).single(),
    supabase.from("user_roles").select("campus_id, roles(key, name, portal)").eq("user_id", data.user.id),
  ]);
  if (!profile?.is_active) return null;
  const mapped = (roles ?? []).flatMap((r) => {
    const role = Array.isArray(r.roles) ? r.roles[0] : r.roles;
    return role ? [{ key: role.key as string, name: role.name as string, portal: role.portal as PortalKey, campusId: r.campus_id as string }] : [];
  });
  return {
    id: data.user.id,
    email: data.user.email ?? null,
    fullName: profile.full_name || data.user.email || "User",
    roles: mapped,
    isSuperAdmin: mapped.some((r) => r.key === "super_admin"),
  };
});

export function portalsFor(user: SessionUser): PortalKey[] {
  if (user.isSuperAdmin) return ["super-admin", "principal", "admin", "teacher", "accounts", "parent", "student"];
  return [...new Set(user.roles.map((r) => r.portal))];
}

export function homePortal(user: SessionUser): PortalKey | null {
  const order: PortalKey[] = ["super-admin", "principal", "admin", "accounts", "teacher", "parent", "student"];
  const mine = portalsFor(user);
  return order.find((p) => mine.includes(p)) ?? null;
}

/** Guards a portal: preview mode passes through; otherwise the user must hold a role for that portal. */
export async function requirePortal(portal: PortalKey): Promise<SessionUser | null> {
  if (!isSupabaseConfigured) return null;
  const user = await getSessionUser();
  if (!user) redirect("/login");
  if (!portalsFor(user).includes(portal)) {
    const home = homePortal(user);
    redirect(home ? `/${home}` : "/login?error=no-role");
  }
  return user;
}
