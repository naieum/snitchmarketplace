## CATEGORY 72: HTTP/Protocol Header Injection
> Type: sink-pattern · Groups: web · CWE: CWE-113

User input concatenated into HTTP request headers, response headers, or any line-based protocol field, without stripping CR / LF / control characters. The attacker injects a delimiter (typically `\r\n`) and smuggles an extra header, an extra protocol field, or a fake response. Old class (CWE-93, CWE-113, CWE-74), still landing high-severity CVEs in 2026 because protocol parsers are everywhere AI-generated code reaches: webhook dispatchers, request-forwarding proxies, custom auth middleware, internal service callers. CVE-2026-3854 (GitHub Enterprise Server RCE, April 2026) was exactly this pattern: a push option value with a delimiter char escalated to RCE on the appliance.

**Data flow tracing required (SKILL.md Rule 7).** Trace every value written into a header sink (`res.setHeader`, `res.writeHead`, `response.headers.set`, `fetch({ headers })`, `axios.defaults.headers`, raw socket writes, custom protocol writers) back to its source. Hardcoded header values are Passes. Trace `res.setHeader` / `res.writeHead` like any other sink, then disposition the completed trace with the runtime-guard block below — the guard decides Pass vs finding, it does not excuse you from tracing. Header values built from `req.*` / cookies / OAuth state / push options / webhook payload / agent output without CR/LF stripping or value escaping are findings. The trace must reach the actual write call: header values often flow through `setCors(req, res)` style helpers where the unsafe write hides one layer down.

**Runtime-guard rule (the only place this category decides it).** A trace that reaches a header
write unsanitized is a Pass because of a runtime guard only when all three hold:

1. **The runtime or client that performs the write is evidenced** in the scope: an import or type
   that names it (`express`, `node:http`, `undici`), or a runtime pin (`package.json` `engines`, a
   lockfile entry, a Dockerfile base image, a platform file), or the user's stated deployment.
2. **Its version is evidenced, or the guard exists in every release the evidence admits.** Node's
   response side meets this from the import alone: `OutgoingMessage.setHeader` and `writeHead`
   throw `ERR_INVALID_CHAR` on CR/LF (`http.validateHeaderValue()` exposes the same check), and the
   response-splitting fix to `writeHead`'s reason argument shipped in 0.10.47 / 0.12.16 / 4.6.0 /
   6.7.0, so every supported release has it. A bare global `fetch` does not meet it: the name does
   not say which implementation sends the request (undici in a given Node release, a polyfill,
   another runtime), so the implementation and its version must come from the repository or the
   user.
3. **The guard covers this header path.** The value goes through the guarded API (the header
   setter, the `Headers` object or the `fetch` `headers` init of the evidenced client), not a raw
   `socket.write()`, a response string written to a stream, a custom transport that bypasses the
   header layer, or a stack in another language with no equivalent check. A proxy or CDN that
   reparses the output is outside every guard.

When all three hold, **record a Pass that names the runtime or client, the version evidence and the
guarded call**, with no severity. When any one fails, the trace is disposed by the Severity table;
say which condition failed. Outbound requests are judged the same way as responses: no guard is
assumed for an HTTP client that the scope does not identify.

**HTTP request smuggling is a separate check in this category (CWE-444).** Header injection is
about a value: caller input written into a header. Request smuggling is about framing: two HTTP
parsers on the same path (a front proxy, load balancer or CDN, and the origin behind it) disagree
on where one request ends, so bytes the front treats as the body of one request are read by the
origin as the start of the next. No application code writes a tainted header, so the Rule 7 trace
above does not decide it. The evidence is configuration: which intermediaries forward to the
origin, how each hop parses and forwards message framing, and whether connections between them are
reused. Do not report smuggling from a header-injection trace, and do not report header injection
from a framing mismatch. Where the forwarding and parsing configuration is not in the repository,
the answer is unknown, recorded as such. A product name or a version number does not stand in for
configuration that was not read.

