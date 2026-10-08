# Stack hardening: Cloudflare Workers / Hono

Load on Wrangler configuration or Hono source. Inspect `compatibility_date`, flags and dependency locks, route registration and middleware order.

| Search candidates | Category | Verify |
|---|---|---|
| `fetch`, request URL/redirect construction | 05 | caller-controlled destination and redirect policy |
| D1 `prepare`, `bind`, SQL interpolation | 01 | value binding versus query text |
| Hono routes, auth middleware, service bindings | 28 | server-side caller/object authority |
| `csrf()` from `hono/csrf` | 47 | covered routes, content types and origin policy |
| `caches.default`, `cacheEverything`, shared headers | 73 | user-specific data and cache key |

Hono's CSRF middleware checks Origin and Sec-Fetch-Site for unsafe methods with form-compatible content types. Verify that it runs on the cookie-authenticated mutation; installation alone proves nothing. Bearer-only routes need separate authority checks, not a generic cookie-CSRF Finding. Workers `fetch` runs server-side; browser same-origin assumptions do not establish SSRF protection.

Docs checked 2026-10-06: [Hono CSRF](https://hono.dev/docs/middleware/builtin/csrf) and [Workers Fetch API](https://developers.cloudflare.com/workers/runtime-apis/fetch/), unversioned current documentation. Runtime behavior still follows the scanned project's compatibility settings and installed Hono version.
