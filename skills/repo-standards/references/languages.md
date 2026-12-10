# Language tooling

What actually enforces the rules, per language, with the config that goes in the repo. Everything here was checked against the tool's own docs.

## TypeScript / JavaScript

**File length**: core ESLint rule, no plugin.

```js
// eslint.config.js
rules: {
  "max-lines": ["error", { max: 300, skipBlankLines: true, skipComments: true }],
}
```

**Imports between folders**: `eslint-plugin-import`.

```js
"import/no-restricted-paths": ["error", { zones: [
  { target: "./src/features/orders", from: "./src/features/billing", message: "features never import each other; go through src/shared" },
  { target: "./src/ui", from: "./src/features", message: "ui stays dumb" },
]}]
```

**Layering with more than a few zones**: `dependency-cruiser`, which also draws the graph.

```js
// .dependency-cruiser.js
forbidden: [{
  name: "no-upward-import",
  severity: "error",
  from: { path: "^src/(domain)" },
  to: { path: "^src/(ui|infra)" },
}],
```

**Monorepo**: Nx `@nx/enforce-module-boundaries` does the same across packages, with `depConstraints` per tag.

**Comments**: no mainstream rule bans all comments. `no-warning-comments` catches `TODO`/`FIXME` only. Use `check_repo.py` for the full ban.

## Python

**File length**: pylint, not ruff (ruff has statement and branch limits, not module lines).

```toml
# pyproject.toml
[tool.pylint.format]
max-module-lines = 300
```

**Imports between folders**: `import-linter`, which expresses architecture as contracts.

```ini
# .importlinter
[importlinter]
root_packages = myapp

[importlinter:contract:layers]
name = layers
layers =
    myapp.api
    myapp.services
    myapp.domain
```

`forbidden` contracts cover "feature A never imports feature B". `tach` (`tach.toml`) does the same with a simpler file and per-module `depends_on`.

**Unused and misplaced imports**: ruff `I` (isort) plus `TID` (flake8-tidy-imports, with `banned-api` for specific symbols).

**Comments**: pylint `fixme` catches `TODO`; the full ban is `check_repo.py`. Docstrings are not comments, keep the distinction the user asked for.

## Go

**Imports between packages**: `depguard` inside golangci-lint. Allow-list on the inner layer, deny-list between siblings.

```yaml
# .golangci.yml
version: "2"
linters:
  enable: [depguard]
settings:
  depguard:
    rules:
      domain-is-pure:
        list-mode: allow
        files: ["**/internal/domain/**"]
        allow: ["$gostd", "MODULE/internal/domain"]
      adapters-are-independent:
        list-mode: deny
        files: ["**/internal/adapter/postgres/**"]
        deny:
          - pkg: "MODULE/internal/adapter/redis"
            desc: "adapters never import each other"
```

`forbidigo` bans specific calls (`fmt.Print`, `time.Sleep`) the same way.

**File length**: no linter for it; `funlen` caps functions, `gocognit` caps complexity. Module length is `check_repo.py`.

## Rust

**Imports**: module privacy does most of it (`pub(crate)`, private modules, `pub use` at the boundary). `clippy::too_many_lines` caps a function, not a file. For crate boundaries, `cargo-deny` covers licenses and bans, not internal layering; a workspace with separate crates is the structural answer.

**File length**: `check_repo.py`. This is the language where structure is strongest and linting weakest for this rule.

## What no tool does well

- **Ban all comments.** There is no rule for it in any of the four ecosystems, because comments are legal syntax everywhere. The script is the deterministic answer, and it has to strip strings first so a `#` inside a template literal is not a false positive.
- **"Folders make sense".** Not checkable. The proxy is flatness: count files directly under `src/`, and a folder with a single file. Both go in the report as signals, never as failures.
- **"Split by responsibility".** Binary check: a `utils`/`helpers`/`misc` folder is the symptom that the split followed no name.