### Detection
- Any code that builds an HTTP header value from a request body, query string, header, cookie, path segment, or any other input the caller controls.
- Target functions / properties: `fetch(..., { headers: { ... } })`, `Headers.set()`, `Headers.append()`, `axios.get(..., { headers: ... })`, `http.request({ headers: ... })`, `XMLHttpRequest.setRequestHeader()`, `Response.headers.set()`, framework reply helpers that don't auto-sanitize, and raw `socket.write()` / stream writes of hand-built response text.
- Look for string concatenation, template literals, or property assignment where the right-hand side is user-derived and the left-hand side is a header name.
- Also look at logging libraries that write user input to access logs without escaping (CRLF log forging — same family, lower severity).
- For request smuggling: reverse-proxy, load-balancer, ingress and CDN configuration in the repo (`proxy_pass`, `upstream`, `backend`, load-balancer and listener resources, ingress manifests, compose and service definitions that put one HTTP hop in front of another); HTTP server construction options and runtime flags at the origin; any code that parses a raw request itself or reads `Content-Length` / `Transfer-Encoding` to decide a body length

### What to Search For

**Outbound headers built from request input:**
- `headers: { "X-Forwarded-User": req.headers["x-user"] }` — passes an inbound header straight through to an outbound call.
- `headers: { Authorization: \`Bearer ${req.body.token}\` }` — interpolates user input into an Authorization header.
- `headers.set("X-Webhook-Source", req.body.source)` — explicit set with no sanitization.
- Custom proxy / API-gateway code: copying every `req.headers` entry into the outbound request without filtering control chars.

**Inbound-to-outbound forwarding without filtering:**
- Webhook dispatch that takes a customer-supplied URL + custom header map and sends the outbound request as-is.
- Request-replay endpoints (debug consoles, admin tools) that take a header dict from JSON and pass it to `fetch`.
- Reverse-proxy code (e.g., on Cloudflare Workers, Express, Hono) that does `init.headers = req.headers` without stripping CR/LF.

**Protocol-field smuggling (the GHES bug shape):**
- Code that takes a user-controlled option/parameter and appends it to a string built with a known delimiter — `\n`, `\r\n`, `;`, null byte, or a custom delimiter the protocol uses to separate fields.
- Pattern: `internalHeader = "field1=" + value1 + "\nfield2=" + value2` where any of the values is user-supplied and unescaped.
- Common in: build-tool wrappers, internal-RPC clients, anything wrapping a wire protocol that uses line-based framing.

**Response-side splitting (only where no runtime guard exists):**
- Raw response construction: `socket.write("HTTP/1.1 302 Found\r\nLocation: " + userValue + "\r\n\r\n")` — no library is between the value and the wire.
- A response assembled as a string in a language or runtime whose header API performs no CR/LF validation, then written to a stream.
- `res.setHeader("Location", req.body.next)` on Node is an **open-redirect** question (Category 4), not a splitting one — the CR/LF half is caught by the runtime.

**Request smuggling (framing across intermediaries):**

The protocol rule is fixed: a message that carries both `Transfer-Encoding` and `Content-Length`
is framed by `Transfer-Encoding`, an intermediary must remove the `Content-Length` before
forwarding, a server may reject such a request and must then close the connection, and differing
`Content-Length` values are an unrecoverable framing error. A smuggling path exists where two hops
do not both follow that rule. Establish the chain first, then read each hop.

1. **The chain.** Every intermediary the repo declares between the client and the origin, in order,
   with the directive that forwards to the next hop. If the repo declares none, look for evidence
   of one that is not declared (a trusted-proxy setting, reads of forwarding headers, platform
   configuration that implies a managed edge).
2. **Connection reuse and protocol translation on each hop.** Smuggled bytes need a second request
   to land on: a reused upstream connection, or a front that accepts HTTP/2 and rewrites to
   HTTP/1.1. Read the upstream protocol version and keep-alive settings, and establish the default
   for the version the project pins. Defaults change between releases: nginx's `proxy_http_version` defaults
   to 1.1 from 1.29.7 and to 1.0 before it. Read the documentation for the pinned version and do
   not assume.
