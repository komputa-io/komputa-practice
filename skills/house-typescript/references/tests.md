# Tests

```ts
// Good (illustrative): MSW typed at the HTTP boundary, failing on any unhandled request
import { http, HttpResponse } from "msw";
import { setupServer } from "msw/node";
import { afterAll, afterEach, beforeAll, expect, it, vi } from "vitest";

const server = setupServer();
beforeAll(() => server.listen({ onUnhandledRequest: "error" }));
afterEach(() => server.resetHandlers());
afterAll(() => server.close());

it("shows the saved order and invokes the callback", async () => {
  server.use(http.get("/api/orders/42", () => HttpResponse.json({ id: "42", totalCents: 1500 })));
  const onSaved = vi.fn(); // lightweight React callback prop spy is fine
  // render(<OrderCard orderId="42" onSaved={onSaved} />) ...
  expect(onSaved).toHaveBeenCalledTimes(1);
});
```

## Choosing the test layer

- **vitest for pure logic and modules; vitest Browser Mode (or jsdom with
  Testing Library) for Client Components; Playwright for critical user journeys
  and async Server Components.** vitest cannot render an async Server Component.
- **While you work, check the UI with a browser tool (`agent-browser`).** It is
  faster for exploration, but a critical journey worth keeping becomes a
  Playwright test so it runs in CI.
- **Test names describe behaviour**: `it("records the volume of a completed
  workout")`. Assert on user-visible output and boundary effects, not internal
  component state.

## Fakes, MSW and spies

- **Do not use `vi.mock(...)` for whole-module mocking.** Module mocks couple
  tests to import graphs and let contracts drift silently. Fake external HTTP
  boundaries with MSW, or pass a hand-written fake implementing the seam type.
- **`vi.fn()` is allowed for React callback props and lightweight spies** (and
  narrow `vi.spyOn` assertions on a callback or browser API where no seam
  exists). Never use it to stub internal modules.
- **Fake our API at the HTTP level with MSW**, typed from the generated schema,
  and start the server with `onUnhandledRequest: "error"`. Any unexpected
  network call then fails the test immediately instead of escaping to the
  network.
- **Control time with `vi.useFakeTimers()` and `vi.setSystemTime()`.** The clock
  is a seam, not a collaborator; restore real timers in `afterEach`.

## Contracts and properties

- **One contract suite runs over the MSW fake and the real API with
  `describe.each`**, running the real case only in the integration suite so the
  fake cannot drift from the server.
- **Property-based tests with `fast-check`** cover parsers, formatters and
  calculations across input families instead of hand-enumerating cases.
