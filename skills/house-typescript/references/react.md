# React and Next.js

## Server state

- **TanStack Query does all data fetching in Client Components.** Never `fetch`
  in `useEffect`: the query cancels, dedupes and caches, and the effect does none
  of it.
- **A Server Component fetches the first load through the server entry, or
  prefetches it under `HydrationBoundary`. Each piece of data has one owner.**
  Rendered from both a Server Component and a query, the copies disagree after
  the first mutation.
- **React Context holds preferences only** (theme, locale, layout choices).
  Server data never goes in Context.
- **Live updates come from one shared SSE (`EventSource`) or SignalR
  (`HubConnection`) per app**, never one connection per card or unconditional
  `refetchInterval` / `setInterval` polling against our own API. Route incoming
  events into `queryClient.invalidateQueries` (or direct cache updates) and
  reconcile on reconnect. Only static CDN version checks (≥ 5 min or focus) or
  bounded third-party fallbacks (conditional, ≥ 5 s, paused on `document.hidden`,
  justified in a comment) may poll.

## Components

- **A component is a named `export function`, one per file**, with a default
  export only where Next requires one (`page`, `layout`, `error`). A default
  export takes whatever name its importer gives it.
- **One file per screen or component. The shell only loads them.**
- **Write React 19**: `ref` is a prop, and `<Ctx value={…}>` replaces
  `<Ctx.Provider>`. New code needs no `forwardRef`.
- **With the React Compiler on, add no `useMemo` or `useCallback`** unless an
  effect needs a stable dependency. Turning the compiler on is the project's
  call, because it costs build time.
- **A state machine in a component is a `kind` union and a pure reducer.**

## Next.js health, telemetry and error boundaries

```ts
// Good (illustrative): app/alive/route.ts — process liveness only (container HEALTHCHECK target)
import { NextResponse } from "next/server";

export const dynamic = "force-dynamic";

export function GET() {
  return NextResponse.json({ status: "ok" });
}
```

```ts
// Good (illustrative): app/health/route.ts — cached dependency check + semver, never public
import { NextResponse } from "next/server";
import { APP_VERSION } from "@/lib/version";

export const dynamic = "force-dynamic";

const CACHE_TTL_MS = 10_000;
let cached: { readonly expiresAt: number; readonly ok: boolean; readonly checks: Record<string, string> } | undefined;

export async function GET() {
  const now = Date.now();
  if (cached && cached.expiresAt > now) {
    return NextResponse.json(
      { status: cached.ok ? "ok" : "degraded", version: APP_VERSION, checks: cached.checks },
      { status: cached.ok ? 200 : 503 },
    );
  }
  const checks = await runDependencyChecks(AbortSignal.timeout(5_000));
  const ok = Object.values(checks).every((v) => v === "ok");
  cached = { expiresAt: now + CACHE_TTL_MS, ok, checks };
  return NextResponse.json(
    { status: ok ? "ok" : "degraded", version: APP_VERSION, checks },
    { status: ok ? 200 : 503 },
  );
}
```

- **Set `typedRoutes: true` in `next.config.ts`.** A bad `href` then fails the
  type check.
- **Map `app/alive/route.ts` and `app/health/route.ts` in every environment**,
  restricted by network or proxy (never public). `/alive` checks the process
  only and is the container `HEALTHCHECK` target; `/health` runs each dependency
  check with its own timeout, caches the report for ~10 s, caps total wait at
  ~5 s, and returns JSON naming each check plus semver `version` (`house-otel`).
- **A Server Action, route handler or Node use case is wrapped in one
  `withUseCase(name, fn)` function** over `@opentelemetry/api`, which records
  its span and duration (`house-otel`).
- **Default to server-side OTel** (`@vercel/otel`, with `propagateContextUrls`
  set to our API so the Next.js server hop stays in the same trace), with an
  `error.tsx` per route segment that fetches plus `global-error.tsx`. Show the
  error `digest` and offer `retry`.
- **Export `onRequestError` from `instrumentation.ts`** and log the error
  `digest` alongside the active trace ID, so a user-quoted digest maps directly
  to the server trace (`house-otel`).

## Security headers

- **An app that a browser reaches sets one header policy for every response**:
  `Content-Security-Policy` with `base-uri 'none'` and `frame-ancestors 'none'`,
  `X-Content-Type-Options: nosniff`, and `Referrer-Policy`. No `unsafe-inline`
  and no `unsafe-eval` for scripts in production. `house-dotnet` holds the same
  policy for an ASP.NET host.
- **Choose nonce vs. hash CSP deliberately for Next.js rendering modes**:
  generating a per-request CSP nonce in middleware forces **dynamic rendering**
  (opting routes out of static generation and ISR). Use per-request nonces for
  authenticated or dynamic routes; for static or ISR routes, use hash-based CSP
  (`script-src 'sha256-...'`) or static security headers in `next.config.ts` so
  caching stays intact.
- **A test reads the headers** on a 200 and on an error page.
- **Never add `X-XSS-Protection`, `Expect-CT` or `Public-Key-Pins`.** Behind a
  proxy, let the proxy write HSTS.
