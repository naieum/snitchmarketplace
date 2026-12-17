# Smart Detection Logic (mode `quick`)

## Detection Method
1. Read manifests and relevant imports: `package.json`, `pyproject.toml`/requirements, `go.mod`, `Gemfile`, `pom.xml`/Gradle, `composer.json`, `*.csproj`, `Cargo.toml`, `bun.lock`, and platform configuration such as `wrangler.toml` / `wrangler.jsonc`. Package names alone are candidates; confirm the integrated surface.
2. Parse dependencies and devDependencies
3. Check for security-relevant packages

## Selecting the set — deterministic, capped at 10, never padded

This file owns Quick scan selection. The same project must produce the same set every time,
whatever order files or dependencies were listed in. The triggers below produce candidates; the
steps here turn candidates into the selected set.

### Steps

1. **Collect.** Read every manifest and configuration file in the scan scope and evaluate every
   trigger in this file. Do not stop at the first ten that fire. The candidate list is a set:
   a category that several triggers name is one candidate.
2. **Add `quick-core`.** Every row in `categories/_index.md` whose `Groups` column contains
   `quick-core`. Resolve it from the manifest, never from a number list written here.
3. **Drop anything not `active`.** Follow a `merged→NN` row to its target. Deprecated rows never
   enter the set, whatever number a trigger names. The remainder is the **applicable** set.
4. **Assign each candidate a tier** from the best evidence that exists for it in the scope. Look
   for the higher tiers before settling on a lower one, and record the evidence with file:line.

   | Tier | Evidence |
   |---|---|
   | 0 | The category is in `quick-core`. Never cut. |
   | 1 | **Exposure.** Source shows the category's surface reachable from outside: a registered route, handler, server function, queue consumer, webhook or scheduled job that reads external input into the category's sink or control. |
   | 2 | **Integration.** Source constructs the client, imports the sink library or sets the configuration the category audits, and no externally reachable path to it was found. |
   | 3 | **Declared only.** A dependency, file name or configuration key is present and no use in source was found. |
   | 4 | **Keyword only.** The trigger is a keyword list with no dependency or configuration behind it. |

   The highest tier a candidate can reach is a lookup, not a judgment:

   - A category whose manifest `Type` is `sink-pattern` reaches tier 1 when its sink is quoted
     inside a registered route, handler, server function, consumer or scheduled job. It is tier 2
     when the sink library is imported or called only outside such an entry point, and tier 3
     when the dependency is only declared or when the trigger fired on a framework alone and no
     sink of that category is quoted anywhere in source. "Its sink" is a call or construct the
     category file lists as a sink in its Detection or Evidence Chain section. A construct that the
     category file says is not its sink (for example object spread under Category 62) raises
     nothing, even inside a route.
   - A category of any other `Type` reaches tier 1 only through an entry in the
     "Source-evidence triggers" section of this file that names it, with that entry's evidence
     quoted. Otherwise it is tier 2 when its package, framework or configuration is used in
     source, and tier 3 when it is only declared.
   - Code that resembles a category's concern without the package or pattern its trigger names
     does not raise the tier.

5. **Sort** by tier, lowest number first. Within a tier, sort by category ID, lowest first. The
   category ID is the only tie-break. Do not reorder by judgment, by severity expectations or by
   the order things were found.
6. **Cap at 10.** Keep the first ten of the sorted list. Everything after is **omitted by the
   cap**.
7. **Never pad.** If fewer than ten are applicable, scan only those. If fewer than five are
   applicable, say so and offer `preset:web` or `full`. A category that no trigger named and that
   is not in `quick-core` is never added to reach a number.

Mode `full` does not use these steps. It considers every row with Status `active`, whether or
not any trigger fired, and a category with no applicable surface is a Skip with that reason.

### What to disclose

Print this before scanning and repeat it in the report's Coverage section:

- **Applicable:** the count of candidates after step 3.
- **Selected:** the count and the IDs, each with its tier, and the file:line evidence for each
  one at tier 1 or tier 2.
