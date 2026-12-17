# Stack hardening: React / Next.js

Loaded when stack detection identifies React or Next.js (`react`, `next` in `package.json`,
`app/`/`pages/` routers, `.tsx`). Also load on `next.config.*`, `middleware.ts` or `proxy.ts`,
`app/**/route.ts`, `app/**/page.tsx`, imports from `next/*`, or a `"use client"` / `"use server"`
directive. The defining trait: **React auto-escapes JSX**, so most rendered
output is safe — the sinks are the specific escape hatches plus the *server* surface (API routes,
route handlers, Server Actions) which is real backend code.

This guide informs framework-default checks only: it records what React and Next.js do before any
project code runs. The category file owns the detailed unsafe-argument rules. More than one stack
guide can load for one project — a Next.js application commonly also matches the Supabase, Better
Auth or Cloudflare Workers guide; read each one that matches.

## Where the sinks are (trace these — Rule 7)

| Pattern | Risk | Cat |
|---|---|---|
| React's raw-HTML prop (the `dangerously` + `SetInnerHTML` prop) fed user input | XSS | 02 |
| `searchParams` / `params` props of a `page.tsx`, `useSearchParams()`, `useParams()` reaching a sink | request-controlled source: the value comes from the URL the browser is showing | 02 / 05 |
| `href`/`src = userInput` allowing `javascript:` / `data:` | XSS / open redirect | 02 / 05 |
| A real secret in any module reachable from a `"use client"` import graph — **prefix irrelevant** | secret crosses to the browser | 03, CWE-200 |
| `process.env.NEXT_PUBLIC_*` **read** holding a non-public credential | inlined into the bundle at build | 03, CWE-200 |
| **Server Actions** (`"use server"`) without authZ inside | broken access control (they are public endpoints) | 28 / 04 |
| Next API routes / route handlers: SQL, `fetch(userURL)`, `fs` path, `exec` | SQLi / SSRF / path / cmdi | 01 / 05 / 29 / 10 |
| Route-handler / API input used without validation | input validation | 30 / 44 |
| `redirect(userInput)` / `NextResponse.redirect` to user URL | open redirect | 05 |
| A whole record passed as a prop from a Server Component to a Client Component | every field is serialized to the browser | 12 |
| `middleware.ts` / `proxy.ts` as the only session or role check for a page, action or handler | broken access control | 28 / 04 |
| `unstable_cache`, `"use cache"`, `dynamic = 'force-static'`, `revalidate` around data read for one user | one user's data served to another | 73 |
| Cookie-authenticated mutation in `app/**/route.ts`; `serverActions.allowedOrigins` | CSRF | 47 |
| `.nvmrc`, `engines.node`, `FROM node:` in the Dockerfile, the platform's Node runtime setting | runtime on an end-of-life line, or below its latest security release | 27 |

## Framework auto-protections (do NOT flag these)

- **JSX text interpolation `{userValue}` is auto-escaped** — not XSS. Only React's raw-HTML prop,
  URL/attribute injection, and dangerous props are sinks (02). Don't flag normal `{value}` rendering.
- Server/client boundary: code in `"use client"` runs in the browser (so secrets there leak);
  server components / actions / route handlers are backend (real authZ + injection surface).
  **`"use client"` is transitive.** It marks a boundary, not a file: everything the annotated module
  imports, and everything *those* import, is pulled into the browser bundle. A secret two hops down
  a `lib/` chain is as exposed as one written in the component. This is why a secret module's own
  text can never decide the question — build the importer graph and look for the boundary.
- Next sets some headers; a full CSP + the rest still needs config (32).

## App Router defaults (credit only when the condition holds)

Each row is current documented behavior, checked on the date below. Read the installed `next`
version from the lockfile and `next.config.*` before crediting any of them; quote the project's
files as evidence, not this table.

