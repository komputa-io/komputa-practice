#!/usr/bin/env bash
# Tests for scripts/last-reply.mjs (Antigravity, Claude Code, and Pi transcript tail + redaction).
set -Eeuo pipefail
shopt -s inherit_errexit

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(cd -- "$here/../.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/last-reply-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT

node --input-type=module - "$root/scripts/last-reply.mjs" "$tmp" <<'EOF'
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import path from "node:path";

const [modPath, tmp] = process.argv.slice(2);
const { cleanReply, lastReplyIn, readLastReply } = await import(modPath);

// 1. Redaction strips tokens, PEM blocks, URL passwords, and denylist items
const fakeKey = "sk-" + "ant-api03-1234567890abcdef";
const cleaned = cleanReply(
  `Use ${fakeKey} and https://u:pass@host/db for ZanzibarCo`,
  ["zanzibarco"],
  200,
);
assert.doesNotMatch(cleaned, /sk-ant-/);
assert.doesNotMatch(cleaned, /u:pass@/);
assert.doesNotMatch(cleaned, /zanzibarco/i);
assert.match(cleaned, /\[redacted\]/);
assert.match(cleaned, /\[private\]/);

// 2. Claude Code / Pi format
const claudeTail = [
  JSON.stringify({ type: "user", message: { content: "hi" } }),
  JSON.stringify({ type: "assistant", timestamp: "2026-11-29T10:00:00Z", message: { content: [{ type: "text", text: "Should I deploy?" }] } }),
].join("\n");
assert.equal(lastReplyIn(claudeTail)?.text, "Should I deploy?");

// 3. Antigravity transcript format
const agyDir = path.join(tmp, ".gemini", "antigravity-cli", "brain", "conv-123", ".system_generated", "logs");
mkdirSync(agyDir, { recursive: true });
writeFileSync(
  path.join(agyDir, "transcript.jsonl"),
  JSON.stringify({ role: "model", timestamp: "2026-11-29T11:00:00Z", parts: [{ text: "Ready for approval." }] }) + "\n",
);
const agyReply = readLastReply("conv-123", { home: tmp, env: {}, denylistFile: path.join(tmp, "none") });
assert.equal(agyReply?.text, "Ready for approval.");

// 4. Path traversal rejected
assert.equal(readLastReply("../etc/passwd", { home: tmp, env: {} }), null);

console.log("ok    last-reply.mjs (all assertions passed)");
EOF
