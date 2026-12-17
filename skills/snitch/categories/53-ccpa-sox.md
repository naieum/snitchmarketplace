## CATEGORY 53: CCPA & SOX Compliance
> Type: compliance · Groups: compliance · CWE: CWE-359

> **Cross-reference:** Category 23 owns erasure mechanics; Category 60 owns audit-log integrity; Category 21 owns shared access-review and change-control checks. This category evaluates CCPA opt-out/disclosure and SOX-specific financial segregation of duties; avoid duplicate Findings for the same defect.

### Detection
- Applications collecting personal information from California residents
- Financial applications without audit trails
- Missing data deletion or opt-out mechanisms
- Administrative access to financial data without approval workflows
- No segregation of duties in financial operations

### What to Search For

**CCPA (California Consumer Privacy Act):**
- No "Do Not Sell My Personal Information" link or mechanism in consumer-facing applications
- No opt-out mechanism for sale or sharing of personal data
- Collecting personal data without disclosure of categories collected and purposes
- No mechanism to verify consumer identity before processing data requests
- Missing response to data access requests within 45-day window (look for request handling logic)
- Collecting data from users under 16 without opt-in consent (COPPA overlap)
- No privacy policy page or route in the application
- User data shared with third-party analytics, ad networks, or data brokers without opt-out
- Missing data inventory or mapping (no documentation of what personal data is collected and where it flows)

**SOX (Sarbanes-Oxley Act):**
- Admin users can modify financial records directly without approval workflow
- No segregation of duties: same user can create, approve, and process financial transactions
- Backup and recovery procedures not documented or tested for financial data

**Detection Patterns (Code-Level):**

*JavaScript/TypeScript:*
- Admin routes for financial operations with no approval or dual-control middleware

*Java (Spring):*
- Financial service methods without `@PreAuthorize` role checks enforcing segregation of duties

*Go:*
- Missing role-based authorization on financial endpoints

*Ruby (Rails):*
- Missing `acts_as_paranoid` or soft-delete on financial records (SOX requires retention)

### Actually Vulnerable
- Consumer-facing application with no "Do Not Sell" page, link, or API endpoint
- User personal data shared with third-party analytics (Google Analytics, Segment, Mixpanel) with no opt-out mechanism
- Admin panel where a single user can create an invoice, approve it, and process payment
- No privacy policy route or page in a consumer-facing application
- Collecting data from minors without age gate or parental consent mechanism

### NOT Vulnerable
- Applications that do not serve California residents or do not collect personal information
- Non-financial applications (SOX requirements do not apply)
- "Do Not Sell" link present and functional, with opt-out persisted and respected across data flows
- Segregation of duties enforced: different roles required for creation, approval, and processing of financial transactions
- Applications using a consent management platform (OneTrust, TrustArc), where the repository shows the third-party data flows gated on the platform's opt-out state. A platform script that is only loaded is not that evidence; see Confidence Scoring

### Context Check
1. Does the application collect personal information from California residents (CCPA applicability)?
2. Is there a "Do Not Sell" mechanism and data deletion API?
3. Does the application handle financial data subject to SOX requirements?
4. Route shared audit-log integrity to Category 60; evaluate SOX-specific financial duties here.
5. Is segregation of duties enforced for financial operations (no single user can create and approve)?
6. Are there change management controls for financial system code changes?
7. Is user data shared with third parties, and is there an opt-out mechanism?

### Evidence Chain
These are separate checks. Before reporting a Finding, verify each item that applies to it:
1. [ ] Confirmed the application collects personal information from California residents (CCPA applicability)
2. [ ] Checked for "Do Not Sell" link/page/API endpoint in the application
3. [ ] Verified data deletion capability exists for user requests
4. [ ] For SOX: confirmed the application handles financial data (invoices, payments, transactions)
5. [ ] For SOX: traced separation of financial creation, approval and processing authority
6. [ ] Verified segregation of duties (different roles for creation, approval, processing of financial transactions)
7. [ ] Checked if a consent management platform handles CCPA compliance externally

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them. A tier rates the technical gap. It
does not classify a SOX deficiency and it is not a statement about CCPA compliance.

| Evidence | Severity |
|---|---|
| One user can both create and approve the same financial transaction, and the quoted flow then pays or posts it with no further human step | **High** |
| One user can both create and approve the same financial transaction, and a further human step before payment or posting is quoted, or what happens after approval is not in scope | **Medium** |
| An administrator can change a financial record directly, with no approval step on the route | **Medium** |
| Personal data is sent to a third party against a recorded opt-out, or is sent where no opt-out mechanism exists | **Medium** |
| Personal data is collected from users the application knows are under 16, with no age gate and no consent step | **Medium** |
| A data-request route returns or deletes a consumer's personal data with no check that the requester is that consumer | **Medium** |
| No opt-out link, page or endpoint, where no third-party data flow is in scope | **Low** |
| No privacy policy route or page; no disclosure of the categories collected; no handling for access requests; no data inventory | **Low** |
| Financial records that can be hard-deleted; undocumented or untested recovery for financial data | **Low** |

- **Segregation of duties.** The first row needs both halves quoted: the missing separation (one
  role covers both actions and the approval does not compare creator with approver) and the step
  that moves money or posts the entry without another person. Do not lower the tier because the
  user must hold a finance role. An insider is the threat this control exists for.
- **Two flows, two Findings.** An opt-out ignored in two functions is two Findings at Medium, as
  `references/finding-identity.md` counts them.
- **Low confidence.** A control that may live in a consent platform or in a separate approval
  system takes the tier of the row it would meet if the control were absent, at Low confidence
  with `needs human verification`.

### Confidence Scoring
- **HIGH**: Established CCPA scope with no required opt-out mechanism; or a financial operation with no segregation of duties.
- **MEDIUM**: Privacy mechanisms exist partially (privacy policy page present but no opt-out endpoint). Audit-log mutation routes to Category 60. An opt-out that is stored and never applied to a data flow is HIGH when the stored preference and the flow are both quoted and nothing on the flow reads the preference; it is MEDIUM when the gating could live in code that was not read.
- **LOW**: Application may not serve California residents or may not handle financial data subject to SOX. Or the control may be carried by an external tool whose configuration is outside the repository: a consent management platform is loaded but the repository does not show whether the third-party data flows are gated on it, or approvals run in a separate system. Tag `needs human verification` and name the setting to confirm.
- **Not a Finding**: record a Pass with evidence for each check that ran clean, and a Skip with its reason only where the category has no surface in the project. Where the application does not collect personal information from California residents, or does not handle financial data, the CCPA or SOX checks have no surface: that is a Skip with the evidence as its reason (`references/coverage-accounting.md`), not a Pass.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/privacy*`, `**/consent*`, `**/opt-out*`, `**/data-request*`
- `**/models/**` (financial entities: invoices, payments, transactions, ledger)
- `**/admin/**`, `**/finance/**`, `**/billing/**`, `**/accounting/**`
- `**/audit*`, `**/changelog*`, `**/history*`
- `**/middleware/**` (audit logging, authorization)
- Privacy policy pages: `**/privacy*.tsx`, `**/privacy*.html`, `**/legal/**`
- Database migrations (check for audit trail columns on financial tables)
