# Stack hardening: Supabase / PostgreSQL

Load on a `supabase/` directory (`config.toml`, `migrations/`, `functions/`), a
`@supabase/supabase-js`, `@supabase/ssr` or `@supabase/server` dependency, imports of
`createClient`, `createBrowserClient` or `createServerClient`, `SUPABASE_URL` or Supabase key
variables in environment files, or SQL that uses `auth.uid()`, `auth.jwt()`, `storage.objects`,
`create policy` or `enable row level security`. The PostgreSQL rows below also apply to any
project with SQL migrations that define row security, views or `security definer` functions.

This guide informs framework-default checks only: it records what the platform and the database do
before any project code runs. The category file owns the detailed unsafe-argument rules. More than
one stack guide can load for one project — the application framework's own guide (Next.js, TanStack
Start, Cloudflare Workers) and the Better Auth guide can load beside this one; read each one.

The defining trait: **the browser talks to the database.** The Data API exposes tables, views and
functions in an exposed schema to anyone holding the publishable key, which is public by design. A
grant decides whether a role can reach an object; row security decides which rows. Both are in the
migrations, so read the SQL before reading application code.

## Where to look

| Search candidates | Category | Verify |
|---|---|---|
| `create table` in an exposed schema; `enable row level security`; `create policy` | 06 | row security enabled for each table, and a policy that actually restricts rows |
| Policy predicates: `using (true)`, missing `with check`, missing `to <role>`, `auth.jwt() -> 'user_metadata'` | 06 / 28 | what the predicate compares, and whether the caller can edit the claim it reads |
| `create view` without `security_invoker`; materialized views | 06 | the view's owner, its grants, and the row security of the tables under it |
| `security definer` functions, `grant execute` / `revoke execute`, `search_path` | 06 | which roles may call it, and what in the body ties the rows to the caller; a pinned search path is not that check |
| `service_role` or `sb_secret_` keys, `SUPABASE_SERVICE_ROLE_KEY`, admin clients | 03 / 06 for where the key is; 28 for how a handler uses it | the key stays in server-only code (03, 06); each server use has its own caller check (28) |
| `storage.buckets` rows, `public` flag, policies on `storage.objects` | 06 | bucket visibility, and policies for upload, list and download. The upload handler's type, size and path checks are 29 |
| `supabase/functions/*`, `verify_jwt`, `--no-verify-jwt`, `auth:` mode, webhook handlers | 28 / 04 | what the platform check proves, and the caller check in the handler |
| `.rpc(...)`, `.from(...).select('*')` with caller-supplied filters, `.or(<string>)` in application code | 28 / 01 | the call site: which key the client holds and where the filter values come from. A defect in the SQL function the RPC reaches is 06, reported at the function |
| Grants: `grant ... to anon`, `alter default privileges`, schema exposure settings | 06 / 43 | privileges a table has beyond what policies assume |

## Which category owns a defect

One defect is reported once, by the category that owns the object where the fix goes. This holds
when several of these categories are selected together.

| Where the defect is | Owner | Anchor |
|---|---|---|
| A SQL object in a migration: a table's row security and policies, a view, a `security definer` function, a bucket and its `storage.objects` policies | 06, ruleId class `supabase` | `supabase/migrations/<file>.sql::schema.object` — `public.note_titles`, `public.note_count` (no argument list), `storage.buckets.receipts` |
| An Edge Function, route handler or server action: the key it builds its client with, and the caller check before it reads or writes | 28, ruleId class `authorization`. The Finding is the missing caller check; the same handler is not reported again under 04 | the named function that holds the query; for an anonymous handler passed to `Deno.serve`, `supabase/functions/<name>/index.ts::<module>` |
| A secret key in client code, a public environment variable or source control | 06 for the client exposure, 03 for a literal committed to source | the binding or configuration key that holds it |

A `security definer` function that takes the target user as an argument is therefore a category
06 Finding at the function, not a category 28 Finding, even though the shape (a caller-supplied
id with no ownership check) is the one category 28 describes for application code.

## Platform and database defaults (credit only when the condition holds)

Each row is current documented behavior, checked on the date below. Project settings held in the
dashboard are not in the repository; when a row depends on one, record the dependency and lower
confidence instead of assuming either way. Quote the project's files as evidence, not this table.

