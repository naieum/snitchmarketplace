## CATEGORY 39: Token & Session Lifetime Analysis
> Type: posture · Groups: secrets-auth, modern-stack · CWE: CWE-613

> **Cross-reference:** Category 4 covers auth mechanism security (weak JWT secrets, open redirects). Category 14 covers provider misconfiguration. Category 21 flags *missing* timeouts for SOC 2 compliance. This category evaluates whether *configured* lifetimes are reasonable for the application's use case, whether refresh flows exist (rotation/reuse belongs to Category 54), and whether logout actually invalidates tokens.

### Detection
- JWT libraries: `jsonwebtoken`, `jose`, `next-auth`, `@auth/core`, `better-auth`, `lucia`
- Session libraries: `express-session`, `iron-session`
- Auth providers: `@clerk/nextjs`, `@auth0/nextjs-auth0`
- Token patterns: `expiresIn`, `maxAge`, `ttl`, `refreshToken`, `jwt.sign`, `session.cookie.maxAge`

### What to Search For
- Token expiry configuration (`expiresIn`, `maxAge`, `ttl`)
- Refresh token lifetime and refresh-flow availability (Category 54 owns rotation/reuse)
- Logout endpoint — does it invalidate the token server-side (blocklist, DB delete)?
- Session cookie lifetime (`maxAge`); Category 4 owns cookie security flags
- Different token types (access vs refresh vs API key) and their durations

### Actually Vulnerable

Apply the Context-Aware Evaluation Rules (see after Files to Check) before flagging any lifetime as too long or too short.

**Severity.** The lists below are this category's tiers, and they are final: do not apply the
adjustments in `references/standards-table.md` on top of them. Nothing in this category is
Critical: every item needs a token that has already been stolen or left behind, and the lifetime
decides how long it stays useful. The quoted lifetime value, or the quoted logout handler, decides
the tier. The application type decides whether a lifetime is a Finding at all (the Lifetime
Reasonableness Table), not which tier it takes. A token configuration that meets items in two
lists is one Finding at the higher tier, anchored where the lifetime is set. A logout handler is
a different anchor with a different fix: a client-side-only logout is its own Finding even when
the token it fails to revoke is also reported for its lifetime, and the report says what the two
mean together.

#### High
- No expiration set at all — token lives forever (`expiresIn` absent and no default)

#### Medium
- Access token >24 hours with no refresh flow
- Logout endpoint only clears client-side cookie/storage but does not invalidate token server-side (JWT stays valid until expiry)
- Refresh token >1 year
- Admin/elevated token >4 hours with no step-up authentication
- Access token duration longer than refresh token (inverted — refresh should always outlive access)

#### Low
- Short access token with no refresh mechanism — users get silently logged out mid-session
- Same duration for all token types (copy-paste pattern — access, refresh, and API tokens all set to `'1h'`)
- Mismatched session strategy — e.g., JWT with `express-session` both configured but not coordinated
- No sliding window / rolling session — session expires at fixed time regardless of activity

### NOT Vulnerable
- Short access token (15 min) + working refresh flow with rotation
- Banking/healthcare app with aggressive 5–15 min timeout
- Lifetime loaded from environment variable with documentation explaining the choice
- Auth provider (Clerk, Auth0) managing token lifetime via their dashboard — app code defers to provider and sets no lifetime of its own. This is a **Skip with reason**, not a Finding: name the provider setting that could not be read
- `expiresIn: '1h'` with an explanatory comment like `// 1 hour access, refresh handles long sessions`
- Logout endpoint that calls `session.destroy()`, deletes refresh token from DB, or adds JWT to server-side blocklist

### Context Check
1. What type of application is this? (Determines reasonable lifetime ranges)
2. Is there a refresh token flow, or only a single access token?
3. Does logout actually invalidate the token (server-side blocklist, DB delete, session destroy)?
4. Are different token types (access, refresh, API) configured with appropriate different durations?
5. Is the lifetime value from an env var or config file (deliberate) vs hardcoded; neither alone proves insecurity?

### Evidence Chain
- The lifetime configuration quoted at file:line (`expiresIn`, `maxAge`, `ttl`, cookie settings) with its literal value
- The app-type determination and which Lifetime Reasonableness Table row was applied, citing the evidence used (package.json description, README, route structure, domain context)
- For logout findings: the logout handler at file:line showing client-side-only clearing, plus where server-side invalidation was searched for (blocklist, DB delete, `session.destroy()`) and not found
- Whether a refresh flow exists (file:line) or was searched for and absent
- Whether the value is env-driven/commented (deliberate) vs hardcoded; evidence must show an unsafe lifetime, not missing commentary

### Confidence Scoring
- **High**: the lifetime value read directly from config at file:line, the app type clearly established, and the table row makes the verdict unambiguous (no expiry at all, refresh token >1 year, logout provably client-side only).
- **Medium**: the value is found but the app type is inferred, or the app sets a lifetime in code that a provider (Clerk, Auth0) may override in a dashboard not visible in code.
- **Low**: the app issues the token or session itself, but the lifetime value comes from configuration outside the repo (an environment variable with no default, example or documented value in the files read), or the duration semantics (units, library defaults) cannot be resolved — tag `needs human verification` and name the setting to read. This is a kept, counted Finding at Low confidence, not a deferred surface and not a Pass: quote the line that reads the value, state what was searched for (a default, an example file, a documented value), and rate it Medium, the tier of the items an unsafe configured lifetime meets, or High when the code shows that an unset variable leaves the token with no expiry. The Severity and Evidence Chain requirement for a quoted value applies to confirmed Findings. A lifetime managed entirely by an external provider is a Skip (see NOT Vulnerable), not a Low-confidence Finding.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/auth*.{ts,js}`, `**/session*.{ts,js}`, `**/login*.{ts,js}`
- `**/logout*.{ts,js}`, `**/refresh*.{ts,js}`, `**/token*.{ts,js}`
- `**/api/auth/**`, `**/middleware*.{ts,js}`
- `.env*`, `**/config/**`

### Context-Aware Evaluation Rules

**Before flagging any lifetime as too long or too short, determine the app type** from `package.json` description, README, route structure, and domain context. Apply the Lifetime Reasonableness Table:

| App Type | Access Token | Refresh Token | Notes |
|---|---|---|---|
| Banking / Healthcare | 5–15 min | 30–60 min | Short is correct; do NOT flag |
| Admin Panel | 15 min–1 hr | 4–8 hr | Step-up auth for sensitive ops |
| SaaS / Productivity | 15 min–1 hr | 7–30 days | Standard web app |
| Social / Consumer | 15 min–1 hr | 30–90 days | Long refresh is expected |
| API Service (M2M) | 1–24 hr | No refresh needed | API keys / service tokens |
