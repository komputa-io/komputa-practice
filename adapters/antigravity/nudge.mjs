#!/usr/bin/env node
/**
 * Antigravity PreInvocation playbook nudge hook.
 *
 * Matches the user's latest prompt against process/playbooks.toml's generated
 * nudge-rules.json (once per scenario per conversation, silenced on "skip").
 * Advice only: any error returns {} and never blocks execution.
 */

import { mkdirSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

export function loadRules() {
  const here = dirname(realpathSync(fileURLToPath(import.meta.url)));
  const file = join(here, "..", "pi", "nudge-rules.json");
  return JSON.parse(readFileSync(file, "utf8"));
}

const SKIP_RE = /^\s*(?:skip|no nudges?|stop nudg(?:ing|es))\s*[.!]?\s*$/i;

function wordCount(text) {
  return text.trim().split(/\s+/).filter(Boolean).length;
}

export function matchRule(prompt, rules, seen) {
  const trimmed = String(prompt ?? "").trim();
  if (!trimmed || trimmed.startsWith("/") || trimmed.startsWith("[")) return null;
  if (wordCount(trimmed) < 4) return null;
  const lower = trimmed.toLowerCase();
  for (const r of rules) {
    if (seen.has(r.id)) continue;
    for (const trig of r.triggers ?? []) {
      const escaped = trig.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
      if (new RegExp(`(?<![a-z0-9])${escaped}(?![a-z0-9])`).test(lower)) {
        return r;
      }
    }
  }
  return null;
}

export function nudgeStep(input, rules, state) {
  const prompt = String(input?.lastUserInput ?? "").trim();
  const next = {
    seen: Array.isArray(state?.seen) ? [...state.seen] : [],
    silenced: Boolean(state?.silenced),
    lastPrompt: state?.lastPrompt ?? "",
  };
  if (!prompt || prompt === next.lastPrompt) return { state: next, output: {} };
  next.lastPrompt = prompt;
  if (SKIP_RE.test(prompt) && next.seen.length > 0 && !next.silenced) {
    next.silenced = true;
    return {
      state: next,
      output: {
        injectSteps: [
          {
            systemMessage: {
              systemMessage: "",
              metadata: { user_markdown: "Playbook nudges are off for this conversation." },
            },
          },
        ],
      },
    };
  }
  if (next.silenced) return { state: next, output: {} };
  const rule = matchRule(prompt, rules, new Set(next.seen));
  if (!rule) return { state: next, output: {} };
  next.seen.push(rule.id);
  const skills = Array.isArray(rule.skills) && rule.skills.length > 0 ? rule.skills.join(", ") : "none";
  const msg = [
    `Playbook: ${rule.title} (Tier ${rule.tier})`,
    rule.done_check ? `Check before starting: ${rule.done_check}` : "",
    `Skills: ${skills}`,
    `Guide: https://docs.komputa.io/guides/playbooks/${rule.id}`,
  ]
    .filter(Boolean)
    .join("\n");
  return {
    state: next,
    output: {
      injectSteps: [
        {
          systemMessage: {
            systemMessage: msg,
            metadata: { user_markdown: `**Komputa Playbook — ${rule.title} (Tier ${rule.tier})**\n${rule.done_check || ""}` },
          },
        },
      ],
    },
  };
}

if (process.argv[1] && resolve(process.argv[1]) === resolve(fileURLToPath(import.meta.url))) {
  try {
    const input = JSON.parse(readFileSync(0, "utf8"));
    const convId = typeof input?.conversationId === "string" && input.conversationId ? input.conversationId : "";
    if (!convId) {
      process.stdout.write("{}");
      process.exit(0);
    }
    const uid = process.getuid?.() ?? "u";
    const baseDir = process.env.XDG_RUNTIME_DIR || tmpdir();
    const stateDir = join(baseDir, `komputa-nudge-${uid}`);
    mkdirSync(stateDir, { recursive: true, mode: 0o700 });
    const stateFile = join(stateDir, `${convId.replace(/[^A-Za-z0-9_-]/g, "_")}.json`);
    let state = { seen: [], silenced: false, lastPrompt: "" };
    try {
      state = JSON.parse(readFileSync(stateFile, "utf8"));
    } catch {}
    const { state: next, output } = nudgeStep(input, loadRules(), state);
    writeFileSync(stateFile, JSON.stringify(next), { mode: 0o600 });
    process.stdout.write(JSON.stringify(output));
  } catch {
    process.stdout.write("{}");
  }
}
