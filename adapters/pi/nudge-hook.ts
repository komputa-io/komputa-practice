/**
 * The Claude Code UserPromptSubmit hook behind gates/nudge-prompt.sh: the prompt JSON on stdin, the nudge (nudge.ts) as
 * JSON on stdout. The state of a session is kept in a UID-scoped runtime folder (`0o700`).
 * Advice only: any failure prints nothing and exits 0.
 */
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { hookStep, type NudgeState } from "./nudge.ts";

try {
	const input = JSON.parse(readFileSync(0, "utf8"));
	const sessionId = typeof input?.session_id === "string" && input.session_id.trim() ? input.session_id.trim() : "";
	if (!sessionId) process.exit(0);
	const rules = JSON.parse(readFileSync(join(dirname(fileURLToPath(import.meta.url)), "nudge-rules.json"), "utf8"));
	const uid = process.getuid?.() ?? "u";
	const dir = join(process.env.XDG_RUNTIME_DIR || tmpdir(), `komputa-nudge-${uid}`);
	const file = join(dir, `${sessionId.replace(/[^A-Za-z0-9_-]/g, "_")}.json`);
	let state: NudgeState = { seen: [], silenced: false };
	try {
		state = JSON.parse(readFileSync(file, "utf8"));
	} catch {}
	const step = hookStep(String(input.prompt ?? ""), rules, state);
	mkdirSync(dir, { recursive: true, mode: 0o700 });
	writeFileSync(file, JSON.stringify(step.state), { mode: 0o600 });
	if (step.out) process.stdout.write(JSON.stringify(step.out));
} catch {}