| Default | Version and setting | Applies | Does not apply |
|---|---|---|---|
| An exported Server Action is reachable by a direct POST. Encrypted, non-deterministic action ids and removal of unused actions reduce discovery; they are not access control. | Server Actions are stable and on by default from Next.js 14. | Nothing to credit for authorization: the check must be inside the action. | A page-level or layout-level session check does not extend to the actions defined in it. |
| Server Actions compare the `Origin` host with `X-Forwarded-Host`, or `Host` when that is absent, and reject a mismatch. | `experimental.serverActions.allowedOrigins` adds trusted hosts. A request with no `Origin` header skips the comparison. | A cookie-authenticated Server Action called from a browser, with no broad `allowedOrigins` entry. | Route handlers: no equivalent check is documented for them, so a cookie-authenticated `POST` in `route.ts` needs its own origin or token check. A wildcard `allowedOrigins`. A proxy that lets the caller set `X-Forwarded-Host`. |
| Server Action request bodies are limited to 1MB. | `experimental.serverActions.bodySizeLimit`. | Size only. | It validates nothing about shape or type; input validation is still required in the action (30). |
| Middleware (renamed Proxy in Next.js 16) runs only on paths its `matcher` selects. Server Functions are POSTs to the route that uses them, so an excluded path skips them too. | `config.matcher`; the file is `proxy.ts` from 16, `middleware.ts` before. | An early redirect for signed-out users, as a first filter. | Authorization. The documentation says it should not be the only line of defense, and a matcher edit or a moved action removes coverage silently. Self-hosted releases before 15.2.3, 14.2.25, 13.5.9 and 12.3.5 let a crafted internal header skip middleware altogether; report that under dependencies (27). |
| `GET` route handlers and `fetch` results are not cached unless the code opts in. | From Next.js 15. In 14 and earlier both were cached by default; establish the behavior from the installed version. `dynamic = 'force-static'`, `revalidate`, `"use cache"`. | A handler that reads the session on 15 or later with no caching export. | A handler or page that opts into static caching and returns data chosen by cookie or header. |
| `unstable_cache` keys an entry by the function's source, its arguments and `keyParts`. A variable captured from the enclosing scope is **not** in the key unless it is listed in `keyParts`. | `keyParts`, `revalidate`, `tags`. | `unstable_cache(async (accountId) => ..., ["totals"])` called with the account id: the argument is in the key. | `unstable_cache(async () => query(accountId), ["totals"])`: every account shares one entry. |
| `"use cache"` keys an entry by its arguments and by variables it captures from outer scopes, and cannot read `cookies()` or `headers()` inside the cached scope. | Cache Components; `"use cache: private"` allows request APIs and is not stored in a server cache across production requests. | A per-user value passed in as an argument or captured variable gives each user a separate entry. | A cached function that takes no user-identifying input yet returns user data fetched some other way. |
| Props passed from a Server Component to a Client Component are serialized into the RSC payload, which is inlined in the page HTML. | `import 'server-only'` fails the build when a client module imports the file; `experimental.taint` blocks tainted values. | A component given only the fields it renders. | A full user or database record passed as a prop: fields the component never renders still reach the browser. |
| Only `process.env.NEXT_PUBLIC_*` reads are inlined at build. Dynamic lookups such as `process.env[name]` are not inlined. | The variable prefix; `env` in `next.config.js`. | See Rule A and Rule B below. | See Rule A and Rule B below. |

## Hardening checklist

- **Treat every Server Action and route handler as a public, unauthenticated endpoint** until it
  checks authN + authZ server-side — the client cannot be trusted to gate them (28, 04).
- Never ship secrets to the client. Two separate checks, both required: no non-public credential in
  a `process.env.NEXT_PUBLIC_*` read, **and** no real secret in any module a `"use client"` graph
  imports, whatever it is named (03 — see the exposure/inlining split under Forbidden claims).
- Sanitize anything passed to React's raw-HTML prop (e.g., DOMPurify) and validate URL schemes for
  user-controlled `href`/`src` (02).
- Validate all route-handler/action input with a schema (30); parameterize server-side queries (01);
  guard server-side `fetch` against SSRF (05).
- Set a CSP and security headers (32); scope CORS on route handlers (08).
- Authorize in the action, route handler or data-access function that touches the data, not only
  in Middleware/Proxy or a layout (28).
- Pass every per-user input to a cached function as an argument, and never cache a response chosen
  by cookie under a shared key (73).

## Forbidden claims

- Flagging ordinary `{userValue}` JSX as XSS — it's auto-escaped (02).
- Assuming a Server Action is "internal" — it's a callable endpoint whose id is discoverable in the
  client bundle; require server-side authZ evidence before passing it (28).
- Passing a Server Action or route handler because `middleware.ts` / `proxy.ts` redirects signed-out
  users, or reporting a missing matcher entry when the handler itself checks the session (28).
- Crediting the Server Action origin check to a route handler, or demanding a CSRF token on a
  Server Action that the origin check already covers (47).
- Calling cached per-user data a leak without reading the cache key, or passing it because a
  cache helper is "per request" (73).
- Tracing a prop of a `page.tsx` default export to "a parent component". The framework renders
  that export and passes it `params` and `searchParams` only; any other prop on it has no
  supplier in the project.
- Treating "rendered inside the client tree" as the boundary test. In App Router the `"use client"`
  directive is the boundary: a server component passed as `children` into a client component is
  *not* bundled. Trace the import graph, not the render tree.
