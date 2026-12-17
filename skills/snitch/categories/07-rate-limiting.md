## CATEGORY 7: Rate Limiting
> Type: posture · Groups: secrets-auth · CWE: CWE-770

### Detection
- Auth endpoints: login, signup, password reset, OTP verification routes
- Rate limiter libraries: `express-rate-limit`, `@upstash/ratelimit`, `rate-limiter-flexible`
- API routes handling sensitive operations
- A limiter key derived from the client address: `keyGenerator`, `identifier`, `key`, a throttle
  class's ident method, `req.ip`, `request.ip`, `remote_ip`, `getClientIp`, `getConnInfo`
- Reads of `X-Forwarded-For`, `X-Real-IP`, `CF-Connecting-IP`, `True-Client-IP`, `Fly-Client-IP`,
  `Forwarded`, or any other header used as a client address
- Framework proxy-trust settings: `trust proxy`, `trustProxy`, `NUM_PROXIES`, `trusted_proxies`,
  `set_real_ip_from`, `real_ip_header`, `ProxyFix`, `ForwardedHeaders`
- Ingress configuration in the repository: reverse-proxy config (nginx, Caddy, HAProxy, Traefik),
  container `ports` / `expose`, load-balancer infrastructure code, platform config (`wrangler.*`,
  `vercel.json`, `fly.toml`)

### What to Search For
- Auth endpoints: login, signup, password reset
- Rate limiter imports and usage
- In-memory vs persistent rate limiting

**Client address used as the limiter key (spoofed forwarding headers):**

A limiter is only as strong as its key. When the key is a header the caller can write, each
request can carry a fresh value and the limit never applies. The limiter is present, so a check
that stops at "a limiter exists" passes a control that does nothing. For every limiter on a
sensitive endpoint, answer four questions in order:

1. **What is the key?** Quote the key expression. A limiter with no key option uses its library's
   default; read which value that default takes for the installed version.
2. **Where does that value come from?** Trace it to one of three sources: the socket peer address
   (`req.socket.remoteAddress`, `REMOTE_ADDR`), a framework-derived address (`req.ip`,
   `request.remote_ip`) whose meaning depends on a proxy-trust setting, or a raw header read.
   Follow helpers such as `getClientIp()` into their body; a fallback chain
   (`a ?? b ?? socket`) is as weak as its first header.
3. **Which hop writes that header, and does it overwrite, append, or pass through?** A header is
   trustworthy only when a hop the project controls replaces whatever the caller sent. Appending
   keeps the caller's entries, so only the entries the trusted hops added (counted from the right)
   are trustworthy, and the left-most entry is the caller's.
4. **Does every supported ingress path go through that hop?** A proxy that overwrites the header
   protects only the requests that pass through it. Look for a published container port, a second
   listener, an origin reachable without the proxy, a second route or domain, an internal caller
   that forwards the header, or a hop count that is right for one path and wrong for another.

Documented behavior to test the project against. These were read from each project's own
documentation on 2026-12-16; treat them as the question to ask of the installed version and its
configuration, and quote the project's files, not this list, as evidence:

- Express: `trust proxy` is off by default and `req.ip` is then the socket address. Set to `true`,
  `req.ip` is the left-most `X-Forwarded-For` entry, which the caller supplies unless the last
  trusted proxy overwrites the header. Set to a number, it is the address that many hops from the
  application, which is wrong whenever two ingress paths have different lengths. Set to addresses
  or subnets, the list is read right to left past the trusted ones.
- `express-rate-limit`: the default key is `req.ip`. Its startup validations warn about an
  `X-Forwarded-For` header with `trust proxy` off and about `trust proxy` set to `true`; a custom
  `keyGenerator` skips both, and `validate: false` turns them off. Neither is proof of a safe key.
- Fastify: `trustProxy` is off by default.
- Django REST framework throttles: `X-Forwarded-For` is used when present, otherwise
  `REMOTE_ADDR`. `NUM_PROXIES` is unset by default, which leaves the looser header matching in
  place; `0` always uses `REMOTE_ADDR`; a positive number takes the entry that many proxies from
  the right.
- Rails: `remote_ip` is the last address that is not in the trusted-proxy list. The default list
  is loopback and private ranges, and a custom list replaces it.
- nginx: `$proxy_add_x_forwarded_for` appends `$remote_addr` to the `X-Forwarded-For` the caller
  sent. `proxy_set_header X-Real-IP $remote_addr` (or the same for `X-Forwarded-For`) overwrites.
  `set_real_ip_from` names the peers whose header is believed.
