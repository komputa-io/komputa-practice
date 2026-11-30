/**
 * Claude Code's `@path` imports, for Pi. Claude Code expands an `@path`
 * written in a CLAUDE.md into that file's text; Pi loads the same context
 * files but leaves the line as it is. This module finds the imports of the
 * loaded context files with Claude Code's rules, so the extension can add
 * the imported text to the system prompt:
 *
 * - A relative path resolves from the real folder of the importing file
 *   (following symlinks, e.g. `~/.pi/agent/AGENTS.md -> ~/.claude/CLAUDE.md`);
 *   `~/` is the home folder.
 * - An import inside a fenced code block (3+ backticks or tildes) or an inline
 *   code span (1+ backticks) is text.
 * - An imported file can import more, to a depth of 5.
 * - Only a token that names a readable regular file is an import, so an
 *   e-mail address or an `@name` mention stays text.
 * - Credential/secret paths and oversized files are never imported, so an
 *   untrusted repository's AGENTS.md cannot silently exfiltrate `~/.ssh/*` or
 *   `.env` into the system prompt.
 *
 * It imports nothing from Pi, so the test runs it with plain Node.
 */

import { readFileSync, realpathSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { basename, dirname, join, resolve } from "node:path";

export const MAX_DEPTH = 5;
export const MAX_FILE_BYTES = 128 * 1024;
export const MAX_TOTAL_BYTES = 512 * 1024;
export const IMPORTS_SECTION = "context_imports";

export interface ContextFile {
	path: string;
	content: string;
}

export interface ImportedFile {
	path: string;
	via: string;
	content: string;
}

// `@` at the start of a line or after a space, then a path with no space or quote.
const TOKEN = /(?:^|\s)@([^\s`'"<>()[\]]+)/g;
const OPEN_FENCE = /^\s*(`{3,}|~{3,})/;

// Paths that must never be silently pulled into a system prompt from `@path`.
const SENSITIVE_DIR = /(?:^|\/)(?:\.ssh|\.aws|\.gnupg|\.kube|\.password-store|\.config\/gh|\.config\/onedev)(?:\/|$)/i;
const SENSITIVE_FILE =
	/^(?:\.env(?:\..+)?|\.npmrc|\.pypirc|\.netrc|\.pgpass|\.git-credentials|credentials(?:\.json)?|service[-_]?account.*\.json|id_(?:rsa|dsa|ecdsa|ed25519)(?:_sk)?|.*\.(?:pem|key|p12|pfx|kdbx|keystore|jks))$/i;
const SENSITIVE_ABS = /^\/etc\/(?:shadow|gshadow|sudoers)(?:$|\/)/;

export function isSensitivePath(filePath: string): boolean {
	const norm = filePath.replace(/\\/g, "/");
	if (SENSITIVE_ABS.test(norm) || SENSITIVE_DIR.test(norm)) return true;
	if (/\/\.docker\/config\.json$/i.test(norm)) return true;
	const name = basename(norm);
	if (SENSITIVE_FILE.test(name)) return true;
	return false;
}

/** Strip CommonMark inline code spans (single or multi-backtick). */
function stripInlineCode(line: string): string {
	let out = "";
	let i = 0;
	while (i < line.length) {
		if (line[i] !== "`") {
			out += line[i++];
			continue;
		}
		let ticks = 0;
		while (i + ticks < line.length && line[i + ticks] === "`") ticks++;
		const delim = "`".repeat(ticks);
		const close = line.indexOf(delim, i + ticks);
		if (close === -1) {
			out += delim;
			i += ticks;
		} else {
			out += " ";
			i = close + ticks;
		}
	}
	return out;
}

/** The import tokens of a text, in order, outside code blocks and code spans. */
export function importTokens(text: string): string[] {
	const tokens: string[] = [];
	let fenceChar: string | undefined;
	let fenceLen = 0;
	for (const line of text.split(/\r?\n/)) {
		if (fenceChar) {
			const trimmed = line.trim();
			if (trimmed.length >= fenceLen && [...trimmed].every((c) => c === fenceChar)) {
				fenceChar = undefined;
				fenceLen = 0;
			}
			continue;
		}
		const open = OPEN_FENCE.exec(line);
		if (open) {
			fenceChar = open[1][0];
			fenceLen = open[1].length;
			continue;
		}
		const prose = stripInlineCode(line);
		for (const m of prose.matchAll(TOKEN)) tokens.push(m[1]);
	}
	return tokens;
}

function fileSize(path: string): number | undefined {
	try {
		const st = statSync(path);
		return st.isFile() ? st.size : undefined;
	} catch {
		return undefined;
	}
}

/** The file a token names, from the folder of the importing file; undefined when it names no file. */
function resolveToken(token: string, fromDir: string, home: string): string | undefined {
	const candidates = [token];
	// A sentence can end right after a path: "see @./notes.md."
	const trimmed = token.replace(/[.,;:!?]+$/, "");
	if (trimmed !== token && trimmed) candidates.push(trimmed);
	for (const c of candidates) {
		const path = c === "~" ? home : c.startsWith("~/") ? join(home, c.slice(2)) : resolve(fromDir, c);
		if (fileSize(path) !== undefined) return path;
	}
	return undefined;
}

function realKey(path: string): string {
	try {
		return realpathSync(path);
	} catch {
		return resolve(path);
	}
}

/**
 * The files the context files import, depth first in the order they appear,
 * each once. A file that is already a loaded context file, a sensitive/credential
 * file, an oversized file, or an unreadable file is left out.
 */
export function expandImports(files: readonly ContextFile[], home = homedir()): ImportedFile[] {
	const seen = new Set(files.map((f) => realKey(f.path)));
	const out: ImportedFile[] = [];
	let totalBytes = 0;
	const walk = (path: string, content: string, depth: number) => {
		if (depth > MAX_DEPTH) return;
		const baseDir = dirname(realKey(path));
		for (const token of importTokens(content)) {
			const target = resolveToken(token, baseDir, home);
			if (!target) continue;
			const key = realKey(target);
			if (seen.has(key)) continue;
			seen.add(key);
			if (isSensitivePath(target) || isSensitivePath(key)) continue;
			const size = fileSize(key);
			if (size === undefined || size > MAX_FILE_BYTES || totalBytes + size > MAX_TOTAL_BYTES) continue;
			let text: string;
			try {
				text = readFileSync(key, "utf8");
			} catch {
				continue;
			}
			totalBytes += size;
			out.push({ path: target, via: path, content: text });
			walk(target, text, depth + 1);
		}
	};
	for (const f of files) walk(f.path, f.content, 1);
	return out;
}

function escapeAttr(value: string): string {
	return value.replaceAll("&", "&amp;").replaceAll('"', "&quot;");
}

/** The system prompt section for the imports, or undefined when there are none. */
export function renderImports(imports: readonly ImportedFile[]): string | undefined {
	if (imports.length === 0) return undefined;
	const parts = imports.map(
		(f) => `<file path="${escapeAttr(f.path)}" imported-by="${escapeAttr(f.via)}">\n${f.content.trimEnd()}\n</file>`,
	);
	return [
		"The context files above import these files with `@path` lines, as Claude Code imports them. Follow them as part of those context files.",
		...parts,
	].join("\n\n");
}
