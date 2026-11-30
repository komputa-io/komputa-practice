import { defineConfig } from "blume";
import { cloudflare, node } from "blume/deploy";

export default defineConfig({
  title: "Komputa Practice",
  description:
    "How Komputa engineers software with governed AI coding agents: the quality funnel, the life of a program, the working rules, the guards, and the evidence behind each rule.",
  content: {
    // .site/ is built by scripts/docs-prepare.mjs from site/, imported repo
    // files, and generated reference pages. Nothing else is published:
    // not docs/handoffs/, not .audit/.
    root: ".site",
  },
  // The Komputa brand v1. public/brand/README.md says where the files come from.
  logo: { image: "/brand/komputa-icon.svg", text: "Komputa Practice" },
  theme: {
    accent: { light: "#C2410C", dark: "#FF5A1F" },
    background: { light: "#F4F3EF", dark: "#111111" },
    fonts: {
      display: { name: "Outfit", weights: [600, 700, 800] },
      body: "inter",
      mono: "jetbrains-mono",
    },
  },
  navigation: {
    // The way to engage Komputa from every page.
    cta: { label: "Work with Komputa", href: "https://komputa.io" },
    // 4 clean top-level tabs; Conventions live under Reference. docs:smoke checks each tab root.
    tabs: [
      { label: "Get started", path: "/start", icon: "rocket" },
      { label: "Guides", path: "/guides", icon: "map" },
      { label: "Explanation", path: "/explanation", icon: "lightbulb" },
      { label: "Reference", path: "/reference", icon: "book-open" },
    ],
  },
  agents: {
    llmsTxt: {
      details:
        "Search these docs before you invent a guard, rule, skill, playbook, or template question of Komputa Practice.",
    },
    mcp: {
      enabled: true,
      instructions:
        "Search these docs before you invent a script, guard, or rule of Komputa Practice. The Guards page (/reference/guards) lists every PreToolUse guard; Enforcement matrix (/reference/enforcement) maps each rule to its check; Skills (/reference/skills) and Template questions (/reference/template-questions) list every skill and template answer.",
    },
  },
  // Legacy routes redirected permanently so bookmarks and external links never 404.
  redirects: [
    { from: "/reference/scripts", to: "/reference/guards", status: 301 },
    { from: "/reference/hooks", to: "/reference/guards", status: 301 },
    { from: "/reference/gates", to: "/reference/guards", status: 301 },
    { from: "/reference/versioning", to: "/reference/conventions/versioning", status: 301 },
    { from: "/reference/forge-vocabulary", to: "/reference/conventions/forge-vocabulary", status: 301 },
    { from: "/conventions", to: "/reference/conventions", status: 301 },
    { from: "/conventions/branch-names", to: "/reference/conventions/branch-names", status: 301 },
    { from: "/conventions/commits-and-pull-requests", to: "/reference/conventions/commits-and-pull-requests", status: 301 },
    { from: "/conventions/files-and-tests", to: "/reference/conventions/files-and-tests", status: 301 },
    { from: "/conventions/forge-vocabulary", to: "/reference/conventions/forge-vocabulary", status: 301 },
    { from: "/conventions/issues", to: "/reference/conventions/issues", status: 301 },
    { from: "/conventions/tiers-and-reports", to: "/reference/conventions/tiers-and-reports", status: 301 },
    { from: "/conventions/versioning", to: "/reference/conventions/versioning", status: 301 },
    { from: "/start/set-up-pi", to: "/start/set-up", status: 301 },
    { from: "/start/set-up-claude-code", to: "/start/set-up", status: 301 },
    { from: "/guides/deploy", to: "/guides/configure", status: 301 },
    { from: "/guides/design-by-interview", to: "/guides/start-your-own-project", status: 301 },
    { from: "/guides/tutorial-tip-splitter", to: "/guides/tutorial-habit-tracker", status: 301 },
    { from: "/explanation/sitrep-live", to: "/guides/operator-inbox", status: 301 },
    { from: "/explanation/running-services", to: "/guides/overnight", status: 301 },
    { from: "/explanation/the-watcher", to: "/guides/overnight", status: 301 },
  ],
  ai: { openInChat: false },
  // DOCS_TARGET=cloudflare builds the Worker that .github/workflows/docs-deploy.yml deploys to
  // docs.komputa.io. Every other build, docs:smoke's included, is the Node server.
  deployment:
    process.env.DOCS_TARGET === "cloudflare"
      ? cloudflare({ site: process.env.DOCS_SITE_URL ?? "https://docs.komputa.io" })
      : node({ site: process.env.DOCS_SITE_URL ?? "http://localhost:4321" }),
});