- Cloudflare: appends to an `X-Forwarded-For` that is already present and adds
  `CF-Connecting-IP`. At an origin these headers mean something only when the origin authenticates
  the connection from the edge; allowing the provider's shared address ranges does not show that a
  request passed through this project's zone. In a Worker that receives the request directly,
  `CF-Connecting-IP` is the caller's address; in a Worker invoked by another Worker's subrequest
  it carries a value the calling Worker can set.
- AWS Application Load Balancer: `X-Forwarded-For` handling defaults to `append`; `preserve`
  passes the caller's header through unchanged; `remove` deletes it.
- Vercel: overwrites `X-Forwarded-For` and does not forward addresses supplied from outside,
  unless a trusted-proxy feature is enabled for the project.
- Fly.io: `Fly-Client-IP` is set by the platform's proxy; `X-Forwarded-For` keeps caller entries.

A platform not listed here has no known default. Establish its behavior from the project's own
configuration and that platform's documentation for the deployed version, or treat it as unknown.

### Actually Vulnerable
- Login endpoint with no visible rate limiting
- Password reset without rate limiting
- In-memory limiter in production
- **Limiter keyed on a header the caller controls.** Both halves must be evidenced:
  1. the limiter key traces to a forwarding header, or to a framework-derived address under a trust
     setting that accepts caller-supplied entries (`trust proxy: true`, the left-most
     `X-Forwarded-For` entry, a hop count larger than the number of proxies on some path); and
  2. the repository shows that on at least one supported ingress path no trusted hop overwrites
     that header. Accepted evidence: the project's own proxy config appends to or passes through
     the header the application reads; the application port is published beside the proxy, so the
     proxy can be bypassed; the deployment config shows the application facing the network with no
     proxy at all; a second listener or route skips the hop.
- Shapes that meet both halves:
  - `keyGenerator: (req) => req.headers["x-forwarded-for"].split(",")[0]` behind an nginx block
    with `proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for` — the proxy appends, the
    application reads the entry the caller wrote.
  - A key read from `X-Real-IP`, which the proxy does overwrite, in a service whose container
    port is also published directly — the direct path carries whatever the caller sends.
  - `app.set("trust proxy", true)` with the default `req.ip` key and a front proxy that appends.
  - An origin that keys on `CF-Connecting-IP` while its deployment config accepts connections
    from any address with no authenticated edge connection.
- A header-derived key with **no** ingress evidence either way is not this Finding. It is the
  Low-confidence case under Confidence Scoring.

### NOT Vulnerable
- Endpoints with rate limit middleware
- Infrastructure-level limiting (Cloudflare, WAF)
- Redis-backed rate limiting
- Non-sensitive endpoints
- **A limiter key that traces to an address a trusted hop sets, on every ingress path.** A Pass
  needs all three, each with a source location:
  1. the key expression and what it resolves to;
  2. the hop that sets the value, quoted from the project's config: an overwrite
     (`proxy_set_header X-Real-IP $remote_addr`), or an append paired with a trust setting that
     selects the entry that hop added (`trust proxy` set to the real proxy count, `NUM_PROXIES`,
     a trusted-proxy list), or a platform whose documented behavior for this deployment sets the
     header and whose config in the repository shows the project is deployed there;
  3. the ingress paths enumerated, with the search scope stated (which compose, infrastructure,
     and platform files were read) and the result: no published application port, no second
     listener, no route around the hop.
- A key that is the socket peer address with no proxy in front. It cannot be spoofed through a
  header. If a proxy **is** in front, every caller shares the proxy's address; that is a
  limiter-accuracy problem, report it as such and not as spoofing.
- An nginx block that uses `$proxy_add_x_forwarded_for` is not a Finding by itself. With the
  application trusting exactly the hops that exist, the entry it reads is the one the proxy
  appended.
- A key that is not an address at all (account id, API key id, the submitted username for a login
  limiter). The header question does not apply; say what the key is.
- A forwarding header read only for logging or analytics, never as a limiter key or an access
  decision.

### Context Check
1. Is rate limiting handled at infrastructure level (Cloudflare, AWS WAF, API Gateway)?
2. Is this a public endpoint or a sensitive auth endpoint?
3. Is there a reverse proxy or load balancer applying rate limits upstream?
4. What is the limiter key, and does it resolve to the socket address, a framework-derived address,
   or a raw header?
5. Which hop sets the value the key reads, does it overwrite or append, and is that hop's
   configuration in the repository?
6. Can a request reach the application without passing through that hop?

