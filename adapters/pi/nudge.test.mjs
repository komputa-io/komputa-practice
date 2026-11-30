// Tests for nudge.ts: which prompts get a playbook, which are left alone, and once for each scenario.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { hookStep, isSkip, matchScenario, nudgeText } from "./nudge.ts";

const rules = JSON.parse(readFileSync(new URL("./nudge-rules.json", import.meta.url), "utf8"));
const pick = (text, seen = new Set()) => matchScenario(text, rules, seen)?.id;

// Prompts from real sessions, shortened. [prompt, the scenario, or undefined for none].
const REAL = [
	["I've just realised the caption on the image looks like it's been crushed in height, can you redesign the layout", "ui-change"],
	["Continue the work from the handoff at docs/handoffs/x.md. Read it first. This session is on the practice watch.", undefined],
	["can you fix the path so that I can run herdr from the command line", undefined],
	["the login is broken again and users see a crash on the second click", "bug-fix"],
	["we need a new app to track my gym sessions, start from scratch", "new-app"],
	["add support for exporting the calendar as a PDF, it is a new feature", "new-feature"],
	["can you refactor the parser and clean up the helpers", "refactor"],
	["how does the watcher decide a session is idle", "investigation"],
	["I am going to bed, leave it running and run until done", "unattended"],
	["the buildspec fails on the helm step of the pipeline", "delivery"],
	["that's wrong, you forgot the tier again", "correction"],
	["catch me up on where we are", "resume"],
	["tell me what happened overnight", "resume"],
	["give me a sitrep on active runs", "resume"],
	["check the official documentation for the grok api - don't guess.", undefined],
	["whats the full command line for pi install", undefined],
	["Yes, this sounds like a really exciting way. Let's do a test, hitting the cap, to prove it works.", undefined],
	["[practice-watch] This session has been idle for 34 minutes, on the watch for unattended work", undefined],
	["/skill:design-review the new home screen layout", undefined],
	["sounds good, let's carry on here.", undefined],
	["fix the bug", undefined],
	["Oh they will take a few days, just build the local version and we can catch-up when they merge.", undefined],
];

test("real prompts get the right playbook, or none", () => {
	for (const [text, want] of REAL) assert.equal(pick(text), want, text);
});

test("a scenario speaks once", () => {
	const seen = new Set();
	const first = matchScenario("the login is broken and users see a crash", rules, seen);
	seen.add(first.id);
	assert.equal(matchScenario("it is broken again with another crash", rules, seen), undefined);
});

test("the text names the tier, the check question, the page and the way out", () => {
	const rule = rules.find((r) => r.id === "bug-fix");
	const text = nudgeText(rule);
	assert.match(text, /Tier 1: stay in this session, no pstack/);
	assert.match(text, /Before you start: What does the failing case do now/);
	assert.match(text, /docs\.komputa\.io\/guides\/playbooks\/bug-fix/);
	assert.match(text, /Say "skip"/);
	assert.match(nudgeText(rules.find((r) => r.id === "new-feature")), /Tier 2: write the short plan/);
});

test("skip is the word alone", () => {
	assert.equal(isSkip(" Skip "), true);
	assert.equal(isSkip("skip the tests"), false);
});

test("the Claude Code step nudges once, then skip blocks the prompt and silences the session", () => {
	let state = { seen: [], silenced: false };
	const step = (text) => ({ ...hookStep(text, rules, state), prompt: text });
	let r = step("the login is broken and users see a crash");
	assert.match(r.out.hookSpecificOutput.additionalContext, /Fix a bug/);
	state = r.state;
	assert.equal(step("it is broken again with another crash").out, null);
	r = step("skip");
	assert.equal(r.out.decision, "block");
	state = r.state;
	assert.equal(step("we need a new app, start from scratch").out, null);
});
