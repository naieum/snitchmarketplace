## CATEGORY 44: API Security
> Type: posture · Groups: — · CWE: CWE-862

> **Owns:** the API surface as posture — endpoint auth coverage, response shape, pagination,
> inventory and third-party response handling. **Does not own:** mass assignment
> (Category 28), GraphQL configuration (Category 57), CORS (Category 8), or rate limiting
> (Category 7). Note those detections here and report them under their owner.

**Conditional Rule 7 trace for third-party response consumption.** Trace every third-party API response that reaches a database write or a rendered surface: `const data = await partnerApi.get(); db.insert(data)` with no schema between them is a finding, and a Zod/Yup/class-validator schema that strips unknown keys on the response is a Pass — record the schema's file:line. A partner API is an external party's data, not yours, and a compromised or simply sloppy upstream is an attacker-adjacent source. Un-traceable sources downgrade to Low confidence + `needs human verification`.

### Detection
- OpenAPI/Swagger specification files (`openapi.yaml`, `swagger.json`)
- API route handlers (Express, Fastify, Next.js API routes, Flask, Django REST)
- GraphQL schemas and resolvers
- REST API middleware and controllers

### What to Search For
- OpenAPI/Swagger specs: endpoints without `security` schemes defined
- Missing authentication middleware on sensitive endpoints (CRUD operations)
- Excessive data exposure (returning full database objects instead of DTOs/projections)
- Mass assignment — owned by Category 28. If `req.body` reaches `.update()` / `.create()` without field-picking, note the detection and report it there
- GraphQL surfaces at all — a schema, resolvers, or a `/graphql` route. Note the detection and scan Category 57 (GraphQL Deep Security), which owns introspection, depth, complexity, and field-level auth. Do not re-derive those rules here
- Missing pagination on list endpoints (unbounded result sets)
- Inconsistent error responses (stack traces or internal details in some endpoints) — owned by
  Category 12; note the detection and report it there
- Missing request validation schemas (no zod, joi, yup, or equivalent validation). Equivalent
  validation includes a handler that reads only scalar values and converts each one with
  `Number(...)` or `String(...)` before use, where each converted value reaches its sink only
  through a bound query parameter, `encodeURIComponent`, a min/max clamp or an integer check. No
  further range check is needed when the sink is a bound parameter. Record such a handler as a
  Pass. This item is for a handler that passes a request body or query object, or fields of it,
  on without checking them

### Actually Vulnerable
- API endpoint with no authentication middleware that performs database writes
- List endpoint returning all records with no `limit` or pagination
- Error handler returning full stack trace or database error messages to client — owned by
  Category 12. Note the detection and report it there
- OpenAPI spec with endpoints missing `security` field (no auth required). A missing `security` entry is a Finding only when the handler for that operation is also unauthenticated or cannot be found; when the handler enforces authentication, record a Pass for coverage and note the spec drift
- API that returns full user objects including `passwordHash`, `internalId`, or `stripeCustomerId`.
  The conditions are those of Category 12's "Whole record returned to the caller": a Finding
  needs the sensitive column quoted from a schema, model or type; with the schema out of scope
  it is Low confidence with `needs human verification`; a row with no sensitive column, or a
  projection that leaves it out, is a Pass. When both categories are selected, a route
  handler's whole-record response is reported once, here

### NOT Vulnerable
- Authentication middleware applied to all routes (or explicit public route allowlist)
- DTO/projection pattern — only selected fields returned from queries
- Request validation with schema library (zod, joi, yup, class-validator)
- A handler that reads only scalar values and converts and checks each one before its sink, as described in Detection
- Pagination enforced with maximum page size
- Role-based access control middleware on admin routes
- Error handler that returns generic messages with correlation IDs

### Context Check
1. Is authentication middleware applied globally or per-route? Are there intentionally public endpoints?
2. Are database objects transformed before being returned (DTO pattern)?
3. Are third-party API responses validated against a schema before being stored or rendered?
4. Are list endpoints paginated with a maximum page size?
5. Are admin operations protected by role/permission checks?

### Evidence Chain
These are separate checks. Before reporting a Finding, verify each item that applies to it:
1. [ ] Confirmed the unauthenticated endpoint performs state-changing operations (not just read-only or intentionally public)
2. [ ] Checked if authentication middleware is applied globally or per-route (and if there is an explicit public route allowlist)
3. [ ] Verified database objects are not transformed before being returned (no DTO/projection pattern)
4. [ ] Confirmed list endpoints lack a `limit` parameter or maximum page size
5. [ ] Checked if role/permission middleware protects admin-level operations
6. [ ] For a whole-record response, quoted the schema, model or type that lists the row's columns and named the sensitive one

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them. "No authentication" means the
quoted mount or registration shows no authentication middleware on the route and the route is
not on an explicit public allowlist. The rows cover the Shadow API and third-party consumption
sections below as well.

