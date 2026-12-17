# Stack hardening: Bun / Elysia

Load on `elysia` or an `@elysiajs/*` package in `package.json`, `bun.lock`, `bun.lockb` or
`bunfig.toml`. Content signals that work when the layout is unconventional: `new Elysia(`, imports
from `elysia`, `bun`, `bun:sqlite` or `@elysiajs/*`, `Bun.serve(`, `Bun.sql`, `Bun.file(`, and
shell tagged templates of the form `` $`...` ``. A Bun server with no Elysia loads this guide for
the Bun rows. More than one stack guide can load for one project; read each that matches.

This guide informs framework-default checks only. The category file owns the detailed
unsafe-argument rules. When the two disagree, read the installed version and configuration, record
both rules, and never drop a check silently.

## Establish first

- **Versions.** Read the resolved `elysia` version and the Bun version the project pins
  (`engines`, `packageManager`, a Dockerfile or CI file). The defaults below were checked for
  Elysia 1.4 and Bun 1.4. For another major version, establish each one from the installed code.
- **Constructor options.** Read every `new Elysia({...})` for `normalize` and `cookie`.
- **Registration order.** Read the file top to bottom. Order decides which hooks cover which routes.

| Search candidates | Category | Verify |
|---|---|---|
| `` sql`...` ``, `sql.unsafe(`, `sql.file(`, `sql(` as a helper, `bun:sqlite` `query(`/`run(`/`exec(` | 01 | whether the value is an interpolation of a tagged template or part of the query text |
| `` $`...` ``, `{ raw:`, `bash -c`, `sh -c`, `Bun.spawn(` | 10 | which API runs the command and how the argument is built |
| `body:`, `query:`, `params:` with `t.Object(`, routes with no schema | 30 | what the schema constrains and what the handler uses beyond it |
| `.guard(`, `beforeHandle`, `.onBeforeHandle(`, `.derive(`, `.resolve(`, `.macro(`, `as: 'global'`, `as: 'scoped'` | 28, 04 | the hook is registered before the route and its scope reaches the route |
| `cookie: {` with `secrets` and `sign`, `t.Cookie(`, `cookie.<name>.value` | 04, 03 | the cookie that carries authority is in `sign`, and the secret is not in source |
| `file(` or `Bun.file(` with a request value | 30 | containment of the resolved path |
| `staticPlugin(`, `{ dir:` route values | 51 | what the served directory holds |
| `cors(` from `@elysiajs/cors` | 08 | the effective `origin` and `credentials` values |
| `jwt(` from `@elysiajs/jwt` | 63 | algorithm, secret source and expiry checks |
| `fetch(` with a caller-supplied URL | 05 | destination control |

## Protection defaults

| Default | Version and setting | Applies | Does not apply |
|---|---|---|---|
| `Bun.sql` binds interpolated values | Bun `sql` tagged templates | `` sql`SELECT * FROM users WHERE id = ${id}` `` sends `id` as a parameter. `sql("name")` quotes a table or column name as an identifier | `sql.unsafe(text)` and `sql.file(...)`, which send the string as written. A nested `sql.unsafe(...)` fragment inside a tagged template is also added as written |
| Bun Shell treats interpolations as single literal strings | Bun `$` tagged templates; no system shell is invoked | `` $`ls ${name}` `` | `{ raw: value }`. A command that starts a new shell, such as `bash -c`. A value the target program reads as one of its own options |
| Schemas validate the declared parts | Elysia `t` schemas on `body`, `query`, `params`, `headers`, `cookie`, `response` | A request that fails the schema is rejected before the handler | A part with no schema. `headers` and `cookie`, which allow additional properties by default |
| Unknown properties are removed | `normalize`, default `true` since Elysia 1.1.0; `false` makes an unknown property an error | A property the schema does not declare is not passed to the handler | A privilege property the schema itself declares |
| Hooks are local to their instance | Elysia lifecycle scope, default `local`; `as: 'scoped'` reaches the parent, `as: 'global'` reaches every instance | A hook covers routes registered after it on the same instance and its descendants | Routes registered before the hook. A parent that `.use()`s a plugin whose guard was left `local` |
| Cookies are unsigned | Signing is off until `cookie.secrets` is set and the cookie name is listed in `sign` | A cookie named in `sign` is verified, and a value that fails verification is rejected | Cookies not named in `sign`. A `secrets` array that contains `null`, which accepts unsigned cookies. `httpOnly` defaults to `false` and `secure` is unset |
| Directory routes reject dot segments | Bun `{ dir }` route values | A path with a `.` or `..` segment, an empty segment or an encoded separator gets `404`; symlinks do not lead out of `dir` except on Windows | Dotfiles. Bun serves any regular file under `dir`, including `.env` or `.git` content |

**Validation is not authorization, and it is not SQL safety.** A schema proves a value has a type.
It does not prove the caller may act on the object the value names (28), and a validated string
placed in query text with `sql.unsafe` is still caller-controlled query text (01).

**Order of the lifecycle.** `derive` runs before validation, so it reads unvalidated input.
`resolve` and `beforeHandle` run after validation. A `beforeHandle` that returns a value ends the
request there; one that returns nothing lets the handler run. Read what the guard returns on the
failing branch (28).

**CORS plugin.** The documented defaults for `@elysiajs/cors` are `origin: true` and
`credentials: true`. A bare `cors()` is a candidate for category 08; establish the emitted headers
from the installed plugin version before rating it.

**`Bun.file(path)` and `file(path)`.** This guide credits no path containment to either one.
A path built from request input is a candidate for category 30.

## Forbidden claims

- Flagging an interpolated value in a `sql` or `$` tagged template as injection (01, 10).
- Passing a query or command because "Bun escapes input" when the call is `sql.unsafe`,
  `{ raw: }` or a spawned shell (01, 10).
- Calling a route authorized because the application defines a guard, without reading its
  registration order and scope (28).
- Calling a route's input validated because another route has a schema (30).
- Treating a cookie value as tamper-proof without reading `secrets` and `sign` (04).

Docs checked 2026-12-16: Elysia [life cycle](https://elysiajs.com/essential/life-cycle),
[plugin scope](https://elysiajs.com/essential/plugin), [validation](https://elysiajs.com/essential/validation),
[configuration](https://elysiajs.com/patterns/configuration), [cookie](https://elysiajs.com/patterns/cookie),
[static plugin](https://elysiajs.com/plugins/static) and [CORS plugin](https://elysiajs.com/plugins/cors),
current for Elysia 1.4; Bun [SQL](https://bun.com/docs/runtime/sql), [Shell](https://bun.com/docs/runtime/shell)
and [routing](https://bun.com/docs/runtime/http/routing), current for Bun 1.4. This is guidance, not
evidence of the scanned project's versions or registration order; quote its lockfile and source for
every Pass.
