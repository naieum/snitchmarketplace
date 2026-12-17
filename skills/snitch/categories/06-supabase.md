## CATEGORY 6: Supabase Security
> Type: posture · Groups: modern-stack · CWE: CWE-862

### Detection
- `@supabase/supabase-js`, `@supabase/ssr` imports
- `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` environment variables
- Supabase migration files in `supabase/migrations/`
- Views: `create view`, `create or replace view`, `alter view`, and the `security_invoker` option, in migrations, `supabase/seed.sql` and schema dumps
- Privilege statements: `grant ... to anon` / `to authenticated`, `revoke`, `alter default privileges`
- `supabase/config.toml`: `[db] major_version` and the `[api]` schema list
- Functions: `create function`, `create or replace function`, `alter function`, `security definer`, `grant execute` / `revoke execute`
- Storage: rows inserted into `storage.buckets`, the `public` column, `storage.createBucket(...)` with `public: true`, policies on `storage.objects`

### What to Search For
- Tables without RLS in migrations
- Service role key in client code
- Service role in NEXT_PUBLIC variables
- RLS policies using just true

**Views over row-level-security tables.** A view is a second way into a table, and it does not
inherit the table's policies by default. PostgreSQL checks the underlying tables with the
privileges of the view's **owner**, and applies the owner's row-level-security policies, unless the
view has `security_invoker` set to true. Migrations normally create a view as the role that owns
the tables, and a table owner is not subject to that table's policies unless
`FORCE ROW LEVEL SECURITY` is set. The effect is that a caller reads the view's rows unfiltered.
For each view that reads a table with RLS enabled, establish these five facts and quote each one:

1. **Effective `security_invoker`.** Read the view's `with (...)` options and every later
   `alter view ... set` / `reset` and `create or replace view` for the same name. The last
   statement in migration order decides, not the first. A `create or replace view` changes the
   view's `with (...)` parameters along with its query, so read the options on the replacing
   statement; where it omits an option an earlier statement set, do not assume the option
   survived.
2. **Owner.** The role that runs the migrations, unless an `alter view ... owner to` changes it.
   Then ask whether that owner is subject to the underlying tables' policies: a table owner, a
   superuser or a role with `BYPASSRLS` is not.
3. **Grants to application roles.** `grant` and `revoke` statements that name the view, the schema
   (`all tables in schema` also covers views), or `alter default privileges`. A view that neither
   `anon` nor `authenticated` can select from is not reachable by an application caller.
4. **Exposure.** The view's schema, and whether that schema is in the Data API schema list.
5. **What the view returns.** The underlying tables' policies, and the view's own `where` clause.
   An owner-rights view can still be correct when its own predicate limits rows to the caller.

**PostgreSQL version.** `security_invoker` exists from PostgreSQL 15. Before 15 a view always runs
with the owner's rights, so the only protections are a revoked grant, an unexposed schema, or a
caller-scoped predicate in the view. Read the version from the project (`[db] major_version` in
`supabase/config.toml`, or a recorded version in the repo) and name the file. That file describes
the local stack; say so when nothing in the repo records the hosted version.

**Default privileges are a project fact, not a constant.** Whether a new object in `public` is
granted to `anon` and `authenticated` automatically depends on when the project was created and on
its Data API settings, and the platform default is moving to opt-in. Do not assume either answer.
A grant is evidenced by a statement in the repo, or it is unknown.

**Functions that run with the owner's rights (`security definer`).** This category owns them.
A function in an exposed schema is a third way into a table: the Data API lets any role that
holds `execute` call it as an RPC, and a `security definer` function reads and writes with its
**owner's** privileges, so the policies on the tables it touches are not applied to the caller
when the owner is not subject to them. A function without `security definer` runs with the
caller's rights and the caller's policies apply; it is not this defect. For each
`security definer` function, establish these five facts and quote each one:

1. **The option.** `security definer` on the `create function`, or on a later
   `alter function` or `create or replace function` for the same signature. The last statement in
   migration order decides.
2. **Owner.** The role that runs the migrations unless `alter function ... owner to` changes it,
   and whether that owner is subject to the policies of the tables the body touches.
3. **Who may call it.** PostgreSQL grants `execute` on a new function to `PUBLIC` by default, so
   `anon` and `authenticated` can call it unless a statement in the repo revokes it
   (`revoke execute ... from public`, and from the named roles) or changes the default
   privileges for functions. Read every `grant execute` and `revoke execute` for the signature.
4. **Exposure.** The function's schema, and whether that schema is in the Data API schema list.
5. **What the body returns or changes, and for whom.** Find what ties the rows to the caller: a
   predicate on `auth.uid()` or on a claim the caller cannot edit, or a check in the body that
   raises for anyone else. An argument the caller supplies (`target_user uuid`) is not such a
   tie.

A pinned `search_path` and a narrowed `execute` grant are hardening. Neither one creates this
Finding and neither one clears it: a function that `authenticated` may call and that takes the
target user as an argument is the defect with both in place. This category reports the missing
caller scope. It does not report an unpinned `search_path` as a Finding of its own.

