# Ultra Scan — multi-agent audit (mode `ultra` only)

A higher-rigor execution mode for the same audit: parallel scanner subagents find candidates, fresh-context verifier subagents independently confirm the serious ones, then results are merged into the standard report. The methodology is unchanged (Rules 1-7, the evidence format, the scope rule); only the orchestration differs.

Ultra runs only when the user explicitly selects mode `ultra` (its menu entry, `--ultra`, or a "verified" / "multi-agent" request). It is never an automatic upgrade — plain parallel batching (`references/parallel-scanning.md`) is what large scans get by default. Ultra upgrades the category set the user named. With no set named, it upgrades the `quick` selection (`references/smart-detection.md`, cap included); the recorded mode is `ultra`.

## Capability gate

Use Ultra only when the host can spawn subagents. If it cannot, follow `references/host-capabilities.md`: tell the user before scanning, run the selected categories sequentially, label the report `ultra requested — independent verification not performed`, record Scan mode `ultra (verification unavailable)`, and give every Finding `Verified: no`. Never describe a scan as verified or multi-agent-verified if no verifier subagent ran.

## Scan start

Before Phase 1, print the scan plan and, in the same visible output, the threat-model offer
(`references/threat-model.md`): one line saying a threat model is available and what answering
does. Do not wait for the answer. Recording `Threat model: offered, not produced` in the Audit
metadata does not replace this line; the offer must appear where the user can answer it. Where the
host cannot take input, print the offer anyway and say the scan proceeds without one.

## Phase 1 — Fan-out scanners

Run the standard subagent fan-out per `references/parallel-scanning.md` (batch sizing, scanner prompt contents, structured candidate output). Ultra adds nothing here — the difference is Phase 2. With three or fewer categories there is no fan-out: Phase 1 runs in the orchestrator, Phase 2 still runs in verifier subagents, and Execution is recorded as `sequential + verifiers`.

## Phase 2 — Adversarial verification (the core value)

For every Critical and High candidate (and any Medium a scanner marked Low-confidence), spawn a fresh-context verifier subagent. Its job is to REFUTE:

- Re-run the Rule 7 source-to-sink trace independently from the cited file:line, opening the files itself.
- Return `confirmed`, `refuted`, or `needs-human`, with its own evidence. Default to `refuted` or `needs-human` when uncertain.

What each vote does to a candidate that was sent to a verifier:

- `confirmed`: reported as a Finding with `Verified: yes` and the vote count.
- `refuted`: moved to the "Filtered (verifier-rejected)" appendix with the refutation reason.
- `needs-human`: reported at Low confidence with `needs human verification` and `Verified: no`.

For Critical and High, optionally run two independent verifiers and confirm on agreement; a split
vote is `needs-human`. Candidates that were not sent to a verifier (Medium at High or Medium
confidence, and Low) are reported with `Verified: not attempted`.

**What a verifier is given.** The candidate (category, ruleId, anchor and the cited file:line),
the quoted Evidence lines, and the category file. It is not given the scanner's trace,
classification, severity rationale or conclusion, so it reaches its own. The orchestrator
re-reading the code, and the grader, are not verifiers.

## Phase 3 — Merge and report

1. Dedupe across batches by canonical identity (`references/finding-identity.md`), keeping sibling instances apart; sort by severity.
2. Generate the standard report via `references/report-template.md`.
3. Annotate each surviving finding with how it was verified, e.g. `Verified: 2/2 independent traces confirmed`. Add the report's **Verification method** line (`references/report-template.md`): what each verifier was given and what it was not given, and that each verifier opened the files itself. In the Summary's "performed on X of Y Findings", X counts only Findings with `Verified: yes`; a `needs-human` vote is not counted.
4. List refuted candidates in a "Filtered (verifier-rejected)" appendix with the refutation reason. Visible, not silently dropped.

## Orchestration notes

- Prefer non-blocking dispatch: keep orchestrating while subagents run; intervene if one goes off track or lacks context.
- Audit every orchestrator status line against the reads that actually happened (SKILL.md STEP 2).
- Apply Rule 5 defensive framing in every subagent prompt; if a subagent turn is refused, mark that category Incomplete in the report.

## Cost

Ultra spends more tokens (N scanners + M verifiers) to buy higher precision and recall and faster wall-clock. Use it for thorough, pre-deploy, or large scans, not quick checks.
