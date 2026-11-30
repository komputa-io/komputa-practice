/**
 * The prompt nudge: when a prompt looks like one of the process scenarios of process/playbooks.toml, one short
 * message tells the operator and the agent which playbook fits. Pure: the rules come from nudge-rules.json, which
 * `scripts/playbooks.py nudge` writes, and the state is a Set of the scenarios already nudged.
 * It is advice. It never blocks a prompt, and it speaks once for each scenario in a session.
 */

export type Rule = { id: string; title: string; tier: number; triggers: string[]; done_check: string; skills: string[] };

const DOCS = "https://docs.komputa.io/guides/playbooks";
const MIN_WORDS = 4;

const normalise = (text: string) => text.toLowerCase().replace(/[’‘]/g, "'").replace(/\s+/g, " ");
const escape = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

/** A prompt that a person typed: not a command, not a skill, not a message from a tool or another agent, not a one-liner. */
export function isHumanPrompt(text: string): boolean {
	const t = text.trim();
	return !t.startsWith("/") && !t.startsWith("[") && !t.startsWith("<") && t.split(/\s+/).length >= MIN_WORDS;
}

/** The scenario with the most triggers in the prompt (the first in the file on a tie), or undefined. */
export function matchScenario(text: string, rules: Rule[], seen: ReadonlySet<string>): Rule | undefined {
	if (!isHumanPrompt(text)) return undefined;
	const t = normalise(text);
	let best: { rule: Rule; hits: number } | undefined;
	for (const rule of rules) {
		if (seen.has(rule.id)) continue;
		const hits = rule.triggers.filter((w) => new RegExp(`(^|[^a-z0-9])${escape(w)}($|[^a-z0-9])`).test(t)).length;
		if (hits > (best?.hits ?? 0)) best = { rule, hits };
	}
	return best?.rule;
}

export function nudgeText(rule: Rule): string {
	const how = rule.tier === 1 ? "Tier 1: stay in this session, no pstack." : `Tier ${rule.tier}: write the short plan with its acceptance checks first.`;
	const skills = rule.skills.length ? ` Skills: ${rule.skills.join(", ")}.` : "";
	const check = rule.done_check ? ` Before you start: ${rule.done_check}` : "";
	return `Playbook: ${rule.title}. ${how}${check}${skills} ${DOCS}/${rule.id} Say "skip" to stop these.`;
}

export const isSkip = (text: string) => text.trim().toLowerCase() === "skip";

export type NudgeState = { seen: string[]; silenced: boolean };

/** One Claude Code UserPromptSubmit step: the hook's JSON answer (or null for no output) and the state to keep for the session. */
export function hookStep(prompt: string, rules: Rule[], state: NudgeState): { out: object | null; state: NudgeState } {
	if (state.silenced) return { out: null, state };
	if (isSkip(prompt) && state.seen.length > 0) {
		return { out: { decision: "block", reason: "Playbook nudges are off for this session." }, state: { ...state, silenced: true } };
	}
	const rule = matchScenario(prompt, rules, new Set(state.seen));
	if (!rule) return { out: null, state };
	const text = nudgeText(rule);
	return {
		out: { systemMessage: text, hookSpecificOutput: { hookEventName: "UserPromptSubmit", additionalContext: text } },
		state: { ...state, seen: [...state.seen, rule.id] },
	};
}
