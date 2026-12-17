## CATEGORY 59: Backup & Recovery Security
> Type: posture · Groups: — · CWE: CWE-530

### Detection
- Database backup utilities: `pg_dump`, `pg_dumpall`, `mysqldump`, `mongodump`, `pg_basebackup`, `xtrabackup`
- Backup scripts and cron jobs (`*.sh`, `crontab`, scheduled tasks)
- Cloud backup configuration: S3 bucket policies, RDS snapshot settings, Azure Backup vaults
- Backup-related file extensions in web-accessible directories (`.sql`, `.dump`, `.bak`, `.gz`, `.tar`)
- Backup/restore automation tools: `restic`, `borgbackup`, `velero`, `barman`

### What to Search For

**Database Backups Without Encryption:**
- `pg_dump` commands without piping to encryption (`gpg`, `openssl`, `age`)
- `mysqldump` output written to plain `.sql` files without encryption
- `mongodump` without `--ssl` and output not encrypted before storage
- Backup scripts writing plaintext database exports to disk or cloud storage
- S3 `PutObject` for backups without `ServerSideEncryption` parameter
- RDS snapshots without encryption enabled (`StorageEncrypted: false`)
- Backup archives (`.tar.gz`, `.zip`) without password/encryption protection

**Backup Files Accessible via Web:**
- `.sql`, `.dump`, `.bak`, `.sqlite`, `.mdb` files in `public/`, `static/`, `www/`, `htdocs/`, `wwwroot/` directories
- Database export files in web root or publicly served directories
- No `.htaccess`, nginx, or server rules blocking access to backup file extensions
- S3 buckets with backup files and public access enabled (`PublicRead`, `PublicReadWrite`)
- Backup files served by static file middleware without access restriction

**Backup Credentials Hardcoded:**
- `pg_dump` or `mysqldump` commands with `-p password` or `--password=` in scripts
- `PGPASSWORD=` set inline in backup shell scripts
- `.pgpass` or `.my.cnf` files with credentials committed to version control
- Database connection strings with embedded passwords in backup automation
- AWS credentials hardcoded in backup scripts (instead of IAM roles or instance profiles)
- Backup service account passwords in plaintext configuration files

**No Backup Verification/Restore Testing:**
- Backup scripts that never verify backup integrity (no `pg_restore --list`, no checksum validation)
- No automated restore test in CI/CD or scheduled jobs
- Missing backup size or completion status validation after backup runs
- No alerting on backup failure (exit code not checked in scripts)
- Backup jobs that silently fail without notification

**Backup Retention Policy Missing:**
- No automated cleanup of old backups (backups accumulate indefinitely)
- S3 lifecycle rules not configured on backup buckets
- No rotation or pruning logic in backup scripts
- Backup storage growing unbounded with no expiration or archival policy
- Missing compliance-driven retention periods for regulated data

**No Geo-Redundancy:**
- All backups stored in the same region/data center as primary database
- S3 backups without cross-region replication enabled
- No off-site backup copy or secondary storage location
- Single point of failure for backup storage

**S3 Buckets with Backups Publicly Accessible:**
- S3 bucket policies with `"Principal": "*"` on backup buckets
- Bucket ACLs set to `public-read` or `public-read-write`
- No `aws:SecureTransport` condition in bucket policy (allows HTTP access)
- Missing `BlockPublicAccess` configuration on backup buckets
- CloudFormation/Terraform S3 bucket definitions without access restrictions

**Password in Command Line:**
- `pg_dump -U user -W` with password piped or provided inline
- `mysqldump -u root -pMyPassword` -- password visible in process listing
- `mongodump --password=secret` in scripts or cron jobs
- Backup commands with credentials visible via `ps aux` or `/proc/*/cmdline`
- Credentials passed as command-line arguments instead of environment variables or credential files

### Actually Vulnerable
- Cron job: `pg_dump mydb > /var/www/html/backup.sql` -- plaintext database backup in web root
- Backup script with `PGPASSWORD=supersecret pg_dump ...` -- credential in script, visible in process list
- S3 backup bucket with `"Effect": "Allow", "Principal": "*", "Action": "s3:GetObject"` -- anyone can download backups
- `mysqldump -u root -pPassword123 production > backup.sql` -- password on command line, backup unencrypted
- RDS instance with `StorageEncrypted: false` and automated snapshots -- backups stored unencrypted
- Backup script that runs `pg_dump` but never checks exit code or verifies output file size -- silent failures
- All backups stored in `us-east-1` S3 bucket only, same region as primary RDS -- no geo-redundancy
- Backup files with `.sql.gz` extension served by Express `express.static('public')` without exclusion

### NOT Vulnerable
- Backup script that pipes `pg_dump` through `gpg --encrypt` before writing to encrypted S3 bucket
- Credentials sourced from AWS Secrets Manager or HashiCorp Vault in backup automation
- S3 backup bucket with `BlockPublicAccess: true`, SSE-S3 encryption, and lifecycle rules
- Automated restore test running nightly in CI that validates backup integrity
- Backup retention policy with 30-day active, 90-day archive, configured via S3 lifecycle rules
- Cross-region replication enabled on backup S3 buckets
- `.pgpass` file with `chmod 600` permissions, not committed to version control
- Development database backups without encryption (non-production, no real data)
- RDS automated backups with encryption enabled and managed by cloud provider

