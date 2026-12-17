# Scan selection and post-scan actions

## INTERACTIVE SCAN SELECTION

### Scan Selection Menu

Display this menu when no arguments are provided:

```
Security Audit for [project-name]
What would you like to scan?

[1]  Quick Scan (Recommended) — auto-detects stack, picks up to 10 relevant categories
[2]  Web Security — SQLi, XSS, CORS, SSRF, dangerous patterns, data leaks
[3]  Secrets & Auth — hardcoded secrets, authentication, rate limiting
[4]  Modern Stack — Stripe, auth providers, AI APIs, email, SMS, DB, Redis, Supabase, IaC
[5]  Compliance — HIPAA, SOC 2, PCI-DSS, GDPR, CCPA, SOX
[6]  Infrastructure & Supply Chain — dependencies/CVE, authz/IDOR, uploads, CI/CD, headers, IaC
[7]  Full System Scan — all active categories from the manifest (high token cost)
[8]  Governance & Compliance (Extended) — FIPS, governance, BC/DR, monitoring, data lifecycle
[9]  Custom Selection — pick categories by name or number
[10] Scan Changed Files Only (--diff) — git diff, pre-commit mode
[11] Ultra Scan (multi-agent) — parallel scanners + independent verifiers; highest rigor, higher token cost
[0]  Exit

Enter your choice (0-11):
```

### Menu Behavior

The SCAN MODES table maps each number to its mode. These are the extras that table does not carry.

- **[0]:** Display "Security audit cancelled. No changes made." and exit. **Invalid input:** display "Invalid choice. Please enter 0-11." and re-display the menu.
- **[1] `quick`:** Detect the stack, then build the set per `references/smart-detection.md` — collect every candidate, rank by evidence tier then category ID, cap at 10, never pad. Print the applicable, selected and omitted counts and name what the cap omitted.
- **[2]-[8] presets:** group-to-category mappings are in `references/category-groups.md`. **[9] `custom`:** the picker and the name-to-number map are in `references/custom-selection.md`.
- **[10] `diff`:** Get the changed files, then scan them + the sibling instances the change reaches (a changed shared helper/guard/template pulls its call sites into scope) — see `references/scan-planning.md` "Diff scans". Unchanged-but-still-safe siblings are context, not findings. **Which diff:** in a pre-commit context the subject is what is about to be committed — use `git diff --cached --name-only`. Everywhere else use `git diff HEAD --name-only` and add the untracked files from `git ls-files --others --exclude-standard`. Select the categories those files match, per the same section. Say which commands you ran; scanning the wrong one reports on code the user did not stage.
- **[11] `ultra`:** Read `references/ultra-scan.md`. With no category set named, `ultra` upgrades the `quick` selection. Capability-gate on subagent support; if unavailable, follow `references/host-capabilities.md`: tell the user, run the selected categories sequentially, and label the report as not independently verified.

---

**STEP 4: Post-Scan Actions**

After displaying the full report, present this menu:

```
Scan complete. What would you like to do?

[1] Run another scan
[2] Fix one by one
[3] Fix all (batch)
[4] Triage findings -- read references/fp-handling.md for triage flow
[5] Create tickets -- read references/ticketing.md for integration
[6] Verify fixes
[7] Compare to previous
[8] Export SARIF -- read references/sarif-output.md for format spec
[9] Export CSV -- read references/csv-export.md for column spec
[10] Generate SBOM (CycloneDX) -- requires a lockfile
[11] Generate VEX document -- read references/vex-generation.md
[12] Done
```

After a `compliance` scan for which the user named no framework, also list the evidence templates `references/compliance-report.md` can fill (SOC 2, HIPAA, PCI-DSS, GDPR, CCPA, SOX), so the user can ask for one.

- **Option 1:** Return to scan selection. Previous findings remain saved.
- **Option 2:** Read `references/interactive-findings.md` for a walkthrough. For each finding (by severity), display and ask "Apply this fix? [Yes / Skip / Stop]". Apply on Yes, skip on Skip, return to menu on Stop.
- **Option 3:** Show summary of all fixes, confirm "Apply all X fixes? [Yes / No]". Apply on Yes, return to menu on No.
- **Option 4:** For each finding, mark as false positive / accepted risk / confirmed (flow in `references/fp-handling.md`). Show each `.snitch-ignore` line before writing it; entries key on the canonical identity. Offer to migrate older `file:line` entries, and to record durable FP patterns in `.snitch/memory.md`.
- **Options 5, 8, 9, 11:** read the reference the menu line names and produce that artifact from the findings.
- **Option 6:** Re-scan only the fixed findings: for each entry in `recheck_candidates`, re-run the category's search + Rule 7 trace at that anchor and assign a status per `references/scan-history.md`. `resolved` needs quoted current code, not a missing identity.
- **Option 7:** Compare this scan with the preserved earlier report per `references/scan-history.md`. State the overlap in categories and surfaces first. Findings the current scan did not cover are `not reassessed`, never resolved.
- **Option 10:** Generate a CycloneDX SBOM from the project's lockfiles and save it to `SBOM.cdx.json`. Never during the scan — it is a deliverable the user asks for, not a side effect of auditing. Cover every ecosystem Category 27 covers, not npm alone. Emit `bomFormat`, `specVersion` (the current CycloneDX release the project's toolchain accepts — do not assume; state which you emitted), `version`, `metadata` (tool name from `tool_name`, timestamp), and `components`: each `type: "library"` with `name`, `version`, and `purl` (`pkg:npm/name@version`, `pkg:pypi/...`, and so on). If no lockfile exists, say so rather than emitting an empty document.
- **Option 12:** Display this exit message:
```
Security audit complete. Report: SECURITY_AUDIT_REPORT.md (or inline when file writing is unavailable).

Scanned by Snitch v[metadata.version] — category count from the manifest
Get the latest version: https://snitchplugin.com
```

---


`references/host-capabilities.md` owns behavior on restricted hosts. If the host cannot write files, print reports and requested exports inline, identify their formats, and say the save was skipped. Never claim a file was saved. Without input, print the post-scan options and stop; never apply fixes, write suppressions or create tickets.
