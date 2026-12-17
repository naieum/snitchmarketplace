# Coverage accounting

A scan is only trustworthy if the reader knows *what it actually covered*. Findings answer "what's
wrong"; coverage answers "where did you look, and where didn't you." Without it, a clean report is
indistinguishable from a shallow one. This reference defines the coverage discipline that turns
snitch's per-surface Pass-with-evidence (Rule 1 / Rule 7) into an explicit, auditable denominator.

## When surfaced

Every scan that produces a report. The Coverage section is rendered per
`references/report-template.md`; this reference defines what goes in it and the hard rule behind it.

## The hard rule: no silent sampling

Every **in-scope surface** must end the scan with one explicit disposition. There is no silent
state.

| Disposition | Meaning |
|---|---|
| **scanned — pass** | Reached and analyzed; no finding. Carries Rule 7 Pass-evidence per sink. |
| **scanned — finding** | Reached and analyzed; produced ≥1 finding. |
| **scanned — unreachable** | Reached and analyzed; the defect is real in the code but not reachable in this configuration (the sink sits behind a feature flag that is off, an unregistered route, a build target that is not shipped, or a dependency's code path this project never calls). Carries the same trace evidence as a finding **plus** the evidence for the unreachability claim, and the finding is reported at Informational severity — never dropped. This is the honest middle between "we found nothing" and "you are exploitable today". |
| **deferred — reason** | Deliberately not analyzed this run; the reason is stated (out of scope, time/scope budget, needs a tool not present, generated/vendored, requires human verification). |
| **unreadable — reason** | In scope and attempted, but the file could not be read or parsed (permission, encoding, size, binary). Counts as not scanned. Completeness is **partial**. |

**"Unreachable" is a claim that needs evidence, exactly like a finding.** Name the gate you read and
where it is set: the flag and its default, the router that never registers the handler, the build
config that excludes the file. "I could not find a caller" is not unreachability — that is a
partial trace at full severity, and Rule 7's "Confidence when the entry point is out of scope"
sets its confidence: Medium when the source is plainly a request object and only the registration
is missing, Low with `needs human verification` when the source itself is not established.

A surface that is silently skipped — scanned partially, sampled without saying so, or dropped
because the budget ran out — is a Rule 1 / Rule 6 violation. If you sample instead of enumerate,
say so and mark the rest **deferred**, with the sampling ratio. "Looks clean" is never a coverage
claim; "scanned N of N reachable sinks in these files, all pass with trace evidence" is.

## What the Coverage section records

1. **Mode** — `repository` | `scoped-path` | `diff` | `commit`
   (cross-reference `references/scan-planning.md`). Every scan in mode `diff` records `diff`,
   whether it read staged changes or the working tree. `commit` is a scan of a commit or range
   the user named.
2. **Inventory strategy** — how the surface list was built (route map, entrypoint enumeration,
   grep of sink patterns, changed-files for diff mode). Name it so the reader can judge blind spots.
3. **Completeness** — one of:
   - **complete** — every reachable in-scope surface for the selected categories was scanned-pass,
     scanned-finding, or scanned-unreachable; zero deferrals and zero unreadable surfaces.
   - **partial** — some surfaces deferred; each deferral is listed with a reason.
   - **unknown** — the inventory itself couldn't be fully established (e.g., dynamic dispatch /
     reflection / un-openable imports the scan couldn't follow). Say what blocked it.
4. **Surfaces table** — the in-scope surfaces each with its disposition + one-line reason. The
   unit is fixed: for a `sink-pattern` category, one surface per sink site
   reached; for any other category, one surface per file its checks read. A file counted for
   several categories is counted once per category. State the unit beside the count. For large repos, group by
   directory/module and give counts (`scanned 38 / deferred 4 / files 42`) plus the deferred list
   explicitly.
5. **Exclusions** — paths excluded by rule (tests, vendored, generated, `.snitch-ignore`) with the
   rule that excluded them, so an excluded surface is never mistaken for a clean one.

6. **For later comparison** — the target, the revision read, the selected category IDs and the
   scope reductions in effect, as `references/scan-history.md` requires.

## Categories vs surfaces

Coverage has two axes. Report them as separate numbers and never add them together:
- **Category coverage** — counts of categories: applicable, selected, run, Skipped-with-reason and
  Incomplete. In `quick` mode also the candidates the cap omitted, per
  `references/smart-detection.md`.
- **Surface coverage** — counts of surfaces within the categories that ran: scanned-pass,
  scanned-finding, scanned-unreachable, deferred and unreadable. This is the axis that's easy to
  fudge and the one the hard rule protects.

In mode `quick`, "applicable" is the candidate set the triggers produce
(`references/smart-detection.md`); in every other mode it is the selected categories that have a
surface in the scope. In every mode, a selected category that has no applicable surface in the
scope is a Skip with that reason. It is not a Pass. In a scoped scan, a category is applicable when it has a surface
inside the scope.

A Skipped category is not counted as run. Run, Skipped and Incomplete add up to selected.

Two cases sit between those axes:

- **A check Skip inside a category that ran.** One check of the category cannot be decided
  because its deciding fact is outside the files and no user statement supplies it: a lifetime
  set in a provider dashboard, an advisory or registry lookup with no network, a broker ACL
  managed elsewhere. Record it under "Skipped and Incomplete" as a check Skip with the reason and
  what would unblock it. The category still counts as run. A check Skip is not a surface: it is
  not counted as deferred and does not by itself make completeness partial. Where a category
  file says the case is a Low-confidence Finding instead, the category file decides.
- **A referenced file that is not in the tree.** Code imports or names a module, template or
  configuration file that the scope does not contain. Record it as a deferred surface with the
  reason `referenced, not in the tree`, so completeness is partial, unless the user states the
  tree is complete; then say the reference is unresolved and keep the completeness the surfaces
  give.

## A defect seen outside the scope

A scoped scan or a diff scan may read files outside its scope to complete a trace. A defect seen
there is not a Finding of this scan. It may be listed once under Coverage as
`seen outside the scope, not assessed`, naming the file and the category, with no severity, no
count and no status. When the baseline already holds a Finding at that place, leave the line
out: that Finding is `not reassessed` (`references/scan-history.md`) and nothing else is said
about it.

A category that ran can still have deferred surfaces, and a category the Quick cap omitted has no
surfaces at all this run. Label each number with its axis ("9 of 14 applicable categories",
"38 of 42 surfaces").

## Severity of an unreachable defect

A **scanned — unreachable** defect is reported as a Finding at **Informational** severity with
its original severity noted ("would be High if reachable"). Informational is a severity, not a
confidence level: the confidence of an unreachable Finding describes how well the unreachability
is evidenced. `references/report-template.md` owns how Informational appears in the report and in
each export.

## Forbidden claims

- "Scanned the codebase" / "no issues found" without the surfaces table + completeness label.
- A **complete** label while any surface was sampled, time-boxed, or dropped — that's **partial**.
- Treating an excluded or deferred surface as evidence of safety. Absence of a scan is not a pass.

## Feeds

The Coverage section pairs with `references/scan-ledger.md` (per-surface/finding receipts make the
dispositions reconstructable) and `references/finding-identity.md` (stable IDs let coverage be
compared across runs / in diff mode).