- **Omitted by the cap:** the count and the IDs in rank order, each with its tier and the
  evidence that made it a candidate. The first entries are the highest-priority omissions; name
  them as the first thing to run next.
- **Not applicable:** stated as "no trigger fired for the remaining active categories", with the
  count. Do not list them.

Keep two things apart. A **category omitted by the cap** did not run at all. A **deferred
surface** belongs to a category that did run and is accounted for under
`references/coverage-accounting.md`. Never report an omitted category as a deferred surface or as
a Pass, and never count it as covered.

### Scope

In a monorepo, run these steps once over the packages the user selected
(`references/monorepo.md`). Evidence in a package outside the selection does not raise a tier.
In a multi-stack project, evidence from any stack in scope counts, and every matching stack guide
loads.

## Validation Signals (mode `quick` only, and only when one fires)

Two signals survive: the ones that check a security control on a path the scan already cares
about. Test-assurance checks (does a replay script exist, is there a negative test, does this patch
look superficial) were dropped — they grade the codebase's testing practice, not its attack
surface, and this skill does not review code for anything but security.

Other modes (`custom`, `preset`, `full`, `diff`, `ultra`, `compliance`) never evaluate them and
omit the section.

Validation signal rules:
- Only emit a signal when you have direct code/config evidence (file + line). An activation
  condition that holds with no such evidence emits nothing.
- Use status: `pass` when the control is evidenced on every path the signal covers, `warn` when
  it is evidenced on some of them, `fail` when the file:line evidence shows it absent on all of them.
- Keep signals scoped to selected categories.
- If a signal proves a concrete vulnerability, report it as a regular finding too.
- Never invent a signal from assumptions; no evidence means no signal.
- If neither signal fires, omit the Validation Signals section from the report entirely. An empty
  section is not evidence of anything.

Signal IDs and intent:
- `VS-005` Sensitive Flow Traceability — verify logging/trace points exist on critical auth/data paths
- `VS-006` Runtime Guardrails — verify runtime limits/kill-switches/timeouts on risky integrations

## Dependency -> Category Mapping

Every entry below is a **conditional** add, subject to the cap. `quick-core` is already in the set
before any of them is read, so nothing here re-adds it. An entry that fires on a package name
alone is tier 3 until source evidence raises it.

Found `stripe` or `@stripe/stripe-js`:
- Add Category 13 (Stripe Security)

Found `@supabase/supabase-js` or `@supabase/ssr`:
- Add Category 6 (Supabase Security)

Found any of these (npm and PyPI names are mixed — match either) — `openai`, `@anthropic-ai/sdk` / `anthropic`, `ai`, `@ai-sdk/openai`, `@langchain/core`, `langchain`, `@google/genai` / `google-genai`, `cohere-ai` / `cohere`, `@modelcontextprotocol/sdk` / `mcp`, `@anthropic-ai/claude-agent-sdk` / `claude-agent-sdk`, `@openai/agents` / `openai-agents`, `pydantic-ai`, `llamaindex` / `llama-index` — or the superseded Google SDKs `@google/generative-ai` (npm) / `google-generativeai` (PyPI), both deprecated in favour of the `genai` packages but still worth matching:
- Add Category 15 (AI API Security)

Found email SDKs (`resend`, `@sendgrid/mail`, `postmark`, `sendgrid`, `boto3` with SES calls), Django mail, Rails ActionMailer, JavaMail or Go SMTP calls:
- Add Category 16 (Email Services)

Found Redis clients (`@upstash/redis`, `ioredis`, `redis`, `redis-py`, `go-redis`, `redigo`, `jedis`, `lettuce`, `StackExchange.Redis`, PHP `predis`) or actual cache/session connections:
- Add Category 18 (Redis/Cache Security)

Found `twilio`:
- Add Category 19 (SMS/Communication)

Found `@clerk/nextjs`, `@auth0/nextjs-auth0`, `next-auth`, `@auth/core` or `better-auth`:
- Add Category 14 (Auth Providers)

