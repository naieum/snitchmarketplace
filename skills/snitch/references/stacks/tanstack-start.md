# Stack hardening: TanStack Start / Router

Load on a `@tanstack/react-start`, `@tanstack/solid-start` or `@tanstack/react-router` dependency,
the `tanstackStart()` Vite plugin in `vite.config.*`, `src/routes/` with `createFileRoute` or
`createRootRoute`, a generated `routeTree.gen.ts`, `src/start.ts`, `src/router.tsx`, or imports of
`createServerFn`, `createMiddleware` or `createServerOnlyFn`. Read the installed version from the
lockfile first: this framework's APIs and defaults have changed between releases.

This guide informs framework-default checks only: it records what the framework does before any
project code runs. The category file owns the detailed unsafe-argument rules. More than one stack
guide can load for one project — a Start application commonly also matches the React, Better Auth,
Supabase or Cloudflare Workers guide; read each one that matches.

The defining trait: **code is isomorphic unless it is explicitly constrained.** Route `loader` and
`beforeLoad` run on the server for the first request and in the browser on later navigation, so
neither is a server-only place. The server surface is server functions and server routes, and both
are network endpoints reachable without the page that calls them.

## Where the sinks are (trace these — Rule 7)

| Search candidates | Category | Verify |
|---|---|---|
| `createServerFn(...).handler(...)` reading or writing private data | 28 / 04 | session and object-level check in the handler or in attached middleware |
| `beforeLoad` redirects, `_authenticated` layout routes, `context.user` checks in components | 28 | whether the data endpoint behind the route repeats the check |
| Server function input: `.validator(...)` / `.inputValidator(...)`, `data` used without one | 30 | runtime schema, not a TypeScript-only identity function |
| Server routes: `server: { handlers: { GET, POST } }` in `createFileRoute` | 28 / 47 / 08 | authentication, cross-origin policy and CSRF for cookie-authenticated mutations |
| `src/start.ts` `createStart`, `requestMiddleware`, `functionMiddleware`, `createCsrfMiddleware` | 47 | whether the CSRF middleware is registered and which handlers its `filter` covers |
| Middleware `sendContext` from `.client(...)`, values read from it on the server | 28 / 30 | identity or tenant taken from client-sent context |
| SQL, `fetch(userURL)`, `fs` paths, `exec` inside handlers and server routes | 01 / 05 / 29 / 10 | the category's own trace |
| `process.env.*` at module scope or in `loader` / `beforeLoad` / components; `import.meta.env.VITE_*` holding a credential | 03 / 12 | whether the read sits inside a server-only callback; what the public-prefixed value can do |
| Loader or server function returning a whole record | 12 | fields serialized to the browser that the page never shows |
| `redirect({ href: <input> })`, `throw redirect` to a caller-supplied URL | 05 | allow-list of destinations |

## Framework defaults (credit only when the condition holds)

Each row is current documented behavior, checked on the date below. The documentation is
unversioned, so establish each one from the installed version and the project's configuration
before crediting it; quote the project's files as evidence, not this table.

| Default | What changes it | Applies | Does not apply |
|---|---|---|---|
| The build replaces server function bodies with RPC stubs in client bundles; handler code does not reach the browser. | The code must be inside `.handler()` or a `.server()` middleware callback. | A secret read inside the handler. | A secret read at module scope of a file that client code imports, or inside `loader`, `beforeLoad` or a component. |
| Import protection is on by default: files matching `**/*.server.*` and the `@tanstack/react-start/server` specifier are denied in the client environment. The production build fails; development replaces the import with a mock and warns. | The plugin's import-protection options and deny rules; marker imports. | A secret module named `*.server.ts`, on a project that builds for production with the default behavior. | A server-only file that does not follow the naming convention and has no marker; a project that set the build behavior to mock. |
| Server functions are same-origin RPC endpoints. When the project has **no** `src/start.ts`, Start installs its CSRF middleware for server functions, which checks `Sec-Fetch-Site`, `Origin` or `Referer` and rejects a request that carries none of them. | A project that defines `src/start.ts` must add `createCsrfMiddleware()` itself. `filter`, `origin` and `allowRequestsWithoutOriginCheck` change its reach. | A cookie-authenticated server function in a project without `src/start.ts`, on a version that documents this middleware. | A project with `src/start.ts` that does not register it; server routes, unless the middleware is attached to them; a `filter` that excludes the handler; `allowRequestsWithoutOriginCheck: true`. |
| Server functions use `GET` unless `{ method: 'POST' }` is set. | The `method` option. | A read. | A state change on the default method: it is reachable by a plain navigation or image request, so check category 47 with that in mind. |
| Routes matching the first request are rendered on the server, so `beforeLoad` and `loader` run there and their results are sent to the browser. | `ssr` per route, `defaultSsr`, SPA mode. | Nothing to credit for authorization. | Treating a `beforeLoad` redirect as the access check. The documentation calls it route UX and says the data endpoint must authorize the request itself. |
| Client context is not sent to the server unless middleware passes `sendContext`, and it is not validated at runtime. | `sendContext` in a `.client()` callback. | Context set by server middleware from a cookie and a session lookup. | A user id, role or tenant read from client-sent context. |
| Unprefixed variables are readable from `process.env` in server code only; the bundler's public prefix (`VITE_` by default) exposes a variable to client code. | The bundler's public prefix setting. | A publishable key behind the public prefix. | A credential behind the public prefix; grade it by what the credential can do. |

Start provides no session store and no authorization layer. Authentication present in middleware or
a route guard is not evidence that a given server function checks ownership of the object it loads.

## Forbidden claims

- Passing a server function because the route that calls it has a `beforeLoad` guard, or reporting
  a route with no guard when every data endpoint behind it authorizes the request (28).
- Crediting built-in CSRF protection without reading whether `src/start.ts` exists and what it
  registers, or demanding a CSRF token where the default middleware applies (47).
- Treating a `.validator()` that only returns its argument as input validation (30).
- Calling a `loader` server-side code. It also runs in the browser (03, 12).
- Reporting a `process.env` read inside a server function handler as client exposure (03).

Docs checked 2026-12-16: [server functions](https://tanstack.com/start/latest/docs/framework/react/guide/server-functions), [execution model](https://tanstack.com/start/latest/docs/framework/react/guide/execution-model), [code execution patterns](https://tanstack.com/start/latest/docs/framework/react/guide/code-execution-patterns), [middleware](https://tanstack.com/start/latest/docs/framework/react/guide/middleware), [authentication](https://tanstack.com/start/latest/docs/framework/react/guide/authentication), [authentication server primitives](https://tanstack.com/start/latest/docs/framework/react/guide/authentication-server-primitives), [server routes](https://tanstack.com/start/latest/docs/framework/react/guide/server-routes), [selective SSR](https://tanstack.com/start/latest/docs/framework/react/guide/selective-ssr), [import protection](https://tanstack.com/start/latest/docs/framework/react/guide/import-protection) and [environment variables](https://tanstack.com/start/latest/docs/framework/react/guide/environment-variables), unversioned current documentation read from the project's main branch. Not established here: the release that introduced the CSRF middleware and import protection, and whether a public-prefixed variable referenced only inside a handler still ships in the client bundle; establish both from the installed version and the built output.