**Storage buckets.** This category owns bucket visibility and the policies on `storage.objects`.
Category 29 owns the upload handler: file type, size and path handling. A **public** bucket
serves every object to anyone who has its path, with no token, whatever the `select` policy on
`storage.objects` says; on a public bucket the policies govern upload, list, update and delete
only. For each bucket establish the `public` flag (the insert into `storage.buckets`, a later
`update`, or the `createBucket` options), what the bucket holds, and the policies for each
operation.

**One Finding per object, anchored at the object.** A view, function, table or bucket is one
Finding at `path::schema.object`, where `path` is the migration that holds the deciding
statement: `supabase/migrations/20260101000000_notes.sql::public.note_count` for a function
(the name without its argument list), `...::public.note_titles` for a view,
`...::storage.buckets.receipts` for the bucket whose id is `receipts`. Two defective objects in
one migration are two Findings.

**Owner when category 28 is also selected.** A defect in a SQL object (a table's policies, a
view, a function, a bucket) is reported here and only here, with the ruleId class `supabase`.
Category 28 owns the application handler: an Edge Function, route or server action that uses a
secret key or trusts a caller-supplied id. Report each defect once.

Version and default behaviour in this block were checked against the PostgreSQL and Supabase
documentation on 2026-12-16.

### Actually Vulnerable
- CREATE TABLE without matching RLS enablement
- Service role key passed to client-side code
- Service role key in public environment variables
- RLS policies that allow everything
- A view over an RLS table, all of the following evidenced: `security_invoker` is not effectively true; the owner is not subject to the tables' policies; `anon` or `authenticated` holds `select` on the view by a statement in the repo; and neither the view's predicate nor anything else limits rows to the caller. State the rows the caller can read that the table policy would have refused
- A later migration that turns `security_invoker` off (`alter view ... set (security_invoker = false)` or `reset`) on a view that application roles can select from, with the other facts above evidenced
- A `security definer` function, all of the following evidenced: the owner is not subject to the tables' policies; `anon` or `authenticated` can execute it; its schema is exposed; and nothing in the body ties the rows it returns or changes to the caller. State what the caller learns or changes that the table policy would have refused
- A bucket created public that holds files meant for one user or tenant (uploads, receipts, exports, identity documents). Quote the `public` flag and the evidence for what the bucket holds. Owner-scoped policies on `storage.objects` beside it are evidence of intent and do not protect downloads

### NOT Vulnerable
- Tables with RLS enabled and real policies
- Service role in server-only code
- Anon key in client code (expected)
- Intentionally public tables
- A view with `security_invoker` effectively true on PostgreSQL 15 or later: the caller's own policies apply. Quote the option and the version source
- An owner-rights view that no application role can select from: no grant to `anon` or `authenticated` in any migration, or an explicit `revoke`, or a schema outside the Data API schema list. Name the files searched
- An owner-rights view whose own predicate limits rows to the caller at least as tightly as the table policy. Quote both predicates
- **A view over an RLS table is not a Finding on its own.** Without evidence that some caller can read rows outside its authorized scope, there is nothing to report
- A `security definer` function whose body limits rows to the caller (`where user_id = (select auth.uid())`) and takes no argument that widens them. Quote the predicate
- A `security definer` function that no application role can execute (`revoke execute ... from public, anon, authenticated` with no later grant), or that sits in a schema outside the Data API schema list
- A function without `security definer`: the caller's policies apply to what it reads
- A private bucket (`public` false or omitted) whose `storage.objects` policies scope each operation to the caller. Quote the flag and the policies
- A public bucket that holds only files meant for everyone (site images, public avatars), where the project says so

### Context Check
1. Does each table have matching RLS?
2. Do RLS policies actually restrict access?
3. Is service role key server-side only?
4. For each view over an RLS table: what is the effective `security_invoker` after the last migration that touches it?
5. Who owns the view, and is that role subject to the underlying tables' policies?
6. Which statement in the repo gives `anon` or `authenticated` access to the view? If none, is the project's default-privilege behaviour recorded anywhere in the repo?
7. Which PostgreSQL major version does the project declare, and in which file?
8. Which rows can a caller read through the view that the table policy refuses to the same caller?
9. For each `security definer` function: who can execute it, and what in the body ties its rows to the caller?
10. For each bucket: is it public, and are its files meant for everyone?

