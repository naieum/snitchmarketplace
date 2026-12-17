## CATEGORY 30: Input Validation
> Type: sink-pattern · Groups: infra-supply-chain · CWE: CWE-20

> **Scope.** Path traversal, prototype pollution, and body-size posture. Catastrophic regex
> backtracking is Category 61 (ReDoS) — report it there, not here.

**Data flow tracing required (SKILL.md Rule 7).** Trace each user-supplied value to its sink before reporting: a path joined from `req.*` (traversal), or an object merge whose source is `req.body` / user config (prototype pollution). Literals, `path.resolve` + allow-list checks, explicit field-picking, and upstream schema validation are Passes — a flagged merge with a hardcoded / internal source is not a finding. Un-traceable sources downgrade to Low confidence + `needs human verification`.

### Detection
- File system operations with user input
- Object merge/assign patterns with external data
- Request body handling configuration
- Template literals with dynamic content

### What to Search For
- Path traversal: `../` in user input passed to file system operations (`fs.readFile`, `path.join`)
- Prototype pollution: `__proto__`, `constructor.prototype` in object merge/spread/assign
- Missing request body size limits on Express/Fastify
- `Object.assign` or spread with untrusted input without property filtering
- Template literal injection in non-SQL contexts (log forging, header injection)

### Actually Vulnerable
- `fs.readFile(path.join(baseDir, req.query.file))` without sanitizing `../` sequences
- `Object.assign(config, req.body)` allowing `__proto__` pollution
- A body parser whose cap is removed, or **explicitly raised** far beyond what the route's payload needs. The finding is the disproportion, not the presence or absence of the option — compare the configured cap against the largest field the handler actually reads. The tier is in the Severity section below (CWE-770 / CWE-400, resource exhaustion)
- `lodash.merge(defaults, userInput)` with unsanitized user input

### NOT Vulnerable
- File paths validated against an allowlist or using `path.resolve` with base dir check
- Object merge with explicit property picking (`{ name, email } = req.body`)
- **Any body parser left at its framework default** — a cap is configured, it simply isn't spelled out. This covers every parser in the family, not only the ones named here: `express.json()`, `express.urlencoded()`, `express.raw()`, `express.text()` all default to **100kb** whether or not other options (`extended`, `type`, `inflate`) are passed; Fastify's `bodyLimit` defaults to **1 MiB**. An options object without a `limit` key is still the default. Also a Pass when an explicit limit is *proportionate* to the payload the route accepts
- Input validated through schema validation (Zod, Joi, Yup)

### Context Check
1. Does user input flow into file system operations?
2. Is object merging done with explicit property selection or raw input?
3. Is there a body size limit configured on the HTTP framework?

**Body-limit findings are posture, not taint.** This category is `Type: sink-pattern` and its
tracing banner governs the traversal / prototype-pollution findings. A body-cap
misconfiguration has no source and no sink, so the source→sink Evidence Chain below does not apply
to it. Its evidence is: the parser call with its configured cap, the handler's largest consumed
field, and whether the route is authenticated or rate-limited. Confidence is High when you read both
the parser config and the handler, Medium when the route chain crosses a file you could not open.

### Evidence Chain
A finding's Evidence block must show:
- The sink file:line — the file system operation, object merge/assign, or template literal receiving the value
- The traced variable path from source to sink, hop by hop (e.g., `req.query.file` → `path.join` → `fs.readFile`)
- Sanitizers checked along the path and shown absent: `path.resolve` + base-dir/allow-list check, explicit property picking, schema validation (Zod/Joi/Yup), body size limits
- Source classification: user-controlled (`req.*`, params, user config) vs. hardcoded/internal — an internal source is not a finding

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| A request value reaches a file system read or write path with no base-directory or allowlist check, on a route with no authentication check quoted | **Critical** |
| The same traversal on a route with an authentication check quoted | **High** |
| A request body or user-supplied object reaches `Object.assign`, a spread or a recursive merge with no property filtering or schema (prototype pollution) | **High** |
| A body parser cap removed, or explicitly raised far beyond what the route's payload needs | **Medium**, with or without authentication on the route: the bound is absent or disproportionate, the same tier Category 29 gives a disproportionate upload bound |
| A request value interpolated into a log line with no newline stripping (log forging) | **Low** |

An untraced source lowers confidence, not severity.

### Confidence Scoring
- **High**: complete source→sink trace from user input with no sanitizer on the path (e.g., `req.query.file` into `path.join` into `fs.readFile`; `Object.assign(config, req.body)`)
- **Medium**: sink and pattern present but one hop of the trace is indirect (helper function, middleware), or validation may occur upstream but is not confirmed at the call site
- **Low**: the source cannot be classified (dynamic dispatch, external caller) — tag `needs human verification`

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/api/**/*.ts`, `**/routes/**/*.ts`
- `**/middleware/**/*.ts`, `**/server*.ts`
- `**/validation/**/*.ts`, `**/utils/**/*.ts`
- Express/Fastify app configuration files
