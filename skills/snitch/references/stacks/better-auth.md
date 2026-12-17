# Stack hardening: Better Auth

Load on a `better-auth` or `@better-auth/*` dependency, an import of `betterAuth` from
`better-auth`, `createAuthClient` from `better-auth/client` or `better-auth/react`, an `auth.ts`
that calls `betterAuth({ ... })`, a mounted `/api/auth/*` handler (`auth.handler`,
`toNodeHandler`, `toNextJsHandler`), or `BETTER_AUTH_SECRET` / `BETTER_AUTH_URL` in environment
files. Read the installed version from the lockfile first; the library documents each release
line separately and its defaults have changed between them.

This guide informs framework-default checks only: it records what the library does before any
project code runs. The category file owns the detailed unsafe-argument rules. More than one stack
guide can load for one project — Better Auth always sits inside a host framework, so the Next.js,
TanStack Start, Cloudflare Workers or Supabase guide usually loads beside it; read each one.

**Read the `betterAuth({ ... })` call before grading any route.** Almost every answer below is
decided by an option in that one object, and an option that is absent means the default applies.

## Where to look

| Search candidates | Category | Verify |
|---|---|---|
| `socialProviders`, `genericOAuth`, `sso` plugin entries, `clientSecret` values | 54 / 03 | which providers are configured, where each secret comes from |
| `account.accountLinking`: `trustedProviders`, `allowDifferentEmails`, `disableImplicitLinking`, `enabled` | 54 | whether a provider that does not verify email can attach to an existing user |
| `emailAndPassword`: `requireEmailVerification`, `minPasswordLength`, `revokeSessionsOnPasswordReset`, custom `password.hash` | 04 / 09 | sign-in before verification, replacement hash function |
| `session`: `expiresIn`, `updateAge`, `freshAge`, `cookieCache`, stateless mode | 39 | lifetime, and how long a revoked session stays usable |
| `advanced`: `useSecureCookies`, `defaultCookieAttributes`, `crossSubDomainCookies`, `cookiePrefix` | 39 / 47 | `Secure`, `SameSite` and cookie domain actually sent in production |
| `advanced.disableCSRFCheck`, `advanced.disableOriginCheck`, `trustedOrigins` | 47 / 05 | disabled checks, wildcard or request-derived origins |
| `twoFactor()` plugin, `allowPasswordless`, `skipVerificationOnEnable`, `trustDevice`, backup-code calls | 04 | which sign-in methods are challenged; where backup codes are shown |
| `rateLimit`, `advanced.ipAddress` (`ipAddressHeaders`, `trustedProxies`, `disableIpTracking`) | 07 | limiter enabled, storage, and which hop writes the address header |
| Direct `auth.api.*` calls in the project's own routes and actions | 07 / 47 / 28 | protections the HTTP handler applies that a direct call skips |
| `secret`, `secrets`, `BETTER_AUTH_SECRET`, `AUTH_SECRET` | 03 / 52 | literal or default secret, rotation |
| `auth.api.getSession` results used for authorization | 28 | object-level check after the session lookup |

## Library defaults (credit only when the condition holds)

Each row is documented behavior for the 1.7 release line, checked on the date below. Read the
documentation for the installed line before crediting any row, and quote the project's files as
evidence, not this table.

