# Tooling, dependencies and the gate

```toml
# ruff.toml
line-length = 100
extend-exclude = ["*.md"]

[lint]
select = ["F", "E9", "B", "W291", "BLE001", "RUF100", "RUF006", "G", "DTZ", "PLR0915", "C901", "S113", "TID251", "ASYNC"]

[lint.mccabe]
max-complexity = 15
```

```json
// pyrightconfig.json
{
  "pythonVersion": "3.N",
  "typeCheckingMode": "standard",
  "reportMatchNotExhaustive": "error",
  "reportUnnecessaryTypeIgnoreComment": "error"
}
```

```toml
# uv.toml
exclude-newer = "7 days"
```

## Project

- **A new repo starts on the oldest Python still in bugfix support**, set as both
  `requires-python` in `pyproject.toml` and `pythonVersion` in
  `pyrightconfig.json`. Without `pythonVersion`, pyright checks against whatever
  interpreter it finds.
- **Manage the project with uv and commit `uv.lock`.** Apps and services start
  as a uv virtual project (no `[build-system]` needed); when a project ships an
  installable package, add a Hatchling `[build-system]` and a `src/` layout.
- **Dev tools go in the `dev` dependency group** (`[dependency-groups]`), never
  an extra. An extra is published metadata; a group is not.
- **Keep tool config in its own file** (`ruff.toml`, `pyrightconfig.json`,
  `uv.toml`, `pytest.toml`) so the project's `pyproject.toml` stays focused on
  metadata and dependencies. Repo-specific ruff additions go in `extend-select`;
  do not switch to `select = ["ALL"]`.

## Versions and the cooldown

- **Each dependency has a floor and the next major as its ceiling**
  (`>=X.Y,<X+1`), and below 1.0 the next minor, because 0.x packages break in
  minors. `uv tool install` ignores `uv.lock`, so the ceiling is all an installed
  tool has.
- **Hold new releases back with `exclude-newer = "7 days"` in the project's
  `uv.toml`.** `uv.lock` records the span, not a date, so the cutoff rolls. Set
  only in a user's global `uv.toml` instead, it lands in the lock and fails
  `--locked` where it is not set. Let a security fix (or a private index without
  upload dates) through with `exclude-newer-package = { <name> = false }` in
  `uv.toml`; private `[[tool.uv.index]]` and `[tool.uv.sources]` live in
  `pyproject.toml`.
- **Tools are dev-group dependencies with ranges** (ruff, `pyright[nodejs]`,
  `pytest`, `pytest-socket`, `pytest-xdist`), held exact by `uv.lock`. In an MCP
  config or a skill, run a tool as `uvx --exclude-newer "7 days" <tool>`: the
  newest version that is at least a week old. Never `@latest`, which skips the
  cooldown, and never a hand pin.
- **A weekly job runs `uv lock --upgrade` and opens a PR.** ruff adds rules and
  formatter changes in minors, so a refresh can fail the gate. That PR is where
  you see it and fix it. The job never crosses a major; it opens an issue.

## The gate

- **Run everything with `--locked`.** The full gate runs
  `uv run --locked --all-extras --all-groups` over `ruff format --check .`,
  `ruff check .`, `pyright --warnings` (standard mode), `lint-imports` (when
  `.importlinter` exists), and `pytest --durations=5 --durations-min=0.5` (with
  `-n auto` when `pytest-xdist` is locked). A container image runs
  `uv sync --locked --no-dev`. A stale lock then fails instead of re-locking.
- **A suppression gives its reason**: `# noqa: RULE - why` or
  `# pyright: ignore[rule] - why`. `RUF100` and
  `reportUnnecessaryTypeIgnoreComment` fail one that no longer suppresses
  anything.
- **Delete `[tool.mypy]`.** Config for a checker that never runs claims a check
  that does not exist.

## Logging and OTel in Python services

See `house-otel` for full span, metric, and alerting rules. The Python wiring:

- **Log dotted event names with structured `extra` fields**, never interpolated
  values in the message string (`log.info("orders.retry", extra={"op": op, "attempt": n})`).
- **Start long-running Python services under `opentelemetry-instrument`**, with
  instrumentation packages declared in `pyproject.toml` (including
  `opentelemetry-instrumentation-logging` so every stdout log carries `trace_id`).
  Calling an instrumentor without the OTel distro yields a no-op tracer.
- **Do not add a second MCP instrumentor beside FastMCP** (FastMCP emits MCP
  spans itself).
- **Run one uvicorn worker per container, and never `--reload` outside
  development**—both break auto-instrumentation.
