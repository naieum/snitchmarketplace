## CATEGORY 12: Logging & Data Exposure
> Type: posture · Groups: web · CWE: CWE-532

> **Owns:** sensitive values written to logs; internal error detail (message, stack, database
> error text) returned by an application error handler; and a whole database record returned to
> a caller who is not entitled to every column. Categories 44 and 51 route the error-handler
> defect here, and 51 keeps framework debug modes and debug routes. **Does not own:** different
> responses for an unknown user and a wrong password (Category 4), or a secret that reaches a
> browser bundle (Category 3).

### Detection
- Logging libraries: `winston`, `pino`, `morgan`, `bunyan`, `console.log`
- Error handling: `catch` blocks, error middleware, error boundary components
- Debug configuration: `DEBUG=*`, `NODE_ENV` checks

### What to Search For
- Sensitive data in logs
- Stack traces to clients
- Debug mode in production
- Verbose error responses

### Actually Vulnerable
- Passwords or tokens in log statements
- Stack traces returned in API responses
- Debug enabled in production config
- A whole record returned to the caller, where a quoted schema shows a sensitive column in it
  (see "Whole record returned to the caller" below)

### NOT Vulnerable
- Logging without sensitive data
- Development-only verbose errors
- Redacted logging
- Error tracking with PII filtering

### Whole record returned to the caller

A route handler, a Server Action or a server-rendered page that returns or serializes an entire
ORM row (`res.json(user)`, `return await db.user.findUnique(...)` from a Server Action, a row
passed whole as a prop to a client component, `SELECT *` sent straight to the response) sends
every column the row has. Whether that is a defect depends on the columns, so the schema decides
it and the handler alone does not. Rule ID `data-leaks.whole-record-in-response`, CWE-200.

- **Finding** only when both are evidenced: a quoted schema, model or type shows a sensitive
  column in the returned object (a password hash, an MFA secret, a session, reset or API token, a
  payment or identity field, an internal flag such as a role or a risk score), and the caller is
  not entitled to that column. Nobody is entitled to a password hash, an MFA secret or a stored
  token in a response, their own included. Quote the return statement, the query that loads the
  row with no projection, and the column in the schema, and name the column in the Finding.
  "Returns the whole user object" with no column named has not shown the Finding.
- **Low confidence with `needs human verification`** when the row is returned whole and the
  schema, model or type that would list its columns is not in scope. Name the model or table
  whose columns must be read. Do not report a confident Finding on a column that is only assumed
  from the model's name, and do not record a Pass.
- **Pass** when the quoted schema shows no sensitive column in the row, or when the query or a
  serializer narrows the row to named fields that leave the sensitive ones out (an explicit
  `select`, a DTO, a `toJSON` or serializer allowlist). Quote the schema or the projection.
- **Severity.** The whole-record rows of the Severity table below decide it.
- **Counting and anchor.** One Finding per handler that returns the row, anchored at that handler
  (the function, the route registration or the Server Action), with each sensitive column named
  in the Evidence. The query helper that loads the row is Evidence, not a second Finding.
- **One owner.** Category 44 lists the same shape for an API endpoint. When Category 44 is also
  selected, a REST or RPC route handler's whole-record response is reported once, under
  Category 44, on the conditions above. This category reports it when Category 44 is not
  selected, and in every scan for a Server Action or a record passed whole to a client component.

### Context Check
1. Does the log statement include sensitive data (passwords, tokens, PII)?
2. Is verbose error output guarded by a NODE_ENV check?
3. Is this a development/debug log or production logging?
4. Does a handler return a whole record, and does the quoted schema show a sensitive column in it?

### Evidence Chain
These are separate checks. Before reporting a Finding, verify each item that applies to it:
1. [ ] Log statement or error response is in production code (not dev-only debug logging)
2. [ ] Sensitive data (passwords, tokens, PII, secrets) actually flows into the log/response (trace the variable)
3. [ ] No redaction or filtering applied before logging/responding
4. [ ] Verbose error output is not guarded by NODE_ENV or environment check
5. [ ] Log output goes to a persistent destination (file, service) or error response is sent to clients

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| A `catch` around a security decision (a signature, token, permission or payment check) swallows the error, and the quoted next line treats the caller as verified | **High** |
| A whole record with a sensitive column is returned to a caller who needs no session, or who can obtain the record of a user outside their own account or organization | **High** |
| A whole record with a sensitive column is returned to a signed-in caller for their own record or for a member of their own organization | **Medium** |
| A credential is written to a log: a password, a session cookie or token, an `Authorization` header, an API key, a reset or verification token, a full card number | **Medium** |
| Personal data that is not a credential is written to a log (an email address, a phone number, an address, a date of birth), with no credential in the same call | **Low** |
| Internal error detail is returned to the client with no environment guard: an error message, a stack trace, database error text | **Low** |
| Debug or verbose output enabled in production configuration (`DEBUG=*`) | **Low** |

- A log call that writes a credential and personal data together is one Finding at the credential
  tier.
- A whole-record entry at Low confidence (no schema in scope) takes the tier its caller would meet
  in the rows above and keeps `needs human verification`.
- Where the log is kept and who reads it are Evidence Chain items. They decide whether there is a
  Finding, not its tier.

### Confidence Scoring
- **HIGH**: console.log or logger call with password, token, session, credit card, or PII variables. Full stack trace returned in API error response with no NODE_ENV guard. DEBUG=* or verbose mode enabled in production config.
- **MEDIUM**: Log statement includes a variable that could contain sensitive data but the variable name is ambiguous. Error response includes error details but may be guarded by an environment check elsewhere.
- **LOW**: Logging library is configured but unclear what data flows into it. Error handling exists but need to verify if sensitive data is included.
- **Not a Finding**: record a Pass with evidence for each check that ran clean, and a Skip with its reason only where the category has no surface in the project. The clean cases: Logging explicitly redacts sensitive fields. Error responses return generic messages in production. Verbose errors guarded by NODE_ENV !== 'production'. Error tracking uses PII filtering (Sentry data scrubbing, etc.).

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/logger*.ts`, `**/logging*.ts`
- `**/error*.ts`, `**/middleware*.ts`
- Error boundary components, API error handlers

### Error Handling Security (OWASP A10:2025)

Mishandling of exceptional conditions can expose sensitive data and create security vulnerabilities.

#### What to Search For
- `res.status(500).json({ error: err.message })` or `res.send(err.stack)` — exposing internal error details to clients
- A `catch` block around a security decision (a signature, token, permission or payment check)
  that swallows the error and lets the request continue: the check fails open
- Returning raw database error messages to clients (SQL errors, connection strings in error text)

#### Actually Vulnerable
- `catch (err) { res.json({ error: err.toString() }) }` — leaks internal error details
- `try { verify(token) } catch (err) { }` followed by code that treats the caller as verified —
  the security decision fails open. Quote the check, the empty `catch` and the line that continues

#### NOT Vulnerable
- Generic error responses: `res.status(500).json({ error: "Internal server error" })` — safe
- Structured logging with error details server-side only (Pino, Winston) — safe
- Sentry/Datadog error capture that redacts sensitive fields — safe
- Global error boundary in React (componentDidCatch) — frontend error handling, not a data leak
- An empty `catch`, a missing `finally`, a caught error that is not logged, or no
  `unhandledRejection` handler, where no security decision depends on it. These are reliability
  notes and not Findings of this category; mention one only as an observation
- Different responses for an unknown user and a wrong password are user enumeration, which
  Category 4 owns. Note the detection and report it there
