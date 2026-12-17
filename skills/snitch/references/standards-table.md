# Standards Reference

Tag each finding with the applicable CWE, OWASP Top 10:2025 category, and approximate CVSS 4.0
score. The canonical per-category OWASP + CWE mapping is the manifest — `categories/_index.md`,
one row per category — and each category file echoes its own tags in the metadata line under its
title. Omit tags for `Type: performance` categories.

Findings may cite a more specific CWE than the category anchor when the evidence supports it
(e.g., CWE-943 for a NoSQL injection found under category 01); the manifest CWE is the default,
not a ceiling. The OWASP field always carries the manifest's OWASP class for the category,
never a refinement: the report writes it as `A05:2025 Injection`, and exports write it as the
manifest row does (`A05 Injection`). A Finding may name a closer OWASP class in its prose.

## CVSS 4.0 Severity Alignment

| Severity | CVSS 4.0 Range | Example |
|----------|---------------|---------|
| Critical | 9.0 - 10.0 | RCE, auth bypass, SQLi with no constraint quoted, mass data leak |
| High | 7.0 - 8.9 | SQLi behind sign-in, stored XSS, SSRF to internal |
| Medium | 4.0 - 6.9 | Reflected XSS, CORS miscfg, missing headers |
| Low | 0.1 - 3.9 | Info disclosure, verbose errors |
| Informational | no score | An evidenced defect that is unreachable in this configuration; a hardening note with no direct security impact |

Severity and confidence are separate fields. `references/report-template.md` owns the severity
vocabulary and how Informational maps into each export.

## Choosing a severity when the category file gives no tiers

Several categories describe what is vulnerable without ranking it. Use the category file's tiers
when it has them. A category file's `### Severity` section is final: the adjustments below are
never applied on top of it. When the category file gives no tier for the defect, start from the
row of the table above that matches the defect, then apply at most one adjustment and state it in
the Finding:

- **Raise one tier** when all of these are evidenced: no authentication is required, the surface
  is reachable from outside, and the effect reaches every record, every user or a credential.
- **Lower one tier** when the surface requires a privileged caller, or the effect is limited to
  the caller's own data or to a low-impact action. Do not lower because the caller must be signed
  in when the starting point already assumes it: missing authorization on another user's data and
  CSRF both describe a signed-in caller or victim.

Starting points for defects the table does not name:

| Defect | Start at |
|---|---|
| SQL or command injection with request-controlled input | High |
| A live-format credential committed to source | High |
| Missing authorization on another user's data or on an administrative action | High |
| CSRF on an action that changes credentials, money or privileges | High |
| CSRF on any other state-changing action | Medium |
| Stored XSS | High |
| Reflected or DOM XSS | Medium |
| Missing or bypassable rate limit on an authentication endpoint | Medium |
| A cacheable response that carries per-user data | High |
| A credential or session token written to a retained log | Medium |
| A variable-time comparison of a secret | Medium |
| A missing rotation or audit-integrity control with no direct exploit | Medium |
| Personal data sent to a third party against a recorded opt-out, or with no opt-out available | Medium |
| One user can both create and approve a financial transaction | High |
| A response that returns fields the caller has no need for | Medium |
| A third-party response used without validation | Medium |
| A list endpoint with no bound on the number of records returned | Low |

A severity is a judgment about impact. It is never raised to make a Finding more visible or
lowered because the trace is incomplete: an incomplete trace lowers confidence, not severity.
