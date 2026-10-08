# Archetype: CLI / Library / API

## The buying shape

Installed or called by a developer: command-line tools, packages, SDKs, APIs, self-hosted
services. Design default: assume the evaluator decides from the README in one sitting, so the
README is the landing page, the install one-liner is the conversion action and the docs are
the onboarding. Often pairs with snitch-devready; the repo is the product surface.

## Decisions to make

Emit each as a line per blueprint-doc.md, Line grammar.

- Decision: primary distribution channel. The registry or install path the audience already
  uses; one primary now, extras Deferred with triggers. The channel decides the install
  one-liner. Options: a package registry, a binary release, a container image, a hosted API,
  or an agent-callable interface (for example an MCP server) when the tool's users work from
  agent hosts. The agent interface is one channel option here, not positioning.
- Decision: the 60-second proof. The smallest real command-plus-output or
  request-plus-response, reproducible by a stranger. If the proof needs setup (keys, config,
  services), shrink the setup before writing docs around it.
- Decision: versioning and breakage posture. Semver commitment, what pre-1.0 means, how
  breaking changes are announced. Changelog discipline starts at the first release.
- Decision: release integrity. Signed releases, SBOM or provenance attestations (for example
  Sigstore signing, SLSA provenance, registry trusted publishing), and whether a checksum
  file ships with binaries. Default (default, override any time): trusted publishing from CI
  with provenance on, plus signed tags. Reason: cheap at the first release, costly once users
  pin versions.
- Default (default, override any time): telemetry none. Reason: a surprise phone-home costs
  more trust than usage data earns. If opt-in telemetry is chosen, the README discloses it
  and the claim inventory carries exactly what is collected. Rejected: opt-out telemetry.
- Decision: license and name. The license is a distribution decision; the name must be free
  on the chosen channel before the README brands it.
- Default (default, override any time): conversion action is install or first call, proxied
  by what the channel measures (downloads, stars, API signups; counts are noisy); activation
  is the proof succeeding on the user's machine. Reason: "doesn't work" issues against the
  quickstart are the activation-failure signal, and their triage is someone's recorded job.
- Hybrids (a marketing site once the README cannot carry positioning, a hosted tier): merge
  per blueprint-doc.md, Hybrids.

## Surface inventory and build order

1. README. Reason: the landing page. Depends on: wedge, channel, proof.
2. Quickstart. Reason: the proof expanded to the first real use case. Depends on: proof.
3. Error-message surface. Reason: errors are UI; a standing spec for all code. Depends on:
   nothing.
4. Reference docs. Reason: generated from source so they cannot drift. Depends on: a public
   API stable enough to document.
5. Changelog and release notes. Reason: from the first release. Depends on: versioning.
6. Release pipeline. Reason: signed and attested from CI. Depends on: release integrity.

## Per-surface specs

Format: Job; sections; Wiring (build-defaults.md items that apply; most web items wait for a
site); Failure path where there is an action; Done-when seeds `T-<surface>-NN`, one a refusal.

- **README** (`readme`). Job: a stranger knows what this does and for whom, installs it and
  sees it work. Sections: one sentence of wedge; install one-liner; the proof with real
  output; honest feature list from the claim inventory (no "blazingly fast" without a
  benchmark); limits and non-goals; license, versioning posture, how to get help. Wiring:
  package metadata (description, keywords, repo link) written once; it is the channel's
  search surface. Done-when: T-readme-01 the install one-liner works on a clean machine;
  T-readme-02 the proof output matches a fresh run; T-readme-03 a performance or
  compatibility claim absent from the claim inventory is refused.
- **Quickstart** (`quickstart`). Job: the first real use case end to end. Wiring: CI runs it
  on a clean environment on every release. Failure path: a failing step names the fix in the
  error, not only in the doc. Done-when: T-quickstart-01 CI passes the quickstart on a clean
  environment; T-quickstart-02 every command block is copy-paste runnable; T-quickstart-03 a
  step that depends on setup the quickstart does not show is refused.
- **Error messages** (`errors`). Job: the error names the fix. Spec: what failed, why, the
  next command or doc link; never a stack trace as the only output. Failure path: this
  surface is the failure path; an unknown error still says where to report it, with version
  and environment. Done-when: T-errors-01 every user-facing error includes a next action;
  T-errors-02 errors print the version; T-errors-03 an error that exposes a secret or token
  is refused.
- **Reference docs** (`reference`). Job: look up any public symbol or endpoint. Wiring:
  generated from source or from the OpenAPI spec. Done-when: T-reference-01 the build fails
  when a public symbol lacks docs; T-reference-02 the spec and the docs are one artifact;
  T-reference-03 a hand-edited copy of generated reference is refused.
- **Changelog** (`changelog`). Job: what changed and whether it breaks. Wiring: one entry per
  release, breaking changes first; format per snitch-docwriter. Done-when: T-changelog-01
  every tagged release has an entry; T-changelog-02 breaking changes are labelled;
  T-changelog-03 a release without an entry is refused by CI.
- **Release pipeline** (`release`). Job: a user can verify what they installed. Wiring:
  provenance attestation, signed tag, checksums for binaries. Failure path: a signing or
  attestation failure blocks publish and reports which step. Done-when: T-release-01 the
  published artifact carries verifiable provenance; T-release-02 the checksum file matches
  the binaries; T-release-03 a manual publish from a developer machine is refused.

## Day-one wiring

Per build-defaults.md where a web surface exists. Archetype-specific additions:

- CI running the quickstart against a clean environment.
- Issue templates capturing version and environment; a SECURITY.md contact if the tool
  handles anyone's data or secrets.
- For APIs: an OpenAPI or equivalent spec from day one; docs, SDKs and the proof derive from
  it instead of drifting independently.

## Deferred

Each with reason and trigger: a marketing website (the README cannot carry positioning);
logo and branding; comparison pages; a blog; secondary distribution channels (users ask for
one by name); opt-in telemetry (a question only usage data answers).

## Hand-offs

snitch-devready for the repo's agent-readiness; snitch-docwriter for README, docs and
error-message prose (the one archetype where docwriter, not focusedcopy, owns the words);
snitch-cmo when launch posts and channel distribution are wanted; snitch-security before
publishing anything that handles credentials or user data.
