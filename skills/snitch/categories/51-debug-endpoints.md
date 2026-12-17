## CATEGORY 51: Debug Endpoints in Production
> Type: posture · Groups: — · CWE: CWE-489

### Detection
- Debug, profiling, or introspection routes exposed without authentication
- Environment configuration set to development mode in production
- Verbose error pages with stack traces served to end users
- Source maps (.map files) served in production builds
- Admin/debug tooling enabled in production configuration
- Configuration files or directory listings reachable through a static file root

### What to Search For

**Node.js/TypeScript (Express, Next.js, Fastify):**
- Routes matching `/debug`, `/__debug__`, `/test`, `/dev`
- `NODE_ENV` not set to `production` or missing environment check
- `app.use(errorHandler)` that returns stack traces (e.g., `err.stack` in response body) — an
  application error handler's response body is owned by Category 12; note the detection and
  report it there. This category keeps framework debug modes and debug pages
- Source maps generated and served in production (`devtool: 'source-map'` in webpack prod config)
- A GraphQL IDE route (Playground, GraphiQL, Apollo Sandbox) served without an environment check — as a *route exposure*. The GraphQL configuration itself (introspection, depth, complexity, field auth) is Category 57; report it there
- Next.js `/_next/data` or debug pages left in `pages/` or `app/` directories
- Express `morgan('dev')` or verbose logging middleware in production

**Python (Django, Flask, FastAPI):**
- Django `DEBUG = True` in production settings
- Django `django-debug-toolbar` installed and enabled in production
- Flask `app.run(debug=True)` or `FLASK_DEBUG=1` in production
- FastAPI with `docs_url` and `redoc_url` enabled in production (Swagger UI)
- Django `/admin/` accessible without strong authentication
- `ALLOWED_HOSTS = ['*']` in Django production settings

**Java (Spring Boot):**
- Spring Boot Actuator endpoints exposed: `/actuator`, `/actuator/env`, `/actuator/beans`, `/actuator/heapdump`, `/actuator/configprops`
- `management.endpoints.web.exposure.include=*` in `application.properties`
- Missing security on Actuator endpoints (no `management.endpoints.web.exposure.exclude`)
- Swagger UI enabled in production: `springdoc.swagger-ui.enabled=true`
- `server.error.include-stacktrace=always` in properties

**Go:**
- `net/http/pprof` imported and routes registered: `/debug/pprof/`, `/debug/pprof/heap`, `/debug/pprof/goroutine`
- `/debug/vars` endpoint from `expvar` package exposed without auth
- Gin debug mode: `gin.SetMode(gin.DebugMode)` or missing `gin.SetMode(gin.ReleaseMode)` in production
- Custom `/health` or `/status` endpoints returning internal system details (memory, goroutine count, versions)

**Ruby (Rails):**
- `config.consider_all_requests_local = true` in production environment
- `better_errors` or `web-console` gem in production Gemfile group
- Rails `/rails/info/routes` or `/rails/info/properties` accessible in production
- `config.action_dispatch.show_exceptions = false` in production
- Pry or byebug breakpoints left in production code

**General (All Languages):**
- `/phpinfo`, `/info.php` endpoints exposing PHP configuration
- `/elmah.axd` exposing .NET error logs
- `/trace` or `/httptrace` endpoints
- `/metrics` (Prometheus) exposed without authentication
- `/health` endpoints returning database connection strings, internal IPs, or version details
- `.map` files (source maps) accessible via HTTP in production
- `/swagger-ui`, `/api-docs`, `/openapi.json` without authentication

### Actually Vulnerable
- `/debug/pprof/` accessible in production Go application -- exposes heap dumps, goroutine stacks, CPU profiles
- Django `DEBUG = True` in production -- shows full stack traces, settings, and SQL queries to end users
- Spring Boot `/actuator/env` exposed without auth -- reveals all environment variables including secrets
- Spring Boot `/actuator/heapdump` exposed -- allows downloading JVM heap containing in-memory secrets
- A framework error page that shows stack traces because a debug mode is on in production (an
  application error handler that returns `err.stack` itself is Category 12)
