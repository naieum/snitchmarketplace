## CATEGORY 61: ReDoS
> Type: sink-pattern · Groups: web · CWE: CWE-1333

**Data flow tracing required (SKILL.md Rule 7).** A backtracking-prone regex is only a finding when attacker-controlled input reaches it at a length that lets it backtrack. Trace the matched string to its source: hardcoded or small fixed strings and linear-time engines (Go / Rust / RE2) are Passes, and so is a pattern whose worst case is polynomial when the input is capped to a small constant first. A pattern with an ambiguous nested quantifier or an overlapping alternation in a repeated group is exponential: a cap of tens of characters does not make it safe, and applied to `req.*` it is a finding with or without such a cap. Un-traceable sources downgrade to Low confidence + `needs human verification`.

### Detection
- Regex literals and `RegExp` / `re.compile` / `Pattern.compile` constructors
- User input passed to regex `.match`, `.test`, `.exec`, `.search`, `.replace`
- Validation libraries with custom regex: `validator.js`, `joi`, `zod` with `.regex()`, `yup` with `.matches()`
- Log parsers, URL parsers, email validators written with regex

### What to Search For
- Nested quantifiers: a group with `+` or `*` inside another group with `+` or `*` (catastrophic backtracking pattern)
- For a nested quantifier, the deciding question is ambiguity: can one run of input be divided
  between iterations of the outer group in more than one way? `(\w+\s?)+` and `([a-z0-9]+-?)+` can,
  because the separator is optional, and they are exponential. `[a-z0-9]+(?:-[a-z0-9]+)*` cannot,
  because every iteration must begin with a `-` that the inner class does not match, and it is
  linear. Report the first kind and record the second as a Pass
- Alternation with overlap: two branches that can match the same characters, wrapped in a repeated group
- Unanchored greedy matches on attacker-controlled strings
- Regex applied to long strings without length cap on the input
- `.replace(/.../g, ...)` where the pattern could backtrack on the input

### Actually Vulnerable
- Email/URL validators with nested quantifier shapes applied to untrusted input
- A user-supplied header, query param, or body field fed to a regex with overlapping alternation
- Middleware that runs regex on `req.body` or `req.url` with no input length limit

### NOT Vulnerable
- Regex applied only to hardcoded or small fixed-size strings
- Patterns that are linear-time: no overlapping alternation, and no nested quantifier whose repeated body can match the same text in more than one way (see the ambiguity test above)
- A pattern whose worst case is polynomial (an unanchored `\s+$`, two adjacent quantifiers over the same class), with the input capped to a small constant before matching (e.g., `input.slice(0, 256)`)
- A length cap does **not** clear an exponential pattern unless it is very small: about 30 characters are enough to stall a backtracking engine on `(a+)+$`. A cap applied after the match clears nothing
- Engines with guaranteed linear matching (Go `regexp`, Rust `regex`, RE2) — these cannot ReDoS

### Context Check
1. Can attacker-controlled text reach this regex?
2. Is the input length bounded before matching?
3. Does the pattern contain nested quantifiers or overlapping alternation on a repeated group?
4. Is the language's regex engine backtracking-based (JS, Python, Java, .NET, PCRE) or linear (Go, Rust, RE2)?

### Evidence Chain
- The regex sink (`RegExp`, `.test` / `.match` / `.exec` / `.replace`) at file:line, quoting the nested-quantifier or overlapping-alternation shape that backtracks
- The traced path from the matched string's source (`req.body` / `req.query` / header / param) to that sink
- The absence of a length cap (`slice(0, n)`, max-length schema) anywhere between the source and the sink, or, when a cap exists, its value and why it does not bound this pattern (the pattern is exponential, or the cap runs after the match)
- Source classification: attacker-controlled and length-unbounded (finding) vs. hardcoded, small, or fixed-size (Pass)
- The regex engine family: backtracking (JS, Python, Java, .NET, PCRE) vs. linear (Go, Rust, RE2 — cannot ReDoS)

### Severity

Two things decide the tier: how fast the pattern's cost grows, and whether the caller must be
signed in. Use the first row that the quoted evidence meets. These tiers are final: do not apply
the adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| An exponential pattern (an ambiguous nested quantifier, or an overlapping alternation in a repeated group) on a backtracking engine, reached by request input on a path that needs no authentication | **High** |
| The same pattern reached only on a path that needs authentication | **Medium** |
| A pattern whose worst case is polynomial, reached by request input with no length cap or with a cap too large to bound it, on a path that needs no authentication | **Medium** |
| The same polynomial pattern reached only on a path that needs authentication | **Low** |
| The Low-confidence case: the pattern is proven and its source cannot be traced, or the engine could not be established | **Medium**, Low confidence, `needs human verification` |

- No row is Critical. The effect is a stalled worker or process, and no data leaves.
- Middleware registered before the authentication check is on a path that needs no
  authentication, whatever the routes behind it require.
- A length cap does not change the tier of an exponential pattern. It is either small enough to
  make the item a Pass (see NOT Vulnerable) or it changes nothing.

### Confidence Scoring
- **High**: complete trace from attacker-controlled input to a proven catastrophic-backtracking pattern on a backtracking engine, with no length cap in between that is small enough to make it a Pass. A cap that does not bound the pattern counts as no cap.
- **Medium**: the pattern is backtracking-prone and reachable, but the source is only partially traced, or the cap is large enough that whether it bounds the pattern could not be decided.
- **Low**: pattern flagged heuristically, source un-traceable, or the engine in use could not be established — tag `needs human verification`. A pattern on an engine that is shown to be linear (RE2/Go/Rust) is a Pass, not a Low-confidence item.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/validators/**`, `**/middleware/**`, `**/parsers/**`
- `**/schema*.ts`, `**/validate*.ts`
- Route handlers that accept free-form text or URLs

### Reference
- CWE-1333: Inefficient Regular Expression Complexity
- OWASP Top 10:2025 — A06 Insecure Design
