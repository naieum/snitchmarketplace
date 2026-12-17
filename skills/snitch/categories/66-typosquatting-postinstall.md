## CATEGORY 66: Typosquatting & Malicious Install Scripts
> Type: posture · Groups: infra-supply-chain · CWE: CWE-1357

Category 27 (Dependencies) handles known-CVE audit against the package database. This category catches supply-chain risk BEFORE a CVE is published: typosquatted names, dependency confusion, and lifecycle scripts that run on install.

### Detection
- `package.json`, `package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`, `bun.lockb`
- `requirements.txt`, `Pipfile`, `pyproject.toml`, `poetry.lock`, `uv.lock`
- `Gemfile`, `Gemfile.lock`, `composer.json`, `go.mod`, `Cargo.toml`

### What to Search For
- Package names that are one-edit-distance off a popular package (`reqeusts` vs `requests`, `expres` vs `express`, `crossenv` vs `cross-env`, `axois` vs `axios`, `lodahs` vs `lodash`)
- Packages matching the name of a known internal/scoped package but installed from the public registry (dependency confusion — `@yourorg/foo` expected, bare `foo` present)
- Scoped packages with a scope the organization does not own
- Packages with suspicious naming signals: single-character differences from top-1000 packages, homoglyphs (`rn` vs `m`, Cyrillic lookalikes), trailing digits (`express2`, `react-dom-util`)
- `package.json` lifecycle scripts that do anything beyond a build step: `preinstall`, `install`, `postinstall`, `prepare`, `prepublish`, `prepublishOnly` executing network fetches, shell pipelines, or base64/hex-decoded payloads
- When each script runs decides who it reaches, so say which case applies (npm CLI documentation, read 2026-12-16; confirm for another package manager or an old npm): `preinstall`, `install` and `postinstall` run when the package is installed, in the project itself and as a dependency. `prepare` and the deprecated `prepublish` run on a plain `npm install` or `npm ci` in the project that declares them, and `prepare` also runs for a dependency fetched from git; neither runs for a dependency installed from a registry tarball. `prepublishOnly` runs only on `npm publish`, so it reaches the maintainer or the release job that publishes and nobody who installs
- Python packages with `setup.py` that runs code at install time (any non-trivial logic in `setup.py` is a red flag vs `pyproject.toml`)
- Git-URL dependencies (`"pkg": "git+https://github.com/..."`) pointing to forks or unverified accounts

### Actually Vulnerable
- Typo-close name with no prior install history in this repo's git log
- A direct dependency whose latest version added a `postinstall` step that was not present in prior versions
- A scoped namespace used in code but not claimed on the public registry (attacker can publish `@yourorg/foo` if the scope is unclaimed)
- Install script that runs `curl | sh`, writes to `~/.ssh`, reads env vars and POSTs them, or decodes obfuscated strings

### NOT Vulnerable
- Canonical/widely-used package, name exactly matches the popular one
- Install script is a clearly legitimate build task (compile native module, generate bindings)
- Private registry or internal mirror configured as the default, with public registry blocked or scope-pinned
- Lockfile pinned to a specific integrity hash that hasn't changed, for a package whose name and publisher check out. The hash rules out a later substitution of that version. It does not clear a deceptive name: a lockfile that pins a typosquat pins the typosquat

### Context Check
1. Does the package name exactly match the popular one, or is it a near-miss?
2. When was this dependency added? (Recent adds are higher risk — check `git log` for the lockfile.)
3. Does the install script do anything beyond build? If so, what and why?
4. For scoped packages: does your org actually own that scope on the registry?
5. Is there a private registry / scope-pinning / `.npmrc` config preventing dependency confusion?

### Evidence Chain
- The suspicious package entry quoted from the manifest/lockfile at file:line (name, version, and resolved registry URL where the lockfile records it)
- Why the name is suspect, stated explicitly: the popular package it shadows, the edit distance or homoglyph, or the unclaimed scope
- For install scripts: the lifecycle script quoted verbatim from `package.json` / `setup.py` at file:line, with what it executes (network fetch, shell pipeline, decoded payload)
- Reachability/impact link: whether the package actually installs (direct vs dev vs transitive dependency; lockfile presence) and which host executes the script (developer machine, CI runner)
- Registry configuration checked and quoted or shown absent: `.npmrc` / `.yarnrc` scope pinning, private-registry default, integrity hashes in the lockfile

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| A lifecycle script that runs on install (`preinstall`, `install`, `postinstall`, `prepare`, install-time code in `setup.py`), quoted, that downloads and runs code, runs a decoded or obfuscated payload, reads credentials or environment variables and sends them out, or writes to `~/.ssh` | **Critical** |
| The same behavior in a script that runs only on publish (`prepublishOnly`) | **High** |
| A package name one edit or one lookalike character away from a widely used package, with registry evidence of a different and recent publisher | **High** |
| A public, unscoped package that stands in for an internal scoped package; a scope the code depends on that nobody has claimed on the public registry, with no registry configuration that pins it | **High** |
| A near name where registry evidence is unavailable or mixed and some other evidence supports the suspicion (a recent swap in git history, an install script the real package does not have) | **Medium** |
| A git-URL dependency that points at a fork or an account that cannot be verified | **Medium** |
| An install script that does more than build and whose purpose could not be confirmed; a direct dependency whose latest version added an install script | **Medium** |
| The Low-confidence case: a naming signal alone, with no registry or script evidence | **Medium**, Low confidence, `needs human verification` |

- **One package, one Finding.** A deceptive name and that dependency's own install script are one
  Finding at the manifest entry. Do not raise it to Critical on an install script that was not
  read: the Critical row needs the script quoted.
- A lockfile integrity hash does not lower any row. It pins whatever the name resolved to.
- Say which hosts run the script (developer machines, the CI runner). The tier does not depend on
  it.

### Confidence Scoring
- **High**: a name one edit away from a widely used package together with registry evidence of a different, recent publisher, an unclaimed scope your code depends on, or an install script quoted verbatim doing network fetch / credential access / obfuscated-payload execution
- **Medium**: a near name where the registry evidence is unavailable or mixed, or an unverifiable git-URL dependency, or an install script that does more than build but has a plausible legitimate purpose (native compile, codegen) that could not be confirmed
- **Low**: heuristic naming signal only (trailing digits, unusual scope, recent add) with no corroborating registry or script evidence — tag `needs human verification`

### Files to Check
- `package.json` (all — root and in every workspace)
- `package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`, `bun.lockb`
- `.npmrc`, `.yarnrc`, `.yarnrc.yml` (registry + scope config)
- `setup.py`, `pyproject.toml` (for Python install-time code)
- `Gemfile`, `composer.json`, `go.mod`, `Cargo.toml`

### Reference
- CWE-1357: Reliance on Insufficiently Trustworthy Component
- CWE-1395: Dependency on Vulnerable Third-Party Component
- OWASP Top 10:2025 — A03 Software Supply Chain Failures
