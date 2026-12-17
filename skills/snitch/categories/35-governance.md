## CATEGORY 35: Security Governance Certifications
> Type: compliance · Groups: governance · CWE: CWE-693

Covers ISO 27001 / FedRAMP / CMMC certification gaps.

Control numbers: ISO 27001 references in this file use the 2013 Annex A numbering (A.9, A.12 and
so on); the 2022 edition renumbers Annex A, so name the edition when citing one. CMMC references
use the CMMC 2.0 Level 2 identifiers, which carry the NIST SP 800-171 Rev. 2 requirement number.
A scan reports evidence against a control. It never reports that a system is certified,
authorized or compliant: that is the assessor's or authorizing official's determination.

> **Cross-reference:** Overlaps with Category 21 (SOC 2) for audit logs and Category 43 (IaC Security) for IAM/cloud config. Only flag here for ISO 27001 / FedRAMP / CMMC specific gaps — not for general cloud or logging issues already covered by those categories.

### Detection
- Keywords in code/config: `iso27001`, `fedramp`, `cmmc`, `govcloud`, `cui`, `nist800`, `ato`
- `.gov` or `.mil` domains in config/env variables
- `us-gov-*` AWS regions, Azure Government endpoints, GovCloud references
- DoD contract or classification comments (`// CUI`, `// FOUO`, `// CONTROLLED`)
- SSP (System Security Plan) or POA&M references in docs

### What to Search For
- CUI handling: files processing `cui`, `controlled unclassified`, `fouo` without encryption wrapper
- FedRAMP boundary: API calls to non-GovCloud endpoints where federal data context exists
- Audit completeness: privileged operations (user deletion, role change, key rotation) missing audit log entries
- Access control: admin/privileged routes missing MFA enforcement or role-based check
- Data classification: sensitive handlers with no classification labeling
- Incident response: no error/event hooks that could feed a SIEM or alerting system
- CMMC Level 2: multi-factor auth not enforced for privileged accounts, no session timeout
- ISO 27001 A.10: sensitive data stored without encryption at rest
- ISO 27001 A.15: third-party/vendor access not documented or restricted

### Actually Vulnerable

**Severity.** The lists below are this category's tiers, and they are final: do not apply the
adjustments in `references/standards-table.md` on top of them. Nothing in this category is
Critical. High is kept for the two items where controlled data is shown leaving its protection:
the quoted code sends or stores it in the clear, or sends it outside the boundary. A control that
is absent (an audit entry, a second factor, a timeout, a policy, a label, a document) is a gap an
assessor will record, and it is Medium at most.

#### High
- CUI data transmitted without TLS or stored unencrypted (CMMC SC.L2-3.13.8 in transit, SC.L2-3.13.16 at rest)
- Federal data sent to an endpoint that the repository shows is outside the authorized boundary (for
  example a commercial cloud region in a system whose boundary is GovCloud). A third-party endpoint
  whose authorization status the repository does not show is not this bullet; it is Low confidence,
  see Confidence Scoring

#### Medium
- No audit log on privileged operations (ISO 27001 A.12.4, CMMC AU.L2-3.3.1 and AU.L2-3.3.2)
- Admin endpoints with no MFA enforcement (ISO 27001 A.9.4, CMMC IA.L2-3.5.3)
- Missing data retention or deletion policy for sensitive records (ISO 27001 A.8.3)
- No incident response hook or alerting mechanism (ISO 27001 A.16, FedRAMP IR controls)
- Session timeout not enforced for privileged sessions (CMMC AC.L2-3.1.11)

#### Low
- No data classification labels on sensitive model or handler files
- Third-party/vendor data processors not documented or access-controlled (ISO 27001 A.15)
- Encryption-at-rest not documented for sensitive databases

**Absence rules.** A rule here that fires on something missing (an incident-response hook, data classification labels, documented vendor access, documented encryption at rest) is a Finding only when the scan covered the whole repository and the repository is where the control would live. Otherwise record a Skip that names where the control is kept, or that it could not be located.

### NOT Vulnerable
- `govcloud` string in comments discussing migration plans (not actual endpoints)
- CUI labels in documentation/markdown files (not in code handling data)
- Missing audit logs in test helpers or fixtures

### Context Check
1. Is this application under a government contract, FedRAMP ATO, or CMMC certification scope?
2. Are CUI markers in comments indicating awareness, or actual unprotected sensitive data?
3. Is the audit log gap in production code or test scaffolding?

### Evidence Chain
- The gap quoted at file:line (privileged route with no MFA/role check, CUI handler with no encryption wrapper, non-GovCloud endpoint URL, privileged operation with no audit log call)
- The certification-scope evidence that puts the code in scope: CUI/FedRAMP/CMMC marker, `.gov`/`.mil` domain, `us-gov-*` region, or SSP/POA&M reference (quote it)
- The reachability/impact link: the privileged operation or federal data flow the missing control exposes
- The specific framework control cited (ISO 27001 annex, CMMC practice, FedRAMP control family)
- Confirmation the gap is in production code, not tests, fixtures, or documentation

### Confidence Scoring
- **High**: in-scope marker present on a live data path (CUI comment on handling code, GovCloud config in use) and the missing control is definitive — no audit log call on a privileged op, endpoint provably outside the authorized boundary.
- **Medium**: the control gap is real but certification scope is inferred rather than marked, or classification labels are missing while data sensitivity is unconfirmed.
- **Low**: keyword hits only in docs, comments, or migration-plan discussion; or it cannot be determined whether the application is under a government contract or certification scope; or federal data goes to a third-party endpoint and the repository does not show whether that endpoint is inside the authorized boundary (the boundary is recorded in the System Security Plan) — tag `needs human verification` and name the record to check.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/admin*.{ts,js}`, `**/privileged*.{ts,js}`
- `.env*` files with `GOV`, `FEDERAL`, `CUI` vars
- `**/models/*.{ts,js}` for data classification
- `**/routes/**`, `**/api/**` for access control enforcement
