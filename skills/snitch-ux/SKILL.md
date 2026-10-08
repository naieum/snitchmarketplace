---
name: snitch-ux
description: "Design or review interfaces and UI copy against the user's task and decision path. Use for forms, onboarding, checkout, dashboards, navigation, clarity and conversion requests. Reports need surface evidence; dark patterns are refused. For security (use snitch-security), SEO and traffic (use snitch-marketing), accessibility conformance or legal exposure (use snitch-ada), a page's persuasion arc (use snitch-focusedcopy), positioning and brand options (use snitch-cmo), technical prose (use snitch-docwriter), or product decisions (use snitch-blueprint)."
license: MIT with Commons Clause
compatibility: Optional python3 for the copy linter; falls back to manual rules. File or browser access supplies evidence; file writing enables saved reports.
metadata:
  author: Snitch
  version: 0.14.0
  homepage: https://snitchplugin.com
---


# Snitch: ux

Snitch: ux designs and reviews interfaces against the user's task and decision path. Clarity comes first; persuasion must pass the gate.

> Gate first: `ethics-gate.md`.

Use generative mode to build a surface and review mode to critique one. Keep the requested scope. No technique is mandatory merely because it appears in a reference.

## Findings

Read `references/finding-rules.md` before assigning evidence, severity or confidence. Each check ends as an evidenced Finding, an evidenced Pass or a Skip naming its reason and unblocker.

```
- **Surface:** path/to/Component.tsx:47, or URL + CSS selector + state
- **Evidence:** [quoted copy/markup/interaction and the user's task]
- **Principle:** [the violated rule]
- **Risk:** [the supported user loss; measured numbers need supplied evidence]
- **Fix:** [specific change or replacement copy; do not invent facts]
- **Verify:** [observable task result or named metric; no invented baseline]
- **Severity:** Critical | High | Medium | Low
- **Confidence:** High | Medium | Low; name the limiting artifact/judgment axis
```

A review request authorizes a report. If fixes are also requested, finish the evidence pass, state supported changes, then implement within that authorization. Ask only for a new product decision, missing business fact or expanded scope. Re-check changed surfaces; mark each Verify observable confirmed, unconfirmed or Skip. An edit alone does not prove user benefit.

## Workflow

### Step 0: Scope and evidence

Read project-root `snitch-ux.config.md`, falling back to this skill's copy. Honor its lenses, writing mode, minimum severity, output, platform and inclusion settings. No setting disables the ethics gate or the bar on your own writing.

- Enumerate surfaces and states within the requested boundary: default, empty, loading, error, success and relevant authority states.
- Declare Source mode, Crawl mode or both, and the runtime states the chosen method can reach. Source branches do not prove browser behavior.
- Read existing `BLUEPRINT.md` and `marketing/positioning.md` as declared-intent inputs. Apply Decision tensions and claim-inventory rules in `references/finding-rules.md`; never edit those inputs during review.
- Request existing behavioral evidence when available. None supplied is a Skip, not permission to invent drop-off or task success.
- Confirm only an unresolved scope or goal. A named component/page/flow supplies a boundary. With `confirm-scope: false` or no input capability, state assumptions and proceed within that boundary. Ambiguous stakes trigger inclusion.
- Cover every agreed surface and state. If too large, propose a subset; do not silently truncate. In a non-interactive run, list any deferrals and mark coverage partial.

**Single component:** read finding-rules and ethics-gate, then the applicable review-checklist sections: framing, clarity, the component's task and relevant access/state checks. Load copywriting only when copy exists. Principles and writing-system are conditional at this scope; load writing-system and lint when proposing text. Do not preload page-wide persuasion or navigation guidance.

### Step 1: Review

Classify the surface before using the catalog.

| Type | Relevant checks |
|---|---|
| Acquisition: landing, pricing, checkout, sign-up | clarity, commitment disclosure, applicable persuasion and copy |
| Working: settings, admin, editors, destructive actions | clarity, honest defaults, feedback, recovery and inclusion; skip acquisition tactics |
| Content: docs, help, empty states | clarity, scanning, navigation and copy |

Run these moves. Cite workflow actions as `Step 1, move N`; cite individual rules by filename and heading or checklist section.

