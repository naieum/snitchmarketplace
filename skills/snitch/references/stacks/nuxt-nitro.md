# Stack hardening: Nuxt / Nitro

Load on `nuxt`, `nitropack` or `nitro` in `package.json`, `nuxt.config.*`, `nitro.config.*`, or a
`server/` directory holding `api/`, `routes/` or `middleware/`. Content signals that work when the
layout is unconventional: `defineNuxtConfig(`, `defineNitroConfig(`, `defineEventHandler(`,
`defineCachedEventHandler(`, `useRuntimeConfig(`, `useFetch(`, `useAsyncData(`, and imports from
`h3`, `nitropack`, `nitro` or `#imports`. A standalone Nitro server with no Nuxt app loads this
guide too. More than one stack guide can load for one project; read each that matches.

This guide informs framework-default checks only. The category file owns the detailed
unsafe-argument rules. When the two disagree, read the installed version and configuration, record
both rules, and never drop a check silently.

## Establish first

- **Versions.** Read the resolved `nuxt` version and which server engine is installed: `nitropack`
  (Nitro 2) or `nitro` (Nitro 3). The cache rules below differ between the two.
- **Deployment preset.** `routeRules` may be translated into the hosting platform's own rules. A
  default described here for Nitro's cache does not describe a platform cache.
- **Installed modules.** `modules` in `nuxt.config.*` can add headers, CSRF checks or rate limits.
  Read the module's effective configuration before reporting a control as missing or present.

| Search candidates | Category | Verify |
|---|---|---|
| `server/api/**`, `server/routes/**`, `defineEventHandler` | 28, 04 | the caller and object check that runs for this handler |
| `server/middleware/*` | 28 | which paths the middleware rejects, and that it throws instead of only annotating the event |
| `readBody`, `getQuery`, `getRouterParam`, `event.context.params` | 30 | shape and type checks before use; `readValidatedBody` and `getValidatedQuery` run a schema |
| `runtimeConfig` in config, `useRuntimeConfig()` | 03 | whether the key sits under `public`, and where a private value flows |
| `useFetch`, `useAsyncData`, `useState`, `pick:`, `transform:` | 12 | which fields the handler returns and which reach the payload |
| `v-html`, `innerHTML` | 02 | the origin of the rendered string |
| `routeRules`, `defineCachedEventHandler`, `defineCachedFunction`, `swr:`, `isr:`, `cache:` | 73 | caller-specific data and the cache key |
| `routeRules` with `cors:` or `headers:` | 08, 32 | the effective headers on the affected routes |
| `$fetch(` with a caller-supplied URL, `proxyRequest`, `proxy:` rules | 05 | destination control |
| `sendRedirect(` or `navigateTo(` with a caller-supplied target | 04 | an allow-list or same-site check on the target; `navigateTo` throws on an external URL unless `external: true` is passed |
| a state-changing handler that relies on a session cookie | 47 | the origin or token control that covers this handler |

## Protection defaults

| Default | Version and setting | Applies | Does not apply |
|---|---|---|---|
| Only public runtime config reaches the browser | Nuxt 3 and 4: on the client, `useRuntimeConfig()` exposes only `runtimeConfig.public` and the internal `app` key | A private key read inside a server handler or during server rendering | A secret placed under `public`. A private value rendered into a template, passed to `useState`, or returned by a handler |
| Template interpolation is escaped | Vue `{{ value }}` and dynamic attribute bindings | Text and attribute output | `v-html`, render functions that set `innerHTML` |
| Cached handlers do not see request headers | Nitro 2: all incoming request headers are dropped for a cached handler unless named in `varies`. Nitro 3: headers are stripped unless in `varies`, cookies unless in `allowCookies`, query parameters unless in `allowQuery` | `defineCachedEventHandler` and `routeRules` `cache`/`swr` served from Nitro's own cache storage | A header or cookie the code allow-lists, which then shares one entry among every caller sending that value. `shouldBypassCache`. A platform or CDN cache fed by `isr`/`swr` rules |
| Unsafe responses are not stored | Current Nitro 2 and Nitro 3 documentation: only `GET` and `HEAD` are cached; a response that sets a cookie, or carries `cache-control` with `private`, `no-store` or `no-cache`, is not stored | The same Nitro cache storage | A handler that returns caller-specific data without those markers and takes identity from the path or an allow-listed value. For an older Nitro 2 release, establish this from the installed code |

**A secret under `public` is rated by category 03.** A secret-bearing key under
`runtimeConfig.public` is Critical by the row of category 03's Severity table for a key placed in
configuration the framework ships to the browser, whether the config holds a literal or reads the
value from the environment. A key that is public by design is a Pass that says what the key can do
(03).

**Server-fetched data is sent to the browser.** `useFetch` and `useAsyncData` forward what the server
fetched to the client in the page payload. `pick` and `transform` shrink the payload; they do not
change what the handler returns, and the handler stays directly callable. Judge exposure at the
handler's return value first, then at the payload (12).

**Server middleware is global and advisory unless it throws.** Files in `server/middleware/` run on
every request, before any route, in directory listing order. A middleware that sets
`event.context.user` and returns nothing has authenticated no one; the route handler must still
refuse an absent or wrong user, or the middleware must throw (28).

**Route rules are not a security boundary.** The documentation says so directly: `redirect` and
`proxy` rules are applied before server middleware and may be handled by the hosting platform
without reaching the server. An authorization check that lives only in server middleware does not
cover a path a `proxy` rule forwards (28, 05).

**Handlers do not validate input by default.** `readBody`, `getQuery` and route params return
caller-controlled values with no schema. Validation exists only where the code calls a validating
helper or a schema (30).

**CSRF.** The pages checked for this guide describe no built-in CSRF control for server routes.
Establish the effective control from installed modules, cookie attributes and the handler itself
under category 47. Do not credit one from the framework name.

## Forbidden claims

- Reporting a secret as client-exposed because it is in `runtimeConfig`. Read whether the key sits
  under `public` and trace the value (03).
- Passing a handler's data exposure because the page uses `pick` (12).
- Calling a cached route safe for personal data because "Nitro drops headers", without reading
  `varies`, `allowCookies`, the key function and the deployment preset (73).
- Calling routes protected because a file exists in `server/middleware/` (28).
- Flagging `{{ value }}` as XSS; the sink is `v-html` (02).

Docs checked 2026-12-16: Nuxt 4.x [runtime config](https://nuxt.com/docs/4.x/guide/going-further/runtime-config),
[data fetching](https://nuxt.com/docs/4.x/getting-started/data-fetching),
[server directory](https://nuxt.com/docs/4.x/directory-structure/server) and
[rendering and route rules](https://nuxt.com/docs/4.x/guide/concepts/rendering); Nitro 2
[cache](https://v2.nitro.build/guide/cache) and [routing](https://v2.nitro.build/guide/routing); Nitro 3
[cache](https://nitro.build/docs/cache); [Vue security](https://vuejs.org/guide/best-practices/security).
The runtime config rule was also read in the Nuxt 3.x page. Checked against Nuxt 3.21 and 4.7, nitropack 2.14 and the Nitro 3 release candidate. This is guidance, not
evidence of the scanned project's version, modules or preset; quote its lockfile and config for
every Pass.
