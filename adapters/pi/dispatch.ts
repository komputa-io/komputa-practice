/**
 * The Pi gate dispatcher's core: translate a Pi tool call into the gate
 * contract payload (gates/CONTRACT.md) and run the exact gate scripts listed
 * in gates/gates.json, in manifest order.
 *
 * This module imports nothing from Pi, so the extension entry (index.ts),
 * the test CLI (cli.ts) and plain Node all share it. Node 22.19+ runs it
 * with type stripping; keep the types erasable.
 */

import { spawn } from "node:child_process";
import { existsSync, readFileSync, realpathSync } from "node:fs";
import { homedir } from "node:os";
import { basename, dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

export interface ContractPayload {
	tool_name: string;
	tool_input: Record<string, unknown>;
	cwd?: string;
}

export type Verdict = { verdict: "pass" } | { verdict: "block"; reason: string };

/** How long one gate may take before it counts as failed (and fails closed). */
const GATE_TIMEOUT_MS = 20_000;

/** Load matching guard script filenames from gates/gates.json (single source of truth). */
export function guardsForTool(toolName: string, dir = gatesDir()): string[] {
	const manifestPath = join(dir, "gates.json");
	if (!existsSync(manifestPath)) {
		throw new Error(`gates.json not found at ${manifestPath}`);
	}
	const manifest = JSON.parse(readFileSync(manifestPath, "utf8")) as {
		PreToolUse?: { matcher?: string; hooks?: { command?: string }[] }[];
	};
	const scripts: string[] = [];
	for (const entry of manifest.PreToolUse ?? []) {
		const matcher = typeof entry?.matcher === "string" ? entry.matcher : "";
		if (!matcher) continue;
		const re = new RegExp(`^(?:${matcher})$`);
		if (!re.test(toolName)) continue;
		for (const h of entry.hooks ?? []) {
			if (typeof h?.command === "string") scripts.push(basename(h.command));
		}
	}
	return scripts;
}

/**
 * Pi's bash tool has no background flag. Only a single command that genuinely
 * detaches as a whole counts as background: no `;` / `&&` / `||` / newline
 * chains hiding a foreground command (e.g. `sleep 60; true &` or `nohup true; sleep 60`),
 * and trailing comments are stripped before checking trailing `&`.
 */
export function looksBackground(command: string): boolean {
	// Strip single-line comments outside quotes only conservatively: if there is a newline or ;/&&/||, not wholly background.
	const trimmed = command.trim();
	if (!trimmed || /[\n;]|\&\&|\|\|/.test(trimmed)) return false;
	const noComment = trimmed.replace(/\s+#.*$/, "").trim();
	if (/[^&]&$/.test(noComment)) return true;
	const first = noComment.split(/\s+/, 1)[0];
	return first === "nohup" || first === "setsid";
}

function asString(value: unknown): string | undefined {
	return typeof value === "string" ? value : undefined;
}

/**
 * Translate a Pi tool call into the contract payload, or return undefined
 * when no gate judges that tool. Fails closed (throws) when required input
 * fields have the wrong type instead of coercing them to "".
 */
export function translate(toolName: string, input: unknown, cwd?: string): ContractPayload | undefined {
	const ti = (input ?? {}) as Record<string, unknown>;
	let payload: ContractPayload | undefined;
	switch (toolName) {
		case "bash": {
			if (typeof ti.command !== "string") {
				throw new Error("bash input.command must be a string");
			}
			payload = {
				tool_name: "Bash",
				tool_input: { command: ti.command, run_in_background: looksBackground(ti.command) },
			};
			break;
		}
		case "bash_background": {
			if (typeof ti.command !== "string") {
				throw new Error("bash_background input.command must be a string");
			}
			payload = { tool_name: "Bash", tool_input: { command: ti.command, run_in_background: true } };
			break;
		}
		case "read": {
			payload = { tool_name: "Read", tool_input: { file_path: asString(ti.path) ?? ti.path } };
			break;
		}
		case "grep": {
			payload = { tool_name: "Grep", tool_input: { path: asString(ti.path) ?? ti.path, pattern: ti.pattern } };
			break;
		}
		case "write": {
			payload = { tool_name: "Write", tool_input: { file_path: asString(ti.path) ?? ti.path, content: ti.content } };
			break;
		}
		case "edit": {
			const path = asString(ti.path) ?? ti.path;
			if (Array.isArray(ti.edits)) {
				payload = {
					tool_name: "MultiEdit",
					tool_input: {
						file_path: path,
						edits: ti.edits.map((e) => {
							const edit = (e ?? {}) as Record<string, unknown>;
							return { old_string: edit.oldText, new_string: edit.newText };
						}),
					},
				};
			} else {
				payload = {
					tool_name: "Edit",
					tool_input: { file_path: path, old_string: ti.oldText, new_string: ti.newText },
				};
			}
			break;
		}
		default: {
			if (toolName.startsWith("mcp__claude-in-chrome__")) {
				payload = { tool_name: toolName, tool_input: ti };
				break;
			}
			return undefined;
		}
	}
	if (cwd) payload.cwd = cwd;
	return payload;
}

export function gatesDir(): string {
	if (process.env.KOMPUTA_GATES_DIR) return process.env.KOMPUTA_GATES_DIR;
	try {
		const here = dirname(realpathSync(fileURLToPath(import.meta.url)));
		const repoGates = join(here, "..", "..", "gates");
		if (existsSync(join(repoGates, "gates.json"))) return repoGates;
	} catch {
		// fall through to installed copies
	}
	return join(homedir(), ".claude", "hooks");
}

function pickBlockedLine(stderr: string): string {
	const lines = stderr
		.split(/\r?\n/)
		.map((l) => l.trim())
		.filter(Boolean);
	return lines.find((l) => l.startsWith("BLOCKED")) ?? lines[0] ?? "no message";
}

function runOneGate(path: string, payload: ContractPayload): Promise<Verdict> {
	return new Promise((resolve) => {
		const child = spawn("bash", [path], {
			env: { ...process.env, KOMPUTA_HARNESS: process.env.KOMPUTA_HARNESS ?? "pi" },
			stdio: ["pipe", "ignore", "pipe"],
			timeout: GATE_TIMEOUT_MS,
		});
		let stderr = "";
		child.stderr?.on("data", (chunk) => {
			stderr += chunk;
		});
		child.stdin.on("error", () => {});
		child.on("error", (err) => {
			resolve({ verdict: "block", reason: `BLOCKED [gates]: the gate ${path} could not start (${err.message}), so the call is refused.` });
		});
		child.on("close", (code, signal) => {
			const line = pickBlockedLine(stderr);
			if (signal) {
				resolve({ verdict: "block", reason: `BLOCKED [gates]: the gate ${path} did not finish (${signal}), so the call is refused. Check the gate.` });
			} else if (code === 0) {
				resolve({ verdict: "pass" });
			} else if (code === 2) {
				resolve({ verdict: "block", reason: line });
			} else {
				resolve({ verdict: "block", reason: `BLOCKED [gates]: the gate ${path} failed (exit ${code}: ${line}), so the call is refused. Check the gate.` });
			}
		});
		child.stdin.end(JSON.stringify(payload));
	});
}

/** Run every gate that judges this payload, in gates.json order, stopping at the first refusal. */
export async function runGates(payload: ContractPayload, dir = gatesDir()): Promise<Verdict> {
	for (const gate of guardsForTool(payload.tool_name, dir)) {
		const path = join(dir, gate);
		if (!existsSync(path)) {
			return { verdict: "block", reason: `BLOCKED [gates]: the gate ${path} is missing, so the call is refused. Set KOMPUTA_GATES_DIR.` };
		}
		const verdict = await runOneGate(path, payload);
		if (verdict.verdict === "block") return verdict;
	}
	return { verdict: "pass" };
}

export async function runGatesForPiTool(
	toolName: string,
	input: unknown,
	cwd?: string,
	dir?: string,
): Promise<Verdict | undefined> {
	try {
		const payload = translate(toolName, input, cwd);
		if (!payload) return undefined;
		return await runGates(payload, dir);
	} catch (err) {
		const message = err instanceof Error ? err.message : String(err);
		return { verdict: "block", reason: `BLOCKED [gates]: the gate dispatcher failed (${message}), so the call is refused. Check the adapter.` };
	}
}