1. **Locate the moment.** Name the task and the question the screen asks. Trace its primary action through native behavior, imports and effects. Missing implementation is a verification Skip.
2. **Check clarity.** Use `references/clarity.md` for page scope. On a component, use the matching checklist sections; load deeper guidance only for unresolved questions.
3. **Diagnose friction.** Check repeated work, units, consequences and required steps. A blank field or absent technique alone is a Pass or test hypothesis, never a Finding.
4. **Run `references/ethics-gate.md`.** Report failures in the first two response sentences; refuse to strengthen them, and complete the honest review. Check declines, cancellation and consent even with clarity-only settings.
5. **Apply relevant principles.** Read `references/principles.md` when proposing persuasion or comparing a relevant choice. Pick two to four that help the actual task. Working surfaces usually skip acquisition moves.
6. **Review copy.** Read `references/copywriting.md` when copy exists. Load `references/writing-system.md` for scored copy or new text. Use strict for functional strings and report prose; flavored for hero/brand narrative. Honor config on the user's copy, but always check your own replacements and report. Lint each block in its mode. Below 50 words, report hits and count, never a rate. Adjudicate heuristic hits before making Findings. Do not imitate the references' prose style in the report.
7. **Complete the applicable `references/review-checklist.md` sections.** It owns operational checks, including feedback/error design. Record Findings, Passes and named Skips.
8. **Validate contested calls.** Use `references/usability-testing.md` for a proposed test, without claiming it ran. Run `references/navigation.md`'s parachute test on pages with navigation; skip it on isolated components without navigation.

### Generative mode

After Step 0, use these moves to build:

1. Name the user's moment, primary task and one decision question.
2. Choose two to four relevant principles up front, with reasons. A working surface can use clarity, feedback and recovery without acquisition persuasion.
3. Run the ethics gate on the proposed design before writing it. Replace failed mechanisms with honest cost disclosure, opt-in choices and easy exits.
4. Build within the authorized brief and verified claim inventory. Unknown promises become labeled templates, not asserted product facts.
5. Lint proposed copy in the appropriate modes; apply W1-W14 manually if python3 is unavailable. Keep uncertainty that protects meaning.
6. Self-review against the applicable checklist. Trace handlers and states you built, fix supported defects within the brief, and state what remains unverified. Do not call source checks a participant or runtime test.

### Step 2: Report

Use `tool-name` for identity, `report-title` for the heading and `report-output` for the destination. Use this order:

1. Title and scope: mode, evidence method, discovered/in-scope/reviewed surfaces and states.
2. Ethics-gate verdict with Findings, Passes and verification Skips.
3. Findings by severity, with all fields above; below `min-severity` goes to Minor.
4. Evidenced Pass list, then named Skip list with unblockers.
5. Coverage and self-lint line: mode, raw hits/count or rate, and adjudicated exceptions.
6. Minor Findings with their full evidence; state the count and preserve parts of merged Findings.

Example: `Coverage: 3/3 in-scope surfaces reviewed (11 discovered); PARTIAL (loading/error states not supplied). Source mode; runtime not tested.` Explicit exclusions alone do not make an otherwise complete scoped review partial. COMPLETE means every agreed surface and relevant state was checked by the stated method. List all reviewed surfaces, including clean ones. Unknown inventory, sampling and unexamined states are partial.

Write the configured report when supported; otherwise print it inline and disclose the skipped save. In generative mode, report what was built, its self-review and unverified states without fabricating a review baseline.

## Conditional references

Every reference below starts with the gate pointer. Read only when its condition holds.

| Reference | Condition |
|---|---|
| `references/inclusive-design.md` | vulnerable users, high stakes, forced inclusion or ambiguous stakes |
| `references/substrate.md` | working-surface interaction model or an uncovered interaction question |
| `references/substrate-theory.md` | explicit request for theoretical reasons, not routine reviews |
| `references/navigation.md` | multi-screen navigation or a mobile tab bar |
| `references/paywalls.md` | subscription commitment |
| `references/brand-message.md` | hero, tagline, value proposition or onboarding narrative |

Choose defaults you can defend to the user. Reduce pressure under stress. Let inspected behavior outrank visual polish and intuition.
