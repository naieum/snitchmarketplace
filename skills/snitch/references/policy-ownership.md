# Policy ownership

Each shared policy has one owner file. Other files link to the owner and do not restate the
rule. When two files disagree, the owner is right and the other file is a defect to report.
`SKILL.md` routes to these files and carries one-line reminders only.

| Policy | Owner | Used by |
|---|---|---|
| Evidence, tracing and the seven rules | `references/anti-hallucination.md` | every category, grader, report |
| Who can instruct the scan, configuration, custom rule loading | `references/trust-boundaries.md` | SKILL.md, config file, memory, custom rules |
| Optional host capabilities, and scan versus independent verification | `references/host-capabilities.md` | SKILL.md, parallel scanning, Ultra, scan actions |
| Finding identity, anchors, counting, canonical string, digest, matching | `references/finding-identity.md` | report, suppressions, history, ledger, grader, exports |
| Triage, `.snitch-ignore`, inline ignores, legacy migration | `references/fp-handling.md` | scan actions, walkthrough, report |
| Comparison statuses and resolution evidence | `references/scan-history.md` | scan actions, walkthrough, report |
| Surface dispositions and completeness | `references/coverage-accounting.md` | report, ledger, history |
| Redaction | `references/redaction-gate.md` | every output path |
| Grading policy, thresholds, severity cutoff | `references/grader.md` | SKILL.md mode table, config file |
| Quick scan selection, ranking, cap and stack guide mapping | `references/smart-detection.md` | SKILL.md, scan planning, monorepo |
| Preset group membership | `categories/_index.md`, described in `references/category-groups.md` | SKILL.md mode table, custom selection |
| Category identity, Type, Status, CWE and OWASP mapping | `categories/_index.md` | everything that names a category |
| Report layout and severity vocabulary | `references/report-template.md` | SARIF, CSV, tickets, VEX, compliance report |
| Resumable scan records | `references/scan-ledger.md` | long scans, Ultra |
| Batch sizing | `references/parallel-scanning.md` | Ultra |
| Verifier procedure | `references/ultra-scan.md` | mode `ultra` only |
| Menus and post-scan actions | `references/scan-actions.md` | SKILL.md steps 1 and 4 |
| Severity of a Finding | the category file's `### Severity` section or tiers; `references/standards-table.md` when the category file gives none | every category, grader, report |
| Which category reports a defect that two selected categories both describe | the category file of the object where the fix goes; a stack guide's "Which category owns a defect" table where it has one | every category, stack guides |

One defect is one Finding under one category. When two selected categories both describe it,
report it under the category whose file names that sink or setting, and under the category of the
object where the fix goes when both name it. Cite the other category in the Finding instead of
adding a second one. When the owner is not selected, the defect is reported only if a selected
category's file names that sink or setting: then that category reports it, with the CWE and
anchor the owner would use, and the Finding names the owner. When no selected category's file
names it, it is out of scope and is not reported (SKILL.md scope rule). A Supabase SQL object (table policy, view, `security definer` function,
bucket) belongs to category 06; the application handler that calls it belongs to category 28.
