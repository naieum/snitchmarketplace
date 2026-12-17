# Host capabilities

The skill runs on hosts that differ in what they allow. This file is the authority for what
each optional capability is used for and what the scan does when it is absent. The only
requirement is file read and search. Everything else degrades as written here.

Check a capability by using it, not by assuming it. Record in the report which capabilities
were unavailable and what was done about each.

| Capability | Used for | When it is absent |
|---|---|---|
| File read and search | Every scan. | The scan cannot run. Say so and stop. |
| User input during the run | The selection menu, the threat model, triage, fix approval. | With no arguments, run `quick`. Keep explicit arguments. The threat model is offered and not produced; the report says so. Print the post-scan options and stop. Never apply a fix or write a suppression. |
| File writing | Saved report, exports, `.snitch-ignore`, memory, ledger. | Print the report and any requested export inline, name the format, and state that saving was skipped. Never say a file was saved. |
| Subagents | Parallel batches (`references/parallel-scanning.md`) and Ultra verification (`references/ultra-scan.md`). | Scan sequentially. For `ultra`, follow the rule below. |
| Shell or a hashing tool | The optional digest in `references/finding-identity.md`. | Omit the digest and write `digest: not computed`. Identity still works from the canonical string. |
| Git | Diff scans, the `origin` remote for the target, the revision recorded in history. | Diff mode is unavailable: say so and offer a scoped scan of files the user names. Use the directory name for the target. Record the revision as `unknown`. |
| Network and package-manager tools | Advisory lookups in category 27 and the dependency references. | Mark those checks Skip with the reason. Never answer an advisory question from memory. |
| A clock | Dates in reports and ledgers. | Use a date the user or the host supplied. Otherwise write `date: unknown` and order ledger rows by ordinal. |

## Completed scan and independent verification

These are two different claims. Keep them apart in every mode.

- A **completed scan** means every selected category ran and every in-scope surface has a
  disposition, per `references/coverage-accounting.md`.
- **Independent verification** means a separate verifier with a fresh context reopened the
  code and confirmed the Finding, per `references/ultra-scan.md`. Parallel batches, the
  grader and a second read by the same scanner are not independent verification.

When `ultra` is requested and subagents are unavailable:

1. Tell the user before scanning that verification cannot run on this host.
2. Scan the selected categories sequentially.
3. Label the report `ultra requested — independent verification not performed`. Give every
   Finding `Verified: no`. Do not describe the scan or any Finding as verified or multi-agent.
   The field `Verified: no` and the label above are required.
4. Record Scan mode as `ultra (verification unavailable)` and Execution as `sequential`. Grading
   and the threat-model offer follow mode `ultra`: a configuration that names `ultra` in
   `required_scan_modes` still requires grading.

When verification ran for some Findings and not others, say which. An unverified Finding is
still reported, labeled as unverified. It is not dropped and not presented as confirmed.

## Execution by mode

| Mode | Execution |
|---|---|
| `diff` | Always sequential, whatever the category count. |
| Every other mode except `ultra`, with four or more categories | Parallel batches when subagents are available, sequential when not. The Findings must not depend on which was used. |
| `ultra` with four or more categories | Parallel batches plus verifiers: `parallel + verifiers`. |
| `ultra` with three or fewer categories | The orchestrator scans, then verifiers run: `sequential + verifiers`. |
| `ultra` when subagents are unavailable | Sequential, as above. |

Record the execution used (`sequential`, `parallel`, `parallel + verifiers`,
`sequential + verifiers`) in the report.
