// Tests for background.ts: a command starts, the call returns at once, and the end reports its exit code and output.
import assert from "node:assert/strict";
import { mkdtempSync, rmSync, statSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, test } from "node:test";

import { endNotice, startBackground, TAIL_LINES } from "./background.ts";

const dir = mkdtempSync(join(tmpdir(), "pi-bg-test-"));
after(() => rmSync(dir, { recursive: true, force: true }));

const run = (command) =>
	new Promise((resolve, reject) => {
		const timer = setTimeout(() => reject(new Error(`timed out: ${command}`)), 5000);
		const started = Date.now();
		let returnedAfter;
		const job = startBackground(
			command,
			dir,
			(j, end) => {
				clearTimeout(timer);
				resolve({ job: j, end, returnedAfter });
			},
			join(dir, "logs"),
		);
		returnedAfter = Date.now() - started;
		assert.ok(job.pid > 0);
	});

test("the call returns before the command ends, and the end carries the exit code and output", async () => {
	const { job, end, returnedAfter } = await run("echo first; sleep 0.5; echo last >&2; exit 4");
	assert.ok(returnedAfter < 400, `returned after ${returnedAfter} ms`);
	assert.equal(end.code, 4);
	assert.equal(end.signal, null);
	assert.equal(end.tail, "first\nlast");
	assert.equal(statSync(job.log).mode & 0o777, 0o600);
	const notice = endNotice(job, end);
	assert.match(notice, /ended with exit code 4: echo first/);
	assert.match(notice, /first\nlast$/);
});

test(`the end keeps the last ${TAIL_LINES} lines, and says when there was no output`, async () => {
	const { end } = await run("seq 1 100");
	const lines = end.tail.split("\n");
	assert.equal(lines.length, TAIL_LINES);
	assert.equal(lines.at(-1), "100");
	const quiet = await run("true");
	assert.equal(quiet.end.code, 0);
	assert.match(endNotice(quiet.job, quiet.end), /printed nothing/);
});

test("a command ended by a signal says so", async () => {
	const { job, end } = await run("kill -TERM $$");
	assert.equal(end.signal, "SIGTERM");
	assert.match(endNotice(job, end), /was ended by SIGTERM/);
});

test("the command runs in the working directory it was given", async () => {
	const { end } = await run("pwd");
	assert.equal(end.tail, dir);
});
