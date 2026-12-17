## CATEGORY 18: Redis/Cache Security
> Type: posture · Groups: modern-stack · CWE: CWE-312

### Detection
- `@upstash/redis`, `ioredis`, `redis` imports
- `REDIS_URL`, `UPSTASH_REDIS_REST_URL` environment variables

### What to Search For
- Redis credentials in client code
- Unencrypted sensitive data in cache
- Missing authentication

### Actually Vulnerable

#### Critical
- `UPSTASH_REDIS_REST_TOKEN` in client-side code
- `REDIS_URL` with password in frontend
- Redis connection strings in `NEXT_PUBLIC_*` variables

#### High
- No authentication on Redis commands (open Redis instance). The evidence is in the repository or the check is a Skip: client options or a connection URL for a non-local host with no password, ACL user or client certificate; a `redis.conf`, compose service or manifest with `protected-mode no`, or with no `requirepass` and no ACL file on a port published beyond the host. A client that reads its whole URL from the environment shows neither state
- Storing sensitive data (tokens, PII) without encryption
- Cache key built from request-controlled input that omits the identity or tenant the value belongs to, so one caller can read or overwrite another's entry. A key built from a server-side session or user ID is not this Finding, however guessable the ID. Shared response caches belong to Category 73

#### Medium
- No TTL on cached sensitive data
- Serializing full objects with sensitive fields

### NOT Vulnerable
- Redis credentials in server-only code
- Encrypted values in cache
- Public/non-sensitive data cached without encryption

### Context Check
1. Is Redis/cache used server-side only or accessible from client code?
2. Is the cached data sensitive (tokens, PII) or public/non-sensitive?
3. Are cache keys unpredictable or derived from user input?
4. Is there a TTL set on sensitive cached data?

### Evidence Chain
- The config/code snippet at file:line (e.g. `UPSTASH_REDIS_REST_TOKEN` referenced in a client component, or a cache `set` call storing a token/PII field in plaintext)
- Whether the file is client-shipped or server-only (`NEXT_PUBLIC_*` prefix, `use client` directive, import graph)
- The sensitivity of the cached data (tokens/PII vs public), established from the value being stored — not just the key name
- The missing control quoted absent at the call site (no encryption, no TTL, cache key derived from raw user input)
- Impact link: how the weakness is reachable (exposed credential, unauthenticated instance, predictable/poisonable cache key)

### Severity

The Critical, High and Medium lists under Actually Vulnerable are this category's tiers. They are
final: do not apply the adjustments in `references/standards-table.md` on top of them. Two items
can describe one call. Use the first row that the quoted evidence meets.

| Evidence | Severity |
|---|---|
| A Redis token, password or connection string in client code or a `NEXT_PUBLIC_*` variable | **Critical** |
| A token, credential or personal data stored unencrypted, as one field or inside a serialized object | **High**. The "serializing full objects" item is not a second Finding for the same call |
| An encrypted value that serializes a whole object, where the object carries sensitive fields that no reader of that key uses | **Medium** |
| A sensitive value, encrypted or not, stored with no expiry | **Medium** |

Encryption and expiry are separate controls. A plaintext sensitive value with no expiry meets the
second and the fourth row; the missing expiry is rated Medium wherever it is reported.

### Confidence Scoring
- High: Redis credential unambiguously in client-delivered code, or a sensitive value verifiably cached in plaintext at the quoted call site
- Medium: cached data looks sensitive but its classification is partly inferred, or auth/TTL/eviction may be configured outside the repo (managed Redis settings)
- Low: cannot determine whether the code is client-shipped or whether the cached data is sensitive → tag `needs human verification`

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/redis*.ts`, `**/cache*.ts`
- `lib/redis.ts`, `lib/cache.ts`
- `.env*`
