/**
 * The context budget of rules/leadonly-rules.md, for a Pi session. Pure: the
 * state is one boolean, whether the context is above the cap.
 */

export const WORKER_CAP = 300_000;
export const SESSION_CAP = 250_000;

/** `warn` is true only on the step that crosses the cap. A fall below it (a compaction) re-arms it. */
export function budgetStep(above: boolean, tokens: number | null, cap: number): { above: boolean; warn: boolean } {
	if (tokens === null) return { above, warn: false };
	const now = tokens > cap;
	return { above: now, warn: now && !above };
}

export function budgetMessage(worker: boolean, tokens: number, cap: number, terminal?: string): string {
	const head = `Context budget: your context is ${tokens} tokens, past the ${cap} cap.`;
	return worker
		? `${head} Finish your current unit, report PARTIAL with what is left, and stop. A fresh worker continues from your report.`
		: terminal
			? `${head} At the next quiet point, write a handoff, tell the operator where it is, then run: watcher/practice-watch handover <the handoff file> ${terminal} --apply . That starts the fresh session and takes this one off the watch.`
			: `${head} Write a handoff at the next quiet point. A fresh session continues from it.`;
}
