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
- Applications using consent management platforms (OneTrust, TrustArc) for CCPA compliance

### Context Check
1. Does the application collect personal information from California residents (CCPA applicability)?
2. Is there a "Do Not Sell" mechanism and data deletion API?
3. Does the application handle financial data subject to SOX requirements?
4. Route shared audit-log integrity to Category 60; evaluate SOX-specific financial duties here.
5. Is segregation of duties enforced for financial operations (no single user can create and approve)?
6. Are there change management controls for financial system code changes?
7. Is user data shared with third parties, and is there an opt-out mechanism?

### Evidence Chain
Before reporting, verify ALL of these:
1. [ ] Confirmed the application collects personal information from California residents (CCPA applicability)
2. [ ] Checked for "Do Not Sell" link/page/API endpoint in the application
3. [ ] Verified data deletion capability exists for user requests
4. [ ] For SOX: confirmed the application handles financial data (invoices, payments, transactions)
5. [ ] For SOX: traced separation of financial creation, approval and processing authority
6. [ ] Verified segregation of duties (different roles for creation, approval, processing of financial transactions)
7. [ ] Checked if a consent management platform handles CCPA compliance externally

### Confidence Scoring
- **HIGH**: Established CCPA scope with no required opt-out mechanism; or a financial operation with no segregation of duties.
- **MEDIUM**: Privacy mechanisms exist partially (privacy policy page present but no opt-out endpoint). Audit-log mutation routes to Category 60.
- **LOW**: Application may not serve California residents or may not handle financial data subject to SOX. Or compliance may be handled by external tools (consent management platform, separate audit system).
- **SKIP**: Application does not collect personal information from California residents (CCPA not applicable). Application does not handle financial data (SOX not applicable). Or consent management platform (OneTrust, TrustArc) handles CCPA compliance externally.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/privacy*`, `**/consent*`, `**/opt-out*`, `**/data-request*`
- `**/models/**` (financial entities: invoices, payments, transactions, ledger)
- `**/admin/**`, `**/finance/**`, `**/billing/**`, `**/accounting/**`
- `**/audit*`, `**/changelog*`, `**/history*`
- `**/middleware/**` (audit logging, authorization)
- Privacy policy pages: `**/privacy*.tsx`, `**/privacy*.html`, `**/legal/**`
- Database migrations (check for audit trail columns on financial tables)