| Evidence | Severity |
|---|---|
| A route with no authentication whose handler deletes or changes existing records selected by a request value, performs an administrative action, or evaluates or executes request input | **Critical** |
| A route with no authentication whose handler writes to the database in any other way (it only creates records) | **High** |
| A response that returns a whole record, where the quoted schema, model or type shows a credential field in it (a password hash, an MFA secret, a session or API token) | **High** |
| A response that returns a whole record with another sensitive column and no credential field (an internal identifier, a billing customer identifier) | **Medium** |
| A third-party response that reaches a database write or a rendered surface with no schema on the path | **Medium** |
| An OpenAPI operation with no `security` entry whose handler cannot be found | **Medium** |
| A list endpoint with no `limit` and no maximum page size | **Low** |
| An inventory item with authentication in place: a route absent from the specification, a deprecated version still served, a catch-all handler | **Low** |
| A handler with no request validation schema or equivalent validation (see Detection), where no row above is met | **Low** |

- An OpenAPI operation with no `security` entry whose handler is found and has no authentication
  is rated by the first two rows, on the handler. The specification entry is Evidence for that
  Finding, not a second Finding.
- An internal, administrative, test or debug route with no authentication is rated by the first
  two rows. A network restriction that the repository does not show does not lower the tier; it
  lowers confidence.
- A whole-record response at Low confidence, because the schema is out of scope, takes Medium.
- A detection this category notes for its owner (mass assignment, GraphQL, CORS, rate limiting,
  error detail, a hardcoded third-party credential) takes its tier from the owning category.
- A signed-in caller does not lower a row. The rows that depend on authentication say so.

### Confidence Scoring
- **HIGH**: API endpoint performs database writes with no authentication middleware. Or a list endpoint returns all records with no pagination limit. Or a third-party response is traced into a database write with no schema on the path.
- **MEDIUM**: Authentication middleware exists globally but some endpoints may be intentionally public. Or request validation is partial (some fields validated, others not).
- **LOW**: Missing authentication might be intentional (public API endpoint). Or OpenAPI spec missing `security` field but auth is enforced at gateway level.
- **Not a Finding**: record a Pass with evidence for each check that ran clean — routes covered by authentication middleware or an explicit public route allowlist, request validation, pagination with a maximum page size, role checks on administrative routes. The same holds when the repository shows the API is internal-only behind a service mesh with mTLS. This is a Pass, not a Skip: a Skip is a check that did not run.

### Files to Check
- `openapi.yaml`, `openapi.json`, `swagger.yaml`, `swagger.json`
- `**/routes/**`, `**/api/**`, `**/controllers/**`, `**/handlers/**`
- `**/middleware/**` (auth, validation, rate limiting)
- `**/graphql/**`, `**/schema/**`, `**/resolvers/**`
- `**/dto/**`, `**/serializers/**`

### Shadow APIs / Improper Inventory (OWASP API9:2023)

Undocumented or forgotten API endpoints create attack surface that bypasses security controls.

#### What to Search For
- Route definitions in code not present in OpenAPI/Swagger spec
- Deprecated API versions still active (v1 routes when v2 is current, old controllers not removed)
- Internal-only endpoints accessible without network restriction: `/internal/`, `/admin/api/`, `/rpc/`
- Test/development endpoints in production: `/test/`, `/dev/`, `/debug/`, `/sandbox/`
- Catch-all route handlers: `app.all('*', ...)` or `router.use('/', ...)` that silently serve unintended paths

#### Actually Vulnerable
- Internal admin API at `/internal/users/delete` with no auth middleware (assumed network-level restriction but publicly accessible)
- Undocumented `POST /api/debug/eval` endpoint left from development

#### NOT Vulnerable
- Deprecated endpoints returning 410 Gone with migration instructions
- Internal endpoints behind API gateway with IP allowlist
- OpenAPI spec generated from route decorators (auto-documented)

### Unsafe Third-Party API Consumption (OWASP API10:2023)

Trusting third-party API responses without validation creates injection and availability risks.

#### What to Search For
- Third-party API responses used directly without validation: `const data = await thirdPartyApi.get(); db.insert(data)` — no schema validation
- Third-party API credentials hardcoded or never rotated (check Cat 3 and Cat 52)
- Logging full third-party API responses that may contain PII or secrets

#### Actually Vulnerable
- `const userData = await partner.getUser(id); await db.users.create(userData)` — no validation of partner response

#### NOT Vulnerable
- Zod/Yup schema validation on all third-party responses before use
- Third-party credentials managed via secrets manager with rotation
