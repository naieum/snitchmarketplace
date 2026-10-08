# Report redaction gate (always on)

Check the entire draft: Findings, Passes, Coverage, summaries, and exports. Any unredacted credential or real personal data blocks presentation and saving, regardless of grader settings. Known secret shapes include `sk_live_`, `AKIA`, `ASIA`, `ghp_`, `github_pat_`, `sk-ant-`, `xoxb-`, `glpat-`, `npm_`, `SG.`, credential-bearing URIs, and private-key fields. A prefix alone does not establish a real secret; inspect context.

On a leak, set `redaction_hard_fail: true`, replace only sensitive values with X's, and re-check until clean. Preserve ordinary API/function/property names and file:line evidence. Label any actual host-required omission narrowly. Set `redaction_hard_fail: false` only after that check. This gate runs before output, after grader rewrites, and before exports; no configuration disables it. See `references/anti-hallucination.md` Rule 5.
