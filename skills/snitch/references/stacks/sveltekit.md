# Stack hardening: SvelteKit

Load on `@sveltejs/kit` in `package.json`, `svelte.config.js`, a `sveltekit()` plugin in
`vite.config.*`, or `src/routes/` holding `+page.svelte`, `+page.server.*`, `+server.*` or
`+layout.*` files. Content signals that work when the layout is unconventional: imports from
`@sveltejs/kit`, `$app/*`, `$env/*` or `$lib/server`, files named `hooks.server.*`, and `.svelte`
files that read `$props()` or `export let data`. More than one stack guide can load for one
project (for example this guide beside a Go or ASP.NET Core API); read each that matches.

This guide informs framework-default checks only. The category file owns the detailed
unsafe-argument rules. When the two disagree, read the installed version and configuration, record
both rules, and never drop a check silently.

## Establish first

- **Major version.** Read the resolved `@sveltejs/kit` version in the lockfile. SvelteKit 2 keeps
  framework options under `kit` in `svelte.config.js`. SvelteKit 3 passes them to `sveltekit({...})`
  in `vite.config.*`. Several defaults below differ by major version.
- **Where code runs.** `+page.server.*`, `+layout.server.*`, `+server.*` and `hooks.server.*` run
  only on the server. `+page.js`/`+page.ts` and `+layout.js`/`+layout.ts` hold universal `load`
  functions that run on the server during the first render and in the browser afterwards.

| Search candidates | Category | Verify |
|---|---|---|
| `export const actions`, `<form method="POST">`, `csrf:` in config | 47 | the request is a form submission the origin check covers, and no trusted origin widens it |
| `+server.*` exports `POST`/`PUT`/`PATCH`/`DELETE` reading `request.json()` | 47 | cookie authority plus a body the origin check does not cover |
| `handle` in `hooks.server.*`, `event.locals`, `sequence(` | 28, 04 | the guard matches the routes it claims to and runs for the request under review |
| `load` in `+layout.server.*` used as the only guard | 28 | child `+page.server.*` and `+server.*` handlers are covered by something that runs for them |
| `return` values of server `load`, `actions`, `+server.*` responses | 12 | which fields reach the browser |
| `$env/static/private`, `$env/dynamic/private`, `$app/env/private`, `PUBLIC_` names | 03 | the import graph and the configured public prefix |
| `{@html` | 02 | the origin of the rendered string |
| `fetch(` or `event.fetch(` with a caller-supplied URL | 05 | destination control |
| `redirect(` with a caller-supplied target | 04 | an allow-list or same-site check on the target |
| `export const prerender`, `setHeaders({ 'cache-control'` | 73 | caller-specific data in a shared response |

## Protection defaults

| Default | Version and setting | Applies | Does not apply |
|---|---|---|---|
| Origin check on form submissions | SvelteKit 2: `csrf.checkOrigin`, default `true`; `false` turns it off. `csrf.trustedOrigins` (added in 2.36.0, default `[]`) lists extra origins, and `'*'` trusts all. SvelteKit 3: always on, `checkOrigin` is removed, only `trustedOrigins` remains | `POST`, `PUT`, `PATCH` or `DELETE` whose `Content-Type` is `application/x-www-form-urlencoded`, `multipart/form-data` or `text/plain`, in a production build. SvelteKit 3 also rejects such a request that has no `Content-Type` | Any other content type, such as `application/json` sent to a `+server.*` handler. In SvelteKit 2, a request with no `Content-Type`, such as a body-less `POST`. Local development. An origin listed in `trustedOrigins` |
| Text expressions are escaped | Svelte `{expression}` | Values rendered as text or attributes | `{@html ...}`, which injects the string as written |
| Private env modules cannot reach the browser | SvelteKit 2: `$env/static/private` and `$env/dynamic/private`; public names start with `env.publicPrefix`, default `PUBLIC_`. SvelteKit 3: `$app/env/private`, with variables declared in `src/env.*` and exposed only when marked `public: true`; `$env/*` is deprecated | A build that imports the private module from client-reachable code fails | A server `load` that returns the value, or a `+server.*` response that includes it. The build check does not inspect data |
| Server-only modules | A `.server` file name segment, or a `server` directory (SvelteKit 2: only under `$lib/server`) | Imports from client-reachable code fail the build, including through re-exports | Modules in `node_modules` or outside the working directory. Test runs |

**The origin check is not a general CSRF answer.** It covers form-encoded bodies. A cookie-authorized
`+server.*` mutation that reads JSON is outside it, and under SvelteKit 2 so is one that reads no body at all; scan that handler under category 47's own rules
(cookie attributes, CORS, content-type enforcement) instead of crediting the framework default.

**Server `load` return values are public.** They are serialized and sent to the browser. Returning a
whole database row and rendering two fields exposes every field in the row (12).

**Where an authorization guard actually runs.**

- `handle` runs for every request the SvelteKit server receives. Prerendered pages and static assets
  are served without it.
- A layout `load` does not rerun on every client-side navigation, and layout and page `load`
  functions run concurrently unless the page awaits `parent()`. A guard only in `+layout.server.*`
  does not gate a child page's own `load`.
- `+layout` files have no effect on `+server.*` handlers.
- A guard that tests `event.url.pathname` with a string prefix can be bypassed with an encoded path;
  the documented form matches `event.route.id`.
- Remote functions, where the installed version has them, need the check inside each function.
  Their cross-origin handling differs from form actions; establish it from the installed version.

## Forbidden claims

- Reporting a form action as CSRF-unprotected because the source holds no token. There is no token
  to find; read the installed major version and the `csrf` setting (47).
- Passing a JSON `+server.*` mutation for CSRF because "SvelteKit checks the origin" (47).
- Calling a route protected because a parent `+layout.server.*` redirects anonymous users (28).
- Reporting a secret as client-exposed because a file imports a private env module. Trace whether
  the file is server-only and whether the value is returned to the browser (03, 12).
- Flagging `{value}` as XSS; the sink is `{@html}` (02).

Docs checked 2026-12-16: [configuration](https://svelte.dev/docs/kit/configuration),
[form actions](https://svelte.dev/docs/kit/form-actions), [loading data](https://svelte.dev/docs/kit/load),
[routing](https://svelte.dev/docs/kit/routing), [hooks](https://svelte.dev/docs/kit/hooks),
[auth](https://svelte.dev/docs/kit/auth), [server-only modules](https://svelte.dev/docs/kit/server-only-modules),
[environment variables](https://svelte.dev/docs/kit/environment-variables),
[migrating to SvelteKit 3](https://svelte.dev/docs/kit/migrating-to-sveltekit-3) and
[Svelte `{@html}`](https://svelte.dev/docs/svelte/@html), for SvelteKit 2.70 and 3.5. This is guidance,
not evidence of the scanned project's version or configuration; quote its lockfile and config for
every Pass.
