# Monorepo Scanning

Detect and handle monorepo structures for targeted scanning.

## Detection

At scan start, check for:
- `pnpm-workspace.yaml` -- list packages from `packages:` field
- `lerna.json` -- list packages from `packages` field
- `nx.json` -- list projects from `projects` or detect from directory structure
- `turbo.json` -- detect from pipeline configuration
- `rush.json` -- list projects from `projects` field
- Multiple `package.json` files in subdirectories
- Workspace declarations in other ecosystems: Cargo `[workspace]`, a `go.work` file, a .NET solution with several projects, Gradle `settings.gradle` includes

## If Monorepo Detected

Display this menu:
```
Monorepo detected with N packages:

[1] All packages -- scan entire repo
[2] package-name-1
[3] package-name-2
[4] package-name-3
...
[N+1] Changed packages only -- detect via git diff

Enter selection:
```

## Scoping

If specific packages selected, restrict searches by content and path to those directories only.

Finding anchors stay relative to the repository root in every case (`references/finding-identity.md`), so a package-scoped scan and a whole-repository scan give the same Finding the same identity. Quick selection (`references/smart-detection.md`) runs once over the selected packages: evidence in a package outside the selection does not make a category a candidate. Packages that were not selected are recorded as out of scope, and their earlier Findings are `not reassessed` in any comparison (`references/scan-history.md`).

Without user input, scan all packages rather than choosing for the user.

Within each severity section of `references/report-template.md`, group Findings by package; the severity sections and priority order stay as that file sets them:
```
## High Findings
#### Package: @myapp/api
### 1. ...
#### Package: @myapp/web
### 2. ...
```

## Shared Dependencies

When scanning specific packages, also check:
- Root `package.json` for shared dependencies (apply to all packages)
- Shared config files (tsconfig.json, .env) at the root level
- Shared utilities imported across packages

## Changed Packages Detection

Run the diff-mode command from SKILL.md (`git diff --cached --name-only` in a pre-commit context, `git diff HEAD --name-only` otherwise) and map changed files to their owning package based on directory structure.
