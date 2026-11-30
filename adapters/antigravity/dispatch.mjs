#!/usr/bin/env node
/**
 * Antigravity PreToolUse dispatcher for Komputa Practice guards.
 *
 * Reads Antigravity's camelCase PreToolUse JSON payload on stdin, translates
 * CLI/IDE/2.0 tool calls into the shared guard contract (gates/CONTRACT.md),
 * runs every matching guard listed in gates/gates.json, and writes an
 * Antigravity PreToolUse decision JSON object to stdout:
 *   {"decision":"allow"}  or  {"decision":"deny","reason":"BLOCKED ..."}
 *
 * Fail-closed: malformed JSON, missing guards, timeouts, or unexpected exit
 * codes always return {"decision":"deny", ...}.
 */

import { spawn } from "node:child_process";
import { existsSync, readFileSync, realpathSync } from "node:fs";
import { homedir } from "node:os";
import { basename, dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

export const GATE_TIMEOUT_MS = 20_000;

export function gatesDir(env = process.env) {
  if (env.KOMPUTA_GATES_DIR) return env.KOMPUTA_GATES_DIR;
  try {
    const here = dirname(realpathSync(fileURLToPath(import.meta.url)));
    const repoGates = join(here, "..", "..", "gates");
    if (existsSync(join(repoGates, "gates.json"))) return repoGates;
  } catch {
    // fall through
  }
  return join(homedir(), ".claude", "hooks");
}

/** Load matching guard filenames for a contract tool_name from gates/gates.json. */
export function guardsForTool(toolName, dir = gatesDir()) {
  const manifestPath = join(dir, "gates.json");
  if (!existsSync(manifestPath)) {
    throw new Error(`gates.json not found at ${manifestPath}`);
  }
  const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
  const entries = Array.isArray(manifest?.PreToolUse) ? manifest.PreToolUse : [];
  const scripts = [];
  for (const entry of entries) {
    const matcher = typeof entry?.matcher === "string" ? entry.matcher : "";
    if (!matcher) continue;
    const re = new RegExp(`^(?:${matcher})$`);
    if (!re.test(toolName)) continue;
    for (const h of entry.hooks ?? []) {
      if (typeof h?.command === "string") {
        scripts.push(basename(h.command));
      }
    }
  }
  return scripts;
}

/** Translate an Antigravity PreToolUse payload into a gates/CONTRACT.md payload. */
export function translateAntigravity(input) {
  if (!input || typeof input !== "object" || Array.isArray(input)) {
    throw new Error("PreToolUse input must be a JSON object");
  }
  const tc = input.toolCall;
  if (!tc || typeof tc !== "object" || Array.isArray(tc)) {
    throw new Error("missing toolCall object");
  }
  const name = typeof tc.name === "string" ? tc.name : "";
  const args = tc.args && typeof tc.args === "object" && !Array.isArray(tc.args) ? tc.args : {};
  const cwd = typeof input.cwd === "string" ? input.cwd : undefined;
  let payload;

  switch (name) {
    case "run_command": {
      if (typeof args.CommandLine !== "string") {
        throw new Error("run_command args.CommandLine must be a string");
      }
      payload = {
        tool_name: "Bash",
        tool_input: {
          command: args.CommandLine,
          run_in_background: args.IsDaemon === true,
        },
      };
      break;
    }
    case "read_file":
    case "view_file": {
      const filePath = args.Path ?? args.AbsolutePath;
      payload = { tool_name: "Read", tool_input: { file_path: filePath } };
      break;
    }
    case "write_file":
    case "write_to_file": {
      const filePath = args.Path ?? args.TargetFile;
      const content = args.Content ?? args.CodeContent;
      payload = { tool_name: "Write", tool_input: { file_path: filePath, content } };
      break;
    }
    case "edit_file":
    case "replace_file_content": {
      const filePath = args.Path ?? args.TargetFile;
      const oldStr = args.Target ?? args.TargetContent;
      const newStr = args.Replacement ?? args.ReplacementContent;
      payload = {
        tool_name: "Edit",
        tool_input: { file_path: filePath, old_string: oldStr, new_string: newStr },
      };
      break;
    }
    case "multi_replace_file_content": {
      const chunks = Array.isArray(args.ReplacementChunks) ? args.ReplacementChunks : [];
      payload = {
        tool_name: "MultiEdit",
        tool_input: {
          file_path: args.TargetFile,
          edits: chunks.map((c) => ({
            old_string: c?.TargetContent,
            new_string: c?.ReplacementContent,
          })),
        },
      };
      break;
    }
    case "grep_search": {
      payload = {
        tool_name: "Grep",
        tool_input: { path: args.SearchPath, pattern: args.Query },
      };
      break;
    }
    default: {
      if (name.startsWith("browser_")) {
        payload = { tool_name: `mcp__claude-in-chrome__${name}`, tool_input: args };
      } else {
        return undefined;
      }
    }
  }
  if (cwd) payload.cwd = cwd;
  if (typeof input.conversationId === "string") payload.session_id = input.conversationId;
  if (typeof input.transcriptPath === "string") payload.transcript_path = input.transcriptPath;
  return payload;
}

function pickBlockedLine(stderr) {
  const lines = stderr
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter(Boolean);
  return lines.find((l) => l.startsWith("BLOCKED")) ?? lines[0] ?? "no message";
}

function runOneGuard(scriptPath, payload) {
  return new Promise((done) => {
    const child = spawn("bash", [scriptPath], {
      env: { ...process.env, KOMPUTA_HARNESS: process.env.KOMPUTA_HARNESS ?? "antigravity" },
      stdio: ["pipe", "ignore", "pipe"],
      timeout: GATE_TIMEOUT_MS,
    });
    let stderr = "";
    child.stderr?.on("data", (chunk) => {
      stderr += chunk;
    });
    child.stdin.on("error", () => {});
    child.on("error", (err) => {
      done({
        decision: "deny",
        reason: `BLOCKED [guards]: ${scriptPath} could not start (${err.message}); failing closed.`,
      });
    });
    child.on("close", (code, signal) => {
      const line = pickBlockedLine(stderr);
      if (signal) {
        done({
          decision: "deny",
          reason: `BLOCKED [guards]: ${scriptPath} timed out or stopped (${signal}); failing closed.`,
        });
      } else if (code === 0) {
        done({ decision: "allow" });
      } else if (code === 2) {
        done({ decision: "deny", reason: line });
      } else {
        done({
          decision: "deny",
          reason: `BLOCKED [guards]: ${scriptPath} failed (exit ${code}: ${line}); failing closed.`,
        });
      }
    });
    child.stdin.end(JSON.stringify(payload));
  });
}

export async function evaluatePreToolUse(input, dir = gatesDir()) {
  try {
    const payload = translateAntigravity(input);
    if (!payload) return { decision: "allow" };
    const scripts = guardsForTool(payload.tool_name, dir);
    for (const script of scripts) {
      const fullPath = join(dir, script);
      if (!existsSync(fullPath)) {
        return {
          decision: "deny",
          reason: `BLOCKED [guards]: missing guard ${fullPath}; set KOMPUTA_GATES_DIR.`,
        };
      }
      const res = await runOneGuard(fullPath, payload);
      if (res.decision === "deny") return res;
    }
    return { decision: "allow" };
  } catch (err) {
    const msg = err instanceof Error ? err.message : String(err);
    return {
      decision: "deny",
      reason: `BLOCKED [guards]: Antigravity guard dispatcher failed (${msg}); failing closed.`,
    };
  }
}

if (process.argv[1] && resolve(process.argv[1]) === resolve(fileURLToPath(import.meta.url))) {
  let raw = "";
  process.stdin.setEncoding("utf8");
  process.stdin.on("data", (chunk) => {
    raw += chunk;
  });
  process.stdin.on("end", async () => {
    let parsed;
    try {
      parsed = JSON.parse(raw);
    } catch {
      process.stdout.write(
        JSON.stringify({
          decision: "deny",
          reason: "BLOCKED [guards]: PreToolUse payload is not valid JSON; failing closed.",
        }),
      );
      return;
    }
    const verdict = await evaluatePreToolUse(parsed);
    process.stdout.write(JSON.stringify(verdict));
  });
}
