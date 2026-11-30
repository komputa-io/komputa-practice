// Pure decision logic for a file-based reply/nudge handed to a Pi process by practice-watch.
export interface ReplyRequest {
	id: string;
	sessionId: string;
	text: string;
}

export interface ReplyState {
	sessionId: string;
	asking: string | null;
	idle: boolean;
	pending: boolean;
}

/** Why the reply must not be taken, or null when it may be. */
export function mayTake(request: ReplyRequest, s: ReplyState): string | null {
	if (request.sessionId !== s.sessionId) return "this Pi process holds another session";
	if (s.asking !== null) return "a dialog is open; answer it in the pane";
	if (!s.idle || s.pending) return "the session is working";
	return null;
}

/** Parse a request file into a ReplyRequest, or null if invalid. */
export function parseRequest(raw: string): ReplyRequest | null {
	try {
		const r = JSON.parse(raw) as Record<string, unknown>;
		return typeof r.id === "string" && typeof r.sessionId === "string" && typeof r.text === "string" && r.text !== ""
			? { id: r.id, sessionId: r.sessionId, text: r.text }
			: null;
	} catch {
		return null;
	}
}