3. **A lenient or non-standard parser on any hop.** Settings that relax HTTP parsing or framing
   checks: a server constructed with its insecure or lenient parser option, the matching runtime
   flag in a start script, container command or environment (`insecureHTTPParser`,
   `--insecure-http-parser`); a proxy option that accepts or forwards invalid requests; a managed
   load balancer whose desync-mitigation setting is moved off its default to the least protective
   mode (on an AWS application load balancer, `desync_mitigation_mode = "monitor"`, where the
   documented values are `monitor`, `defensive` and `strictest` and the default is `defensive`).
   That load balancer's `drop_invalid_header_fields` defaults to false, so leaving it unset is not
   a Finding. Node's `insecureHTTPParser` defaults to false. For any other setting, confirm what it
   does, and its default, in the product's own documentation before reporting.
4. **Hand-rolled framing.** Application or proxy code that reads the request stream itself and uses
   `Content-Length` while ignoring `Transfer-Encoding`, or accepts either.

Protocol rules, the defaults named above, and the meaning of the settings in point 3 were checked
against the HTTP/1.1 specification and each product's documentation on 2026-12-16.

### Actually Vulnerable
- A webhook dispatcher takes `customHeaders` from a customer's webhook config and passes them straight to `fetch`, and the scope does not identify the `fetch` implementation and version (runtime-guard rule, condition 2). Customer sets `X-Custom: foo\r\nX-Internal-Auth: stolen-value` — the outbound request now carries an unintended `X-Internal-Auth` header that the receiving service trusts.
- A reverse-proxy on Cloudflare Workers does `headers: { ...incomingReq.headers, "X-Forwarded-For": ip }` — an inbound header containing `\r\n` smuggles arbitrary headers into the upstream request.
- A custom build-tool wrapper takes `--build-arg` values from a CI variable and injects them into an internal HTTP header that drives container provisioning. Attacker controls the variable, smuggles a privileged-mode field. (Same shape as CVE-2026-3854.)
- An admin-only "replay request" debug endpoint takes a JSON header map and forwards it. Compromised admin session escalates to internal-service access via header injection.
- A hand-built HTTP response written straight to a socket with a user-controlled `Location` value and no CR/LF stripping — nothing validates it before the wire.
- A logging shim writes `console.log("login attempt: " + email)` where email is user-supplied. Email contains `\nALERT: account locked` — the log line is now two lines, the second one looks like a system event to the log analyzer.
- Request smuggling: the repo evidences an intermediary that forwards to the origin over reused or protocol-translated connections, and a hop on that chain is configured to accept or forward ambiguous framing (point 3 or 4 above). High when the front enforces access control, routing or tenant separation that the origin trusts; Medium otherwise. CWE-444

### NOT Vulnerable
- Header values built only from server-side constants, env vars, or values that have already passed a typed schema (Zod, Pydantic) where the schema rejects strings containing CR/LF.
- Header values that pass through a known sanitizer: `sanitizeHeader()`, `encodeURI()` (for the path/query case).
- Header values written through a runtime guard that meets all three conditions of the runtime-guard rule above. Name the guard and its evidence in the Pass.
- Authorization tokens generated server-side (JWT signed locally, opaque tokens from a secrets manager) — the format guarantees no embedded delimiters.
- Response headers built by the framework's structured helpers (`res.cookie()` in Express with the `signed` option, Fastify `reply.setCookie()`) where the helper handles encoding.
- Test fixtures, mocks, and obvious test files (`*.test.*`, `*.spec.*`, `__tests__/`).
- For request smuggling: a deployment with one HTTP parser. The origin is the only hop, evidenced by deployment configuration (the process binds the public port itself, and no proxy, load balancer or CDN is declared or implied). A lenient parser there is poor practice and can be noted, but there is no second parser to disagree with, so it is not a smuggling Finding
- For request smuggling: a chain where every hop was read, no leniency setting is present on any of them (name the settings searched for and the files searched), and the framing-relevant settings sit at their documented defaults or stricter for the pinned versions
- An intermediary in front of an origin is not a Finding on its own, and neither is HTTP/1.1 between them

