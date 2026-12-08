# Installable PWAs, Service Workers, and offline mutation outboxes

These rules apply when a browser front end ships as an installable Progressive
Web App (PWA) or supports offline reads and writes. API boundary parsing lives
in [boundary.md](boundary.md); server-side optimistic concurrency and
idempotency live in `house-architecture` and `house-dotnet`.

## Service Worker caching and tenant isolation

- **Split caches into a versioned app-shell cache and a user+tenant-scoped API
  cache**: name them `<app>-shell-<buildId>` and
  `<app>-api-<buildId>:<userId>:<tenantId>`. Validate scope identifiers with a
  strict character pattern (for example `/^[0-9a-zA-Z_-]{1,80}$/`). Never store
  authenticated API responses in a global unscoped cache.
- **Allowlist cacheable read routes explicitly**: cache only HTTP `200` GET
  responses matching an explicit read-route allowlist that do not carry
  `Cache-Control: no-store`. Verify that the active scope matches the request
  workspace/tenant header before reading or writing cached API entries.
- **Keep non-SPA paths out of navigation fallback**: never serve the SPA shell
  for `/api/`, `/openapi/`, `/mcp`, `/alive`, or `/health`.
- **Purge authenticated caches on sign-out and switch scopes cleanly**: post a
  `CLEAR_AUTH_CACHES` control message to the Service Worker on sign-out and a
  `SET_CACHE_SCOPE` message on tenant/workspace switches.
- **Guard release updates against unsaved edits**: never call `skipWaiting()`
  and auto-reload unconditionally while a form or composer is dirty. Watch
  `/api/version` or Service Worker `waiting` state, consult an `unsavedWork`
  registry, and show a non-destructive update banner that sends `SKIP_WAITING`
  and reloads only when safe or user-confirmed.

## Offline-writable allowlist vs. strict online-only lock

- **Allowlist only reversible, locally authorable mutations for offline
  queueing** (for example creating or editing records, notes, drafts, or
  tasks).
- **Keep irreversible, external-side-effect, compliance, billing, and AI
  actions strictly online-only** (for example sending messages or email, final
  approvals, erasure/suppression actions, payments, or external API triggers).
  Disable those controls offline with a clear inline cue rather than silently
  queueing them for delayed execution.

## Workspace-scoped IndexedDB offline outbox

- **Scope every outbox entry and temp-ID mapping by `(userId, tenantId)`**
  inside IndexedDB (`entries` and `id_maps` stores), behind a small
  `OutboxStorage` interface with an in-memory fake for fast unit tests.
- **Persist entries sequentially (`seq`) before replay**: when offline or when a
  safe mutation hits a network failure, write the entry to IndexedDB first and
  render an optimistic overlay so newly created or edited items stay usable
  immediately.
- **Remap client temporary IDs in FIFO order on reconnect**:
  - Assign client temporary IDs (`makeTempId(entity)`) on offline creates so
    dependent child mutations (for example adding a contact or note under a
    newly created company) can be queued in the same offline session.
  - When a create succeeds, record `tempId -> serverId` in the scoped ID map.
  - Before replaying each subsequent queued entry, rewrite both `targetId` and
    any foreign-key payload fields from the scoped ID map; halt replay cleanly
    if an entry still references an unresolved temporary ID.
- **Send request-checked `Idempotency-Key` on creates and strong `If-Match` on
  updates**:
  - Every queued create carries a stable client-generated `Idempotency-Key` so
    retries after dropped responses replay the original created record instead of
    duplicating it.
  - Every queued update carries a strong quoted `If-Match` ETag (for example
    `"v:<version>"`, never weak `W/` tokens) captured from the record the user
    edited.
- **Surface `412 Precondition Failed` conflicts explicitly**: when the server
  rejects a replayed update with `412` and returns `currentVersion` plus
  `currentRecord`, pause that entry in a conflict state and open a side-by-side
  conflict resolution modal (retry with refreshed `If-Match`, accept server
  state, or discard). Never silently overwrite newer server edits.
- **Protect pending offline work across workspaces on sign-out**: before
  signing out, query pending outbox entries **across every workspace for the
  user** (`loadEntriesForUser`), not only the active workspace. If unsynced
  entries exist, present a confirmation modal warning that unsynced changes
  must sync first or will be cleared, then purge authenticated caches once
  confirmed.

## Verification

- **Prove offline durability against the real Service Worker and IndexedDB**:
  test pure queue/remap logic in Vitest with the in-memory `OutboxStorage`
  fake, and run Playwright E2E tests using `context.setOffline(true)` against
  the real Service Worker covering offline parent create -> dependent child
  mutation -> reconnect FIFO temp-ID remap -> `412` conflict resolution ->
  cross-workspace sign-out protection.
