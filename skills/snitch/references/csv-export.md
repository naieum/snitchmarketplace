# CSV Export Format

Generate `findings.csv` in the project root. If the host cannot write files, print the CSV inline
and say it was not saved.

## Columns

```
Severity,SeverityIfReachable,Priority,Confidence,NeedsHumanVerification,Category,RuleId,Anchor,Instance,Identity,Digest,CWE,OWASP,File,Line,Title,BlastRadius,Status,Suppression
```

| Column | Value |
|---|---|
| Severity | `Critical`, `High`, `Medium`, `Low` or `Informational`, exactly as in the report |
| SeverityIfReachable | for an Informational row that records an unreachable defect, the severity it would have if reachable. Otherwise empty |
| Priority | `P1`, `P2`, `P3` or `P4`, with no label |
| Confidence | `High`, `Medium` or `Low`. A separate column from Severity |
| NeedsHumanVerification | `yes` or `no` |
| Category | the manifest ID, or `custom` |
| RuleId, Anchor, Instance | the identity fields from `references/finding-identity.md`, unescaped as the report shows them |
| Identity | the canonical identity string, verbatim |
| Digest | `sha256:…` when a hashing tool computed it, otherwise empty |
| CWE, OWASP | `CWE-<number>` and the OWASP value as the manifest row writes it. Empty when the Finding has none |
| File, Line | Evidence location. Not identity |
| BlastRadius | empty for Medium, Low and Informational |
| Status | the comparison status from `references/scan-history.md` when a comparison ran, otherwise `open` |
| Suppression | empty, `false-positive`, `accepted-risk` or `inline-ignore`. Suppressed Findings are included as rows |

## Formatting rules

- UTF-8, first row is the header, one row per Finding. Expand grouped Findings into one row each;
  sibling instances are separate rows.
- Quote every field that contains a comma, a double quote, a carriage return or a line feed.
  Inside a quoted field write a double quote as two double quotes.
- A field that starts with `=`, `+`, `-`, `@`, a tab or a carriage return is prefixed with a
  single quote (`'`) so a spreadsheet does not run it as a formula. The Instance value `-` is
  written as `'-`. The Identity column never starts with one of these characters.
- Run `references/redaction-gate.md` on the finished file. Titles and anchors are redacted in
  place, never dropped.
- The number of rows with an empty Suppression column equals the report's main-list total, and
  the per-severity counts of those rows equal the report's Summary.
- An export may be produced from a report the user supplies. The same rules apply as in
  `references/sarif-output.md`, "Exporting from a saved report".

## Example row

```
High,,P1,High,no,03,hardcoded-secrets.api-key,src/config.ts::stripeKey,'-,snitch-id/1|github.com/acme/shop|03|hardcoded-secrets.api-key|src/config.ts::stripeKey|-,,CWE-798,A07 Authentication Failures,src/config.ts,12,"Hardcoded Stripe API key","Public API, payment data",open,
```
