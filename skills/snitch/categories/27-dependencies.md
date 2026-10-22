## CATEGORY 27: Dependency Vulnerabilities / Supply Chain
> Type: posture · Groups: infra-supply-chain · CWE: CWE-1395

Software composition analysis (SCA) and dependency resolution checks. Code review is necessary but not sufficient when 80-90% of a typical app's bytes come from third-party packages: this category targets the manifests and lockfiles themselves, across npm, PyPI, Go, Rust, Ruby, Maven, PHP, and NuGet.

### Detection
- Manifests: `package.json`, `pyproject.toml`, `setup.py`, `requirements.txt`, `Cargo.toml`, `go.mod`, `Gemfile`, `pom.xml`, `build.gradle`, `composer.json`, `*.csproj`
- Lockfiles: `package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`, `poetry.lock`, `Pipfile.lock`, `uv.lock`, `Cargo.lock`, `go.sum`, `Gemfile.lock`, `composer.lock`, `packages.lock.json`, `gradle.lockfile`, `bun.lock`, `bun.lockb`, `deno.lock`
- CI/CD dependency installation steps; project metadata that pins transitive versions
- Runtime pins: `.nvmrc`, `.node-version`, `.tool-versions`, `package.json` `engines` / `volta`, `composer.json` `require.php`, `.php-version`, `.python-version`, `runtime.txt`, `.ruby-version`, the `go` directive in `go.mod`, `Dockerfile` `FROM node:` / `FROM php:` / `FROM python:` / `FROM ruby:` lines, CI setup actions (`actions/setup-node` `node-version`, the PHP setup action's `php-version`), and platform runtime fields (`vercel.json`, `netlify.toml`, `fly.toml`, `app.yaml`, `serverless.yml`)

### Active Audit Step (REQUIRED)
Run the appropriate audit command for the project's package manager. This gives authoritative CVE data — do not skip it:

**If there is no lockfile, the audit fails with `ENOLOCK` — do not stop there, and do not recommend the step back to the user.** A dependency report whose conclusion is "run `npm audit`" has handed the work back and will miss everything; this is the single most common way this category fails in practice. Materialize a lockfile **outside the scan target** and audit that:

```
scan_audit_dir=$(mktemp -d "${TMPDIR:-/tmp}/snitch-audit.XXXXXX")
cp package.json "$scan_audit_dir/"
cd "$scan_audit_dir"
npm i --package-lock-only --ignore-scripts --no-audit
npm audit --json
```

**`--ignore-scripts` is not optional and `--package-lock-only` is not either.** npm's own `ENOLOCK` message suggests `npm i --package-lock-only`, and it is one keystroke from a plain `npm i` — which would execute the very `postinstall` hooks this category exists to inspect, and write `node_modules/` into the user's repository, breaking the read-only scan phase (SKILL.md Rule 6). Never run an install in the scan target. Python: `pip-audit -r requirements.txt`; Ruby: `bundle audit check --update` against the committed `Gemfile.lock`.

```
npm audit --json          # npm
pnpm audit --json         # pnpm
yarn audit --json         # Yarn 1.x (classic)
yarn npm audit --json     # Yarn Berry (2+); `yarn audit` does not exist there
pip-audit                 # Python
bundle audit              # Ruby
govulncheck ./...         # Go
cargo audit               # Rust
composer audit            # PHP
osv-scanner .             # any ecosystem, if installed
```

Parse the output and report:
- **Critical/High severity advisories** — flag immediately, include CVE ID and affected version range
- **Moderate severity** — flag if the package is in `dependencies` (production)
- **Low/Moderate in devDependencies** — note but mark as lower priority
- **Critical or High in devDependencies** — still report at its severity. A dev-server or test-runner RCE executes on developer machines and in CI, which is where the credentials are. "It doesn't ship to production" bounds the blast radius, not the severity
- **`MAL-` prefixed OSV advisories** (known-malicious packages) — always Critical, regardless of scope. Note these come from `osv-scanner` or a direct OSV query; `npm audit` / `yarn audit` / `pip-audit` do not emit `MAL-` identifiers, so absence in their output is not evidence of absence

### What to Search For
- Missing lockfile entirely (non-deterministic installs); mixed lockfile + bare manifest where the lockfile is stale
- Wildcard or open-ended version ranges (`"lodash": "*"`, `requests>=2`, `serde = "*"`, `latest`) — "whatever resolves at install time" is a security regression risk
- Security-critical dependency names warrant advisory/deprecation checks; neither age nor an uncommented pin establishes a vulnerable version.
- Dependencies with known CVEs in the locked version, and transitive deps with published advisories. **Resolve the affected range from the audit output or OSV — never from a version written here.** Packages worth checking first because they recur and are widely deployed: `lodash`, `log4j`, `requests`, `urllib3`, `axios`, `tar-fs`, `postcss`, `request`, `node-fetch`, `minimist`.
  Any threshold in this file would be a **false negative generator**: a stale "safe above X" reads as a Pass, and the scanner writes a confident clean result on an affected version. Four such thresholds previously written here were each checked against OSV and all four were wrong — every one named a "safe" version that had since acquired advisories. Names age well; numbers do not.
- `requirements.txt` entries with no version constraint and no `--hash` pin
- Dev-only deps referenced in production code paths
- No `npm audit` / `pip-audit` / equivalent step in CI
- Prioritize advisory lookups for widely deployed package names above; no hardcoded safe-version thresholds.

### Actually Vulnerable
- No lockfile committed (anyone running install gets potentially different versions)
- A pinned version matching a Critical or High OSV / GHSA / CVE advisory, with no override or resolution
- Package manager audit returns Critical or High advisories for production dependencies
- Transitive deps resolving to known-malicious packages (`MAL-` OSV advisories, yanked-malicious registry entries)
- Security-critical package pinned to an end-of-life major version
- Production manifest using `latest` or `*` ranges with no lockfile committed
- Unconstrained `requirements.txt` (bare package names, no `--hash`)
- A lockfile pinning a yanked or deprecated package with a successor available
- The runtime itself pinned to an end-of-life line, or to an exact version below its line's latest security release (see Runtime version below)

### NOT Vulnerable
- Lockfile present and committed; versions outside any published vulnerable range
- Well-known packages from verified publishers, on current or recent major versions
- Vulnerabilities only in devDependencies not shipped to production
- Intentional transitive pins via `overrides` / `resolutions` in the manifest
- Internal / forked packages where the org maintains its own security review
- Package manager audit returns zero Critical/High findings
- Runtime pinned to a supported line at or above that line's latest security release, with the deployed pin agreeing with the local one

### Context Check
1. Is the lockfile committed to the repository?
2. Which runtime line is the project pinned to, where is the deployed pin (Dockerfile, CI, platform config), and is that line still receiving security releases?
3. Is the outdated package a dev-only dependency or shipped to production?
4. Does the project run automated dependency auditing (`npm audit` / `pip-audit` / `cargo audit` / equivalent) in CI?
5. Are version ranges constrained (`^1.2.3`, `~1.2.3`, or pinned) or open-ended (`*`, `latest`)?
6. Does the audit command show any Critical or High advisories? Report the CVE ID and affected package.

### Evidence Chain
A finding's Evidence block must show:
- The manifest or lockfile entry file:line pinning the affected package and version
- The advisory identifier (CVE / GHSA / OSV, including `MAL-`) with its affected version range, and that the locked version falls inside it
- The source of the advisory: audit command output (Active Audit Step) or, in pure-skill mode, the lockfile inspection that matched it
- The reachability result: import/call site file:line for the vulnerable function, or an explicit "(unreachable)" note with downgraded severity
- Scope: whether the package is in `dependencies` (production) or `devDependencies`

### Confidence Scoring
- **High**: audit command output matches a Critical/High advisory to the exact locked version; or a `MAL-` advisory — especially when reachability is confirmed or the package is a production dependency
- **Medium**: version-heuristic finding without deterministic audit output (visibly old pin, open-ended range, missing lockfile), or an advisory match where reachability could not be established
- **Low**: a transitive resolution that cannot be confirmed from the lockfile — tag `needs human verification`

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- All manifests and lockfiles listed under Detection
- `.github/workflows/*.yml` (check for audit steps)
- `.npmrc`, `.yarnrc.yml` (registry configuration)

### Reading the audit output

**npm rolls transitive severity up to the parent.** A top-level package can appear with `severity: high` and a version range while having **no advisory of its own** — the severity belongs to something in its tree. The tell is the `via` array: **advisory objects** mean the package itself is affected; **plain strings** name the dependency path and mean the finding belongs to a child. Report the child, name the parent as the path, and do not write "package X has CVE-Y" when `via` holds strings — that is a false positive generated by the authoritative step, and it survives Rules 1–4 because the tool output *is* the evidence.

Also: `fixAvailable` is either `false` or an object — never assume a shape. `false` on an EOL package means the fix is **removal or replacement**, not an upgrade; say so rather than recommending a version bump that does not exist.

**Advisory enrichment (Critical/High only).** The audit command gives the CVE/GHSA id, severity bucket, affected range, and patched version. For a Critical or High advisory, look the identifier up in the GitHub Advisory Database (`https://github.com/advisories?query=<CVE or GHSA id>`) to add exploit availability and the CVSS vector to the finding, then cite the advisory URL in the Evidence block. Cap this at five lookups per scan, highest severity first, and skip it entirely for Low and Moderate — the local audit output is already authoritative for those. Where the network is unavailable, say so in the finding rather than guessing the exploit status.

**Deprecation is registry metadata, not an advisory.** A deprecated package returns nothing from OSV and nothing from `npm audit`. Read the `deprecated` field on entries in the generated lockfile, or `npm view <pkg> deprecated`. Formally deprecated dependencies are durable findings that no advisory feed will ever surface.

### Reachability Analysis

After finding CVEs via the audit command, perform a reachability check to reduce noise. **It only ever downgrades on evidence you actually have.** If the project's source is not in scope, or the import graph cannot be resolved, reachability is **unknown** — keep the severity and record it as unknown per SKILL.md Rule 7, which caps un-traceable findings at Low *confidence* while keeping the finding. Do not treat "I could not check" as "not reachable": a manifest-only scan would otherwise downgrade every CVE in the project to Informational and report nothing.

1. **Read the advisory** to identify the vulnerable function/export in the affected package
2. **Search the project's imports** for that package (`import ... from 'package-name'` or `require('package-name')`)
3. **Trace whether the specific vulnerable function** is imported and called in the project
4. **If not reachable** → downgrade finding to Informational severity with note "(unreachable)"
5. **If reachable** → keep original severity and show the call chain

Example finding with reachability:
```
## Finding: CVE-2024-XXXXX in lodash@4.17.20
- **Vulnerable function:** lodash.template() (prototype pollution)
- **Reachable:** YES — imported in src/email/render.ts:3, called at line 47
- **Severity:** High (reachable)
```

vs:

```
## Finding: CVE-2024-YYYYY in axios@0.21.1
- **Vulnerable function:** axios.interceptors (SSRF via redirect)
- **Reachable:** NO — project imports axios but never uses interceptors
- **Severity:** Informational (unreachable)
```

### Runtime version — the dependency no lockfile lists

`npm audit`, `pip-audit`, `composer audit` and the rest audit packages. None of them audits the runtime
the packages run on. A project with a clean audit output can still run on a Node.js, PHP, Python,
Ruby, Go or Java line that stopped receiving security releases, or on a supported line pinned below
its latest security release — and a runtime bug reachable from an unauthenticated request (a
decompression bug in `fetch()`, a request-parsing bug in the web SAPI) is a vulnerability in every
route of the application at once. Say in the report that the package audit does not cover this, then
check it.

**Resolve status from the live schedule, never from a number written here.** Read the runtime's own
release schedule (the Node.js release schedule, the PHP supported-versions page, and their equivalents;
a community end-of-life tracker is a cross-check, not a source) and record the date you read it in the
Evidence block. Where the network is unavailable, report the pinned line and say its status was not
checked; do not guess. The same rule as package thresholds applies: names age well, numbers do not.

Read every pin, then decide which one is **deployed**. A `.nvmrc` governs laptops; the `Dockerfile`
`FROM` line, the CI setup action, or the platform runtime field governs production. Severity follows
the deployed pin. Where the pins disagree, report that as its own finding — the one that is tested is
not the one that runs.

- **End-of-life line** (no further security releases for that line) → **High**. The fix is a line
  migration, not a version bump; say so. Raise to Critical when a currently published advisory for
  that runtime is reachable from unauthenticated input in this project.
- **Supported line, exact pin below its latest security release** → **High** when a fixed advisory is
  reachable from untrusted input (outbound `fetch()` to an attacker-influenced URL, decompression of
  untrusted bytes, TLS hostname checks on user-supplied hosts, request parsing in a web SAPI);
  **Medium** otherwise. Cite the advisory and the fixed version from the schedule you read.
- **Major-only tag on a supported line** (`FROM node:24-alpine`, `node-version: 24`) → not a currency
  finding; the patch level resolves at build time. Check how: a cached base image keeps the old
  patch release until something pulls, so a CI build without `docker pull` / `docker build --pull`
  is still on whatever it pulled last. Category 42 owns the reproducibility side of an unpinned tag.
- **Pins disagree** (`.nvmrc` on one line, `Dockerfile` on another) → **Medium**, in addition to
  whatever the deployed pin earns on its own.
- **No pin anywhere** → report as a gap under Context Check 2; it is not a vulnerability by itself.

Evidence for a runtime finding: the pin quoted with file:line, which surface it governs (deployed or
local), the line's status and the latest security release as read from the schedule with the date
read, and — for a High — the import or call site that makes the runtime's advisory reachable, or an
explicit "reachability not established" with the severity held at Medium.

### Supply-chain ownership

Category 66 owns package-name deception and lifecycle-script behavior; Category 31 owns workflow trust, and Category 45 owns AI-tool configuration. Route each defect to its selected owner, without duplicate Findings. Category 27 owns advisory matches, deprecation evidence and lockfile/install reproducibility. Package age alone is not evidence of compromise; registry facts must be fetched, never guessed.

### Reference
The Active Audit Step above is the authoritative path — the package manager's own audit command queries the live advisory database, so it returns severity buckets, CVE links, and affected ranges that no amount of version-guessing can reproduce. Run it. Where the network is unavailable, enumerate pinned deps in the lockfiles and flag anything visibly old or matching a known advisory pattern; precision drops sharply without advisory data, so mark version-heuristic findings Medium confidence or below and say in the finding that no advisory lookup was possible.