| Default | What changes it | Applies | Does not apply |
|---|---|---|---|
| A table created through the dashboard has row security enabled. A table created by SQL (a migration, the SQL editor, another tool) does **not** until `alter table ... enable row level security` runs. | The statement itself; an event trigger can enable it for new tables. | A migration that enables row security for the table it creates. | `create table` in an exposed schema with no enabling statement anywhere in the migrations. |
| With row security enabled and no policy, PostgreSQL denies every row to roles that do not bypass it. | `create policy`; `force row level security` for the table owner. | An enabled table with no policy is locked to `anon` and `authenticated`, which is not a missing-policy Finding by itself. | Superusers and roles with `BYPASSRLS`, including `service_role`, always skip row security. |
| On existing projects a new table in `public` is granted every privilege to `anon`, `authenticated` and `service_role`. Policies do not remove grants. The platform is moving to opt-in exposure for new objects only. | `revoke` / `grant` in migrations, `alter default privileges`, the automatic-exposure setting. | A table whose migration revokes from `anon` and `authenticated` and grants back only what is needed. | Assuming a new table is unreachable because no policy mentions it. Establish the project's default privileges; they are not knowable from the date alone. |
| A view runs with its owner's privileges, so a view created by a migration bypasses the row security of the tables under it. | `with (security_invoker = true)` on PostgreSQL 15 and later; on older versions, revoke the view from `anon` and `authenticated` or keep it in an unexposed schema. | A view declared with `security_invoker = true`. | A plain `create view` over a protected table that `anon` or `authenticated` can select from. |
| Functions are `security invoker` by default, and `execute` is granted to every role. | `security definer`; `revoke execute ... from public` and from `anon`. | An invoker function: row security applies to the caller. | A `security definer` function runs as its owner and can return rows the caller may not read. Pinning `search_path` (an empty path, or trusted schemas then `pg_temp`) stops object hijacking; it does not restrict who may call the function or which rows it returns. |
| The publishable (legacy `anon`) key is public and maps to the `anon` or `authenticated` role. The secret (legacy `service_role`) key maps to `service_role`, which bypasses every policy. | Which key a client is constructed with. | A publishable key in client code, including a `NEXT_PUBLIC_` or `VITE_` variable. | A secret key in a browser bundle, a mobile build or source control. A server route that uses the secret key and takes the target user or row id from the request without its own check. |
| Storage denies every file operation until a policy on `storage.objects` allows it, and buckets are private unless created public. | The bucket's `public` flag; policies; a secret key skips them. | A private bucket with owner-scoped policies. | A **public** bucket serves every file to anyone with its path whatever the policies say; policies there still govern upload, list and delete only. A signed URL was authorized when it was created. |
| Edge Functions run with `verify_jwt = true`: the platform rejects a request without a valid token before the handler runs. | `verify_jwt = false` per function in `supabase/config.toml`, or `--no-verify-jwt`. | A handler that then identifies the user from the verified token. | The check also accepts publishable and secret API keys, so it does not prove a signed-in user. A handler that creates a secret-key client and trusts a user id from the body. A webhook with the check off and no signature verification. |
| `raw_app_meta_data` cannot be changed by the user; `raw_user_meta_data` can. Claims in a token are as old as its last refresh. | Where the application writes roles. | A policy that reads `app_metadata`. | A policy or handler that reads a role or tenant from `user_metadata`. |

## Forbidden claims

- Reporting a publishable or `anon` key in client code. It is public by design; grade what row
  security lets it reach (06).
- Passing a table because a policy exists, without reading the predicate, the roles it names and
  the grants beside it (06).
- Reporting `using (true)` on a table the project documents as public and has granted read-only,
  or passing it on a table that holds per-user rows (06).
- Passing a view because the tables under it have row security (06).
- Passing an Edge Function because `verify_jwt` is on, or reporting one with it off when the
  handler verifies a provider signature or a named secret key (28, 04).
- Treating storage policies as protection for downloads from a public bucket (06).
- Passing a `security definer` function because `search_path` is pinned or `execute` is narrowed
  to `authenticated` (06).
- Reporting one SQL object under two categories, or a `security definer` function under 28 (06
  owns it).

Docs checked 2026-12-16: [row level security](https://supabase.com/docs/guides/database/postgres/row-level-security), [securing your API](https://supabase.com/docs/guides/api/securing-your-api), [API keys](https://supabase.com/docs/guides/api/api-keys), [database functions](https://supabase.com/docs/guides/database/functions), [storage access control](https://supabase.com/docs/guides/storage/security/access-control), [storage buckets](https://supabase.com/docs/guides/storage/buckets/fundamentals), [securing Edge Functions](https://supabase.com/docs/guides/functions/auth), [Edge Function authorization headers](https://supabase.com/docs/guides/functions/auth-headers), [function configuration](https://supabase.com/docs/guides/functions/function-configuration), [PostgreSQL row security policies](https://www.postgresql.org/docs/current/ddl-rowsecurity.html) and [PostgreSQL CREATE FUNCTION](https://www.postgresql.org/docs/current/sql-createfunction.html), unversioned current documentation. Not established here: the date from which new projects stop granting default privileges, and the default exposure of a given project's schemas; establish both from the project's own settings and migrations.
