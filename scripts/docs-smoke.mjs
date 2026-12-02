import { spawn } from "node:child_process";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { createServer } from "node:net";
import { join } from "node:path";
import { setTimeout as sleep } from "node:timers/promises";

const CLIENT = "dist/client";
const ENTRY = "dist/server/entry.mjs";
const PAGE = { title: "The life of a program", route: "/explanation/life-of-a-program" };
// Each tab path and redirect in blume.config.ts. Blume serves no page at a tab root by itself.
const CONFIG_TEXT = readFileSync("blume.config.ts", "utf8");
const TAB_ROOTS = [...CONFIG_TEXT.matchAll(/\{ label: "[^"]+", path: "([^"]+)"/g)].map(
  (match) => match[1],
);
const REDIRECTS = [...CONFIG_TEXT.matchAll(/\{ from: "([^"]+)", to: "([^"]+)", status: (\d+) \}/g)].map(
  (match) => ({ from: match[1], to: match[2], status: Number(match[3]) }),
);

if (!existsSync(ENTRY)) {
  console.error(`docs:smoke: ${ENTRY} is missing; run npm run docs:build first`);
  process.exit(1);
}

const port = await new Promise((resolve, reject) => {
  const probe = createServer();
  probe.once("error", reject);
  probe.listen(0, "127.0.0.1", () => {
    const { port } = probe.address();
    probe.close(() => resolve(port));
  });
});
const base = `http://127.0.0.1:${port}`;

const server = spawn(process.execPath, [ENTRY], {
  env: { ...process.env, HOST: "127.0.0.1", PORT: String(port) },
  stdio: ["ignore", "ignore", "inherit"],
});
let exited = false;
server.once("exit", () => {
  exited = true;
});

async function waitForServer() {
  for (let tries = 0; tries < 100 && !exited; tries++) {
    const response = await fetch(`${base}/llms.txt`).catch(() => undefined);
    if (response?.ok) return true;
    await sleep(100);
  }
  return false;
}

async function searchDocs(query) {
  const response = await fetch(`${base}/mcp`, {
    method: "POST",
    headers: { "content-type": "application/json", accept: "application/json, text/event-stream" },
    body: JSON.stringify({
      jsonrpc: "2.0",
      id: 1,
      method: "tools/call",
      params: { name: "search_docs", arguments: { query } },
    }),
  });
  const body = await response.text();
  const json = response.headers.get("content-type")?.includes("text/event-stream")
    ? body.split("\n").find((line) => line.startsWith("data:")).slice(5)
    : body;
  return JSON.parse(JSON.parse(json).result.content[0].text);
}

function htmlFiles(dir) {
  return readdirSync(dir, { withFileTypes: true, recursive: true })
    .filter((entry) => entry.isFile() && entry.name.endsWith(".html"))
    .map((entry) => join(entry.parentPath, entry.name));
}

const checks = [
  [`server answers on ${base}`, waitForServer],
  [
    `/llms.txt lists ${PAGE.route}`,
    async () => (await (await fetch(`${base}/llms.txt`)).text()).includes(`${PAGE.route})`),
  ],
  [
    `${PAGE.route}.md is served as text/markdown`,
    async () => {
      const response = await fetch(`${base}${PAGE.route}.md`);
      return response.ok && response.headers.get("content-type")?.startsWith("text/markdown");
    },
  ],
  [
    `MCP search_docs for "${PAGE.title}" returns ${PAGE.route}`,
    async () => (await searchDocs(PAGE.title)).some((hit) => hit.route === PAGE.route),
  ],
  [
    `each tab root (${TAB_ROOTS.join(", ")}) returns a page, not a 404`,
    async () => {
      let allOk = TAB_ROOTS.length > 0;
      for (const route of TAB_ROOTS) {
        const response = await fetch(`${base}${route}`);
        console.log(`  ${route}: ${response.status}`);
        if (!response.ok) allOk = false;
      }
      return allOk;
    },
  ],
  [
    "every local image link in the built pages names a built file",
    async () => {
      const links = htmlFiles(CLIENT).flatMap((file) =>
        [...readFileSync(file, "utf8").matchAll(/<img[^>]*\ssrc="(\/[^"?#]+)"/g)].map((match) => match[1]),
      );
      const missing = links.filter((src) => !existsSync(join(CLIENT, decodeURIComponent(src))));
      for (const src of missing) console.log(`  missing: ${src}`);
      console.log(`  ${links.length} image link(s) checked`);
      return links.length > 0 && missing.length === 0;
    },
  ],
  [
    `every redirect (${REDIRECTS.length}) returns its status and targets a 200 page`,
    async () => {
      let allOk = REDIRECTS.length > 0;
      for (const { from, to, status } of REDIRECTS) {
        const res = await fetch(`${base}${from}`, { redirect: "manual" });
        const loc = res.headers.get("location") ?? "";
        const target = await fetch(`${base}${to}`);
        if (res.status !== status || !loc.endsWith(to) || !target.ok) {
          console.log(`  FAIL ${from} -> ${to}: got ${res.status} (loc=${loc}), target=${target.status}`);
          allOk = false;
        }
      }
      console.log(`  ${REDIRECTS.length} redirect(s) checked`);
      return allOk;
    },
  ],
  [
    "every internal page link in built HTML resolves without 404",
    async () => {
      const seen = new Set();
      for (const file of htmlFiles(CLIENT)) {
        for (const match of readFileSync(file, "utf8").matchAll(/href="(\/[^"?#]*)"/g)) {
          const path = match[1];
          if (
            path.startsWith("/_astro/")
            || path.startsWith("/brand/")
            || path.startsWith("/figures/")
            || path.endsWith(".png")
            || path.endsWith(".svg")
            || path.endsWith(".ico")
            || path.endsWith(".css")
            || path.endsWith(".js")
            || path.endsWith(".xml")
          ) {
            continue;
          }
          seen.add(path);
        }
      }
      const broken = [];
      for (const route of [...seen].sort()) {
        const res = await fetch(`${base}${route}`);
        if (!res.ok) broken.push(`${route} (${res.status})`);
      }
      for (const item of broken) console.log(`  broken: ${item}`);
      console.log(`  ${seen.size} internal route(s) checked`);
      return seen.size > 0 && broken.length === 0;
    },
  ],
  [
    "Brand v2 wordmark, monogram, and security headers are emitted",
    async () => {
      const home = await (await fetch(`${base}/`)).text();
      const hasBrand =
        home.includes("komputa-wordmark")
        && home.includes("/brand/k-mark-dark.svg")
        && home.includes("/brand/k-mark-light.svg");
      const hasValidFonts =
        home.includes('as="font"')
        && !/font-weight\s*:\s*\d+\.\.\d+/.test(home);
      const headersPath = join(CLIENT, "_headers");
      if (!existsSync(headersPath)) {
        console.log(`  missing: ${headersPath}`);
        return false;
      }
      const headers = readFileSync(headersPath, "utf8");
      const required = [
        "Content-Security-Policy:",
        "X-Content-Type-Options: nosniff",
        "Referrer-Policy: strict-origin-when-cross-origin",
        "Permissions-Policy:",
        "Cross-Origin-Opener-Policy: same-origin",
        "Strict-Transport-Security: max-age=31536000",
      ];
      const missing = required.filter((line) => !headers.includes(line));
      const cspLine = headers.split("\n").find((l) => l.includes("Content-Security-Policy:") && l.includes("script-src")) ?? "";
      const scriptSrc = /script-src ([^;]+)/.exec(cspLine)?.[1] ?? "";
      const strictScriptCsp = scriptSrc.includes("'sha256-") && !scriptSrc.includes("'unsafe-inline'");
      if (!hasBrand) console.log("  missing Brand v2 wordmark/monogram in homepage HTML");
      if (!hasValidFonts) console.log("  missing font preloads or invalid font-weight range in homepage HTML");
      for (const m of missing) console.log(`  missing header: ${m}`);
      if (!strictScriptCsp) console.log(`  unexpected script-src: ${scriptSrc}`);
      return hasBrand && hasValidFonts && missing.length === 0 && strictScriptCsp;
    },
  ],
];

let failed = 0;
for (const [name, check] of checks) {
  let ok = false;
  try {
    ok = Boolean(await check());
  } catch (error) {
    console.log(`  ${error.message}`);
  }
  console.log(`${ok ? "ok  " : "FAIL"} ${name}`);
  if (!ok) failed++;
  if (exited) break;
}

server.kill();
process.exit(failed ? 1 : 0);