### Evidence Chain
- The config/code snippet quoted at file:line: the `CREATE TABLE` without a matching `ENABLE ROW LEVEL SECURITY`, the permissive `USING (true)` policy, or the service-role-key reference in client code / `NEXT_PUBLIC_` env
- For missing-RLS findings: all migrations searched for the enable statement and none found for that table (name the search)
- The reachability/impact link: what the table holds or what the exposed key can do — an anon-key client can read/write the unprotected table; a leaked service role key bypasses RLS entirely
- For key-exposure findings: why the code is client-side (component/bundle path, `NEXT_PUBLIC_` prefix, `"use client"` directive)
- For view findings, each quoted at file:line: the view definition and its options; the statement that decides the effective `security_invoker` (or the search that found none, with the files searched); the owner and why that owner bypasses the policies; the grant that lets `anon` or `authenticated` select from the view; the underlying table's policy; the PostgreSQL version source
- For view findings: the scope breach in one sentence, naming the role, the rows and the policy predicate those rows fail
- For `security definer` function findings, each quoted at file:line: the function definition with the option; the owner and why that owner bypasses the policies; the `grant execute` or the absence of a `revoke` that lets `anon` or `authenticated` call it; the body's predicate and the argument it trusts; the table policy the result escapes
- For bucket findings: the statement that sets `public`, what the bucket holds and where that is stated, and the sentence that a public bucket's downloads are not governed by the `select` policy
- For a function or bucket Pass: the fact that closes the path, quoted (the caller predicate, the revoke, the private flag and the policies)
- For a view Pass: the fact that closes the path, quoted (the option, the revoke, the unexposed schema, or the view's own predicate), plus the search scope for any absence claim, for example "no `grant` naming this view or its schema in `supabase/migrations/**` or `supabase/seed.sql`"

### Severity

Rate the Finding by which role gets through and what crosses. Use the first row that the quoted
evidence meets. These tiers are final: do not apply the adjustments in
`references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| The service role key is in client-side code, a client bundle or a public environment variable (`NEXT_PUBLIC_`, `VITE_`, `PUBLIC_`) | **Critical** |
| A table in an exposed schema with no RLS enablement in any migration, and no statement in the repository that revokes `anon` from it | **Critical** |
| A policy whose expression is `true` (or has no caller predicate) and that applies to `anon`: it names `anon` or `public`, or it has no `to` clause | **Critical** |
| A view or a `security definer` function through which `anon` reads row contents or writes rows | **Critical** |
| A table with no RLS enablement where a statement in the repository revokes `anon` and leaves `authenticated` | **High** |
| A policy whose expression is `true` and that applies to `authenticated` only, on a table that holds per-user or per-tenant rows | **High** |
| A view or a `security definer` function through which `authenticated` reads another user's or tenant's row contents, or writes their rows | **High** |
| A public bucket that holds files meant for one user or tenant, where the repository names the contents as identity, health or payment documents. Receipts and invoices are payment documents for this row | **Critical** |
| Any other public bucket that holds files meant for one user or tenant | **High** |
| A view or a `security definer` function that returns only a count, an existence check or another aggregate about another user's rows, with no row contents, to `anon` or `authenticated` | **Medium** |

- The role is the one the quoted grant or policy names. A migration that turns `security_invoker`
  off on a view is rated by the view rows.
- For views and functions the kind of column (an email address, a total) does not change the
  tier. What changes it is the role that gets through and whether row contents or only an
  aggregate cross.
- A view, function or bucket at Low confidence under Confidence Scoring is reported as unknown. It
  takes the tier its object would meet if the unknown fact were unfavourable, and it keeps
  `needs human verification`.

### Confidence Scoring
- **High** — unambiguous config: table created in migrations with no RLS-enable statement anywhere, `USING (true)` policy on a user-data table, or `SUPABASE_SERVICE_ROLE_KEY` in a `NEXT_PUBLIC_` variable or client bundle
- **Medium** — pattern present but context partial: RLS could be enabled outside migrations (dashboard), or the table's public/private intent is unclear, or the key's client reachability isn't fully confirmed
- **Low** — cannot determine whether the table is intentionally public or whether policies exist outside the repo → tag `needs human verification`
- **Views — High**: all five facts in "Views over row-level-security tables" are quoted from the repo and the out-of-scope rows are named
- **Views — Medium**: the breach is evidenced but one supporting fact is declared only for the local stack (the PostgreSQL version, the migration role)
- **Views — Low, `needs human verification`**: a deciding fact is not in the repo. The usual cases: no `grant` or `revoke` names the view and the project's default privileges are not recorded; the view's owner cannot be established; the view is created outside migrations; a later `create or replace view` omits a `security_invoker` option that an earlier statement set. Record what was read, what is unknown, and the query or setting a person must check (the view's grants and options in the live database, the Data API default-privilege setting). Report it as unknown: a counted Finding at Low confidence (unconfirmed, per `references/report-template.md` Counting rules), not a confirmed Finding and not a Pass

- **Functions and buckets — High**: the facts listed for the object are quoted from the repo
- **Functions and buckets — Medium**: the defect is evidenced but one supporting fact is declared only for the local stack (the migration role) or stated outside the repo
- **Functions and buckets — Low, `needs human verification`**: the object is created or changed outside the migrations, or what a public bucket holds cannot be established

### Files to Check
- `supabase/migrations/**`, `supabase/seed.sql`
- `supabase/config.toml`, schema dumps (`supabase/schemas/**`, `schema.sql`), and any SQL run outside migrations
- `lib/supabase*.ts`, `utils/supabase*.ts`
- `.env*`, `next.config.*`