- Flask `app.run(debug=True)` in production -- enables interactive debugger with code execution
- Source maps deployed to production CDN -- allows reconstructing original source code
- `/metrics` endpoint without auth exposing internal service names, response times, and error rates
- Rails with `web-console` gem in production -- allows executing arbitrary Ruby code from browser
- Swagger UI enabled in production without auth -- documents all API endpoints and parameters

### NOT Vulnerable
- Debug endpoints behind VPN or internal network only (not internet-facing)
- `/health` returning only `{ "status": "ok" }` with no sensitive details
- `/metrics` behind authentication or restricted to internal load balancer
- `NODE_ENV=production` properly set with error handler returning generic messages
- Spring Boot Actuator with only `/actuator/health` exposed and secured
- Source maps uploaded to error tracking service (Sentry) but not served publicly
- Swagger UI disabled in production via environment variable check
- Debug routes registered only when `process.env.NODE_ENV === 'development'`
- `/health` and `/ready` endpoints with no sensitive data (standard for Kubernetes liveness/readiness probes)
- `/metrics` behind authentication or accessible only from internal network (Prometheus scraping from within VPC)
- Debug endpoints gated by environment check (`NODE_ENV`, `RAILS_ENV`, `FLASK_DEBUG`, `ASPNETCORE_ENVIRONMENT`) and confirmed disabled in production
- Swagger/OpenAPI docs intentionally public for documented public APIs (API-as-a-product)
- No GraphQL IDE route reachable in production. On Apollo Server the hosted playground stopped being a production default well before the current major, so its absence is the framework's own behavior rather than a configuration you can credit — see Category 57 for the version-specific reading
- Internal admin tools accessible only behind VPN or corporate SSO, not on the public internet

### Context Check
1. Is the application running in production mode (NODE_ENV, FLASK_DEBUG, Spring profiles)?
2. Are debug/profiling endpoints restricted to internal networks or behind authentication?
3. Do error responses include stack traces, internal paths, or configuration details?
4. Are source maps served to end users or only uploaded to error tracking services?
5. Are Spring Boot Actuator endpoints properly secured?
6. Does the `/health` endpoint expose sensitive internal information?

### Evidence Chain
These are separate checks. Before reporting a Finding, verify each item that applies to it:
1. [ ] Confirmed the debug endpoint or feature is registered without an environment check (not gated to `NODE_ENV === 'development'` or equivalent)
2. [ ] Verified the endpoint is not behind authentication, VPN, or internal network restriction
3. [ ] Checked that error responses include stack traces or internal details (not just generic error messages)
4. [ ] For source maps, confirmed `.map` files are served publicly (not just generated for error tracking upload)
5. [ ] For Spring Actuator, confirmed which endpoints are exposed and whether they are secured
6. [ ] Distinguished between intentionally public endpoints (`/health`, public API docs) and accidentally exposed debug features

### Severity

Rate the Finding by what the exposed surface gives a caller who is not signed in. Use the first
row that the quoted evidence meets. These tiers are final: do not apply the adjustments in
`references/standards-table.md` on top of them. An environment the repository does not show is
rated as production.

