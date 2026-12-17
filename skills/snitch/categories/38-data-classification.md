## CATEGORY 38: Data Classification & Lifecycle
> Type: posture · Groups: governance · CWE: CWE-200

> **Maps to common trust-center control language:** data classification policy established, data retention procedures established, customer data deleted on exit, data encryption utilized.
>
> **Cross-reference:** Overlaps with Category 23 (GDPR) for data deletion/export and Category 20 (HIPAA) for PHI handling. Classification labeling, segregation, retention TTLs and cleanup jobs are always reported here. A deletion, export or PHI defect is reported once: under Category 23 or 20 when that category is selected in the same scan, and here, with a cross-reference note, when it is not.

### Detection
- Data model definitions: Prisma schema, Drizzle schema, Mongoose models, TypeORM entities
- TTL/expiry patterns: `expiresAt`, `ttl`, `retentionDays`, `deleteAfter`
- Cleanup/purge jobs: `cron`, `node-cron`, `@upstash/qstash`, scheduled functions
- PII markers: `@sensitive`, `@pii`, `@classified`, data classification decorators

### What to Search For
- Data classification labels/markers on models or schemas
- Data retention TTLs / cleanup jobs / cron for purging old data
- Customer data export endpoints (data portability)
- Customer data deletion cascades (account deletion completeness)
- PII field markers/decorators in schemas
- Sensitive data segregation (separate tables/collections for PII)
- Data anonymization/pseudonymization functions

### Actually Vulnerable

**Severity ceiling for lifecycle posture: Medium.** A missing deletion path, retention period,
cleanup job, marker or export endpoint does not hand an attacker anything: data lives longer or
is harder to account for than it should be, which is a lifecycle property. This skill reserves
Critical for remote code execution, authentication bypass, and mass data exposure
(`references/standards-table.md`), and nothing in this category is Critical. One item goes above
Medium, and only on quoted evidence: the High item below, where a grant, policy or query shows
who can read the sensitive fields. The lists below are this category's tiers, and they are final:
do not apply the adjustments in `references/standards-table.md` on top of them.

#### High
- Sensitive data (tokens, keys, PII) stored in the same table/collection as public or non-sensitive data with no field-level encryption, access segregation or other access differentiation, **and** a quoted grant, policy, route or query shows that a role or endpoint serving unauthenticated callers, or callers with no need for the sensitive fields, can read them

#### Medium
- The same unsegregated table/collection where no such grant, policy, route or query is quoted: the only readers shown are ones entitled to the sensitive fields
- User/customer data with no deletion mechanism at all — no endpoint, function or job removes a user's records
- Account deletion endpoint exists but does not cascade to all related tables (partial deletion that leaves orphan records)
- No data retention policy — no TTL, `expiresAt`, or cleanup job for any user-generated data
- Data retention TTLs defined but no automated cleanup job to enforce them

#### Low
- No data classification marker on a table, collection or model that holds PII fields (email, phone, address, SSN, DOB), including PII about third parties such as emergency contacts. Judge each table on its own: markers on other tables do not clear it, and who can read the table does not change this item (readers are the segregation items above)
- No anonymization or pseudonymization functions for analytics data derived from PII
- No customer data export/portability endpoint (beyond GDPR scope — general best practice)

### NOT Vulnerable
- A table, collection or model whose PII fields carry explicit markers or comments identifying them as sensitive
- Automated cleanup jobs (cron, scheduled function) purging expired data
- Account deletion that cascades to all related records (ON DELETE CASCADE or application-level)
- Separate encrypted tables/collections for PII with restricted access
- Data anonymization applied before analytics processing
- Data export endpoint returning user's data in portable format

### Context Check
1. Does the application store PII (email, phone, address, financial data)?
2. Is there a data retention policy defined (even informally in docs)?
3. Does account deletion cascade to all related tables and external services?
4. Are PII fields identifiable in schemas (labeled, commented, or in separate models)?

### Evidence Chain
- The schema/model snippet at file:line showing the PII fields and the missing marker, segregation, or encryption
- For deletion gaps: the deletion endpoint at file:line plus the related tables/records it does NOT cascade to (name them)
- For retention gaps: evidence that no TTL or cleanup job exists — the schema fields plus the jobs/cron directories that were searched
- The impact link: which user data persists or remains accessible beyond its intended lifecycle
- A cross-reference note when the finding is really GDPR (Category 23) or HIPAA (Category 20) territory

### Confidence Scoring
- **High**: schema shows PII fields at file:line and the deletion cascade, TTL, or classification marker is definitively absent after checking schemas, jobs/cron directories, and deletion endpoints, in a store the repository declares and nothing outside it is known to manage.
- **Medium**: PII presence is clear and the repository declares the store, but the store has a retention feature of its own that is configured outside the files read (a warehouse retention policy, a managed-service setting).
- **Low**: field sensitivity is ambiguous (e.g., `name` may not be personal data in context), or the store is not declared in the repository, so a TTL or cleanup configured where the store is created cannot be read — tag `needs human verification`.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `prisma/schema.prisma`, `**/schema*.{ts,js}`, `**/models/**/*.{ts,js}`
- `**/cron*.{ts,js}`, `**/jobs/**/*.{ts,js}`, `**/cleanup*.{ts,js}`
- `**/delete*account*.{ts,js}`, `**/account*delete*.{ts,js}`
- `**/anonymize*.{ts,js}`, `**/pseudonymize*.{ts,js}`
- `**/export*data*.{ts,js}`, `**/data*export*.{ts,js}`
