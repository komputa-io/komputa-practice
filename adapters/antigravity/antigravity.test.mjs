import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { after, test } from "node:test";
import { fileURLToPath } from "node:url";

import { evaluatePreToolUse, guardsForTool, translateAntigravity } from "./dispatch.mjs";
import { nudgeStep } from "./nudge.mjs";
import { evaluateStop } from "./stop-check.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const gates = join(here, "..", "..", "gates");
const tmp = mkdtempSync(join(tmpdir(), "agy-adapter-test-"));
after(() => rmSync(tmp, { recursive: true, force: true }));

test("translateAntigravity maps CLI and IDE tool names into gates/CONTRACT.md payloads", () => {
  const cmd = translateAntigravity({
    conversationId: "c1",
    cwd: "/repo",
    toolCall: { name: "run_command", args: { CommandLine: "git status", IsDaemon: false } },
  });
  assert.deepEqual(cmd, {
    tool_name: "Bash",
    tool_input: { command: "git status", run_in_background: false },
    cwd: "/repo",
    session_id: "c1",
  });

  const rd = translateAntigravity({ toolCall: { name: "read_file", args: { Path: "/repo/.env" } } });
  assert.equal(rd.tool_name, "Read");
  assert.equal(rd.tool_input.file_path, "/repo/.env");

  const wr = translateAntigravity({ toolCall: { name: "write_to_file", args: { TargetFile: "/a.ts", CodeContent: "x" } } });
  assert.equal(wr.tool_name, "Write");
  assert.equal(wr.tool_input.file_path, "/a.ts");
  assert.equal(wr.tool_input.content, "x");

  const ed = translateAntigravity({
    toolCall: { name: "edit_file", args: { Path: "/a.ts", Target: "old", Replacement: "new" } },
  });
  assert.equal(ed.tool_name, "Edit");
  assert.equal(ed.tool_input.new_string, "new");

  const grep = translateAntigravity({ toolCall: { name: "grep_search", args: { SearchPath: ".env", Query: "KEY" } } });
  assert.equal(grep.tool_name, "Grep");
  assert.equal(grep.tool_input.path, ".env");

  assert.equal(translateAntigravity({ toolCall: { name: "update_steps", args: {} } }), undefined);
});

test("evaluatePreToolUse blocks dangerous git & secret writes and fails closed on bad input", async () => {
  const blockedGit = await evaluatePreToolUse(
    { toolCall: { name: "run_command", args: { CommandLine: "git push --force origin main" } } },
    gates,
  );
  assert.equal(blockedGit.decision, "deny");
  assert.match(blockedGit.reason, /BLOCKED/);

  const okGit = await evaluatePreToolUse(
    { toolCall: { name: "run_command", args: { CommandLine: "git status" } } },
    gates,
  );
  assert.equal(okGit.decision, "allow");

  const fakeGh = "gh" + "p_abcdefghijklmnopqrstuvwxyz0123456789";
  const blockedSecret = await evaluatePreToolUse(
    { toolCall: { name: "write_file", args: { Path: "/repo/a.txt", Content: `token=${fakeGh}` } } },
    gates,
  );
  assert.equal(blockedSecret.decision, "deny");

  const badType = await evaluatePreToolUse(
    { toolCall: { name: "run_command", args: { CommandLine: 42 } } },
    gates,
  );
  assert.equal(badType.decision, "deny");
});

test("guardsForTool reads directly from gates/gates.json", () => {
  const bashGuards = guardsForTool("Bash", gates);
  assert.ok(bashGuards.includes("block-dangerous-git.sh"));
  assert.ok(bashGuards.includes("block-destructive-delete.sh"));
  const writeGuards = guardsForTool("Write", gates);
  assert.ok(writeGuards.includes("block-secret-write.sh"));
});

test("nudgeStep nudges once per scenario, omits metadata map, and silences on skip", () => {
  const rules = [{ id: "refactor", title: "Refactor", tier: 1, triggers: ["refactor"], done_check: "What pins it?", skills: ["house-architecture"] }];
  const s1 = nudgeStep({ lastUserInput: "please refactor this payment module cleanly" }, rules, {});
  assert.equal(s1.output.injectSteps?.length, 1);
  assert.match(s1.output.injectSteps[0].systemMessage.systemMessage, /Refactor/);
  assert.equal("metadata" in s1.output.injectSteps[0].systemMessage, false);
  // Same prompt does not double-nudge
  const s2 = nudgeStep({ lastUserInput: "please refactor this payment module cleanly" }, rules, s1.state);
  assert.deepEqual(s2.output, {});
  // "skip" turns nudges off without a metadata map
  const s3 = nudgeStep({ lastUserInput: "skip" }, rules, s2.state);
  assert.equal(s3.state.silenced, true);
  assert.match(s3.output.injectSteps[0].systemMessage.systemMessage, /off/i);
  assert.equal("metadata" in s3.output.injectSteps[0].systemMessage, false);
});

test("evaluateStop is opt-in, respects continuationActive, and prompts once on dirty repo with gate.sh", () => {
  const repo = join(tmp, "repo");
  mkdirSync(join(repo, "scripts"), { recursive: true });
  writeFileSync(join(repo, "scripts", "gate.sh"), "#!/bin/sh\n");
  execFileSync("git", ["-C", repo, "init", "-q", "-b", "main"]);
  writeFileSync(join(repo, "dirty.txt"), "hello\n");

  const base = { cwd: repo, terminationReason: "NO_TOOL_CALL", fullyIdle: true, continuationActive: false };
  assert.equal(evaluateStop(base, {}).decision, "stop");
  assert.equal(evaluateStop(base, { KOMPUTA_STOP_CHECK: "1" }).decision, "continue");
  assert.equal(evaluateStop({ ...base, continuationActive: true }, { KOMPUTA_STOP_CHECK: "1" }).decision, "stop");
});