### Evidence Chain
- The sensitive endpoint (login, signup, password reset, OTP) quoted at file:line
- The absence demonstrated: rate limiter middleware checked at the route, router, and app level and confirmed absent (name the limiter libraries searched for)
- Infrastructure-level limiting checked for and not found in the repo (Cloudflare/WAF/API Gateway config), or noted as unverifiable
- The reachability/impact link: what unlimited requests enable here (credential stuffing, OTP brute force, reset-email flooding)
- For in-memory-limiter findings: the limiter config quoted at file:line and why it fails in production (multi-instance, restart resets counters)
- For limiter-key findings and Passes:
  - the limiter and its key expression quoted at file:line, with the trace from the key to its
    source (header read, framework property, or socket), following any helper into its body
  - the proxy-trust setting quoted at file:line, or its absence stated with the files searched and
    the installed version's default for an omitted setting
  - the ingress evidence quoted at file:line: the proxy directive that sets, appends, or forwards
    the header, and the port, listener, or route that does or does not go around it
  - for an absence ("no proxy configuration in the repository", "no published port"), the search
    scope: the globs and directories searched and what would have counted as a hit
  - the impact in one sentence: which endpoint's limit can be evaded, or for a shared key, which
    callers can be locked out by another caller choosing their address

### Severity

Rate the Finding by the endpoint the limit should protect. A limiter that is absent and a limiter
whose key the caller chooses get the same tier: in both cases the limit never applies. Use the
first row that the quoted evidence meets. These tiers are final: do not apply the adjustments in
`references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| The endpoint checks a numeric one-time code, an MFA code or a PIN for a caller who has no full session yet; no limit applies to it (no limiter, or a limiter keyed on a value the caller controls); and the quoted handler keeps no attempt count per account or per code | **High** |
| The endpoint is a password login, a signup, a password-reset request or another unauthenticated endpoint from the Detection list, and no limit applies to it | **Medium** |
| The endpoint needs an authenticated session or an API key, and no limit applies to it | **Low** |
| The only limiter on the endpoint keeps its counters in process memory | One tier below the row the endpoint would meet with no limiter, and never below **Low** |
| The key is the socket peer address behind a proxy, so every caller shares one key | **Low** |

- "No limit applies" needs the absence evidence or the two halves of the limiter-key rule above.
  A limiter with a key that a trusted hop sets is a Pass, not a lower tier.
- The Low-confidence limiter-key case (the hop that would set the header is not in the
  repository) is a Finding. It takes the tier its endpoint would meet if the header were
  caller-controlled, keeps `needs human verification`, and is counted with the unconfirmed
  Findings in the Summary.
- What the endpoint protects decides the tier. The number of requests allowed, the window length
  and the library do not.

### Confidence Scoring
- **High** — sensitive auth endpoint with no limiter at any code level and no infrastructure-limit config in the repo, or an in-memory limiter explicitly configured for a production deployment
- **Medium** — no code-level limiter found, but infrastructure-level limiting is plausible and unverifiable from the repo (deployment behind Cloudflare/API Gateway suspected but not confirmed)
- **Low** — endpoint sensitivity is unclear, or limiting may be applied by an upstream proxy/platform outside the repo → tag `needs human verification`
- Limiter-key findings:
  - **High** — the key traces to a caller-writable header and the repository's own ingress config
    shows the header is appended to or passed through, or shows a path around the hop that
    overwrites it.
  - **Medium** — the key traces to a caller-writable header and the bypass path depends on one
    deployment fact the repository implies but does not state (a published port whose host
    firewall is unknown, a hop count that matches one documented path and not another).
  - **Low, tagged `needs human verification`** — the key traces to a forwarding header or to a
    trust setting, and the hop that would set it is not in the repository: no proxy config, no
    platform config, no infrastructure code, or a platform whose behavior for this deployment
    could not be established. Keep the item. Name the last point the trace reached, list the
    files searched, and state the one fact a human must confirm (which hop overwrites the header,
    and whether the application is reachable without it). Do not raise it to a confident Finding
    because the header is writable in principle, and do not record a Pass because a proxy is
    plausible.
  - A code comment or README line saying the service sits behind a proxy is a hypothesis, not
    ingress evidence. It does not move the item out of Low.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/login*.ts`, `**/signup*.ts`, `**/password*.ts`
- `**/auth/**`, `pages/api/auth/**`, `app/api/auth/**`
- Rate limiter configuration and middleware files
- Client-address helpers: `**/*ip*`, `**/*client-address*`, `**/*request-info*`
- Proxy trust and ingress: `**/nginx*.conf`, `**/Caddyfile`, `**/haproxy*.cfg`, `**/traefik*`,
  `**/docker-compose*.y*ml`, `**/Dockerfile*`, `**/k8s/**`, `**/helm/**`, `**/*.tf`,
  `**/wrangler.*`, `**/vercel.json`, `**/fly.toml`, the application bootstrap file that sets
  `trust proxy` or its equivalent