Found database clients/ORMs (`pg`, `mysql2`, `@prisma/client`, `drizzle-orm`, `sqlalchemy`, `psycopg`, `psycopg2`, `django.db`, `gorm`, `database/sql`, `ActiveRecord`, Spring Data/JPA, Laravel Eloquent, Entity Framework, `sqlx`, `diesel`):
- Add Category 17 (Database Security)

Found HTTP clients (`axios`, `got`, `node-fetch`, `requests`, `httpx`, `aiohttp`, Go `net/http`, Ruby `Net::HTTP`/`Faraday`, Spring `WebClient`/`RestTemplate`, PHP Guzzle, .NET `HttpClient`, Rust `reqwest`) or actual outbound global `fetch(...)` calls; `fetch` is a source API, not a dependency:
- Add Category 5 (SSRF)

Found any auth package (`jsonwebtoken`, `passport`, `next-auth`, `@clerk/nextjs`, `@auth0/nextjs-auth0`, `better-auth`, `express-session`):
- Add Category 7 (Rate Limiting)

Found any auth/session/JWT package (`jsonwebtoken`, `jose`, `next-auth`, `@auth/core`, `better-auth`, `@clerk/nextjs`, `@auth0/nextjs-auth0`, `express-session`, `iron-session`, `lucia`):
- Add Category 39 (Token & Session Lifetime Analysis)

Found `cors` package:
- Add Category 8 (CORS Configuration)

Found Keywords: `patient`, `medical`, `diagnosis`, `prescription`, `mrn`, `phi`:
- Add Category 20 (HIPAA)

**Compliance keyword triggers need two signals, matched as whole words.** A compliance category is
expensive and its keywords are ordinary English: `logging` is in nearly every repo, and `pan`
substring-matches `span` and `expand`. Match on word boundaries (`\bpan\b`), never on a bare
substring, and require **two distinct keywords from the same list** before adding the category. One
hit is a note in the detected-features metadata, not a selected category.

Found two or more of: `soc2`, `soc 2`, `trust services`, `control objective`, `evidence`, `mfa`,
`access review`:
- Add Category 21 (SOC 2)

Found two or more of: `pan`, `cvv`, `cvc`, `cardholder`, `card_number`, `pci`, `luhn`, `track2`:
- Add Category 22 (PCI-DSS)

Found two or more of: `consent`, `gdpr`, `dsar`, `data-export`, `data-delete`, `right to erasure`,
`lawful basis`, `processor`:
- Add Category 23 (GDPR)

Found Keywords: `fips`, `fips140`, `nist`, `cipher`, `tls_min`, `openssl`:
- Add Category 34 (FIPS / Cryptographic Compliance)

Found Keywords: `iso27001`, `fedramp`, `cmmc`, `govcloud`, `cui`, `nist800`, `ato`:
- Add Category 35 (Governance Certifications)

Found missing/stale lockfiles, direct dependency open ranges (`*`, `latest`, `>=`), a requested advisory audit, or a runtime pin (`.nvmrc`, `.node-version`, `.tool-versions`, `engines` in `package.json`, `require.php` in `composer.json`, `FROM node:` / `FROM php:` / `FROM python:` / `FROM ruby:` in a Dockerfile, a runtime field in platform config):
- Add Category 27 (Dependency Vulnerabilities, including the runtime line)

A lockfile counts as missing only when a manifest declares at least one dependency. A platform
compatibility date, such as the one in a Wrangler configuration, is not a runtime pin.

Found any auth/database/API route package (`next-auth`, `@clerk/nextjs`, `@auth0/nextjs-auth0`, `better-auth`, `@prisma/client`, `drizzle-orm`, `express`, `fastify`, `hono`, `elysia`, `@tanstack/react-start`, `@sveltejs/kit`, `nuxt`, `axum`, ASP.NET Core):
- Add Category 28 (Authorization & Access Control / IDOR)

