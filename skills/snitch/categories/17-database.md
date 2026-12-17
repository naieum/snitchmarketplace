## CATEGORY 17: Database Security
> Type: sink-pattern · Groups: modern-stack · CWE: CWE-89

**Data flow tracing required (SKILL.md Rule 7).** The raw-SQL findings here (`$queryRaw`, `$executeRaw`, `$queryRawUnsafe`, string-concatenated SQL) are SQL-injection sinks — trace each interpolated value to its source as in Category 1. Parameterized queries (`Prisma.sql`, placeholders) and hardcoded values are Passes; values from `req.*` / `params.*` reaching a raw query without parameterization are findings. Un-traceable sources downgrade to Low confidence + `needs human verification`.

### Detection
- `@prisma/client`, `drizzle-orm`, `pg`, `mysql2` imports
- `DATABASE_URL`, `POSTGRES_URL` environment variables

### What to Search For
- Connection strings in client code
- Raw SQL with user input
- Missing query safety measures
- The database role the application connects as, and the grants that role holds
- Driver options that allow more than one statement per query

### Actually Vulnerable

#### Critical
- `DATABASE_URL` with credentials in client-side code
- Connection strings in `NEXT_PUBLIC_*` variables
- `$queryRawUnsafe` / `$executeRawUnsafe` where user input is inside the **query string** argument
- `Prisma.raw(...)` / `sql.raw(...)` applied to a user-controlled value — including inside an otherwise-tagged template
- Raw SQL assembled by string concatenation from user input, in any clause of the statement

#### High
- The application's runtime connection uses a superuser or instance-wide role. See "Connection
  role and driver settings" below
- The runtime role holds a grant that reaches the database host: program execution or server
  file access
- A driver option that allows stacked statements, in an application that also builds any SQL text

#### Medium
- Missing connection pooling for serverless (no PgBouncer/Prisma Accelerate)
- Prisma schema with `@db.VarChar` without explicit length limits
- No query time limit at any layer in scope, on a query whose running time the caller controls: a
  leading-wildcard `LIKE` on a caller value, a caller-chosen date range or row count with no upper
  bound, a caller-chosen sort. See "Query time limits" below
- Database errors exposed to users without sanitization

### Connection role and driver settings

The role and the driver decide what one SQL injection is worth. With a least-privilege role and
single-statement queries, an injection reads and changes the application's own tables. With a
superuser role, the same injection reads server files and runs programs on the database host.
Report these as their own findings. They hold whether or not an injection sink is in scope.

| What to read | Finding when |
|---|---|
| The user in the runtime connection string: deploy manifests, Helm values, IaC, production env templates | It is `postgres`, `root`, or another superuser or instance administrator |
| Role definitions in migrations and init scripts | `CREATE ROLE … SUPERUSER`, `ALTER ROLE … SUPERUSER`, MySQL `GRANT ALL PRIVILEGES ON *.*` to the runtime role |
| Host-reaching grants to the runtime role | PostgreSQL `pg_execute_server_program`, `pg_read_server_files`, `pg_write_server_files`; MySQL `FILE` |
| Driver options | `multipleStatements: true` (mysql / mysql2), `allowMultiQueries=true` (MySQL JDBC URL), `CLIENT.MULTI_STATEMENTS` (PyMySQL) |

Reading rules:
- **Judge the runtime role, not the migration role.** A privileged role used only by a migration
  job or an init script is a Pass. Name both roles in the Pass
- **A local development file is not evidence of the production role.** `postgres` in a
  `docker-compose.yml` used for local work is at most Medium confidence. Raise it only when the
  same user appears in deploy configuration
- **A stacked-statement option is a finding only next to built SQL text.** If every query in
  scope is parameterized, record the option as a Pass with that reason. If any SQL text is built
  from values, the option removes the single-statement limit on that sink: report it High
- PostgreSQL note: node-postgres sends a query with no bind values over the simple query protocol,
  which accepts several statements. A concatenated `client.query(text)` there is already
  multi-statement. Do not credit "no stacked queries" as a constraint for it

When an injection finding from this category or Category 1 is in the same report, state the role
in that finding's impact line, and check `references/attack-chains.md`.

### Query time limits

A missing timeout is a Finding only beside a query that a caller can make slow. The absence of an
option proves nothing alone: a limit may be set on the server or on the account, outside the
repository.

- **Layers that count as a limit.** A per-query or pool timeout option of the driver, a time-limit
  parameter in the connection string, a role or session setting (`statement_timeout`,
  `max_execution_time`), or a `MAX_EXECUTION_TIME` optimizer hint in the statement text. Name each
  layer you checked
- **Finding (Medium, CWE-400).** None of those layers is set in scope, and the quoted query does
  work that grows with a caller value. Anchor it at the function that runs the query. Confidence is
  Medium, because a server-side limit is not visible from the code
- **Not a Finding.** The queries in scope have fixed text and bind caller values only to equality
  predicates, or one of the layers above is set. Record the limit as a Pass when one is set;
  otherwise report nothing for this check
- **Do not stack it on an injection.** Where the same query is already an injection Finding, the
  caller controls the whole statement. Mention the missing limit in that Finding and do not file a
  second one