### Context Check
1. Is the value's source actually user-controlled? Trace it back. Hardcoded strings, env vars, and server-generated tokens are not user input.
2. Does a runtime guard apply? Decide it only with the runtime-guard rule at the top of this file. A guard that applies is a Pass, not a downgraded finding; a guard that is plausible but not evidenced is not a Pass.
3. Is the receiver a trust boundary? Header injection into a header that another service trusts (`X-Internal-Auth`, `X-User-Id`) is critical. Header injection into a header the receiver ignores (a vanity `X-Trace-Id`) is low-impact.
4. Is there a sanitizer between the input and the header? `value.replace(/[\r\n]/g, '')`, `sanitizeHeader()`, or a regex-validated schema are all valid mitigations. If the sanitizer runs, the pattern is fine.
5. Is the code path even reachable in production? Header-building code in dev-only debug routes (gated behind `if (env.DEV)`) is not a production exposure.
6. For request smuggling: which hops sit between the client and the origin, and is each one's configuration in the repo? Which hop reuses connections or translates HTTP/2 to HTTP/1.1? Which hop, if any, is set to accept framing the specification forbids? What does the origin trust the front to have enforced?

### Evidence Chain
- The header write sink quoted at file:line (`res.setHeader`, `headers.set`, `fetch({ headers })`, `writeHead`, custom protocol writer)
- The traced variable path from source to the write call, including helper hops (`setCors(req, res)`-style indirection), with file:line for each hop
- Source classification stated explicitly: request header / body / query / cookie / webhook config / CI variable / push option / agent output
- Sanitizers checked and found absent: CR/LF stripping (`replace(/[\r\n]/g, '')`, `sanitizeHeader()`), a typed schema rejecting control chars, or a runtime guard, with the runtime-guard condition that failed
- The receiver-side impact link: which downstream service or client trusts the injectable header (e.g., `X-Internal-Auth`), or why response splitting / protocol-field smuggling is exploitable in this path
- For a request-smuggling Finding, each at file:line: the forwarding directive for every hop on the chain; the connection-reuse or protocol-translation setting, or the pinned version and the documented default relied on, with the documentation named and the date it was read; the leniency setting or hand-rolled framing code; what the origin trusts the front for. No trace of caller input is required, and a constructed request is never part of the evidence
- For a request-smuggling Pass: the chain as read, hop by hop, with the search for leniency settings stated as a scope ("no `insecureHTTPParser`, `--insecure-http-parser` or `NODE_OPTIONS` parser flag in `src/**`, `package.json`, `Dockerfile` or the compose file"); or the deployment evidence that there is a single parser

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them. A trace that ends at a runtime
guard meeting the runtime-guard rule is a Pass and has no tier.

**Header and protocol-field injection**

| Evidence | Severity |
|---|---|
| Caller input reaches an outbound header or a protocol field with no validation on the path; a receiver quoted in scope treats an injectable field as authentication, identity or a privileged-mode switch; and the caller needs no authentication | **Critical** |
| The same flow where the caller must be signed in (a customer's webhook configuration, an administrator's replay tool), or where the receiver is not in scope | **High** |
| Caller input written into a response with no runtime guard on the path: a raw socket write, or response text built as a string | **High** |
| Caller input reaches a header that the quoted receiver reads and does not trust for any decision (a trace or correlation identifier) | **Low** |
| Caller input written to a log line with no escaping of line breaks | **Low** |

**Request smuggling**

| Evidence | Severity |
|---|---|
| A chain with a lenient hop or hand-rolled framing, where the front enforces access control, routing or tenant separation that the origin trusts and does not repeat | **High** |
| The same chain where nothing in scope shows the origin trusting the front for such a decision | **Medium** |
| The Low-confidence case: an intermediary is evidenced and its configuration is not in the repository | **Medium**, Low confidence, `needs human verification` |