| Evidence | Severity |
|---|---|
| A debugger or console that runs code for the requester, enabled in a production configuration, where quoted configuration also switches off its PIN or widens its allowed addresses beyond loopback | **Critical** |
| The same debugger or console enabled in a production configuration with its own guard left at the default: Flask `debug=True` or `FLASK_DEBUG=1`, `web-console` or `better_errors` in a production Gemfile group | **High** |
| An unauthenticated endpoint that returns process memory or configuration values: Actuator `heapdump`, `env` or `configprops`, or `management.endpoints.web.exposure.include=*`, with no security on the management endpoints | **High** |
| A `/health` or status endpoint that returns a connection string or another credential | **High** |
| A file that holds a credential and can be requested from a served directory: a configuration file inside the static root, a dotfile under `dotfiles: 'allow'`, a `.git/` directory the installed release serves, or a static root at the project root where a file under that root holds a credential | **High** |
| A framework debug mode that is on in production and shows stack traces, settings or queries to the requester: Django `DEBUG = True`, an enabled `django-debug-toolbar`, `consider_all_requests_local = true`, `server.error.include-stacktrace=always` | **Medium** |
| An unauthenticated profiling, metrics or trace endpoint: `/debug/pprof/`, `/debug/vars`, `/metrics`, `/trace`, `/httptrace`, `/elmah.axd`, `/phpinfo`, `/rails/info/*` | **Medium** |
| Source maps served to the public in production | **Medium** |
| Directory listing on a path that holds anything other than public assets | **Medium** |
| A served configuration file, or a static root at the project root, where no file it exposes holds a credential | **Medium** |
| API documentation or an IDE served without authentication on an API that is not deliberately public: Swagger UI, `/api-docs`, `/openapi.json`, FastAPI `docs_url` or `redoc_url`, a GraphQL IDE route | **Low** |
| A `/health` or status endpoint that returns versions, dependency state, memory figures or internal addresses and no credential | **Low** |
| Every other item in this file: a debug or test route with none of the effects above, `morgan('dev')` or Gin debug mode in production, a leftover `pry` or `byebug` breakpoint, `ALLOWED_HOSTS = ['*']`, an admin panel that has authentication and no address restriction, a route missing from the API documentation, a catch-all that serves undefined routes | **Low** |

- **Gated by a variable that may be unset.** The Medium-confidence case in Confidence Scoring takes
  the tier of the row the feature would meet if the gate were open. The gate lowers confidence.
- **Web server configuration outside the repository.** A sensitive file in a directory that looks
  served takes the tier of its row at Medium confidence.
- **Several rows on one anchor.** When `references/finding-identity.md` counts one Finding, it
  takes the highest tier it meets. `exposure.include=*` is one Finding at High, not one Finding for
  each endpoint.
- The credential inside an exposed file is named by type and never printed. Category 3 rates the
  credential itself when it is selected.

