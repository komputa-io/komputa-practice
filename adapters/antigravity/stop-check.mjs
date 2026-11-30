#!/usr/bin/env node
/**
 * Opt-in Antigravity Stop hook for Komputa Practice.
 *
 * When KOMPUTA_STOP_CHECK=1 is enabled, checks whether the workspace has a
 * repo gate (scripts/gate.sh) and uncommitted edits when the agent finishes
 * normally (NO_TOOL_CALL, fullyIdle, continuationActive === false). Asks the
 * agent once to run verification before stopping; never loops because
 * continuationActive === true allows stop immediately.
 */

import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

export function evaluateStop(input, env = process.env) {
  if (env.KOMPUTA_STOP_CHECK !== "1") return { decision: "stop" };
  if (!input || typeof input !== "object") return { decision: "stop" };
  if (input.continuationActive === true) return { decision: "stop" };
  if (input.terminationReason !== "NO_TOOL_CALL") return { decision: "stop" };
  if (input.fullyIdle === false) return { decision: "stop" };
  const cwd = typeof input.cwd === "string" ? input.cwd : "";
  if (!cwd || !existsSync(join(cwd, "scripts", "gate.sh"))) return { decision: "stop" };
  try {
    const status = execFileSync("git", ["-C", cwd, "status", "--porcelain"], {
      encoding: "utf8",
      timeout: 3000,
    }).trim();
    if (!status) return { decision: "stop" };
    return {
      decision: "continue",
      reason:
        "Uncommitted changes detected in a repo with scripts/gate.sh. Verify your change with scripts/gate.sh --fast (or confirm your last run covers these edits) before stopping.",
    };
  } catch {
    return { decision: "stop" };
  }
}

if (process.argv[1] && resolve(process.argv[1]) === resolve(fileURLToPath(import.meta.url))) {
  try {
    const input = JSON.parse(readFileSync(0, "utf8"));
    process.stdout.write(JSON.stringify(evaluateStop(input)));
  } catch {
    process.stdout.write(JSON.stringify({ decision: "stop" }));
  }
}
