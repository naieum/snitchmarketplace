## CATEGORY 5: SSRF (Server-Side Request Forgery)
> Type: sink-pattern · Groups: web, modern-stack · CWE: CWE-918

> **Scope.** Category 64 (Cloud Metadata Endpoint Exploitation) was merged into this one: the cloud
> metadata endpoint is SSRF's highest-impact target, not a separate sink. The instance-level
> controls that sit outside application code — IMDSv2 enforcement, egress NetworkPolicy — are
> infrastructure posture and belong to Category 43 (IaC Security).

**Data flow tracing required (SKILL.md Rule 7).** For every `fetch()` / `http.get()` / `axios.*` / `request()` / `urllib` call this category surfaces, trace the URL argument back to its source. Hardcoded URLs are Passes. URLs constructed from validated allow-lists (`if (ALLOWED_HOSTS.includes(host))`) are Passes — record the allow-list's file:line. URLs constructed from `req.*` / `params.*` / file content / agent output without an allow-list check are findings. Trace must cross URL-builder helpers; SSRF often hides in a `buildUrl(host, path)` utility two files away. Escalate severity when the workload carries a stealable instance-profile or service-account token — metadata credential theft chains to lateral movement.

### Detection
- HTTP client libraries: `fetch`, `axios`, `got`, `node-fetch`, `undici`, `requests`, `httpx`, `urllib`, `http.Client`
- URL construction from dynamic sources
- Webhook or callback URL handling patterns
- The high-value SSRF surfaces: webhook delivery, URL preview/unfurl, image proxy, PDF/SSR rendering, file-from-URL import
- Workloads on AWS EC2/ECS/Lambda/EKS, Azure VM/AKS, GCP Compute/GKE — where a reachable metadata endpoint turns an SSRF into credential theft
- URL allowlist/denylist implementations for outbound requests

### What to Search For
- fetch/axios/request with dynamic URLs
- User input flowing into URL parameters
- Webhook URL handling
- URL validation using weak methods — substring or prefix match on the URL string rather than parsing and resolving it
- Outbound HTTP reachable from user input that does not block the link-local metadata address (`169.254.169.254`), its IPv6 form (`fd00:ec2::254`), or the GCP metadata host (`metadata.google.internal`)
- DNS resolved once before the fetch with no re-check of the resolved address against the denylist (DNS rebinding)
- Redirects followed without re-applying the denylist on each hop
- A metadata header (`Metadata-Flavor: Google`, `Metadata: true`) forwarded from user-controlled input

### Actually Vulnerable
- Fetching URLs directly from user input
- User-controlled webhook/callback URLs
- Validation using string includes instead of proper parsing
- URL-fetch endpoint that returns the response body to the user with no host/IP denylist
- Image/PDF/screenshot renderer that follows redirects to `169.254.169.254`, `fd00:ec2::254`, or `metadata.google.internal`

### NOT Vulnerable
- Hardcoded URLs
- Environment variable base with static paths
- Proper URL parsing with allowlist validation
- Internal service calls without user input
- Outbound fetch through a hardened client (a `ssrf-agent` / `safe-fetch`-style wrapper, or an explicit `lookup` function that rejects link-local and private ranges) that re-checks on each redirect
- Metadata reachable in principle but blocked outside the application — IMDSv2 required, or an egress NetworkPolicy/firewall rule. Record it as a Pass here and scan Category 43 for the infrastructure evidence

### Context Check
1. Does user input flow into the URL?
2. Is there URL validation before the request?
3. Does validation handle IP bypass formats (decimal/octal IPs, `0.0.0.0`, internal hostnames)?
4. Is the denylist applied to the **resolved IP**, not just the hostname string?
5. Are redirects followed, and is the denylist re-applied on each hop?
6. Does the code run with an attached instance-profile / service-account token worth stealing?

### Evidence Chain
- The sink (HTTP client call with a dynamic URL) quoted at file:line
- The traced URL path from source to sink, hop by hop — including any URL-builder helpers crossed (e.g. `req.body.webhookUrl` → `buildUrl()` → `fetch()`)
- Validation checked along the path and found absent or weak (allow-list check, proper URL parsing vs string `includes`) — or, for a Pass, the allow-list's file:line
- Source classification: user-controlled (`req.*`, `params.*`, file content, agent output) vs hardcoded/env-based
- Whether the validation, if any, handles IP bypass formats and re-checks the resolved address on every redirect hop
- For a metadata-reachable finding: whether a stealable instance-profile / service-account token is attached, and what Category 43 found (or did not find) about IMDSv2 and egress policy — this decides the first row of the Severity table

### Severity

Rate the Finding by what the caller gets back and what the request can reach. A host check that
does not hold (a substring or prefix match, a denylist on the hostname string and not the resolved
address, a check that is not repeated on each redirect hop) is rated as no check. Use the first
row that the quoted evidence meets. These tiers are final: do not apply the adjustments in
`references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| A request-controlled URL is fetched with no host restriction that holds; the response body is returned to the caller; and the repository shows both that the workload runs with an instance profile or a service-account token and that its metadata endpoint is unprotected (IMDSv1 allowed, or no token requirement and no egress rule declared for it) | **Critical** |
| A request-controlled URL is fetched with no host restriction that holds, and the response body, or an error that carries it, is returned to the caller or rendered into an output the caller receives (a preview, an image, a PDF) | **High** |
| A request-controlled URL is fetched with no host restriction that holds, and the response body does not reach the caller: nothing is returned (a webhook or callback delivery), or only the status code, headers or timing are | **Medium** |

- The metadata evidence for the first row is quoted from infrastructure files in scope. When those
  files are not in scope, the first row is not met; say that the metadata protection is unknown.
- A forwarded metadata header (`Metadata-Flavor: Google`, `Metadata: true`) from request input is
  rated by the same rows.
- Whether the caller must be signed in does not change the tier.
- A source that cannot be traced lowers confidence, not severity.

### Confidence Scoring
- **High** — complete trace from a user-controlled source into the request URL with no allow-list or parsing validation on the path; highest when the workload's metadata endpoint is reachable and holds a stealable token
- **Medium** — dynamic URL confirmed at the sink but the source is partially traced, or validation exists but is weak (string `includes`, prefix match, no IP-bypass handling, denylist not re-checked on redirect), or the workload's metadata protection status is unknown
- **Low** — dynamic URL whose source is un-traceable (config-driven, external caller, dynamic dispatch) → tag `needs human verification`

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/api/**`, `**/routes/**`, `**/services/**`
- Webhook handlers, callback URL processors
- HTTP client utility files
- `**/webhook*.ts`, `**/fetch*.ts`, `**/proxy*.ts`, `**/unfurl*.ts`, `**/preview*.ts`
- Image / PDF / screenshot / SSR renderer code