- Conflating the **exposure** question with the **inlining mechanism**. They are two rules and
  collapsing them into one test gets two of three cases wrong:

  **Rule A — exposure (what decides the finding).** A real secret in a module reachable from a
  `"use client"` import graph has crossed the boundary. **The prefix is irrelevant here.** An
  unprefixed `process.env.RESEND_API_KEY` imported by a client component is a finding; report it.

  **Rule B — inlining (what decides the severity and the claim you may make).** Only
  `process.env.NEXT_PUBLIC_*` *reads* are substituted into the bundle at build time. So:
  - prefixed **and** client-reachable → the literal value ships. State that plainly.
  - unprefixed **and** client-reachable → resolves to no usable value in the browser under stock
    config (the documentation says the read is replaced with an empty string),
    so the boundary is broken but disclosure is not proven. Report the crossing at Medium with the
    live value present during SSR, one config edit (`next.config.js` `env:`, which inlines *any*
    variable regardless of prefix) or one Pages-Router consumer away from shipping. Do **not** claim
    "the key is in the client bundle" — a developer who greps the chunk, finds nothing, and stops
    trusting the report is a worse outcome than the finding.
  - a variable merely *named* `NEXT_PUBLIC_FOO`, or `const NEXT_PUBLIC_KEY = "..."`, is a plain
    identifier that ships nothing. Renaming it is not a fix, and "remove the prefix" as
    remediation leaves the reader believing a leak was closed that never existed.

  **Not every `NEXT_PUBLIC_*` read is a finding.** Publishable, anon and write-only keys are
  *designed* to be public — Stripe `pk_*`, Supabase anon, Clerk publishable, analytics write keys.
  Reporting those is a wasted fix cycle that costs you credibility on the one that matters. The
  heuristic when the vendor has no dedicated category: a `NEXT_PUBLIC_` variable whose name contains
  `ADMIN`, `SECRET`, `SERVICE`, `PRIVATE` or `TOKEN`, or that grants cross-user read or any write
  beyond its own telemetry, is a secret-bearing key regardless of vendor. Category 03's Severity
  table rates it: Critical, by its row for a secret-bearing key placed in configuration the
  framework ships to the browser. Decide whether the key is secret-bearing by what the credential
  can do. When the evidence says what the credential grants, the confidence is High. When only the
  name suggests it, the severity stays Critical and the confidence is Medium; say what was not
  established.
  A public-by-design key in a `NEXT_PUBLIC_` read is a Pass that says what the key can do.

  **Owner, CWE and anchor.** Category 03 owns both client-exposure Findings (Rule A and the
  `NEXT_PUBLIC_` read): the ruleId class is `hardcoded-secrets` and the CWE is CWE-200, not
  CWE-798, as that category's own file says of an environment read that crosses to the browser.
  Category 12 does not own them; it owns a secret written to a log, an error body or a telemetry
  call. When category 03 is not selected, a selected category whose file rates its own key in a
  browser-shipped variable (13, 14, 18) reports it, under its own ruleId class, with CWE-200 and
  this anchor (`references/policy-ownership.md`). Anchor the Finding at the binding that reads the secret
  (`lib/mailer.ts::RESEND_API_KEY`, `lib/analytics.ts::INTERNAL_ADMIN_TOKEN`), which is where
  the fix goes, and quote the `"use client"` line and every import hop from it to that module in
  the Evidence. Two secrets are two Findings even when one client component imports both.

---

Docs checked 2026-12-16: [data security](https://nextjs.org/docs/app/guides/data-security), [authentication](https://nextjs.org/docs/app/guides/authentication), [serverActions config](https://nextjs.org/docs/app/api-reference/config/next-config-js/serverActions), [proxy file convention](https://nextjs.org/docs/app/api-reference/file-conventions/proxy), [route handlers](https://nextjs.org/docs/app/getting-started/route-handlers), [version 15 upgrade guide](https://nextjs.org/docs/app/guides/upgrading/version-15), [unstable_cache](https://nextjs.org/docs/app/api-reference/functions/unstable_cache), [use cache](https://nextjs.org/docs/app/api-reference/directives/use-cache), [use cache: private](https://nextjs.org/docs/app/api-reference/directives/use-cache-private), [Server and Client Components](https://nextjs.org/docs/app/getting-started/server-and-client-components), [environment variables](https://nextjs.org/docs/app/guides/environment-variables) and the [middleware advisory postmortem](https://nextjs.org/blog/cve-2025-29927), current documentation for the latest release. Not established here: the release that introduced encrypted action ids and unused-action removal; read the installed version's documentation before crediting them.

*Per-stack reference, evidence-first and cross-referenced to snitch's category numbers.
Internal reference.*