Found upload handlers (`multer`, `formidable`, `busboy`, `@uploadthing/*`, Django `request.FILES`, FastAPI `UploadFile`, Rails `ActionDispatch::Http::UploadedFile`, Go `ParseMultipartForm`, Spring `MultipartFile`, Laravel `UploadedFile`, .NET `IFormFile`):
- Add Category 29 (File Upload Security)

Found any web framework (`next`, `express`, `fastify`, `koa`, `hono`, `django`, `fastapi`, `flask`, `rails`, `spring`, `laravel`, `aspnet`, `axum`, `actix-web`, Go `net/http`) with a route reading a path or merging a request body:
- Add Category 30 (Input Validation)

Found `.github/workflows` directory exists:
- Add Category 31 (CI/CD Pipeline Security)

Found any web framework (`next`, `express`, `fastify`, `hono`, `django`, `fastapi`, `flask`, `rails`, `spring`, `laravel`, `aspnet`, `axum`, Go `net/http`):
- Add Category 32 (Security Headers)

Found `opossum`, `cockatiel`, or patterns matching circuit breaker / retry / graceful shutdown:
- Add Category 36 (Business Continuity & Disaster Recovery)

Found `@sentry/node`, `@datadog/datadog-api-client`, `newrelic`, `prom-client`, `@opentelemetry/*`, `dd-trace`, `@grafana/*`:
- Add Category 37 (Infrastructure Monitoring & Observability)

Found `cron`, `node-cron`, `@upstash/qstash` with data cleanup patterns, or `ttl`, `retention`, `purge`, `anonymize` keywords:
- Add Category 38 (Data Classification & Lifecycle)

Found `ngrok`, `.ngrok2/`, `.ngrok/`, `NGROK_AUTHTOKEN` in env/config, or `cloudflared`, `.cloudflared/`, `TUNNEL_TOKEN`, `trycloudflare.com` URLs:
- Add Category 40 (Tunnels & DNS Security)

Found `wrangler.toml`, `wrangler.jsonc`, `.dev.vars`, `miniflare`, `CLOUDFLARE_API_TOKEN`, `CF_API_TOKEN`:
- Add Category 40 (Tunnels & DNS Security)

Found `Dockerfile`, `docker-compose.yml`, `docker-compose.yaml`, or any `*.Dockerfile`:
- Add Category 42 (Container & Docker Security)

Found `*.tf`, `*.tfvars`, Kubernetes manifests (`apiVersion` in YAML), or CloudFormation templates:
- Add Category 43 (Infrastructure as Code Security)

Found `openapi.yaml`, `swagger.json`, GraphQL schema files, or API route handlers with Express/Fastify/Next.js API routes:
- Add Category 44 (API Security)

Found `@modelcontextprotocol/sdk` in dependencies, or `SKILL.md` files, or `.cursor/`, `.copilot/`, or MCP server configurations:
- Add Category 45 (AI Tool Supply Chain Security)

Found any web framework with form handling (`next`, `express`, `fastify`, `hono`, `elysia`, `@sveltejs/kit`, `nuxt`, `@tanstack/react-start`, `django`, `flask`, `rails`, `laravel`, ASP.NET Core), or `csurf`, `csrf`, `@fastify/csrf-protection`:
- Add Category 47 (CSRF)

Found payment/financial operations (`stripe`, `paypal`, `braintree`, `adyen`), inventory management, or concurrent write patterns:
- Add Category 48 (Race Conditions)

Found XML parsing libraries (`xml2js`, `fast-xml-parser`, `libxmljs`, `lxml`, `javax.xml`, `System.Xml`):
- Add Category 49 (XXE)

Found token/secret comparison, password verification, or HMAC comparison patterns:
- Add Category 50 (Timing Attacks)

Found debug/metrics endpoints (`/debug`, `/metrics`, `/health`, `/status`, `/pprof`, `express-debug`, `swagger-ui`):
- Add Category 51 (Debug Endpoints)

