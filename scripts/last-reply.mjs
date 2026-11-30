#!/usr/bin/env node
// Reads the newest assistant reply of a session (Antigravity, Claude Code, or Pi)
// and redacts secrets + scrub-denylist items before it leaves the terminal.
//   node scripts/last-reply.mjs <session-id> [--max-chars N]
// Exit 0: prints the redacted reply (or empty if none found). 2: bad arguments.
import { closeSync, fstatSync, openSync, readdirSync, readFileSync, readSync, statSync } from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

export const REPLY_CHARS = 2000;
const TAIL_BYTES = 512 * 1024;
const MARK = "[redacted]";

const SECRET_SHAPES = [
  /(?<![A-Za-z\d])sk-ant-[\w-]{10,}/g,
  /(?<![A-Za-z\d])sk-(?:proj-|svcacct-|admin-)?[\w-]{20,}/g,
  /\bgh[pousr]_[A-Za-z\d]{20,}/g,
  /\bgithub_pat_\w{20,}/g,
  /\bglpat-[\w-]{16,}/g,
  /\bA[KS]IA[\dA-Z]{16}\b/g,
  /\bAIza[\w-]{30,}/g,
  /\bxox[abprs]-[A-Za-z\d-]{10,}/g,
  /\b[srp]k_live_[A-Za-z\d]{16,}/g,
  /\bwhsec_[A-Za-z\d]{16,}/g,
  /\bnpm_[A-Za-z\d]{30,}/g,
  /\beyJ[\w-]{6,}\.eyJ[\w-]{6,}\.[\w-]{3,}/g,
];
const LABELLED = [
  /(\bBearer\s+)[\w.~+/=-]{16,}/g,
  /(\bBasic\s+)[A-Za-z\d+/]{8,}={0,2}/g,
  /(AccountKey=)[A-Za-z\d+/=]{20,}/g,
  /(SharedAccessKey=)[^;\s"']+/g,
];
const URL_CREDS = /\b([a-z][a-z\d+.-]*:\/\/[^\s/:@"'`]+:)([^\s/@"'`]+)(@)/gi;
const PEM_BLOCK = /-----BEGIN [A-Z ]*PRIVATE KEY(?: BLOCK)?-----[\s\S]*?-----END [A-Z ]*PRIVATE KEY(?: BLOCK)?-----/g;
const KEY_VAL = /(\b(?:password|passwd|secret|token|api[_-]?key|access[_-]?key)["']?\s*[:=]\s*["']?)([^\s"'&,;]+)/gi;

export function redactText(text) {
  let out = text.replaceAll(PEM_BLOCK, MARK).replaceAll(URL_CREDS, `$1${MARK}$3`);
  for (const re of SECRET_SHAPES) out = out.replaceAll(re, MARK);
  for (const re of LABELLED) out = out.replaceAll(re, `$1${MARK}`);
  out = out.replaceAll(KEY_VAL, (whole, head, val) =>
    val.length < 4 || /^(?:true|false|null|none|undefined|\$|\[|<)/i.test(val) ? whole : `${head}${MARK}`,
  );
  return out;
}

const escapeRegExp = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

export function denylistItems(text) {
  return text
    .split(/\r?\n/)
    .map((l) => l.replace(/#.*/, "").trim())
    .filter(Boolean);
}

export function cleanReply(text, denylist = [], maxChars = REPLY_CHARS) {
  let out = redactText(text);
  for (const item of denylist) out = out.replace(new RegExp(escapeRegExp(item), "gi"), "[private]");
  return out.length > maxChars ? `…${out.slice(-(maxChars - 1))}` : out;
}

/** Extract the newest assistant text reply from a Claude, Pi, or Antigravity JSONL transcript tail. */
export function lastReplyIn(tail) {
  const lines = tail.split("\n");
  for (let i = lines.length - 1; i >= 0; i--) {
    const raw = lines[i]?.trim();
    if (!raw) continue;
    let rec;
    try {
      rec = JSON.parse(raw);
    } catch {
      continue;
    }
    // Claude Code / Pi format
    const isAssistant = rec?.type === "assistant" || (rec?.type === "message" && rec?.message?.role === "assistant");
    if (isAssistant && Array.isArray(rec?.message?.content)) {
      const texts = rec.message.content.flatMap((b) =>
        b?.type === "text" && typeof b.text === "string" && b.text.trim() ? [b.text] : [],
      );
      if (texts.length > 0) {
        const at = typeof rec.timestamp === "string" ? Date.parse(rec.timestamp) : NaN;
        return { text: texts.join("\n\n"), at: Number.isFinite(at) ? at : 0 };
      }
    }
    // Antigravity transcript format (role: "model" / "assistant" with text or parts)
    if (rec?.role === "model" || rec?.role === "assistant") {
      if (typeof rec.text === "string" && rec.text.trim()) {
        const at = typeof rec.timestamp === "string" ? Date.parse(rec.timestamp) : Number(rec.timestamp) || 0;
        return { text: rec.text, at: Number.isFinite(at) ? at : 0 };
      }
      if (Array.isArray(rec.parts)) {
        const texts = rec.parts.flatMap((p) => (typeof p?.text === "string" && p.text.trim() ? [p.text] : []));
        if (texts.length > 0) {
          const at = typeof rec.timestamp === "string" ? Date.parse(rec.timestamp) : Number(rec.timestamp) || 0;
          return { text: texts.join("\n\n"), at: Number.isFinite(at) ? at : 0 };
        }
      }
    }
  }
  return null;
}

const namesIn = (dir) => {
  try {
    return readdirSync(dir);
  } catch {
    return [];
  }
};

const existsFile = (file) => {
  try {
    return statSync(file).isFile();
  } catch {
    return false;
  }
};

export function findTranscript(sessionId, env = process.env, home = os.homedir()) {
  if (!sessionId || /[/\\]/.test(sessionId) || sessionId.includes("..")) return null;
  // 1. Antigravity CLI / Desktop brain transcripts
  for (const agyDir of [
    env.AGY_DATA_DIR?.trim(),
    path.join(home, ".gemini", "antigravity-cli"),
    path.join(home, ".gemini", "antigravity"),
  ].filter(Boolean)) {
    const file = path.join(agyDir, "brain", sessionId, ".system_generated", "logs", "transcript.jsonl");
    if (existsFile(file)) return file;
  }
  // 2. Claude Code projects
  const claudeProjects = path.join(env.CLAUDE_CONFIG_DIR?.trim() || path.join(home, ".claude"), "projects");
  for (const dir of namesIn(claudeProjects)) {
    const file = path.join(claudeProjects, dir, `${sessionId}.jsonl`);
    if (existsFile(file)) return file;
  }
  // 3. Pi sessions
  const piSessions = path.join(env.PI_CODING_AGENT_DIR?.trim() || path.join(home, ".pi", "agent"), "sessions");
  for (const dir of namesIn(piSessions)) {
    const match = namesIn(path.join(piSessions, dir)).find((n) => n.endsWith(`_${sessionId}.jsonl`));
    if (match) return path.join(piSessions, dir, match);
  }
  return null;
}

export function readLastReply(sessionId, opts = {}) {
  const file = findTranscript(sessionId, opts.env, opts.home);
  if (!file) return null;
  const fd = openSync(file, "r");
  try {
    const { size } = fstatSync(fd);
    const length = Math.min(size, TAIL_BYTES);
    const buf = Buffer.alloc(length);
    readSync(fd, buf, 0, length, size - length);
    const reply = lastReplyIn(buf.toString("utf8"));
    if (!reply) return null;
    const denyFile =
      opts.denylistFile ??
      process.env.SCRUB_DENYLIST?.trim() ??
      path.join(opts.home || os.homedir(), ".config", "komputa", "public-denylist.txt");
    let deny = [];
    try {
      deny = denylistItems(readFileSync(denyFile, "utf8"));
    } catch {
      deny = [];
    }
    return { ...reply, text: cleanReply(reply.text, deny, opts.maxChars ?? REPLY_CHARS) };
  } finally {
    closeSync(fd);
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === path.resolve(fileURLToPath(import.meta.url))) {
  const args = process.argv.slice(2);
  let sessionId = "";
  let maxChars = REPLY_CHARS;
  for (let i = 0; i < args.length; i++) {
    if (args[i] === "--max-chars" && args[i + 1]) {
      maxChars = Number(args[++i]);
    } else if (!args[i].startsWith("-") && !sessionId) {
      sessionId = args[i];
    } else {
      console.error("usage: last-reply.mjs <session-id> [--max-chars N]");
      process.exit(2);
    }
  }
  if (!sessionId || !Number.isInteger(maxChars) || maxChars < 16) {
    console.error("usage: last-reply.mjs <session-id> [--max-chars N]");
    process.exit(2);
  }
  const reply = readLastReply(sessionId, { maxChars });
  if (reply?.text) process.stdout.write(`${reply.text}\n`);
}
