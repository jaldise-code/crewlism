// Starts one of the three web apps. They are built once with stand-in values, and this puts the real public
// settings in before the first request, so the same build runs at any address.
import { readFileSync, readdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const app = process.env.APP ?? "web";
const addresses = ["NEXT_PUBLIC_SUPABASE_URL", "NEXT_PUBLIC_API_URL", "NEXT_PUBLIC_APP_URL", "NEXT_PUBLIC_DOCS_URL"];
const optional = ["DEMO_AGENT_ID", "FIREBASE_API_KEY", "FIREBASE_PROJECT_ID", "FIREBASE_SENDER_ID", "FIREBASE_APP_ID", "FIREBASE_VAPID_KEY"].map((n) => `NEXT_PUBLIC_${n}`);

const problems = ["web", "admin", "developer-portal"].includes(app) ? [] : ["APP must be web, admin or developer-portal."];
const values = new Map();
for (const name of [...addresses, "NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY", ...optional]) {
  const value = (process.env[name] ?? "").trim().replace(/\/+$/, "");
  // These end up inside scripts and headers, so nothing that could end a piece of text is allowed.
  if (/[^\w.:/%=+-]/.test(value)) problems.push(`${name} has characters that aren't allowed.`);
  else if (addresses.includes(name) && !/^https?:\/\/[^/]+/.test(value)) problems.push(`${name} must be an address such as https://app.example.com.`);
  else if (!value && !optional.includes(name)) problems.push(`${name} is missing.`);
  const plain = name.toLowerCase().replaceAll("_", "-");
  values.set(addresses.includes(name) ? `https://${plain}.invalid` : `${plain}-stand-in`, value);
}
/** Only a key that is known to be public may reach a browser. Older projects have a signed "anon" key instead of a publishable one. */
function isPublic(key) {
  if (key.startsWith("sb_publishable_")) return true;
  try { return JSON.parse(Buffer.from(key.split(".")[1], "base64url")).role === "anon"; } catch { return false; }
}
const key = values.get("next-public-supabase-publishable-key-stand-in");
if (key && !isPublic(key)) problems.push("The publishable key isn't a public key. Browsers can read it, so use the one that starts with sb_publishable_, or the anon key.");
if (problems.length) {
  console.error(`Crewlism can't start:\n- ${problems.join("\n- ")}`);
  process.exit(1);
}

const pattern = new RegExp([...values.keys()].map((k) => k.replaceAll(".", "\\.")).join("|"), "g");
for (const entry of readdirSync(join(import.meta.dirname, "apps", app), { recursive: true, withFileTypes: true })) {
  if (!entry.isFile() || entry.parentPath.includes("node_modules") || !/\.(js|mjs|cjs|json|html|rsc|body|meta|xml|txt)$/.test(entry.name)) continue;
  const file = join(entry.parentPath, entry.name);
  const text = readFileSync(file, "utf8");
  const ready = text.replace(pattern, (found) => values.get(found));
  if (ready !== text) writeFileSync(file, ready);
}
await import(`./apps/${app}/server.js`);