### NOT Vulnerable
- `DATABASE_URL` in server-only code
- A dedicated runtime role with table-level grants, with the privileged role confined to migrations
- A stacked-statement driver option in a codebase where every query in scope is parameterized
- `Prisma.sql` fragments, including fragments composed into a larger `Prisma.sql` template — composition preserves the bindings
- A `$queryRaw` / `$executeRaw` **tagged template** whose every slot you have **traced** to a plain
  JS value. Concatenation *outside* the slot does not make the slot unsafe — a plain string is bound
  however it was assembled. But a slot holding a `Prisma.Sql` from `Prisma.raw(...)` is a finding,
  **and a slot you could not trace is also a finding** (Low confidence, `needs human verification`),
  because a helper-returned `Prisma.raw` is visually identical to a plain string at the call site.
  This category is reachable via `preset:modern-stack` **without** Category 1, so that rule is
  restated here rather than referenced — see `categories/01-sql-injection.md` for the full call-form
  table and the non-scalar escaping caveat
- `$queryRawUnsafe` / `$executeRawUnsafe` with a literal query string and user values passed as trailing bind arguments — the method name alone is not the finding
- ORM query-builder methods (Prisma/Drizzle finders) that escape by construction
- Raw queries with only hardcoded values
- No timeout option on a pool whose queries in scope have fixed text and bind caller values to equality predicates
- A caller-controlled search or range query that carries a time limit at any layer listed under "Query time limits"

**Call form decides this category's raw-SQL dispositions, and Category 1 owns both the table and
the severity ladder.** Read `categories/01-sql-injection.md` before rating any `$queryRaw`-family
finding: the call-form table under "What to Search For", the per-value rule, and the table under
"Severity". The **raw-SQL** Critical items listed above are sink-form starting points: count the
constraints the Finding quotes, as Category 1's table says, to reach the final severity, so a
finding does not get two different ratings depending on which category surfaced it.

When Category 1 is also selected, a raw-SQL sink is reported once, under Category 1. This
category then reports only role, driver, connection-string and time-limit Findings.

### Context Check
1. Is the raw SQL using parameterized placeholders or string interpolation?
2. Does user input actually flow into the query, or is it hardcoded/server-generated?
3. Is the database connection server-only or potentially exposed to client code?
4. Is there an ORM layer handling escaping automatically?
5. Which role does the running application connect as, and is that file deploy configuration or
   local development configuration?
6. Does the driver allow more than one statement per query?
7. For a missing timeout: can a caller make the quoted query slow, and was every limit layer checked?

### Evidence Chain
- Sink file:line — the `$queryRaw`/`$executeRaw`/`$queryRawUnsafe` call or string-concatenated SQL statement
- The traced variable path from source to sink (e.g. `req.body.email` → query helper → raw query argument)
- Sanitizers/parameterization checked on that path and found absent (no `Prisma.sql` tag, no placeholder binding, no ORM escaping)
- Source classification: user-controlled (`req.*`, `params.*`) vs hardcoded/server-generated
- For role and driver findings: the connection user or grant quoted at file:line, and the kind of file it is (deploy, migration, local development)
- For a stacked-statement option: the built-SQL site that makes it matter, quoted at file:line
- For a missing time limit: the query a caller can make slow, quoted at file:line, the caller value that sets its cost, and the layers checked and found without a limit
- For connection-string exposure findings: the credential's file:line plus proof it ships to the client (`NEXT_PUBLIC_*` prefix or import from client-side code)

### Severity

Use the first row that the quoted evidence meets. Apart from the first row, these tiers are final:
do not apply the adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| A raw-SQL sink: request input inside the query string of `$queryRawUnsafe` / `$executeRawUnsafe`, `Prisma.raw` / `sql.raw` on a request value, or SQL text concatenated from request input | The `### Severity` table in `categories/01-sql-injection.md`: **Critical** with no quoted constraint, **High** with one, **Medium** with two or more |
| A connection string with credentials in client code or in a `NEXT_PUBLIC_*` variable | **Critical** |
| The runtime role is a superuser or instance-wide role in deploy configuration, a role definition or a grant | **High** |
| The runtime role holds program execution or server file access | **High** |
| A stacked-statement driver option in an application that builds any SQL text | **High** |
| No connection pooling in a serverless deployment | **Medium** |
| No query time limit beside a query a caller can make slow | **Medium** |
| Database errors returned to the caller | **Medium** |
| `@db.VarChar` with no length | **Medium** |

- A superuser name that appears only in a local development file keeps the **High** tier of its
  row. What it lowers is confidence, as "Connection role and driver settings" says.
- An availability item (pooling, a time limit) is never above Medium.

### Confidence Scoring
- High: complete source→sink trace shows user input interpolated into raw SQL with no parameterization, or a connection string verifiably reachable from client code
- Medium: raw SQL interpolation exists but the value passes through intermediate layers only partially traced, or posture items (missing pooling, no query time limit, unsanitized DB errors) where the deployment context is unconfirmed
- Low: the interpolated value's source cannot be traced (dynamic dispatch, external caller) → tag `needs human verification`

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `prisma/schema.prisma`, `drizzle.config.ts`
- `**/db*.ts`, `lib/prisma.ts`, `lib/db.ts`
- `.env*`
- Migrations and init scripts (`**/migrations/**`, `**/*.sql`, `**/initdb*/**`), `docker-compose*.yml`, Helm values and deploy manifests that carry the connection user
