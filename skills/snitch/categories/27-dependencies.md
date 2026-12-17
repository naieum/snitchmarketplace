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

**When no audit command can run** (no network, no package manager on the host): record the
advisory check as a Skip with that reason and what would unblock it, and still perform every check
that needs no feed: the lockfile, the version ranges, the `deprecated` fields, the CI install and
audit steps, and the runtime pins. Never judge an advisory from memory. An audit result that
arrives with the task (pasted `npm audit` output, a statement that the audit is clean) is recorded
as supplied, with who supplied it; it is not a Pass this scan earned and it does not replace the
Skip.

### What to Search For
- Missing lockfile entirely (non-deterministic installs); mixed lockfile + bare manifest where the lockfile is stale
- Wildcard or open-ended version ranges (`"lodash": "*"`, `requests>=2`, `serde = "*"`, `latest`) — "whatever resolves at install time" is a security regression risk
- Security-critical dependency names warrant advisory/deprecation checks; neither age nor an uncommented pin establishes a vulnerable version.
- Dependencies with known CVEs in the locked version, and transitive deps with published advisories. **Resolve the affected range from the audit output or OSV — never from a version written here.** Packages worth checking first because they recur and are widely deployed: `lodash`, `log4j`, `requests`, `urllib3`, `axios`, `tar-fs`, `postcss`, `request`, `node-fetch`, `minimist`.
  Any threshold in this file would be a **false negative generator**: a stale "safe above X" reads as a Pass, and the scanner writes a confident clean result on an affected version. Four such thresholds previously written here were each checked against OSV and all four were wrong — every one named a "safe" version that had since acquired advisories. Names age well; numbers do not.
- `requirements.txt` entries with no version constraint and no `--hash` pin
- Dev-only deps referenced in production code paths
- No `npm audit` / `pip-audit` / equivalent step in CI, in a repository whose CI configuration is in scope
- A CI install command that does not hold the build to the committed lockfile (`npm install` where
  `npm ci` would fail on a lockfile that disagrees with the manifest). For another package manager,
  read its documentation for the install mode that fails on lockfile drift; do not assume one
- Prioritize advisory lookups for widely deployed package names above; no hardcoded safe-version thresholds.

### Actually Vulnerable
- No lockfile committed (anyone running install gets potentially different versions)
- A pinned version matching a Critical or High OSV / GHSA / CVE advisory, with no override or resolution
- Package manager audit returns Critical or High advisories for production dependencies
- Transitive deps resolving to known-malicious packages (`MAL-` OSV advisories, yanked-malicious registry entries)
- Security-critical package pinned to an end-of-life major version
- Production manifest using `latest` or `*` ranges with no lockfile committed
- The same open-ended range with a lockfile committed: a lesser Finding, because the lockfile pins
  what installs today and the range decides only what the next lockfile update takes (see Severity)
- Unconstrained `requirements.txt` (bare package names, no `--hash`)
- A lockfile entry, or the registry, marking a package deprecated or yanked. The quoted
  `deprecated` message is the evidence; a named successor is not required
- CI configuration in scope that installs dependencies and runs no advisory check, or installs
  with a command that does not fail when the lockfile and the manifest disagree
- The runtime itself pinned to an end-of-life line, or to an exact version below its line's latest security release (see Runtime version below)

### NOT Vulnerable
- Lockfile present and committed; versions outside any published vulnerable range
- A bounded range (`^1.2.3`, `~1.2.3`, `>=1.2 <2`) is not an open-ended range, with or without a
  lockfile. Do not report every caret range
- Well-known packages from verified publishers, on current or recent major versions
- Low or Moderate advisories only in devDependencies not shipped to production: note them at lower
  priority. A Critical or High advisory in a devDependency is still reported at its severity
  (Active Audit Step)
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
- For a Finding that rests on no advisory (an open-ended range, a missing or stale lockfile, a
  deprecation, a CI step, a runtime pin), the advisory and reachability lines above do not apply.
  Quote the manifest, lockfile, workflow or pin line that is the defect, and for an absence name
  what was searched for and where

### Severity

Each row is decided by what the files show. Use the first row that matches.

