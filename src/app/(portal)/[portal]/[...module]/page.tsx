import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { ModuleScreen } from "@/components/modules/module-screen";
import { getModule } from "@/config/modules";
import { PORTAL_KEYS, isPortalKey, portalModuleSlugs } from "@/config/portals";

export const dynamicParams = false;

export function generateStaticParams() {
  return PORTAL_KEYS.flatMap((portal) =>
    portalModuleSlugs(portal)
      .filter((slug) => getModule(slug))
      .map((slug) => ({ portal, module: slug.split("/") })),
  );
}

export async function generateMetadata({ params }: PageProps<"/[portal]/[...module]">): Promise<Metadata> {
  const { module } = await params;
  return { title: getModule(module.join("/"))?.title ?? "Not found" };
}

export default async function ModulePage({ params }: PageProps<"/[portal]/[...module]">) {
  const { portal, module } = await params;
  const slug = module.join("/");
  const def = getModule(slug);
  // A portal only exposes the modules its role is allowed to use.
  if (!isPortalKey(portal) || !def || !portalModuleSlugs(portal).includes(slug)) notFound();
  return <ModuleScreen portal={portal} module={def} />;
}
