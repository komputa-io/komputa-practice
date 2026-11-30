// Tests for budget.ts: the warning fires once for each crossing of the cap, with the text of the session's kind.
import assert from "node:assert/strict";
import { test } from "node:test";

import { budgetMessage, budgetStep, SESSION_CAP, WORKER_CAP } from "./budget.ts";

test("a crossing warns once, staying above is silent, a fall re-arms it, null changes nothing", () => {
	let s = { above: false, warn: false };
	const run = (tokens) => (s = budgetStep(s.above, tokens, 100));
	assert.equal(run(90).warn, false);
	assert.equal(run(101).warn, true);
	assert.equal(run(150).warn, false);
	assert.deepEqual(run(null), { above: true, warn: false });
	assert.equal(run(40).warn, false);
	assert.equal(run(101).warn, true);
});

test("each kind has its cap and the rule's words", () => {
	assert.equal(WORKER_CAP, 300_000);
	assert.equal(SESSION_CAP, 250_000);
	assert.match(budgetMessage(true, 310_000, WORKER_CAP), /report PARTIAL with what is left, and stop/);
	assert.match(budgetMessage(false, 260_000, SESSION_CAP), /handoff at the next quiet point/);
});

test("a lead inside Herdr is told the handover command; outside it keeps the short text", () => {
	assert.match(budgetMessage(false, 260_000, SESSION_CAP, "t9"), /practice-watch handover <the handoff file> t9 --apply/);
	assert.doesNotMatch(budgetMessage(false, 260_000, SESSION_CAP), /handover/);
});