| Default | What changes it | Applies | Does not apply |
|---|---|---|---|
| Account linking is enabled. An OAuth sign-in whose email matches an existing user is linked automatically **only if the provider reports the email as verified**. Linking never changes the local `email` or `emailVerified`. | `trustedProviders` links without the verified signal. `disableImplicitLinking: true` rejects the sign-in with `account_not_linked`. `allowDifferentEmails` permits linking under another address. `enabled: false` stops all linking. | A provider with a reliable verified-email signal and no `trustedProviders` entry. | A provider listed in `trustedProviders` whose accounts can carry an address the user does not control: anyone who registers that address there takes over the local account. |
| Passwords are hashed with scrypt; length must be 8 to 128 characters. | A custom `password.hash` / `verify`; `minPasswordLength`, `maxPasswordLength`. | The stock hash is not a fast-hash Finding (09). | A replacement hash function: grade the replacement. |
| Email verification is **not** required before a session is created. | `emailAndPassword.requireEmailVerification: true`, which also makes sign-up with an existing address return a success response. | With the option on, an unverified address cannot sign in. | The default: any address can be registered and used, so code that treats `user.email` as proof of ownership needs `emailVerified`. |
| Sessions last 7 days and are extended once the session is a day old. The `session_token` cookie is an opaque signed identifier checked against stored session data. | `session.expiresIn`, `updateAge`, `disableSessionRefresh`. | Revocation takes effect on the next request. | `session.cookieCache`: a revoked session stays valid on other devices until the cache `maxAge` passes. Stateless mode, entered automatically when no database is configured, never consults a store. |
| Cookies are `httpOnly`; `Secure` is set when the server runs in production mode; session cookies use `SameSite=Lax`. | `advanced.useSecureCookies`, `defaultCookieAttributes`, `crossSubDomainCookies`, `baseURL` protocol. | A production deployment with no override. | A production process not run in production mode; `SameSite=None` set through `defaultCookieAttributes`; a cookie domain widened to every subdomain. |
| Requests that reach `auth.handler` get origin validation against the base URL and `trustedOrigins`, Fetch Metadata checks, and validation of `callbackURL` / `redirectTo` values. | `advanced.disableCSRFCheck`, `advanced.disableOriginCheck`, entries in `trustedOrigins`. | Library endpoints mounted through the handler. | A direct `auth.api` call skips these checks, including the callback URL check, even when the browser's headers are passed in. The project's own cookie-authenticated routes get nothing from it. |
| The rate limiter is on in production and **off in development**: 100 requests per 10 seconds, with stricter rules such as 3 per 10 seconds on `/sign-in/email` and `/two-factor/*`. Counters are kept in memory. | `rateLimit.enabled`, `window`, `max`, `customRules`, `storage` (`memory`, `database`, `secondary-storage`). | A single long-lived server process, for requests made by clients to the handler. | Direct `auth.api` calls are not rate limited. In-memory counters do not hold across instances or serverless invocations. |
| The limiter keys on the client address read from `X-Forwarded-For`. | `advanced.ipAddress.ipAddressHeaders` (one header that a trusted hop overwrites), `trustedProxies` (proxies that append), `disableIpTracking` (turns the limiter off for every HTTP request). | A proxy that replaces the header, with clients unable to reach the server except through it. | Clients that connect directly: the header is theirs to write. A header list containing any header no trusted hop overwrites. Category 07 owns the ingress trace. |
| With the `twoFactor` plugin, the second-factor challenge applies to the credential sign-in endpoints (`/sign-in/email`, `/sign-in/username`, `/sign-in/phone-number`). Verification failures lock the account temporarily; a used backup code is removed. | `allowPasswordless` lets users without a password enable the feature; it does not change which sign-ins are challenged. `skipVerificationOnEnable` enables TOTP without a confirming code. `trustDevice` skips the challenge on that device for 30 days. | A project whose only sign-in methods are credential endpoints. | Social/OAuth, magic link, email OTP and passkey sign-ins are **not** challenged unless the project adds hooks for them. `twoFactorEnabled` on the user does not show that the current session passed a challenge. |
| With no `secret` option and no `BETTER_AUTH_SECRET` or `AUTH_SECRET`, a built-in default secret is used; in production the library throws instead. | The `secret` / `secrets` options and those variables. | A production deployment fails closed. | A non-production deployment that is reachable from the network, or a literal secret in source (03). |

## Forbidden claims

- Reporting account linking as account takeover because it is enabled. The default requires a
  verified email from the provider; the Finding needs a `trustedProviders` entry, or a provider
  whose verified signal is not trustworthy, traced to evidence (54).
- Passing second-factor coverage because the `twoFactor` plugin is installed, without listing the
  configured sign-in methods (04).
- Crediting the built-in rate limiter or CSRF checks to a route that calls `auth.api` directly, or
  to the project's own endpoints (07, 47).
- Passing the limiter key without tracing which hop writes the address header, or reporting the
  default header when the deployment evidence shows a hop that overwrites it (07).
- Calling authorization present because `getSession` returned a user. The library authenticates;
  object-level checks belong to the project (28).

Docs checked 2026-12-16: [users and accounts](https://www.better-auth.com/docs/concepts/users-accounts), [OAuth](https://www.better-auth.com/docs/concepts/oauth), [session management](https://www.better-auth.com/docs/concepts/session-management), [cookies](https://www.better-auth.com/docs/concepts/cookies), [rate limit](https://www.better-auth.com/docs/concepts/rate-limit), [email and password](https://www.better-auth.com/docs/authentication/email-password), [two-factor plugin](https://www.better-auth.com/docs/plugins/2fa), [security reference](https://www.better-auth.com/docs/reference/security) and [options reference](https://www.better-auth.com/docs/reference/options), the documentation for the 1.7 release line. Not established here: the same defaults on earlier release lines, and how backup codes are stored at rest; read the installed line's documentation and schema before relying on either.