| Condition | Severity |
|---|---|
| A `MAL-` advisory, or a registry entry yanked as malicious, for a package the lockfile resolves | Critical |
| An advisory matching the locked version of a production dependency, reachable or reachability unknown | The advisory's own severity |
| The same, with the vulnerable function shown unreachable (Reachability Analysis) | Informational |
| A Critical or High advisory in a devDependency | The advisory's own severity |
| A Moderate or Low advisory in a devDependency | Low |
| An open-ended range (`*`, `latest`, `x`, `>=1.2` with no upper bound, a bare name in `requirements.txt` with no `--hash`) on a production dependency, and **no lockfile committed** for that manifest | High |
| The same open-ended range where a committed lockfile pins the resolved version | Low |
| No lockfile committed for a manifest that declares dependencies | Medium |
| A committed lockfile that does not satisfy its manifest (a declared package missing from it, or a locked version outside the declared range) | Medium |
| A production dependency the lockfile or registry marks deprecated or yanked, which the scanned source imports, or whose use cannot be checked because the source is out of scope | Medium |
| A deprecated or yanked dependency with no import in the scanned source, or declared only under devDependencies | Low |
| A dependency pinned to a major line its maintainers have declared end-of-life, status read from the project's own page with the date read | Medium |
| CI configuration in scope installs dependencies and no workflow runs an advisory check | Low |
| A CI install command that does not fail on lockfile drift, with a lockfile committed | Low |
| The runtime | See Runtime version below |

An open-ended range with no lockfile is two Findings, the missing lockfile and the range: adding a
lockfile leaves the range to decide the next update, and bounding the range leaves installs
unpinned. With no CI configuration in scope, the two CI rows have no subject: record that under
Context Check 4 and report neither.

### Identity

- **Rule IDs.** `dependencies.advisory-match`, `dependencies.malicious-package`,
  `dependencies.open-ended-range`, `dependencies.missing-lockfile`, `dependencies.stale-lockfile`,
  `dependencies.deprecated-package`, `dependencies.eol-major`, `dependencies.no-ci-audit`,
  `dependencies.unlocked-ci-install`, `dependencies.runtime-eol`, `dependencies.runtime-behind`,
  `dependencies.runtime-pins-disagree`.
- **A Finding about one package** is anchored at the manifest entry that declares it
  (`package.json::dependencies.request`), one Finding per package per rule ID. The lockfile entry
  and its `deprecated` field are Evidence, not the anchor. Two deprecated packages are two
  Findings. A transitive package that no manifest declares is anchored at its lockfile entry
  (`package-lock.json::node_modules/<name>`), because no manifest entry exists.
- **A missing or stale lockfile** is one Finding per manifest, anchored at the manifest's
  dependency table (`package.json::dependencies`, `composer.json::require`).
- **A CI Finding** is anchored at the job that installs the dependencies
  (`.github/workflows/ci.yml::jobs.test`). A missing audit step and an unlocked install in one job
  are two Findings with two rule IDs: each is fixed without the other.
- **A runtime Finding** is anchored at the deployed pin: the stage of the Dockerfile whose `FROM` instruction
  names the runtime (`Dockerfile::<module>` for an unnamed stage, `Dockerfile::<stage>` for one
  named with `AS <stage>`, with `FROM` as the `instance`), the CI job, or the platform runtime
  key. One Finding per runtime per rule ID. Every other pin of the same runtime
  is Evidence in that Finding.

### CWE by finding class

The manifest's `CWE-1395` is the default. Tag each Finding with the row that fits; the default is
accepted where a row names another.

| Finding | CWE |
|---|---|
| Advisory match, malicious package | CWE-1395 (Dependency on Vulnerable Third-Party Component) |
| End-of-life runtime line, end-of-life major, deprecated or yanked package | CWE-1104 (Use of Unmaintained Third Party Components) |
| Open-ended range, missing or stale lockfile, unlocked CI install | CWE-1357 (Reliance on Insufficiently Trustworthy Component) |
| Runtime behind its line's security release, pins disagree, no advisory check in CI | CWE-1395 |

### Confidence Scoring
- **High**: audit command output matches a Critical/High advisory to the exact locked version; or a `MAL-` advisory — especially when reachability is confirmed or the package is a production dependency
- **High** also: a fact read directly from a file in scope, with the line quoted: a `deprecated`
  field in the committed lockfile, an open-ended range in the manifest, a lockfile absent from a
  directory that was listed, a CI install or audit step, a runtime pin together with the schedule
  that was read. The defect is the quoted line; nothing is inferred
- **Medium**: a visibly old pin judged with no advisory or schedule read, or an advisory match where reachability could not be established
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

