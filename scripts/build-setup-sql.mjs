// Concatenates supabase/migrations into supabase/setup.sql for pasting into the Supabase SQL editor.
import { readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const dir = "supabase/migrations";
const parts = ["-- PBSS School ERP · complete database setup (generated from supabase/migrations)", "-- Run once in the Supabase SQL editor of a NEW, empty project."];
for (const f of readdirSync(dir).filter((f) => f.endsWith(".sql")).sort()) {
  parts.push("", `-- ==== ${f} ====`, readFileSync(join(dir, f), "utf8"));
}
writeFileSync("supabase/setup.sql", parts.join("\n"));
console.log("wrote supabase/setup.sql");