Found a signing-key or token-issuance surface that a source scan can actually read — a JWKS
endpoint or `kid` header, a configured token TTL, a KMS/Secrets Manager rotation setting in IaC, or
a dual-key (`*_KEY_CURRENT` / `*_KEY_PREVIOUS`) arrangement:
- Add Category 52 (Secrets Rotation)

Found California user data patterns, SOX compliance keywords (`ccpa`, `sox`, `sarbanes`, `california_consumer`, `financial_reporting`):
- Add Category 53 (CCPA/SOX)

Found OAuth/OIDC libraries (`passport-oauth2`, `openid-client`, `@auth0/*`, `oidc-provider`,
`oauth2-server`, `arctic`, `better-auth` with a social or SSO provider configured), or SAML libraries and artifacts (`@node-saml/node-saml`,
`@node-saml/passport-saml`, `passport-saml`, `samlify`, `saml2-js`, `python3-saml`, `pysaml2`,
`djangosaml2`, `ruby-saml`, `omniauth-saml`, `spring-security-saml2-service-provider`, `OpenSAML`,
`Sustainsys.Saml2`, an `EntityDescriptor` element in a checked-in `*.xml`, or a route handling a
`SAMLResponse` form field):
- Add Category 54 (Federated Identity: OAuth/OIDC & SAML)

Found Kubernetes/service mesh configs (`k8s`, `istio`, `envoy`, `linkerd`, `consul`), or microservice communication patterns:
- Add Category 55 (Microservices)

Found WebSocket libraries (`ws`, `socket.io`, `@fastify/websocket`, `websockets`, `ActionCable`):
- Add Category 56 (WebSocket Security)

Found GraphQL (`graphql`, `@apollo/server`, `type-graphql`, `nexus`, `pothos`, `graphql-yoga`):
- Add Category 57 (GraphQL Deep)

Found message queue libraries (`amqplib`, `kafkajs`, `@aws-sdk/client-sqs`, `bull`, `bullmq`, `nats`, `redis` with pub/sub):
- Add Category 58 (Message Queues)

Found backup scripts/configs, database dump utilities, or snapshot management patterns:
- Add Category 59 (Backup Security)

Found audit logging implementations, structured log libraries (`winston`, `pino`, `bunyan`), or compliance logging patterns:
- Add Category 60 (Audit Log Integrity)

Found any web framework or validator library (`validator`, `joi`, `zod`, `yup`, `class-validator`, `ajv`) with route handlers accepting free-form text:
- Add Category 61 (ReDoS)

Found Node/JS projects with merge utilities (`lodash`, `deepmerge`, `minimist`, `yargs-parser`, `set-value`, `mixin-deep`) or body parsers with nested-object expansion (`qs`, `express` with `extended: true`):
- Add Category 62 (Prototype Pollution)

Found JWT libraries (`jsonwebtoken`, `jose`, `jwt-decode`, `@fastify/jwt`, `pyjwt`, `python-jose`, `jjwt`, `golang-jwt/jwt`) or any OAuth/OIDC stack:
- Add Category 63 (JWT Algorithm & Key Attacks)

Found deserialization modules for non-JSON formats (`js-yaml`, `yaml`, `jackson-databind`, `Newtonsoft.Json` with TypeNameHandling, `BinaryFormatter`, Python `pickle`/`dill`/`shelve`, Ruby `Marshal`, PHP `unserialize`):
- Add Category 65 (Insecure Deserialization)

Found an install hook (`preinstall` / `postinstall` / `prepare`) in the project's own manifest or in a
direct dependency, or a direct dependency whose name is within edit-distance 1 of a popular package:
- Add Category 66 (Typosquatting & Malicious Install Scripts)

Found a loose equality or type-flexible comparison (`==`, `!=`, PHP `==`, Ruby `==` on mixed types)
inside auth, password, token, or role-comparison code in a JavaScript, TypeScript, PHP, Python, or
Ruby project:
- Add Category 67 (Type Coercion Bypasses)