### Context Check
1. Are database backups encrypted both in transit and at rest?
2. Are backup files stored outside of web-accessible directories?
3. Are backup credentials sourced from secret managers or environment variables (not hardcoded)?
4. Is there automated backup verification and periodic restore testing?
5. Is there a defined backup retention and rotation policy?
6. Are backups stored in multiple geographic regions?
7. Are S3 or cloud storage buckets for backups configured with restrictive access policies?

### Evidence Chain
Before reporting, check ALL of these and quote what decided each. Each is a question the files answer, never an outcome to assume:
1. [ ] Where backup files are written, and whether that directory is web-accessible (public/, static/, www/)
2. [ ] Whether backup output is encrypted before storage (piped through gpg, openssl, age, or stored in encrypted S3)
3. [ ] Whether backup scripts or committed credential files carry credentials (inline passwords, PGPASSWORD in script, `.pgpass`)
4. [ ] Whether backup scripts check exit codes and have alerting on failure
5. [ ] Whether S3 backup buckets have `BlockPublicAccess` enabled and restrictive bucket policies
6. [ ] Whether a backup retention and rotation policy exists (lifecycle rules, pruning logic)
7. [ ] Whether this is a development-only backup process with no real sensitive data

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them. The bucket rows match the tiers
Category 43 gives the same resources. A backup the repository does not show to be development
data is rated as production.

| Evidence | Severity |
|---|---|
| A production database backup written to, or committed in, a directory that a quoted server or static middleware serves with no authentication in front of it | **Critical** |
| A backup bucket policy with `Effect: Allow`, a wildcard principal and no constraining condition; a backup bucket ACL of `public-read` or `public-read-write` | **Critical** |
| A backup file in a directory that is served by convention (`public/`, `www/`, `htdocs/`), where the server configuration is not in scope | **High** |
| A public access block on a backup bucket with any of the four settings omitted or `false`, where a public policy or public ACL on that bucket is in scope | **High**. The exposure itself is rated on the grant's own Finding |
| The same ineffective public access block with no public grant in scope | **Medium** |
| A credential in a backup script or in a committed credential file (`.pgpass`, `.my.cnf`, an inline `PGPASSWORD=` literal, a `-p` literal, cloud keys) | **High**. Redact the value |
| A production backup stored without encryption: a plaintext dump written to disk or object storage, `StorageEncrypted: false`, an upload with no server-side encryption on a bucket that sets none | **Medium** |
| A backup script that does not check for failure and sends no alert when the dump fails | **Medium** |
| A password passed as a command-line argument, where the value is not in the repository | **Low** |
| No `aws:SecureTransport` condition on the backup bucket; a dump taken over a connection with TLS off | **Low** |
| No integrity check or restore test; no retention or pruning rule; no copy in a second region | **Low** |
| The Low-confidence case: the bucket, snapshot schedule or managed backup is declared outside the repository | **Medium**, Low confidence, `needs human verification`. One item that lists what to confirm |

- **Served means quoted.** The first row needs both halves: the path the backup is written to and
  the line that serves that directory. With only the write path, use the third row.
- **A dump that is both exposed and unencrypted** is one Finding at the exposure's tier, with the
  missing encryption named in its Evidence. A second Finding for the encryption is allowed by
  `references/finding-identity.md` and takes Medium.
- **Two resources, two Findings.** A public policy and an ineffective public access block on one
  bucket are two Findings, at Critical and High.
- The three Low absences in the eleventh row stay Low whatever the data is. They decide whether a
  recovery works. They do not give an attacker anything.

### Confidence Scoring
- **HIGH**: The defect is quoted directly. Database backup written to web-accessible directory without encryption. Backup script or committed credential file with a hardcoded credential. S3 backup bucket with public access enabled. Or backup script with no exit code checking (silent failures).
- **MEDIUM**: The Finding is an absence in backup configuration the repository declares, established by searching the files that could hold it: backups stored only in a single region with no geo-redundancy, no retention rule, or no automated restore testing to verify backup integrity.
- **LOW**: The deciding configuration is outside the repository: the bucket, snapshot schedule or managed-database backup is declared elsewhere or operated by a cloud provider, so its encryption, access, retention and redundancy cannot be read. Tag `needs human verification` and list what to confirm.
- **Not a Finding**: Backup script encrypts with GPG before uploading to encrypted S3 bucket with BlockPublicAccess, lifecycle rules, and cross-region replication. Credentials from secrets manager. Automated restore tests in CI. Record this as a Pass with that evidence. It is not a Skip: a Skip is a check that did not run.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/backup/**`, `**/backups/**`, `**/scripts/backup*`, `**/cron/**`
- `**/Makefile` (backup targets), `**/docker-compose.yml` (backup volumes)
- `crontab`, `**/cron.d/**`, scheduled task definitions
- `*.sh` scripts containing `pg_dump`, `mysqldump`, `mongodump`
- Terraform/CloudFormation defining S3 buckets, RDS snapshots, backup vaults
- `.pgpass`, `.my.cnf` (database credential files)
- Web server configuration (nginx.conf, apache .htaccess) for file extension blocking
- `public/`, `static/`, `www/`, `dist/` directories for stray backup files