A Dockerfile or platform runtime field is the deployed pin for the directory it builds. Assume it
ships unless a file in scope says otherwise (a path under `test/` or `examples/`, a compose profile
used only for development), and state the assumption. The assumption alone does not lower
confidence. Where a schedule is supplied with the task because the network is unavailable, use it
as the schedule read and cite it with its date; "status was not checked" is for a run that has no
schedule at all.

**An advisory or schedule that does not mention a line says nothing about that line.** Vendors stop
assessing a line when it reaches end-of-life, so an advisory's affected list usually names
supported lines only. Decide from what the advisory or schedule states:

| What the source states about the pinned line | Treat the advisory as |
|---|---|
| Names the line as affected, with or without a fix | Affecting the line. It can raise the Finding (below) |
| Names the line as not affected | Not affecting the line. Say so, with the quote |
| Does not name the line, and the line is end-of-life | Not assessed. Keep the end-of-life Finding at its own tier, name the advisory, and say the vendor did not assess the line. Do not raise the severity on it and never write that the line is unaffected |
| Does not name the line, and the line is supported | Not affecting the line, as far as the source shows. Quote the affected list |

A schedule that omits a line altogether (no row, no status) leaves the line's status unknown:
record a Skip for that pin's currency check and name the page that would settle it. Do not infer
end-of-life from a version number.

- **End-of-life line** (no further security releases for that line) → **High**. The fix is a line
  migration, not a version bump; say so. Raise to **Critical** when all three hold: a published
  advisory names this line as affected; the line has no fixed release; and the advisory is
  reachable from unauthenticated input in this project. Reachable means either a call site in
  scope that passes untrusted input to the affected runtime function, quoted, or an advisory that
  states the bug is reached through the runtime's own request handling before application code
  runs, on a pin that runs that request handling (a web SAPI image, an application server image).
  The tier is the Finding's severity. The advisory's own rating goes in the Evidence and does not
  cap it.
- **Supported line, exact pin below its latest security release** → **High** when a fixed advisory is
  reachable from untrusted input (outbound `fetch()` to an attacker-influenced URL, decompression of
  untrusted bytes, TLS hostname checks on user-supplied hosts, request parsing in a web SAPI);
  **Medium** otherwise. Cite the advisory and the fixed version from the schedule you read.
- **Major-only tag on a supported line** (`FROM node:24-alpine`, `node-version: 24`) → not a currency
  finding; the patch level resolves at build time. Check how: a cached base image keeps the old
  patch release until something pulls, so a CI build without `docker pull` / `docker build --pull`
  is still on whatever it pulled last. Category 42 owns the reproducibility side of an unpinned tag.
- **Pins disagree** (`.nvmrc` on one line, `Dockerfile` on another) → **Medium**, in addition to
  whatever the deployed pin earns on its own. One Finding per runtime, listing every pin. A local
  or CI pin that sits on an end-of-life line and differs from the deployed pin is Evidence in this
  Finding, not a second end-of-life Finding: the deployed pin carries the end-of-life severity.
- **No pin anywhere** → report as a gap under Context Check 2; it is not a vulnerability by itself.

Evidence for a runtime finding: the pin quoted with file:line, which surface it governs (deployed or
local), the line's status and the latest security release as read from the schedule with the date
read, and — for a supported line reported at High, or an end-of-life line raised to Critical — the
import or call site (or the advisory's own statement about request handling) that makes the
runtime's advisory reachable. Without it, say "reachability not established" and hold the severity
at the lower tier: Medium for the supported line, High for the end-of-life line.

### Supply-chain ownership

Category 66 owns package-name deception and lifecycle-script behavior; Category 31 owns workflow trust, Category 33 owns unused packages and build or test tools listed under production `dependencies`, and Category 45 owns AI-tool configuration. Route each defect to its selected owner, without duplicate Findings. Category 27 owns advisory matches, deprecation evidence and lockfile/install reproducibility. A package that is both deprecated and unused carries one Finding here and one under Category 33 when both are selected: the defects and the rule IDs differ. Package age alone is not evidence of compromise; registry facts must be fetched, never guessed.

### Reference
The Active Audit Step above is the authoritative path — the package manager's own audit command queries the live advisory database, so it returns severity buckets, CVE links, and affected ranges that no amount of version-guessing can reproduce. Run it. Where the network is unavailable, enumerate pinned deps in the lockfiles and flag anything visibly old or matching a known advisory pattern; precision drops sharply without advisory data, so mark version-heuristic findings Medium confidence or below and say in the finding that no advisory lookup was possible.
