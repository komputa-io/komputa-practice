# Tooling, dependencies and the gate

## Dependencies

- **Take `^` ranges, commit the lockfile, and install in CI with `npm ci`**
  (pnpm: `--frozen-lockfile`). CI then builds what was tested.
- **Hold every release seven days**: `min-release-age=7` in `.npmrc`, or
  `minimumReleaseAge: 10080` in `pnpm-workspace.yaml`. The units differ: npm
  counts days, pnpm minutes.
- **Let a security fix through, then remove the entry**:
  `min-release-age-exclude[]=<pkg>` in `.npmrc`, or `<pkg>@<version>` under
  `minimumReleaseAgeExclude`. Take a Next or React security release within days
  this way; a `^` range picks it up only when someone reinstalls.
- **Run a dependency's install script only once approved.**
  `npm install-scripts approve <pkg>` writes `allowScripts` in `package.json`,
  and `strict-allow-scripts=true` in `.npmrc` fails the install on an unreviewed
  one (the template also supports `allow-scripts=` in `.npmrc`). pnpm's list is
  `allowBuilds`, written by `pnpm approve-builds`; it ignores the older
  `onlyBuiltDependencies`. An install script runs with your credentials the
  moment it lands.
- **A weekly job runs `npm update` within the ranges and opens a PR.** The
  lockfile holds the exact versions. The job never crosses a major; it opens an
  issue.
- **The React Compiler (`babel-plugin-react-compiler`) has an exact version in
  `package.json`, moved only by the weekly job.** Its output changes between
  patches, so each bump arrives as its own reviewed PR.

## Compiler and lint

- **Set `strict`, `noUncheckedIndexedAccess`, `erasableSyntaxOnly`,
  `verbatimModuleSyntax`, `skipLibCheck` and `noEmit` in `tsconfig.json`**
  (with `target: "ES2023"`, `module: "esnext"`, `moduleResolution: "bundler"`).
  `erasableSyntaxOnly` and `verbatimModuleSyntax` refuse `enum`, runtime
  `namespace`s and constructor parameter properties, and keep type-only imports
  visible to Node's type stripping.
- **Lint with `eslint-config-next/core-web-vitals` (in Next.js apps) and
  typescript-eslint `recommendedTypeChecked`, plus by name**:
  - `@typescript-eslint/no-non-null-assertion`
  - `@typescript-eslint/switch-exhaustiveness-check`
  - `@typescript-eslint/consistent-type-definitions: ["error", "type"]`
  - `@typescript-eslint/no-unsafe-type-assertion`
  - `max-lines-per-function` (60 lines for `.ts` logic modules; relaxed or
    disabled on `.tsx` components and test files where declarative JSX and test
    blocks legitimately run longer)
  - `@eslint-community/eslint-comments/require-description` (every disable must
    state its reason)
- **Disable type-checked rules on plain JS config files** (`**/*.{js,mjs,cjs}`)
  and ignore `**/generated/**`, `.next/**`, and `dist/**`.
- **Hold slice boundaries with `eslint-plugin-boundaries` or
  `dependency-cruiser`.**

## The gate

- **The TypeScript gate runs `npx --no-install tsc --noEmit`,
  `npx --no-install eslint --max-warnings 0 .`,
  `npx --no-install prettier --check .`, and
  `npx --no-install vitest run --passWithNoTests`** (fast pre-commit runs
  Prettier and ESLint on staged files only).
- **Keep generated OpenAPI schemas in the ESLint and Prettier ignores**, and if
  the repo generates a client schema, add a regeneration diff check in
  `scripts/gate.local.sh` so spec drift fails CI.

## Node scripts and MCP servers

- **Run a Node script's or MCP server's `.ts` directly under Node's built-in
  type stripping** (matching `erasableSyntaxOnly` and `verbatimModuleSyntax` in
  `tsconfig.json`), with `@types/node` in `devDependencies`. There is no build
  step to keep.
- **Build an MCP server on `@modelcontextprotocol/server`, not
  `@modelcontextprotocol/sdk`.** The older package is the previous major, and
  agents reach for it from memory.
