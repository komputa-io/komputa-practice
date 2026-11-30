/**
 * Background commands for Pi, as Claude Code's `run_in_background`: start a
 * command, return at once, and learn its exit code and output when it ends.
 * Pi's bash tool has no such mode, and a command ended with `&` detaches with
 * no word back. The extension (index.ts) registers the `bash_background`
 * tool on this module and posts the end notice into the session.
 *
 * A job runs `bash -c <command>` in its own process group, with its output
 * (stdout and stderr) in a log file, and outlives the Pi session that started
 * it, as a process that a finished bash command left in the background does.
 * Its end is noticed only while that session's Pi process lives.
 *
 * It imports nothing from Pi, so the test runs it with plain Node.
 */

import { spawn } from "node:child_process";
import { closeSync, fstatSync, mkdirSync, openSync, readdirSync, readSync, statSync, unlinkSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

export const TAIL_LINES = 40;
const TAIL_BYTES = 8_000;
const MAX_LOG_AGE_MS = 7 * 24 * 60 * 60 * 1000;

export interface BackgroundJob {
	id: string;
	command: string;
	pid: number | undefined;
	log: string;
}

export interface JobEnd {
	code: number | null;
	signal: NodeJS.Signals | null;
	tail: string;
}

let counter = 0;

/** The last lines of a log, reading at most TAIL_BYTES from the end so huge logs never OOM. */
export function logTail(log: string): string {
	let fd: number;
	try {
		fd = openSync(log, "r");
	} catch {
		return "";
	}
	try {
		const { size } = fstatSync(fd);
		if (size === 0) return "";
		const length = Math.min(size, TAIL_BYTES);
		const buf = Buffer.alloc(length);
		readSync(fd, buf, 0, length, size - length);
		return buf.toString("utf8").trimEnd().split("\n").slice(-TAIL_LINES).join("\n");
	} catch {
		return "";
	} finally {
		closeSync(fd);
	}
}

function pruneOldLogs(logDir: string): void {
	try {
		const cutoff = Date.now() - MAX_LOG_AGE_MS;
		for (const name of readdirSync(logDir)) {
			if (!name.endsWith(".log")) continue;
			const full = join(logDir, name);
			try {
				if (statSync(full).mtimeMs < cutoff) unlinkSync(full);
			} catch {}
		}
	} catch {}
}

/** Start the command and return at once; onEnd runs once, when it exits. */
export function startBackground(
	command: string,
	cwd: string,
	onEnd: (job: BackgroundJob, end: JobEnd) => void,
	logDir = join(tmpdir(), `komputa-bg-${process.getuid?.() ?? "u"}`),
): BackgroundJob {
	mkdirSync(logDir, { recursive: true, mode: 0o700 });
	pruneOldLogs(logDir);
	counter += 1;
	const id = `bg${process.pid}-${counter}`;
	const log = join(logDir, `${id}.log`);
	const fd = openSync(log, "w", 0o600);
	let job: BackgroundJob;
	try {
		const child = spawn("bash", ["-c", command], { cwd, detached: true, stdio: ["ignore", fd, fd] });
		job = { id, command, pid: child.pid, log };
		let ended = false;
		const end = (code: number | null, signal: NodeJS.Signals | null) => {
			if (ended) return;
			ended = true;
			onEnd(job, { code, signal, tail: logTail(log) });
		};
		child.on("error", (err) => {
			ended = true;
			onEnd(job, { code: null, signal: null, tail: `the command could not start: ${err.message}` });
		});
		child.on("exit", end);
		// The job must not keep Pi alive, and Pi's exit must not end the job.
		child.unref();
	} finally {
		closeSync(fd);
	}
	return job;
}

/** The notice the session gets when a job ends. */
export function endNotice(job: BackgroundJob, end: JobEnd): string {
	const how = end.signal ? `was ended by ${end.signal}` : `ended with exit code ${end.code}`;
	const tail = end.tail ? `\nThe last lines of its output (all of it is in ${job.log}):\n${end.tail}` : `\nIt printed nothing.`;
	return `Background command ${job.id} ${how}: ${job.command}${tail}`;
}
