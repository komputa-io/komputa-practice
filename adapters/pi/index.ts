/**
 * komputa-gates: the Pi adapter for the komputa-practice gates and rules.
 *
 * Every Pi tool call the gates judge (bash, read, write, edit) is translated
 * into the gate contract payload (gates/CONTRACT.md) and piped through the
 * same gate scripts Claude Code runs, in the same order. A gate's exit 2
 * blocks the call with its BLOCKED line; any other failure blocks too, so a
 * gate that cannot start never waves a call through.
 *
 * It also expands the `@path` imports of the loaded context files
 * (imports.ts), as Claude Code does, so a global AGENTS.md that links to
 * ~/.claude/CLAUDE.md brings the working rules it imports; and it adds the
 * bash_background tool (background.ts), Claude Code's run_in_background on
 * Pi: the command's end comes back as a message.
 *
 * Install: add this directory to "extensions" in ~/.pi/agent/settings.json
 * (README.md). The gates are found next to the adapter (the repo's gates/)
 * or in KOMPUTA_GATES_DIR, falling back to ~/.claude/hooks.
 */

import { execFileSync } from "node:child_process";
import { readFileSync, realpathSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";
import { endNotice, startBackground } from "./background.ts";
import { budgetMessage, budgetStep, SESSION_CAP, WORKER_CAP } from "./budget.ts";
import { runGatesForPiTool } from "./dispatch.ts";
import { isSkip, matchScenario, nudgeText, type Rule } from "./nudge.ts";
import { expandImports, IMPORTS_SECTION, renderImports } from "./imports.ts";

function isWorker(): boolean | undefined {
	const id = process.env.HC_TERMINAL_ID;
	if (!id) return false;
	try {
		const me = JSON.parse(execFileSync("hc", ["get", id, "--json"], { encoding: "utf8", timeout: 5000 }));
		return me.template != null || me.parent != null;
	} catch {
		return undefined; // transient hc failure: do not cache permanently
	}
}

function loadNudgeRules(): Rule[] {
	try {
		return JSON.parse(readFileSync(join(dirname(realpathSync(fileURLToPath(import.meta.url))), "nudge-rules.json"), "utf8"));
	} catch {
		return [];
	}
}

export default function komputaGates(pi: ExtensionAPI) {
	pi.on("tool_call", async (event, ctx) => {
		const result = await runGatesForPiTool(event.toolName, event.input, ctx.cwd);
		if (result?.verdict === "block") {
			return { block: true, reason: result.reason };
		}
	});

	pi.registerTool({
		name: "bash_background",
		label: "Bash (background)",
		description:
			"Run a bash command in the background and return at once with its job id and log path. When the command ends, " +
			"its exit code and the last lines of its output arrive as a message: after your current tool calls, or as a new " +
			"turn when you are idle. Use it for a wait (CI, a deploy, merge-on-green, a long test run) and for a server, " +
			"in place of a foreground wait or a trailing &. Do not poll it: go on working, or end your turn.",
		parameters: Type.Object({
			command: Type.String({ description: "The bash command to run" }),
		}),
		async execute(_toolCallId, params, _signal, _onUpdate, ctx) {
			const job = startBackground(params.command, ctx.cwd, (ended, end) => {
				pi.sendMessage(
					{ customType: "komputa-bash-background", content: endNotice(ended, end), display: true },
					{ deliverAs: "steer", triggerTurn: true },
				);
			});
			return {
				content: [{ type: "text", text: `Started ${job.id} (pid ${job.pid}); its output goes to ${job.log}. A message tells you when it ends.` }],
				details: { id: job.id, pid: job.pid, log: job.log },
			};
		},
	});

	// The context budget: warn once each time the context crosses the cap. A worker is an hc terminal with a
	// template or a parent, as gates/block-foreground-wait.sh tests it.
	let above = false;
	let worker: boolean | undefined;
	pi.on("turn_end", (_event, ctx) => {
		const tokens = ctx.getContextUsage()?.tokens ?? null;
		if (worker === undefined) worker = isWorker();
		const isW = worker === true;
		const k = Number(isW ? process.env.WATCH_WORKER_CTX_K : process.env.WATCH_CTX_K);
		const cap = k > 0 ? k * 1000 : isW ? WORKER_CAP : SESSION_CAP;
		const step = budgetStep(above, tokens, cap);
		above = step.above;
		if (step.warn && tokens !== null) {
			pi.sendMessage(
				{ customType: "komputa-context-budget", content: budgetMessage(isW, tokens, cap, process.env.HC_TERMINAL_ID), display: true },
				{ deliverAs: "steer", triggerTurn: isW },
			);
		}
	});

	// The prompt nudge (nudge.ts): advice, never a block, once for each scenario. It fails open: no rules file, no nudge.
	const rules = loadNudgeRules();
	const nudged = new Set<string>();
	let silenced = false;
	pi.on("input", (event, ctx) => {
		if (event.source !== "interactive" || !isSkip(event.text) || silenced || nudged.size === 0) return { action: "continue" };
		silenced = true;
		ctx.ui.notify("Playbook nudges are off for this session.", "info");
		return { action: "handled" };
	});
	pi.on("before_agent_start", (event) => {
		if (silenced || event.messageType !== "user") return;
		const rule = matchScenario(event.prompt ?? "", rules, nudged);
		if (!rule) return;
		nudged.add(rule.id);
		return { message: { customType: "komputa-nudge", content: nudgeText(rule), display: true } };
	});

	// On every agent start, as the context files do, so compaction cannot drop it.
	pi.on("before_agent_start", (event) => {
		const options = event.systemPromptOptions;
		const text = renderImports(expandImports(options.contextFiles));
		if (text) options.sections[IMPORTS_SECTION] = text;
		else delete options.sections[IMPORTS_SECTION];
	});
}
