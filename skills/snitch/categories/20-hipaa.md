## CATEGORY 20: HIPAA
> Type: compliance · Groups: compliance · CWE: CWE-200

### Detection
- Health-related data models: `patient`, `medical`, `diagnosis`, `prescription`, `treatment`
- Healthcare terms in schemas, APIs, or variables: `PHI`, `ePHI`, `clinical`, `healthcare`
- Medical identifiers: `mrn`, `medical_record`, `insurance_id`, `health_plan`, `provider_npi`

### What to Search For
- PHI logged to console or logging systems
- Unencrypted health data storage
- Missing audit trails on health endpoints
- PHI exposed in URLs or query parameters
- Health data in error messages

### Actually Vulnerable

The tier of each item is set by the Severity section below.

- `console.log`, `logger.*` with patient data, diagnosis, prescription, or medical records
- MRNs, or any patient identifier that is meaningful outside the system (insurance ID, national ID), in URL path segments or query parameters. An opaque internal record id in a path is not this Finding
- Patient data leaked in catch blocks or error responses
- Health data written to a storage layer you located and read, with no encryption on the path: the
  column/collection/bucket definition quoted, and the table's or bucket's encryption setting quoted
  as absent or disabled. **Keyword absence is not evidence** — encryption at rest is usually a
  database, disk, or bucket property, not an `aes` call in application code, so "no `encrypt` string
  in the repo" proves nothing. Find the storage definition (migration, schema, Terraform, ORM model)
  or record a Skip saying which one you could not reach
- Health endpoints without audit log decorators or middleware
- HTTP (non-HTTPS) endpoints handling health data
- Health data endpoints without role-based access control checks
- No data retention/deletion patterns for health records

**Absence rules.** A rule here that fires on something missing (retention or deletion handling for health records, a breach-notification or incident hook, a business associate record) is a Finding only when the scan covered the whole repository and the repository is where the control would live. Otherwise record a Skip that names where the control is kept, or that it could not be located.

### NOT Vulnerable
- Health-related variable names in test files with mock data
- Encrypted PHI with proper key management
- Audit-logged health endpoints with RBAC
- Development/staging environments with synthetic data

### Context Check
1. Is this in test code or production code?
2. Is the data actually PHI (protected health information)?
3. Is there encryption or audit logging applied elsewhere in the stack?
4. Does the application actually handle healthcare data?

### Evidence Chain
- The code snippet at file:line showing PHI handled unsafely (logged, stored unencrypted, placed in a URL, or included in an error response)
- Why the data qualifies as PHI — actual patient/medical fields flowing through the code, not just health-flavored variable names
- The missing safeguard verified absent (the storage definition's encryption setting quoted as absent or disabled, no audit-log middleware, no RBAC check on the route)
- Reachability: production code path, not test/mock or synthetic data
- Impact link: which PHI is exposed and where it lands (logs, URL, response body)

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| A route that returns or changes health data, with no authentication check anywhere on its quoted path | **Critical** |
| A route that returns or changes health data behind a session, with no role or permission check | **High** |
| Patient data, a diagnosis, a prescription or a medical record written to a log | **High** |
| Patient data in an error response or in catch-block output returned to the caller | **High** |
| An MRN, or another patient identifier that is meaningful outside the system, in a URL path or query string | **High** |
| Health data sent or served over plain HTTP: a listener, a base URL or a redirect with no TLS | **High** |
| A storage definition that holds health data, with its encryption setting quoted as absent or disabled | **Medium**. Category 43 gives the same resource the same tier |
| A health-data endpoint with no audit log decorator or middleware | **Medium** |
| No retention or deletion handling for health records | **Medium** |

**Ceiling for an absent control: Medium.** A missing audit log, a missing retention job and a
storage setting left off hand an attacker nothing directly. Critical is kept for health data that a
caller with no credentials can read or change. A Low-confidence item takes the tier its row gives;
the doubt is carried by the confidence and by `needs human verification`.

### Confidence Scoring
- High: production code demonstrably handling real PHI with the safeguard verifiably absent (e.g. a patient record passed to `console.log` in a live route)
- Medium: health-related identifiers present but PHI status inferred from naming, or a safeguard other than encryption at rest may exist at another layer that the repository names but does not define (gateway audit logging, an access proxy). Encryption at rest whose storage definition cannot be reached is a Skip, as the storage item says, not a Medium Finding
- Low: cannot confirm the application handles real healthcare data or that the data is PHI → tag `needs human verification`

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/patient*.ts`, `**/medical*.ts`, `**/health*.ts`
- `**/ehr/**`, `**/clinical/**`
- API routes handling health data
- Database schemas with health-related tables
