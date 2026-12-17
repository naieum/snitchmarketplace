# Final Report Format

This file owns the report layout and the severity vocabulary that every export reuses. The
report leads with what a reader must act on and keeps the full detail below it.

## Severity and confidence are different fields

- **Severity** says how bad the defect is if it is real: `Critical`, `High`, `Medium`, `Low` or
  `Informational`. `Informational` is used for a defect that is evidenced but not reachable in
  this configuration (`references/coverage-accounting.md`) and for hardening notes with no direct
  security impact. It carries no CVSS score. Note the severity the defect would have if it were
  reachable.
- **Confidence** says how completely the Evidence establishes the Finding: `High`, `Medium` or
  `Low`. A Low-confidence Finding keeps its severity and carries `needs human verification`.

Never use one to adjust the other, and never write "Informational" as a confidence value.

## Counting rules

- Count each Finding once, by its canonical identity (`references/finding-identity.md`). Sibling
  instances are separate Findings. A table that groups Findings for display does not change the
  count.
- A Finding at Low confidence keeps its severity and is counted in the totals, and the Summary
  also states how many of the counted Findings are unconfirmed, so a reader never mistakes an
  unconfirmed High for a confirmed one.
- The severity totals at the top cover the main list only. Suppressed Findings and Findings
  below `min_confidence` (Needs Review) are counted on their own lines, by severity.
- Category counts and surface counts are different axes (`references/coverage-accounting.md`).
  Label each number with its axis.
- The same totals, identities and severities must appear in the Markdown report, in every export
  and in tickets.