Found AI SDKs + agent/tool-use frameworks — npm and PyPI names mixed, match either (`@anthropic-ai/sdk` / `anthropic`, `openai`, `ai`, `@ai-sdk/*`, `@google/genai` / `google-genai`, `@google/generative-ai` / `google-generativeai` (both superseded, still deployed), `langchain`, `@langchain/core`, `langgraph`, `llamaindex` / `llama-index`, `@mastra/core`, `crewai`, `autogen`, `pydantic-ai`, `@anthropic-ai/claude-agent-sdk` / `claude-agent-sdk`, `@openai/agents` / `openai-agents`, `@modelcontextprotocol/sdk` / `mcp`) combined with a vector DB (`pinecone`, `@pinecone-database/pinecone`, `weaviate`, `chromadb`, `pgvector`, `@cloudflare/vectorize`) OR a `tools:` array / function-calling pattern:
- Add Category 68 (Agent & Indirect Prompt Injection)

Found a shared-cache surface — `vercel.json` / `netlify.toml` with a `headers` or `routes` block,
`wrangler.toml` plus `caches.default` or `cacheEverything`, a CloudFront/Fastly/Varnish config
(`aws_cloudfront_cache_policy`, `*.vcl`), an nginx `proxy_cache`, a response-cache package
(`apicache`, `@fastify/caching`), or source writing `s-maxage`, `CDN-Cache-Control`,
`Surrogate-Control`, or a Next.js `export const revalidate` — **and** an authenticated route in the
same project:
- Add Category 73 (Web Cache Poisoning & Cacheability)

## Source-evidence triggers

These triggers fire on what the source does, not on a package name. Each one is tier 1 or tier 2
evidence by construction, so quote its file:line when it fires.

Found Hono routes (`new Hono()`, `app.get` / `app.post` / `app.route`) whose handler reads a
path or query identifier and reads or writes a store (D1, KV, R2, a Durable Object, a database
client):
- Add Category 28 (Authorization & Access Control / IDOR)

Found a state-changing route (`POST`, `PUT`, `PATCH`, `DELETE`) in a project that authenticates
with cookies (`getCookie` / `setCookie` from `hono/cookie`, a session cookie set by an auth
library, `Set-Cookie` written by hand):
- Add Category 47 (CSRF)

Found a configured Better Auth instance (`betterAuth({ ... })`) with `socialProviders`, a generic
OAuth or SSO plugin, or `account.accountLinking`:
- Add Category 14 (Auth Providers)
- Add Category 54 (Federated Identity: OAuth/OIDC & SAML)

Found a native Workers queue: a `queues` producer or consumer in the Wrangler configuration, an
exported `queue(batch, env)` handler, or `env.<BINDING>.send(` / `sendBatch(`:
- Add Category 58 (Message Queues)

Found a shared cache written from a Worker or an edge function (`caches.default`, `caches.open`,
`cache.put`, `cf: { cacheEverything }`, a KV namespace used to store rendered responses) and an
authenticated route in the same project:
- Add Category 73 (Web Cache Poisoning & Cacheability)

Found signature or token verification written against Web Crypto (`crypto.subtle.verify`,
`crypto.subtle.sign` followed by a comparison, `crypto.subtle.importKey` for HMAC or a public key):
- Add Category 50 (Timing Attacks)
- Add Category 09 (Cryptography)
- Add Category 63 (JWT Algorithm & Key Attacks) when the verified value is a JWT

Found a throttling or abuse-control key built from a client address: a read of `X-Forwarded-For`,
`X-Real-IP`, `Forwarded`, `CF-Connecting-IP` or a framework client-address accessor in a limiter,
lockout or quota path, or a proxy-trust setting (`trust proxy`, `trustProxy`, forwarded-headers
middleware, a real-IP directive in a proxy configuration). No limiter package needs to be present:
- Add Category 07 (Rate Limiting)

Found a payment provider webhook route: a registered handler that receives provider events and
verifies, or should verify, their signature (`stripe.webhooks.constructEvent` /
`constructEventAsync`, a `Stripe-Signature` header read, the equivalent for another provider):
- Add Category 13 (Stripe Security) when the provider is Stripe

