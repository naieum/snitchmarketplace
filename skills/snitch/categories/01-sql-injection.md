## CATEGORY 1: SQL Injection
> Type: sink-pattern · Groups: web, quick-core · CWE: CWE-89

**Data flow tracing required (SKILL.md Rule 7).** For every raw-SQL or `$queryRaw` / `sql.raw` / `knex.raw` call this category surfaces, trace each interpolated value back to its source before reporting. Literals and parameterized bindings are Passes; values flowing from `req.*` / `params.*` / file content / message payloads to the sink without intervening parameterization are findings. Un-traceable sources downgrade to Low confidence + `needs human verification`.

### Detection
- Raw SQL usage: `pg`, `mysql2`, `better-sqlite3`, `knex`, `@prisma/client`, `drizzle-orm` imports
- Query builder or ORM raw methods: `$queryRaw`, `$executeRaw`, `$queryRawUnsafe`, `$executeRawUnsafe`, `Prisma.raw`, `sql.raw`, `knex.raw`
- Database connection patterns without an ORM

### What to Search For
- String concatenation in SQL queries
- Template literal interpolation in queries
- Format string interpolation in queries

**Classify by call form and argument position, never by method name.** The same method is safe
or injectable depending on how it is invoked and where the value lands. Grepping the method name
produces matches; this table turns a match into a disposition.

Throughout the table, **"literal" means the value you arrive at after tracing, not the token at the
call site.** `conn.query(sql)` where `sql` was assigned from `mysql.format(...)` two lines above is
a literal-with-binds, not an unparameterized call. Trace first, then classify.

| Call form | Disposition |
|---|---|
| ``$queryRaw`...${v}...` `` — **tagged template** (backtick directly after the method) | Every `${}` slot compiles to a bound placeholder — including a plain JS string, however it was assembled. **Pass**, however tainted `v` is — *unless* a slot holds a `Prisma.Sql` value produced by `Prisma.raw(...)` (or a `Prisma.sql` fragment embedding one), which splices raw SQL text and is a finding (row 4). Judge what each slot **is**, not how it was built |
| ``$queryRaw(Prisma.sql`...${v}...`)`` — function call on a `Prisma.sql` fragment | Slots are bound; fragments compose safely. **Pass** — this is the ordinary dynamic clause-builder |
| `$queryRawUnsafe(str, ...binds)` / `$executeRawUnsafe` | Trailing arguments are bind values (**Pass**). The finding is user input inside `str`, the query text |
| `Prisma.raw(v)` / `sql.raw(v)` — anywhere, including inside a tagged template | Spliced into SQL text unbound. **Always a finding** when `v` is user-controlled |
| `knex.raw(str, [binds])` | `?` binds a value, `??` an escaped identifier. Only the bound positions are protected |
| `pg` — `client.query(text, values)` | `$1`-style placeholders with a `values` array are bound. The finding is a template literal or concatenation inside `text`. A parameterless literal query is a Pass — a missing `values` array is only relevant when `text` is non-literal |
| `mysql2` — `conn.execute(sql, params)` | True server-side prepared statement; `?` binds values. It does not support `??` identifier placeholders; choose identifiers through a trusted allow-list |
| `mysql2` — `conn.query(sql, params)` / `mysql.format(sql, params)` | Client-side interpolation by the driver's escaping library, which differs by installed version (see the non-scalar rule below). The finding is concatenation or template-literal interpolation inside `sql`. `format()` escapes **scalars** — see the non-scalar rule below before passing it |
| `better-sqlite3` — `db.prepare(sql).run/get/all(params)` | Named (`:name`) and positional (`?`) params bind. The finding is user input inside the `prepare()` string |

Rules the table depends on:

- **Parameterization is per-value, not per-query.** A statement may bind one clause and concatenate
  another; the concatenated clause is still injectable. `knex.raw("... tenant = '" + t + "' AND active = ?", [true])`
  is a finding despite the real bindings array.
- **Identifier positions cannot be parameterized at all.** Column and table names, `ORDER BY`
  targets, and `ASC`/`DESC` never accept a bind parameter — which is why they get routed through
  `Prisma.raw` in the first place. The fix is an allow-list of permitted values, never "use a bind
  parameter." Proposing a placeholder here is wrong advice.