- **Unconfirmed receiver trust lowers confidence, not severity.** The second row is High at
  Medium confidence when the receiver is not in scope. Say that the receiver's trust in the
  injected field was not established.
- A Low-confidence header-injection item takes the tier of the row it would meet if the trace
  were complete.
- A lenient parser on a deployment with one HTTP parser is a note, not a smuggling Finding, and
  has no tier.

### Confidence Scoring
- **High**: complete trace from user-controlled input to a header write with **no runtime validation on that path** (raw socket write, string-built response, custom transport, or a stack with no equivalent check), no sanitizer, and a receiver that trusts the injectable field
- **Medium**: the sink is confirmed but the receiver's trust in the header is unconfirmed, or the client that sends an outbound request is not identified with a version (runtime-guard rule, condition 2), so whether a guard exists is unknown
- **Low**: header value derives from input whose format is constrained upstream (server-generated token, validated enum) or the path appears dev-only/unreachable and could not be fully traced — tag `needs human verification`
- **Request smuggling — High**: every hop on the chain is in the repo and quoted, and the disagreement is evidenced on both sides (what the front forwards, what the origin accepts)
- **Request smuggling — Medium**: the chain and a leniency setting on one hop are quoted, and the other hop's handling of ambiguous framing rests on its documented behaviour for the pinned version, not on configuration read in the repo
- **Request smuggling — Low, `needs human verification`**: an intermediary is evidenced but its forwarding or parsing configuration is not in the repository (a managed load balancer or CDN, a platform router, a proxy configured elsewhere); or the repo holds no deployment configuration, so the chain itself is unknown; or a hop's version cannot be resolved. Record each missing detail as unknown, name what a person must obtain (the product and version of each hop, its framing and normalisation settings, whether upstream connections are reused), and stop there. Do not infer a mismatch from the products involved, and do not record a Pass

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/proxy*.{ts,js}`, `**/forward*.{ts,js}`, `**/gateway*.{ts,js}` (request-forwarding code)
- `**/webhook*.{ts,js}`, `**/dispatch*.{ts,js}` (outbound webhook dispatchers with custom header maps)
- `**/middleware/**` (custom auth / CORS helpers that write headers)
- API routes and handlers that call `headers.set` / `fetch` with constructed headers, and any code writing response text to a socket or stream directly
- Logging shims and access-log formatters (CRLF log forging)
- For request smuggling: `nginx.conf`, `conf.d/**`, `haproxy.cfg`, `envoy.yaml`, `Caddyfile`, ingress and gateway manifests, load-balancer and CDN resources in IaC, `docker-compose*.yml`, platform routing files, server entry points (`server.{ts,js}`, `main.*`), start scripts in `package.json`, `Procfile` and container `CMD` / `ENTRYPOINT` lines

### Reference

The CVE-2026-3854 disclosure (April 2026) is the canonical recent example. A push-option value the user supplied via `git push --push-option=...` was concatenated into an internal HTTP header that GHES used to drive a service call; a delimiter character in the value smuggled an extra metadata field that escalated to RCE. The fix shape is universal: sanitize CR/LF/control chars at the point you build the header value, not at the wire.

A safe reference sanitizer:

```js
function sanitizeHeader(value) {
  return value
    .replace(/[\r\n\t\u0000-\u001F\u007F]/g, " ")
    .trim()
    .slice(0, 998);
}
```

Strips CR / LF / tab / control chars, replaces with a space, trims, clamps to RFC-allowed line length (998 chars). Safe to apply at the boundary even when the runtime would also reject; defense in depth is appropriate for header construction.

OWASP: A05:2025 Injection. CWE selection by finding shape: request-side / outbound header injection (CRLF or header smuggling into outbound requests) → CWE-93 (Improper Neutralization of CRLF Sequences); response-side splitting → CWE-113 (HTTP Response Splitting, the manifest anchor); non-HTTP line-based protocol smuggling → CWE-74 (Injection family).