Found TanStack Start server functions (`createServerFn`) or server routes:
- Add Category 28 (Authorization & Access Control / IDOR)
- Add Category 30 (Input Validation)

Found an external collector input — a handler or job that takes content from outside the trust
boundary other than a signed-in browser user: a webhook receiver, a telemetry, log or analytics
ingest endpoint, a feed, scrape or crawl job, inbound email, or a queue consumer fed by a third
party:
- Add Category 30 (Input Validation)
- Add Category 05 (SSRF) when the collector fetches a URL taken from that content
- Add Category 68 (Agent & Indirect Prompt Injection) when that content reaches a model prompt
  or a tool call

## Validation Signal Activation (Auto in Quick Scan)

Trigger VS checks when relevant patterns are detected:
- `VS-005` when any selected category is `Type: compliance`, or covers authentication or logging of
  sensitive data (resolve from the manifest's Type and Title columns, not a number list)
- `VS-006` when any selected category covers an outbound integration or a rate/consumption control

## Per-stack hardening references (load on stack detection)

When the detected stack matches one below, also read the matching `references/stacks/<name>.md`
before scanning. Each names that stack's real sink patterns, the framework auto-protections to
**not** flag, and a hardening checklist cross-referenced to the category numbers above — so
findings stay precise and framework defaults aren't reported as bugs.

| Detected stack | Load |
|---|---|
| `express` / bare Node `http` backend | `references/stacks/node-express.md` |
| `react` / `next` (esp. API routes, route handlers, Server Actions, `next.config.*`, `middleware.ts` / `proxy.ts`, `app/**/route.ts`) | `references/stacks/react-next.md` |
| `django` (`settings.py`, `manage.py`) | `references/stacks/python-django.md` |
| `fastapi` | `references/stacks/python-fastapi.md` |
| `flask` | `references/stacks/python-flask.md` |
| Java/Spring (`pom.xml`, Gradle, Spring imports) | `references/stacks/java-spring.md` |
| PHP/Laravel (`composer.json` requiring `laravel/framework`, `artisan`, Laravel imports) | `references/stacks/php-laravel.md` |
| Cloudflare Workers / Hono (`wrangler.toml`, `wrangler.jsonc`, `wrangler.json`, `.dev.vars`, `hono`, `wrangler`, `@cloudflare/workers-types`, `@cloudflare/vite-plugin`) | `references/stacks/cloudflare-workers-hono.md` |
| TanStack Start / Router (`@tanstack/react-start`, `@tanstack/solid-start`, `@tanstack/react-router`, `tanstackStart()` in `vite.config.*`, `routeTree.gen.ts`, `src/start.ts`) | `references/stacks/tanstack-start.md` |
| Better Auth (`better-auth`, `@better-auth/*`, `betterAuth(` in `auth.ts`, `BETTER_AUTH_SECRET`) | `references/stacks/better-auth.md` |
| SvelteKit (`@sveltejs/kit`, `svelte.config.js`, `sveltekit()` in `vite.config.*`, `src/routes/+page*` / `+server*`) | `references/stacks/sveltekit.md` |
| Nuxt / Nitro (`nuxt`, `nitropack` or `nitro` dependency, `nuxt.config.*`, `nitro.config.*`, `server/api/`, `server/routes/`, `server/middleware/`) | `references/stacks/nuxt-nitro.md` |
| Bun / Elysia (`elysia` or `@elysiajs/*`, `bun.lock`, `bun.lockb`, `bunfig.toml`) | `references/stacks/bun-elysia.md` |
| Rust / Axum (`axum` in `Cargo.toml` or `Cargo.lock`, with `tower`, `tower-http`, `sqlx` or `diesel`) | `references/stacks/rust-axum.md` |
| ASP.NET Core (`.csproj` with `Microsoft.NET.Sdk.Web` or `Microsoft.AspNetCore.*`, `Program.cs`, `Startup.cs`, `appsettings*.json`, `.cshtml`, `.razor`) | `references/stacks/aspnet-core.md` |
| Supabase / PostgreSQL (`supabase/config.toml`, `supabase/migrations/`, `supabase/functions/`, `@supabase/supabase-js`, `@supabase/ssr`) | `references/stacks/supabase-postgres.md` |
| Go (`go.mod`, `net/http`, `database/sql`) | `references/stacks/go.md` |
| Rails (`Gemfile` with `rails`, `config/application.rb`, `app/controllers/`) | `references/stacks/ruby-rails.md` |

**Fall back to file contents when the layout is not conventional.** Path-based triggers miss vendored, flattened, extracted, or partially-checked-out trees. Content signals that identify a stack on their own: `Rails::Application` / `ActionController::Base` / `ActiveRecord::Base` / `.html.erb` (Rails), `django.` imports or `DJANGO_SETTINGS_MODULE` (Django), `from fastapi import` (FastAPI), `require('express')` / `express()` / any `import` of `express`, including `import type` (Express), `from flask import` / `Flask(__name__)` (Flask), `Illuminate\` namespaces or `Route::` route files (Laravel), `Rails.application` (Rails), `next/` imports or `"use client"` (Next.js), `package main` with `net/http` (Go), imports from `hono` or `cloudflare:workers` or a module exporting `fetch` / `scheduled` / `queue` (Workers), `createServerFn` / `createFileRoute` from `@tanstack/react-start` (TanStack Start), `betterAuth` imported from `better-auth` (Better Auth), `createServerClient` / `createBrowserClient` or SQL containing `auth.uid()`, `create policy` or `enable row level security` (Supabase / PostgreSQL), imports from `@sveltejs/kit`, `$app/*` or `$env/*` (SvelteKit), `defineNuxtConfig(` / `defineEventHandler(` / imports from `h3` (Nuxt / Nitro), `new Elysia(` / `Bun.serve(` / `Bun.sql` (Bun / Elysia), `use axum::` / `Router::new()` / `tower_http::` (Rust / Axum), `WebApplication.CreateBuilder(` / `using Microsoft.AspNetCore` / `[ApiController]` (ASP.NET Core). These examples are not exhaustive: an import or call of the stack's own package in any form is a signal, with or without a manifest. Plain PHP with no framework, and a runtime with no guide listed above, load no guide; say so. A stack file that does not load is worse than one that does not exist — the scan proceeds with the category rules alone, which is exactly the state the stack file was written to correct.

Load every guide that matches. One project often matches several: a framework guide, an auth
library guide and a database guide together (for example TanStack Start + Better Auth + Supabase),
or two services in different languages (a Next.js frontend + a Go service). Record the guides
loaded in the report. If no
per-stack reference exists for the detected stack, proceed with the category guidance alone (the
63 active categories are cross-cutting and stack-agnostic).

## Example Output

On this stack fourteen candidates are applicable and four are omitted by the cap. Run it twice,
or list the dependencies in another order, and the selection is the same.

```
Quick Scan selected.
Detected tech stack: Next.js, Prisma, Stripe, Supabase
Applicable: 14 categories. Selected: 10. Omitted by the cap: 4.
Selected: 01 02 03 04 (tier 0) · 06 13 17 28 47 (tier 1) · 05 (tier 2)
  06 — Supabase client created with a request cookie at lib/supabase/server.ts:9
  13 — Stripe webhook route at app/api/webhooks/stripe/route.ts:12
  17 — Prisma query in a route handler at app/api/orders/route.ts:21
  28 — order lookup by request id at app/api/orders/[id]/route.ts:14
  47 — cookie session and a POST handler at app/api/profile/route.ts:8
  05 — fetch client imported at lib/http.ts:3, no request-controlled URL found
Omitted by the cap, highest priority first: 30 (tier 2) · 32 (tier 2) · 62 (tier 3) · 63 (tier 3)
  Run these next with a custom selection, or run a Full System Scan.
No trigger fired for the remaining active categories.
Starting scan...
```