- **String concatenation *outside* a slot does not make the slot unsafe.** How the JS value was
  built is irrelevant; what matters is its type at the slot. `const clause = "status = " + x;`
  then `` $queryRaw`SELECT ... WHERE ${clause}` `` is a **Pass** — `clause` is a plain string, so it
  is bound as a value rather than becoming SQL text. (In this particular shape the statement also
  happens to error, but *breakage is not the test* — `` WHERE id = ${clause} `` binds cleanly and
  returns rows, and is equally a Pass. The reason is binding, full stop.) Only a `Prisma.Sql` value
  becomes SQL text. Do not flag concatenation reflexively; flag it where it lands in the query
  *string* (`$queryRawUnsafe`, `knex.raw`, driver-level `query(text)`).
- **MySQL client-side formatting is type-dependent; do not generalize it to all bindings.**
  What `query` / `format` do with a non-scalar depends on the installed driver and version.
  `mysql`, and `mysql2` through 3.16.3, format with `sqlstring`: a plain object in a `?` value
  position becomes `` `k` = v `` pairs and an array a comma list — SQL syntax, not a quoted string.
  `mysql2` from 3.17.0 formats with `sql-escaper`: a plain object in a value position becomes one
  quoted string and is not expanded; it is still expanded where the driver's documentation says
  so, such as a `SET` or `ON DUPLICATE KEY UPDATE` assignment list or a value the code explicitly
  marks for expansion. Arrays remain comma lists. Establish the installed version from the
  lockfile, or from the manifest when it pins an exact version, and quote it. A range that spans
  3.17.0, or no version evidence, leaves the expansion unestablished: Low confidence, tagged
  `needs human verification`, never a silent Pass. Checked 2026-12-16:
  [sqlstring](https://github.com/mysqljs/sqlstring/blob/master/README.md),
  [mysql2 extras](https://sidorares.github.io/node-mysql2/docs/documentation/extras). Establish whether the installed request parser permits those shapes and whether
  the formatter expands them in a way that changes the query's intended predicate. Do not assume
  an Express parser default across versions. For ``format("... id = ?", [req.query.id])``, trace
  the parser and any schema/type conversion before judging the argument.
  The expected scalar type must reach this client-side formatter; a schema can enforce that type
  while the formatter supplies SQL escaping. Missing parser/driver evidence leaves confidence Low.
  PostgreSQL bound objects/arrays remain parameter data; they are not MySQL-style SQL expansion.
  For `knex.raw`, read the configured client and trace whether each slot is a bound value or an
  explicit SQL fragment. Never apply the MySQL formatter rule to every Knex binding.

  **An un-traced slot is not a Pass.** If you cannot determine a slot's type — it comes from a
  helper, a cross-file assignment, or a function parameter — trace it per Rule 7. A bare identifier
  in a slot looks identical whether it holds a plain string or a `Prisma.raw` value, so "it looks
  like a string" is not evidence. Untraceable within scope → finding at Low confidence, tagged
  `needs human verification`, never a silent Pass.

### Actually Vulnerable

These are shorthand for the call-form table above; **where the two appear to disagree, the table
wins.** In particular a *tagged* template is not "a template literal in a SQL string" — its slots are
bound, and it is a Pass.

- User input concatenated into a SQL string that is then executed (`+`, `.join`, f-string, `%`, `.format`)
- A template literal **evaluated into a string** and passed as the query text — `` db.query(`... ${v}`) ``, `` $queryRawUnsafe(`... ${v}`) ``. The distinguishing test is whether the method received a *string* or a *tag*
- A `Prisma.raw` / `sql.raw` value reaching any query, including inside an otherwise-bound tagged template
- A `${}` slot whose contents you could not trace (Low confidence, `needs human verification`)
- A non-scalar reaching MySQL client-side formatting whose expansion changes the intended predicate; establish the accepted input shape and driver behavior

### NOT Vulnerable
- Parameterized queries with placeholders ($1, ?, :name) — for the *values that are bound*; check every clause
- ORM query-builder methods that escape by construction (`prisma.user.findMany`, TypeORM/Sequelize finders). This does **not** extend to the raw escape hatches — see the call-form table
- A `$queryRaw` / `$executeRaw` **tagged template**, even with a fully user-controlled `${}` slot — unless a slot contains a `Prisma.Sql` value produced by `Prisma.raw(...)` (or a `Prisma.sql` fragment embedding one), or you could not determine what the slot holds
- `$queryRawUnsafe` / `$executeRawUnsafe` whose query string is a literal and whose user values are trailing bind arguments
- `knex.raw` with a bindings array, for the clauses actually using `?` / `??`
- Queries in comments or documentation
- Queries with only hardcoded values

### Context Check
1. Does user input actually flow into this query?
2. Does a traced control prevent SQL syntax at this argument position? A schema's string/length checks alone do not protect concatenated SQL text; binding the parsed value does.
3. Is this in test code or production code?

### Evidence Chain
- The sink (raw SQL call with interpolation) quoted at file:line
- The traced variable path from source to sink, hop by hop (e.g. `req.body.name` → `buildFilter()` → `db.query()`)
- Sanitizers/parameterization checked along the path and found absent (name what was looked for: placeholders, ORM binding, escaping)
- Source classification: user-controlled (`req.*`, `params.*`, file content, message payload) vs internal/literal
- If the source could not be fully traced, state where the trace stopped

### Severity

Every Finding in this category is user input that becomes SQL text. The tier is set by how many
constraints the Finding quotes. Use the first row that the quoted evidence meets. These tiers are
final: do not apply the adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| The file that holds the sink is not wired into any build target or run script: no import chain from an entry point, absent from the manifest's scripts, or it references models or exports that no longer exist. Quote the build or script evidence | **Informational** |
| No constraint from the list below is quoted | **Critical** |
| Exactly one constraint is quoted | **High** |
| Two or more constraints are quoted | **Medium** |

A constraint counts only when the Finding quotes it at file:line. When the constraint is
behaviour inside a library (a formatter's escaping), quote the call that invokes it and the
installed version; the behaviour itself rests on the library's documentation or a user
statement, named in the Finding. There are four:

1. **Sign-in.** An authentication check runs before the sink on the path the trace followed.
2. **A restriction beyond sign-in.** A role check that admits administrators or operators only, or
   a listener or route group that the repository shows is internal-only. An administrator-only
   route normally quotes both this and the sign-in check, which makes it Medium.
3. **An expressivity limit.** The caller can change the statement and provably cannot append SQL:
   the value passes through an escaping identifier quoter (knex `??`, `escapeId`), or a client-side
   formatter escapes every key and value it expands, so only the predicate changes. This
   constraint is not counted when the driver configuration allows stacked statements.
4. **A framework column check.** The framework itself rejects everything but a column reference
   before it builds the statement: Active Record `order` and `pluck` on Rails 6.1 or later. Quote
   the version evidence with the call: the lockfile entry, or a manifest constraint whose whole
   range is 6.1 or later (`~> 7.0`). Without that evidence, or where the
   value is wrapped in `Arel.sql`, the check is not counted.

None of these is a constraint: an identifier position on its own, a length cap, a schema that
checks only that the value is a string, a route whose registration is outside the files read, or a
guard that is assumed and not quoted. If you cannot point to the guard, the Finding stays at the
tier its quoted evidence gives.

- **Position is not expressivity.** A `Prisma.raw` / `sql.raw` in an `ORDER BY` earns no
  constraint: `raw` splices arbitrary text, so `?sort=id) UNION SELECT ...` is not confined to a
  column name. An identifier position counts only when something escapes the identifier.
- **Unreachable code is not a guard.** Establish the first row from the build and script graph,
  never from "it looks unused", and say so in the Finding: dead code gets wired up.
- **The connecting role sets the impact line, not the tier.** Read the role the application
  connects as and the driver's statement options, as `categories/17-database.md` describes under
  "Connection role and driver settings". When the role is a superuser or holds a host-reaching
  grant, say so in the Finding: the injection reaches server files or program execution on the
  database host. Category 17 owns the role and driver Findings. Do not report them twice.
- **An untraceable source lowers confidence, not severity.** A Low-confidence slot takes the tier
  it would meet if its source were request-controlled. State the potential impact and the unknown
  preconditions; do not imply confirmed exploitation.

### Confidence Scoring

Severity is about the sink and its reachability; confidence is about how completely you traced it. Rate them independently.

- **High** — complete trace from a user-controlled source to the raw SQL sink with no parameterization or escaping on the path
- **Medium** — interpolation into SQL is confirmed at the sink, but the value's source is partially traced (e.g. crosses a module boundary where the caller couldn't be confirmed as user-controlled)
- **Low** — interpolation pattern present but the source is un-traceable (dynamic dispatch, external caller, generated code) → tag `needs human verification`

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/db*.ts`, `**/query*.ts`, `**/sql*.ts`
- `**/repository*.ts`, `**/model*.ts`
- Database migration files, raw query utilities
- **Framework route handlers, where most queries actually live in modern apps:**
  `**/api/**/route.ts` (Next.js App Router), `**/pages/api/**`, `**/actions/**` and `"use server"`
  files (Server Actions), `**/server/**`, `**/routers/**` (tRPC), `**/resolvers/**` (GraphQL),
  `**/lib/prisma.ts` and equivalent client singletons
- Do not build your inventory from this list alone — enumerate the route tree, then grep it. A
  name-based glob misses `app/api/patients/[mrn]/route.ts`, which is where the queries are
