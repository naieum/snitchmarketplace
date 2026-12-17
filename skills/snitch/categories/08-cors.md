## CATEGORY 8: CORS Configuration
> Type: posture · Groups: web · CWE: CWE-346

### Detection
- CORS middleware: `cors` package, `Access-Control-Allow-Origin` headers
- Framework CORS config: Next.js `next.config.js` headers, Express `cors()` middleware
- Manual header setting in API routes

### What to Search For
- CORS middleware configuration
- Access-Control headers
- Origin handling with credentials

### Actually Vulnerable
- Wildcard origin combined with credentials enabled
- Origin reflection without validation, combined with credentials enabled
- An origin check that an origin outside the intended set can pass, combined with credentials
  enabled: a substring test, a suffix or prefix test with no boundary (`endsWith("example.com")`
  accepts `notexample.com`), or a regular expression that is unanchored or leaves a dot unescaped

### NOT Vulnerable
- Wildcard origin without credentials (public APIs)
- Reflected origin without credentials: it grants what a wildcard grants. Confirm that no
  `Access-Control-Allow-Credentials` header is set and that the covered routes do not answer from a
  cookie or other credential the browser attaches by itself
- Specific origin allowlist
- Origin validation function that compares the whole origin with a fixed set of known origins.
  Reflecting the request origin after such a check is the allowlist pattern, not origin reflection

### Context Check
1. Is this a public API intended for cross-origin access?
2. Are credentials (cookies, auth headers) being sent with CORS requests?
3. Is the origin allowlist properly restricted to known domains?

### Evidence Chain
- The CORS config or header-setting code quoted at file:line (middleware options, `next.config.js` headers, or manual `res.setHeader` calls)
- Both halves of the dangerous combination shown: the origin value (`*` or reflected `req.headers.origin`) AND the credentials setting (`credentials: true` / `Access-Control-Allow-Credentials: true`)
- For origin-reflection findings: confirmation that no validation function or allowlist check guards the reflected value
- The reachability/impact link: which routes the config covers and whether they serve authenticated (cookie/session-bearing) responses

### Severity

Every Finding in this category is an origin outside the intended set that is allowed with
credentials. The tier is set by whether a browser attaches the credential to a request from
another site. Use the first row that the quoted evidence meets. These tiers are final: do not
apply the adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| The covered routes answer from a session cookie, and the cookie is set with `SameSite=None` (quoted from the code, or stated for the scan) | **High** |
| The covered routes answer from a session cookie whose `SameSite` attribute is `Lax`, `Strict`, unset or not in scope | **Medium** |
| The covered routes answer only from a credential the page's script must attach (an `Authorization` header), with no cookie | **Low** |

- How the origin gets through (a wildcard, reflection, or a check that a foreign origin can pass)
  does not change the tier.
- What the covered routes return or change does not change the tier.

### Confidence Scoring
- **High** — unambiguous config: wildcard or unvalidated reflected origin together with credentials enabled, on routes that serve authenticated responses
- **Medium** — permissive origin confirmed but the credentials side or the routes' authenticated status is only partially established, or an origin validation function exists but its allowlist couldn't be confirmed as restrictive
- **Low** — CORS headers may be set or overridden at a proxy/CDN layer outside the repo, or the API's public-vs-authenticated intent is unclear → tag `needs human verification`

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/cors*.ts`, `**/middleware*.ts`
- `next.config.*`, `**/server*.ts`
- API route files setting response headers