### Confidence Scoring
- **HIGH**: Debug endpoint (pprof, actuator/env, actuator/heapdump) is registered unconditionally with no environment check or authentication. Or `DEBUG = True` / `debug=True` is set in what appears to be a production configuration file.
- **MEDIUM**: Debug features are present but gated by an environment variable check that may or may not be correctly set in production (e.g., `if (!process.env.PROD)` which defaults to debug if the var is missing).
- **LOW**: Debug endpoint or tool exists but is likely only used in development (e.g., in a dev-only config file, or behind a VPN that is not visible in application code).
- **Not a Finding**: record a Pass with evidence for each check that ran clean, and a Skip with its reason only where the category has no surface in the project. The clean cases: All debug routes are explicitly gated to non-production environments. `/health` returns only status with no sensitive data. Source maps are uploaded to Sentry but not served publicly. GraphQL configuration is out of scope here — Category 57 owns it.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/app.ts`, `**/app.js`, `**/server.ts`, `**/server.js`, `**/main.go`
- `**/routes/**`, `**/router*`
- `**/settings.py`, `**/config.py`, `**/config/environments/production.rb`
- `**/application.properties`, `**/application.yml`, `**/application-prod.yml`
- `**/webpack.config.*`, `**/next.config.*`, `**/vite.config.*` (source map settings)
- `**/error*handler*`, `**/error*middleware*`
- `Gemfile`, `requirements.txt`, `pom.xml` (debug dependencies in production)
- Served directories and web server configuration: `public/**`, `static/**`, `nginx*.conf`, `**/sites-*/**`, `.htaccess`, `httpd*.conf`

### Shadow / Undocumented Endpoints

#### What to Search For
- Routes defined in source code but not referenced in API documentation or OpenAPI spec
- Health/status endpoints exposing internal details: dependency versions, database connection status, memory usage, uptime
- Admin routes accessible without IP restriction or VPN requirement
- Catch-all middleware that serves content for undefined routes instead of returning 404
- Commented-out routes that were re-enabled without review

#### Actually Vulnerable
- `/health` endpoint returns `{ db: "connected", redis: "connected", version: "2.1.3", memory: "512MB" }` — internal system info
- Admin panel at `/admin` with auth but no IP restriction — accessible from public internet
- `app.use('*', serveApp)` catches all paths including undocumented API routes

#### NOT Vulnerable
- `/health` returns only `{ status: "ok" }` — no internal details
- Admin routes behind VPN or IP allowlist
- 404 handler for undefined routes: `app.use((req, res) => res.status(404).json({ error: "Not found" }))`

### Sensitive files and listings in a served directory

A static file root serves whatever is inside it. A configuration file there is one request away
from the internet, and a directory listing tells the requester which files to ask for.

#### What to Search For
- Configuration and credential files inside a served directory (`public/`, `static/`, `www/`,
  `htdocs/`, a document root): `.env*`, `config.*`, `settings.*`, `credentials*`, `*.pem`, `*.key`,
  `.git/`
- A static root set to the project root: `express.static('.')`, `express.static(__dirname)`, an
  nginx `root` or Apache `DocumentRoot` that points at the repository's top level
- `dotfiles: 'allow'` on `express.static` / `serve-static`
- Directory listing switched on: nginx `autoindex on`, Apache `Options Indexes` or `+Indexes`, the
  `serve-index` middleware, Python's `http.server` used as the production server

#### Actually Vulnerable
- A production configuration file with credentials inside the served directory
- A static root at the project root, in a project whose root holds configuration files
- Directory listing enabled on a path that holds anything other than public assets

#### NOT Vulnerable
- `.env` beside an `express.static` root with default options: a request for a file whose own
  name starts with a dot is refused, so the dotfile is not served. The server does serve a
  `config.json` in the same directory. The default protects dotfiles only
- What the default does for a file **inside** a dot-directory depends on the installed release,
  so establish it from the lockfile before a Pass rests on it. `serve-static` 1.16.2 with `send`
  0.19.0 (the pair Express 4.21.2 pins) applies the default to the last path segment only: an
  ordinary file inside a directory whose name starts with a dot (`public/.git/config`) is served
  unless `dotfiles` is set to `'ignore'` or `'deny'` explicitly. `send` 1.2.0 (reached through
  `serve-static` 2.2.0 in the Express 5 line) defaults to `'ignore'` for every segment. A `.git/`
  or other dot-directory under the static root on the first pair is the Finding in the first
  Actually Vulnerable bullet, not a Pass (released packages read 2026-12-16)
- A `public/` directory that holds only built assets
- Directory listing on a deliberately public download directory

#### Ownership
- Database dumps and backup archives in a served directory belong to Category 59. Report them there
- The credential inside an exposed file is a Category 3 concern. Report the exposure here
  as CWE-538, or CWE-548 for a listing. Name the credential type, and never print its value

#### Identity
A credential or configuration file in a served directory is anchored at the file
(`public/config.production.json::<module>`), one Finding per file, with the static-serving
registration quoted as Evidence. A directory listing, or the serving call itself (a static root at
the project root), is anchored at the binding it is registered on (`src/server.ts::app`, the
`server` block of an nginx file).

#### Evidence
- The served root quoted at file:line, and the sensitive file's path inside it
- For a listing: the directive quoted at file:line and the path it applies to
- If the web server configuration is outside the repo, say so. Report the file's location at
  Medium confidence and do not assert that the server exposes it