```markdown
# Security Audit Report

## Summary
- **Overall Risk:** [Critical/High/Medium/Low | None evidenced] — [one sentence: the worst reachable confirmed Finding and what it exposes. An unconfirmed (Low-confidence) Finding does not set it; name it in the sentence when it is worse. With no Findings, "None evidenced" and the coverage that supports it]
- **Findings:** X Critical, X High, X Medium, X Low, X Informational
- **Of these, unconfirmed (Low confidence, needs human verification):** X — by severity
- **Suppressed:** X (by severity) · **Needs Review (below min_confidence):** X (by severity)
- **Needs human verification:** X Findings — [the short identities, or "none"]
- **Independent verification:** [not requested | performed on X of Y Findings | requested, not performed: reason]. X is the number of Findings with `Verified: yes`; Y is the number of Findings in the main list
- **Coverage:** [complete | partial | unknown] — categories: X run of X selected (X applicable); surfaces: X scanned of X in scope, X deferred, X unreadable
- **Recommended actions:** [up to five, most urgent first, each naming a Finding by its short identity]
- **Changes since last comparable scan:** [X new, X unchanged, X changed, X moved, X resolved, X reopened, X not reassessed, X unable to verify — or "no earlier scan", or "earlier scan not comparable: reason"]
- **Scope reductions:** [each setting that narrowed this report, its source file and the count it affected — or "none"]

## Audit metadata
- **audit_metadata.skill_version:** [SKILL.md metadata.version]
- **Target:** [target] (from [target_id | git origin | directory name]) · **Target root:** [directory]
- **Revision:** [commit, plus "dirty" when the tree had changes | unknown]
- **Scan mode:** [mode, or `ultra (verification unavailable)` per references/host-capabilities.md] · **Execution:** [sequential | parallel | parallel + verifiers | sequential + verifiers]
- **Selected categories:** [IDs]
- **Standards:** CWE Top 25 (2025), OWASP Top 10 (2025), CVSS 4.0
- **scan_mode_detected_features:** [comma-separated detected tech/features]
- **Stack guides loaded:** [files, or "none"]
- **Custom rules:** [loaded / skipped as invalid / excluded]
- **Host limits:** [capabilities that were unavailable and what was done, per references/host-capabilities.md — or "none"]
- **Redaction gate:** [clean | N values redacted] (every report)
- **Grading:** [ran | did not run: reason], settings from [configuration | defaults] (every report; when it ran, the `grader` block from references/grader.md follows)
- **Threat model:** [produced | offered, not produced | not offered]. "Offered" means the offer was printed at scan start (`references/threat-model.md`); this line records it and does not replace it
- **Verification method:** (mode `ultra` only) [what each verifier was given — the candidate's category, ruleId, anchor, cited file:line and quoted Evidence, plus the category file — and what it was not given — the scanner's trace, classification and conclusion; how many verifiers ran per candidate; that each opened the files itself | verification unavailable: reason]
- **recheck_candidates:** [canonical identities requiring post-fix verification]

## Coverage
- **Mode:** [repository | scoped-path | diff | commit]
- **Inventory strategy:** [how the surface list was built — route map / entrypoint enum / sink grep / changed-files]
- **Completeness:** [complete | partial | unknown]
- **Categories:** applicable [N] / selected [N] / run [N] / skipped [N] / incomplete [N] (run + skipped + incomplete = selected). In mode `quick`, omitted by the cap [N]: [IDs in rank order with tier and evidence]
- **Surfaces:** scanned-pass [N] / scanned-finding [N] / scanned-unreachable [N] / deferred [N] / unreadable [N] — list each deferred or unreadable surface + reason, and each unreachable one with the gate that makes it unreachable
- **Exclusions:** [paths excluded by rule — tests / vendored / generated — and the rule]
- **Seen outside the scope, not assessed:** [file and category, per references/coverage-accounting.md — scoped and diff scans only; omit when there is none]

<!-- Render per references/coverage-accounting.md. Hard rule: every in-scope surface ends with a
disposition (scanned-pass / scanned-finding / scanned-unreachable / deferred-with-reason /
unreadable-with-reason) — no silent sampling. A "complete" label requires zero deferrals and zero
unreadable surfaces; if any surface was sampled or time-boxed, it is "partial". A category the
Quick cap omitted is not a deferred surface and is never counted as covered. -->

## Changes since the last comparable scan
[Only when an earlier report exists. Render per references/scan-history.md: the overlap in
categories and surfaces first, then one list per status. Keep "not reassessed" and "unable to
verify" in their own lists.]

## Critical Findings

### 1. [Title]
- **Severity:** [Critical/High/Medium/Low/Informational] | CVSS 4.0: ~[score, omitted for Informational]
- **CWE:** CWE-[id] ([name])
- **OWASP:** A[nn]:2025 [category name]
- **Finding ID:** `[ruleId]@[anchor]` [`#instance` if siblings]
- **Identity:** `[canonical identity string from references/finding-identity.md]`
- **Digest:** `[sha256:… | not computed]`
- **File:** path/to/file.js:47
- **Evidence:** [exact code from file, secrets replaced with X's]
- **Risk:** [What could happen]
- **Fix:** [Specific remediation]
- **Priority:** P1 (Quick Win) | P2 (Important) | P3 (Plan) | P4 (Track)
- **Confidence:** High | Medium | Low [+ `needs human verification` and what is unknown]
- **Verified:** [yes: N/N independent traces | no | not attempted] (mode `ultra` only)
- **Status:** [new | unchanged | changed | moved | reopened] (only when compared with an earlier scan)
- **Blast Radius:** [public/internal endpoint, data type handled, traffic estimate] (Critical/High only)

**Finding presentation rules:**
- Order findings by priority: P1 first, then P2, P3, P4
- P1 = Critical/High severity + simple fix. P2 = Critical/High + moderate or complex fix. P3 = Medium, whatever the fix. P4 = Low or Informational.
- Use one section per severity that has Findings: Critical, High, Medium, Low, Informational.
- Findings with identical CWE + pattern may share a table (identity, file, line, context) and a shared fix. Each row keeps its own identity and counts as one Finding.
- Include before/after code snippets when the fix is a clear one-liner. For complex fixes, describe the approach.

## Attack Chains
[Only when `references/attack-chains.md` was loaded and found a chain, in that file's format. Omit otherwise.]

## Validation Signals

### VS-00X [Signal Name]
- **Status:** pass | warn | fail
- **Category Links:** [Category numbers from current scope]
- **Evidence:** path/to/file.ts:line -- [minimal proof snippet]
- **Impact:** [Why this assurance gap matters]
- **Recommended Action:** [Concrete next step]
- **Confidence:** high | medium | low

## Carried forward, not reassessed
[Only when a baseline was replaced. Each baseline Finding this run did not reassess or could not
verify: canonical identity, severity, and the scan that last assessed it. Not counted above.]

## Resolved earlier
[Canonical identity and resolving scan for each Finding resolved in this run or listed here by
the baseline. Kept so a returning defect is reported as reopened. Not counted above.]

## Needs Review
[Findings below `min_confidence`, in the same format, counted by severity in the Summary.]

## Suppressed
[Each Finding a `.snitch-ignore` entry or inline ignore suppressed, in the full Finding format
above so exports have every field, plus the suppression status (`false-positive`,
`accepted-risk` or `inline-ignore`), reason, approver, and the entry or annotation location. An
entry that suppressed a Finding appears only with that Finding. Then entries listed as
`suppression needs review`, `stale suppression` and `not reassessed`, then `Proposed migrations`
for legacy entries, per references/fp-handling.md.]

## Passed Checks
- [ ] <what the check confirmed, in the category's own terms> (Category <ID> - <manifest Title>)

## Skipped and Incomplete
[Each selected category that did not run or did not finish, with the reason and what would unblock it.]
```

## Passed Checks

Include only evidenced Passes for in-scope scanned categories, using titles from `categories/_index.md`. A Pass whose deciding file or setting was not read carries `(Medium confidence: <what was not read>)`; any other Pass carries no confidence. There is no one-Pass-per-category quota. Name the sweep and clean control or trace (SKILL.md Rule 7); zero findings alone is not a Pass. A category with no applicable control belongs under Skipped with its reason, and incomplete evidence belongs in coverage or verification notes.

Worked examples of the shape:

```
- [ ] No SQL injection found — 14 query sites traced, all parameterized (Category 1 - SQL Injection)
- [ ] Stripe webhook signatures verified at api/webhooks/stripe.ts:31 (Category 13 - Stripe Security)
- [ ] Resource ownership verified on all 9 mutating endpoints (Category 28 - Authorization & Access Control (IDOR))
```

## Report Footer

Append this line at the very end of the report:

`*Scanned by Snitch v[metadata.version] -- category count from the manifest. Get the latest version at https://snitchplugin.com.*`

## Saving

Save only after the redaction gate, and the grader when it runs, have finished. Preserve an
earlier report first (`references/scan-history.md`). State where the report actually went: a file
path the host confirmed, or "printed inline, not saved". Never name a file that was not written.

## Secret Redaction in Reports

`references/redaction-gate.md` owns redaction and covers every section above, including
identities, Suppressed entries and the comparison. When reporting findings involving secrets,
ALWAYS redact the actual values:
- `sk_live_abc123` -> `sk_live_XXXXXXXX` (a documented provider prefix may stay)
- `password: "secret123"` -> `password: "XXXXXXXX"`
- `postgresql://user:pass@host` -> `postgresql://user:XXXXXXXX@host`

Never describe a redacted value beyond its credential type and location: no prefix, length,
marker word or other detail of it (`references/redaction-gate.md`, Describing a redacted value).

## Worked Finding (illustrative, not scan evidence)

Example source `src/routes/search.js`:
```js
export function search(req, res, db) {
  const query = "SELECT id FROM products WHERE name = '" + req.query.name + "'";
  return db.query(query).then(rows => res.json(rows));
}
```

### SQL text built from request input
- **Severity:** Critical | CVSS 4.0: approximate, assess actual deployment
- **CWE:** CWE-89 (SQL Injection)
- **OWASP:** use the SQL-injection manifest row
- **Finding ID:** `sql-injection.query-text@src/routes/search.js::search`
- **Identity:** `snitch-id/1|dir:example|01|sql-injection.query-text|src/routes/search.js::search|-`
- **Digest:** not computed
- **File:** src/routes/search.js:2
- **Evidence:** `const query = "SELECT id FROM products WHERE name = '" + req.query.name + "'";`
- **Input trace:** request query field `req.query.name` (line 2) → SQL text `query` (line 2) → `db.query(query)` (line 3). In this illustrative complete handler there is no validation or parameter binding. A real report must also inspect route registration, middleware and the installed driver.
- **Classification:** User-controlled without effective protection at the SQL text argument.
- **Risk:** An unauthenticated caller can alter database query semantics if this handler is publicly registered as assumed here.
- **Fix:** Keep SQL text constant and bind the name through the installed driver's value-parameter API.
- **Priority:** P1
- **Confidence:** High when route registration and driver evidence confirm the stated assumptions. Medium when the handler's own request parameter establishes the source but its registration is not in scope. Low + `needs human verification` when the source itself is not established.
- **Blast Radius:** database permissions available to this route; do not invent data volume.
