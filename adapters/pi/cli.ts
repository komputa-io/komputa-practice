#!/usr/bin/env node
/**
 * Test entry for the Pi gate dispatcher: reads one JSON line on stdin,
 *   {"tool": "bash", "input": {"command": "..."}, "cwd": "/optional"}
 * runs the gates as the extension would, and exits like a gate: 0 passes,
 * 2 refuses with the BLOCKED line on stdout. The acceptance tests in
 * komputa-gates.test.sh drive this; it is not loaded by Pi.
 */

import { runGatesForPiTool } from "./dispatch.ts";

let text = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (chunk) => {
	text += chunk;
});
process.stdin.on("end", async () => {
	let request: { tool?: unknown; input?: unknown; cwd?: unknown };
	try {
		const parsed = JSON.parse(text);
		if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
			console.log("BLOCKED [gates]: the dispatcher expects a JSON object payload, so the call is refused.");
			process.exit(2);
		}
		request = parsed as { tool?: unknown; input?: unknown; cwd?: unknown };
	} catch {
		console.log("BLOCKED [gates]: the dispatcher got a payload that is not JSON, so the call is refused.");
		process.exit(2);
	}
	const result = await runGatesForPiTool(
		String(request.tool ?? ""),
		request.input,
		typeof request.cwd === "string" ? request.cwd : undefined,
	);
	if (result?.verdict === "block") {
		console.log(result.reason);
		process.exit(2);
	}
	process.exit(0);
});
