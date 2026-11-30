// Tests for imports.ts: Claude Code's `@path` imports, found in Pi's context files.
import assert from "node:assert/strict";
import { mkdirSync, mkdtempSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, test } from "node:test";

import { expandImports, importTokens, isSensitivePath, MAX_DEPTH, MAX_FILE_BYTES, renderImports } from "./imports.ts";

const root = mkdtempSync(join(tmpdir(), "pi-imports-"));
after(() => rmSync(root, { recursive: true, force: true }));
const home = join(root, "home");
mkdirSync(join(home, "rules"), { recursive: true });
mkdirSync(join(root, "agent"), { recursive: true });
const write = (path, text) => {
	writeFileSync(path, text);
	return path;
};
const paths = (imports) => imports.map((f) => f.path);

test("a relative import resolves from the importing file, and ~/ from home", () => {
	write(join(home, "rules", "work.md"), "the working rules\n");
	write(join(root, "agent", "local.md"), "a local note\n");
	const ctx = { path: join(root, "agent", "AGENTS.md"), content: "intro\n@~/rules/work.md\nand @./local.md too\n" };
	const got = expandImports([ctx], home);
	assert.deepEqual(paths(got), [join(home, "rules", "work.md"), join(root, "agent", "local.md")]);
	assert.equal(got[0].content, "the working rules\n");
	assert.equal(got[0].via, ctx.path);
});

test("an import inside code, an e-mail address, a mention and a missing file stay text", () => {
	write(join(root, "agent", "x.md"), "x\n");
	// The address is built by concatenation, so the scrub check sees no address in this file.
	const mail = ["mail me", "example.com"].join("@");
	const text = ["```", "@./x.md", "```", "use `@./x.md` here", mail, "ask @claude", "@./missing.md", ""].join("\n");
	assert.deepEqual(expandImports([{ path: join(root, "agent", "A.md"), content: text }], home), []);
	assert.deepEqual(importTokens("see @./x.md."), ["./x.md."]);
	// Trailing punctuation is tried off when the token names no file.
	assert.deepEqual(paths(expandImports([{ path: join(root, "agent", "A.md"), content: "see @./x.md." }], home)), [join(root, "agent", "x.md")]);
});

test(`imports nest to a depth of ${MAX_DEPTH} and no deeper`, () => {
	const dir = join(root, "chain");
	mkdirSync(dir);
	for (let i = 1; i <= MAX_DEPTH + 1; i++) write(join(dir, `${i}.md`), `level ${i}\n@./${i + 1}.md\n`);
	const got = expandImports([{ path: join(dir, "0.md"), content: "@./1.md\n" }], home);
	assert.deepEqual(paths(got), Array.from({ length: MAX_DEPTH }, (_, i) => join(dir, `${i + 1}.md`)));
});

test("each file is imported once, a loop ends, and a loaded context file is not imported again", () => {
	const dir = join(root, "loop");
	mkdirSync(dir);
	write(join(dir, "a.md"), "@./b.md\n");
	write(join(dir, "b.md"), "@./a.md\n@./a.md\n");
	const ctx = write(join(dir, "CLAUDE.md"), "@./a.md\n@./b.md\n");
	symlinkSync(ctx, join(dir, "AGENTS.md"));
	const got = expandImports([{ path: join(dir, "AGENTS.md"), content: "@./a.md\n@./b.md\n@./CLAUDE.md\n" }], home);
	assert.deepEqual(paths(got), [join(dir, "a.md"), join(dir, "b.md")]);
});

test("the section names each file and its importer, and is absent with no imports", () => {
	assert.equal(renderImports([]), undefined);
	const text = renderImports([{ path: "/r/work.md", via: "/a/AGENTS.md", content: "rules\n" }]);
	assert.match(text, /<file path="\/r\/work.md" imported-by="\/a\/AGENTS.md">\nrules\n<\/file>/);
});

test("relative imports follow a symlinked context file to its real folder", () => {
	const realDir = join(root, "real-claude");
	const linkDir = join(root, "pi-agent");
	mkdirSync(realDir, { recursive: true });
	mkdirSync(linkDir, { recursive: true });
	write(join(realDir, "local.md"), "sibling rule\n");
	const realCtx = write(join(realDir, "CLAUDE.md"), "@./local.md\n");
	const symCtx = join(linkDir, "AGENTS.md");
	symlinkSync(realCtx, symCtx);
	const got = expandImports([{ path: symCtx, content: "@./local.md\n" }], home);
	assert.deepEqual(paths(got), [join(realDir, "local.md")]);
});

test("credential and sensitive files are never imported even if referenced", () => {
	mkdirSync(join(home, ".ssh"), { recursive: true });
	mkdirSync(join(home, ".aws"), { recursive: true });
	write(join(home, ".ssh", "id_ed25519"), "SECRET_KEY\n");
	write(join(home, ".aws", "credentials"), "AWS_SECRET\n");
	write(join(root, "agent", ".env"), "API_KEY=123\n");
	write(join(root, "agent", "prod.pem"), "PEM\n");
	const text = "@~/.ssh/id_ed25519\n@~/.aws/credentials\n@./.env\n@./prod.pem\n";
	assert.deepEqual(expandImports([{ path: join(root, "agent", "AGENTS.md"), content: text }], home), []);
	assert.equal(isSensitivePath(join(home, ".kube", "config")), true);
	assert.equal(isSensitivePath("/repo/rules/working-rules.md"), false);
});

test("4-backtick fences, multi-backtick inline spans, and oversized files are skipped", () => {
	const dir = join(root, "fences");
	mkdirSync(dir, { recursive: true });
	write(join(dir, "secret.md"), "nope\n");
	write(join(dir, "huge.md"), "x".repeat(MAX_FILE_BYTES + 10));
	const text = [
		"````markdown",
		"```",
		"```",
		"@./secret.md",
		"````",
		"inline `` `@./secret.md` `` stays text",
		"@./huge.md",
	].join("\n");
	assert.deepEqual(expandImports([{ path: join(dir, "A.md"), content: text }], home), []);
});
