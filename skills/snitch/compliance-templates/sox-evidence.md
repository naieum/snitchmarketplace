# SOX Evidence Template

Fill in the [Evidence] placeholders with findings and passed checks from your Snitch scan report.

> This template supports your compliance process. It does not certify compliance.

---

## Section 302 -- Financial Reporting Controls

**Mapped Snitch Categories:** 37 (Infrastructure Monitoring & Observability), 60 (Audit Log Integrity)

### Control Description

Corporate officers must personally certify that financial reports are accurate and complete. Technical controls must ensure the integrity of systems that generate, process, and store financial data. Audit trails must be maintained for all financially significant transactions.

### Snitch Evidence

**Category 37 -- Infrastructure Monitoring & Observability**
- Findings: [Evidence]
- Passed Checks: [Evidence]
- Log completeness: [Evidence]
- Tamper-resistance of logs: [Evidence]

**Category 60 -- Audit Log Integrity**
- Findings: [Evidence]
- Passed Checks: [Evidence]
- Financial transaction audit trail: [Evidence]
- Log retention policy: [Evidence]

### Status

- [ ] Compliant
- [ ] Non-Compliant
- [ ] Partially Compliant

### Notes

[Add auditor notes, remediation timelines, or compensating controls here.]

---

## Section 404 -- Internal Controls

**Mapped Snitch Categories:** 28 (Authorization & Access Control (IDOR)), 31 (CI/CD Pipeline Security)

### Control Description

Management must establish and maintain an adequate internal control structure and procedures for financial reporting. This includes IT general controls over change management and access authorization.

### Snitch Evidence

**Category 31 -- CI/CD Pipeline Security**
- Findings: [Evidence]
- Passed Checks: [Evidence]
- Deployment approval workflow: [Evidence]
- Pipeline integrity controls: [Evidence]

**Category 28 -- Authorization & Access Control (IDOR)**
- Findings: [Evidence]
- Passed Checks: [Evidence]
- Role-based access controls: [Evidence]
- Privilege escalation prevention: [Evidence]

### Status

- [ ] Compliant
- [ ] Non-Compliant
- [ ] Partially Compliant

### Notes

[Add auditor notes, remediation timelines, or compensating controls here.]

---

## Change Management

**Mapped Snitch Categories:** 31 (CI/CD Pipeline Security)

### Control Description

All changes to systems involved in financial reporting must be authorized, tested, and documented. Change management procedures must prevent unauthorized modifications to production systems.

### Snitch Evidence

**Category 31 -- CI/CD Pipeline Security**
- Findings: [Evidence]
- Passed Checks: [Evidence]
- Change authorization records: [Evidence]
- Pre-deployment testing evidence: [Evidence]
- Rollback procedures: [Evidence]

### Status

- [ ] Compliant
- [ ] Non-Compliant
- [ ] Partially Compliant

### Notes

[Add auditor notes, remediation timelines, or compensating controls here.]

---

## Segregation of Duties

**Mapped Snitch Categories:** 28 (Authorization & Access Control (IDOR)), 53 (CCPA & SOX Compliance)

### Control Description

No single individual should have control over all phases of a financial transaction. Technical controls must enforce separation between development, testing, and production environments, and between users who authorize, record, and reconcile transactions.

### Snitch Evidence

**Category 28 -- Authorization & Access Control (IDOR)**
- Findings: [Evidence]
- Passed Checks: [Evidence]

**Category 53 -- CCPA & SOX Compliance** (segregation of financial duties)
- Findings: [Evidence]
- Passed Checks: [Evidence]
- Role separation enforcement: [Evidence]
- Environment isolation: [Evidence]
- Multi-approval workflows: [Evidence]

### Status

- [ ] Compliant
- [ ] Non-Compliant
- [ ] Partially Compliant

### Notes

[Add auditor notes, remediation timelines, or compensating controls here.]

---

## Findings outside the template's mapped controls

List here every Finding in the audit report whose category no section above maps, with the control its category file names. No Finding the audit report counts is left out of this document. Write "none" when every Finding is cited above.

- Findings: [Evidence]
