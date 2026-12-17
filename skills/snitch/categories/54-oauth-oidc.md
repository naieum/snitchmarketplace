## CATEGORY 54: Federated Identity Deep Security (OAuth/OIDC & SAML)
> Type: posture · Groups: — · CWE: CWE-287

> **Owns:** the federated-identity protocol surface in both dialects. For OAuth/OIDC — PKCE,
> `state`, `nonce`, grant type, the registered `redirect_uri` and how the server matches it,
> refresh-token rotation, scopes, client-secret placement, and which local account a federated
> sign-in is bound to (the provider's issuer and subject, or an email match). For SAML — signature verification and
> what it actually covers, the assertion's audience, recipient and validity window, replay defence,
> how the IdP's signing certificate is obtained and trusted, and `RelayState` handling. **Does not
> own:** where the resulting session token is stored, or a generic post-login
> `res.redirect(userInput)` — both are Category 4. The JWT verification algorithm is Category 63;
> XXE and entity expansion in the XML parser itself is Category 49 (this category owns what the
> signature covers, that one owns what the parser will do with hostile XML); a known-CVE version of
> a SAML library is Category 27; provider-specific config is Category 14.

### Detection
- OAuth 2.0 or OpenID Connect implementation in the application
- Authorization code flow, implicit flow, or client credentials flow usage
- OAuth libraries: NextAuth/Auth.js, Passport.js, Spring Security OAuth, Django OAuth Toolkit, Go oauth2 package
- Token storage patterns in frontend code
- Redirect URI handling and validation
- Account linking: an account / identity table keyed on provider and subject, a user lookup by
  email inside an OAuth callback or a library's sign-in hook, and linking options —
  `allowDangerousEmailAccountLinking` (Auth.js / NextAuth), `account.accountLinking` with
  `trustedProviders` / `disableImplicitLinking` (Better Auth), `SOCIALACCOUNT_EMAIL_AUTHENTICATION`
  and `SOCIALACCOUNT_EMAIL_AUTHENTICATION_AUTO_CONNECT` (django-allauth), a Passport verify
  callback or OmniAuth `from_omniauth` that finds a user by email
- More than one sign-in method for the same user table (two or more OAuth providers, or OAuth
  beside email-and-password or magic-link sign-in)
- SAML libraries: `@node-saml/node-saml`, `@node-saml/passport-saml`, `passport-saml`, `samlify`,
  `saml2-js`, `python3-saml`, `pysaml2`, `djangosaml2`, `ruby-saml`, `omniauth-saml`,
  `spring-security-saml2-service-provider`, `OpenSAML`, `Sustainsys.Saml2`, `ITfoxtec.Identity.Saml2`
- SAML artifacts in the repo: `*.xml` IdP metadata, an `EntityDescriptor` or `IDPSSODescriptor`
  element, a route named `acs`, `sso`, `saml/callback`, `saml/consume`, or a `SAMLResponse` form field

### What to Search For

**Authorization Code Flow Without PKCE:**
- OAuth authorization requests missing `code_challenge` and `code_challenge_method` parameters
- NextAuth/Auth.js configuration without PKCE enabled for custom providers
- Passport.js OAuth2 strategy without `pkce: true` or `S256` code challenge
- Spring Security OAuth2 client without PKCE configuration
- Django OAuth Toolkit authorization endpoint without PKCE enforcement
- Go `golang.org/x/oauth2` usage without PKCE extension

**Missing State Parameter:**
- Authorization URL constructed without `state` parameter
- OAuth callback handler that does not validate the `state` parameter against session
- State parameter generated but never verified on callback
- A comparison that passes when both values are absent: `query.state !== session.state` with no
  check that the session holds a `state` accepts a callback that carries none, in a browser that
  started no flow

**Nonce Validation (OIDC):**
- ID token received without verifying `nonce` claim matches the one sent in the authorization request
- OIDC flow without sending `nonce` parameter in the authentication request
- ID token `nonce` claim not checked, allowing token replay

**Implicit Flow Usage:**
- `response_type=token` in authorization requests (implicit flow -- should be flagged)
- `response_type=id_token token` without code flow fallback
- SPA using implicit flow instead of authorization code flow with PKCE

**Token Storage** — owned by Category 4. If tokens land in `localStorage`, a global, a URL fragment,
or a cookie missing `HttpOnly` / `Secure` / `SameSite`, note the detection and report it there.

**Redirect URI Validation (the registered `redirect_uri`, not a generic redirect):**
- Redirect URI not strictly matched (e.g., prefix matching allows `https://example.com.evil.com`)
- Wildcard redirect URIs: `redirect_uri=https://*.example.com`
- Callback accepting an arbitrary `redirect_uri` value not in the registered set
- `redirect_uri` validated on the client side but not on the authorization server
- Path traversal in redirect URI: `redirect_uri=https://example.com/../evil`
- Redirect URI with different port or path accepted (e.g., `https://example.com:8080`)

**Refresh Token Issues:**
- Refresh token rotation not enforced (same refresh token can be reused indefinitely)
- No refresh token expiration or absolute lifetime
- Refresh tokens not revoked on password change or logout
- Refresh token reuse detection not implemented (compromised token not detected)

**Scope Issues:**
- Requesting more OAuth scopes than necessary (scope inflation)
- Not validating scopes on the resource server (trusting the token without checking scope claims)
- Admin scopes requested by default for all users

**Client Secret Exposure:**
- OAuth `client_secret` included in frontend JavaScript code
- Client secret in mobile application source code (reverse-engineerable)
- Client secret committed to public repository
- Client secret in client-side OAuth configuration

**Automatic Account Linking by Email:**

A federated sign-in proves one thing: this provider says this subject authenticated. The only
identifier a relying party can treat as stable is the issuer and subject together. An email is
an attribute the provider reports, and providers differ on whether they verified it, whether the
user can edit it, and whether a tenant administrator can set it to anything. A sign-in that finds
an existing local account by email and logs the caller into it has accepted that attribute as
proof of ownership. Whoever can make any trusted provider report a victim's address then owns the
victim's account. Answer these in order for every sign-in path that can reach an existing account:

1. **What key binds a provider identity to a local account?** Find the account / identity table
   and the lookup in the callback. The key must include the provider (or issuer) **and** the
   subject. A lookup by subject alone lets one issuer's subject collide with another's; this
   matters most where the issuer is per-tenant or customer-supplied.
2. **Is there a second lookup by email?** Search the callback, the library's sign-in hook, and
   the adapter for a user lookup by email that runs when no identity row matched. Note whether it
   runs for a caller who is not already signed in; linking from a settings page by a signed-in
   user is a different, explicit flow.
3. **Which providers can reach that lookup?** List every configured provider, including ones
   added from environment values or a database. One provider with a weak email assertion is
   enough, however strong the others are.
4. **Does each of those providers assert a verified email, and is the assertion checked?** Quote
   the read of the provider's verified-email signal and the branch on it. A claim that is
   requested, mapped onto the user, or logged, and never branched on, is not checked. A profile
   mapping that sets the verified flag to a constant is not checked.
5. **Is the local account's own email verified?** If accounts can be created with an unverified
   address (password sign-up with no confirmation step), an attacker can create the account first
   and wait; a later, fully verified provider sign-in by the real owner is linked into an account
   the attacker can still enter.
6. **What does the installed library do when the option is absent?** Resolve the library's name,
   installed version (lockfile or the installed package), and the project's configuration before
   concluding anything. An omitted linking option takes the library's default, and the default
   differs between libraries: in one it refuses to link, in another it links under a condition.

Documented behavior to test the project against. These were read from each project's own
documentation on 2026-12-16; treat them as the question to ask of the installed version, and quote
the project's files and installed package, not this list, as evidence:

- Auth.js / NextAuth: linking between providers is off by default. A sign-in whose email belongs
  to a user not linked to that provider is refused (`OAuthAccountNotLinked`).
  `allowDangerousEmailAccountLinking: true` on a provider turns linking by email on for that
  provider. The documentation read does not say the library checks the provider's verified-email
  claim when the flag is on, so establish the check from the project (a `signIn` callback or the
  provider's `profile()` mapping) or from the installed package.
- Better Auth: account linking is **enabled** by default, and by default a same-email sign-in is
  linked only when the provider reports the email as verified. `trustedProviders` links for the
  named providers even when the provider does not confirm verification. `disableImplicitLinking`
  (off by default) refuses the same-email sign-in and leaves linking to a signed-in user. How
  each provider's verified signal is derived is not stated in the documentation read; for a
  custom or generic provider, read where its verified flag is populated.
- django-allauth: `SOCIALACCOUNT_EMAIL_AUTHENTICATION` is `False` by default. Set to `True`,
  globally or per provider with `EMAIL_AUTHENTICATION`, a social login is treated as the local
  account with the matching address. `SOCIALACCOUNT_EMAIL_AUTHENTICATION_AUTO_CONNECT` (`False`
  by default) also attaches the social account to it.
- Supabase Auth: identities with the same email are linked to one user automatically. The
  documentation read does not state whether the incoming identity's email must be verified, and
  the setting lives in the hosted project, so establish it from the project's own configuration.
- Passport, OmniAuth, Authlib, `golang.org/x/oauth2`, and Spring Security's OAuth client do not
  link anything. The verify callback or user-service code in the project decides, so that code is
  the whole answer.
- Provider signals: an OIDC ID token's `email_verified` claim is the standard signal. Google
  issues `email_verified` with the `email` scope. Microsoft Entra documents its `email` claim as
  mutable and not guaranteed correct, and offers a separate optional claim, `xms_edov`, for
  whether the email's domain owner was verified. GitHub's email-list endpoint returns a `verified`
  flag per address; the `email` field on its user endpoint carries no documented verification
  status, so a callback that links on that field alone has not checked verification.

A library or provider not listed here has no known default. Establish its behavior from the
installed version and the project's configuration, or treat it as unknown.

### Actually Vulnerable

**JavaScript/TypeScript (NextAuth, Passport.js):**
- NextAuth custom provider without PKCE: `providers: [{ id: 'custom', ...options }]` missing `checks: ['pkce']`
- Passport OAuth2 callback not validating `state`: `passport.authenticate('oauth2')` without state check
- OAuth callback accepting any `redirect_uri` parameter without validation against the registered allowlist
- Client secret in Next.js client-side code: `process.env.NEXT_PUBLIC_OAUTH_SECRET`

**Python (Django OAuth Toolkit, Authlib):**
- Django OAuth Toolkit with `PKCE_REQUIRED = False` for public clients
- OAuth callback view not verifying `state` parameter from session
- Implicit grant type enabled: `GRANT_TYPES = ['implicit']` in Django OAuth Toolkit settings
- Flask-OAuthlib redirect URI validation using `startswith()` instead of exact match

**Java (Spring Security OAuth2):**
- Spring Security OAuth2 client registration without PKCE: missing `client-authentication-method: none` with code challenge
- `redirect-uri: "{baseUrl}/**"` with wildcard matching
- ID token `nonce` claim not verified in custom OIDC authentication handler
- Client secret in `application.properties` deployed with frontend assets

**Go:**
- `golang.org/x/oauth2` authorization URL without `oauth2.SetAuthURLParam("state", state)`
- Redirect URI validated with `strings.HasPrefix()` instead of exact match

**Ruby (OmniAuth, Doorkeeper):**
- OmniAuth with state checking turned **off**: `provider :oauth2, ..., provider_ignores_state: true`. The option defaults to `false` (state is validated), so its *absence* is the secure configuration and is never the finding — the finding is an explicit `true`, and the fix is to remove the option or get the provider to return `state`
- Doorkeeper with `force_ssl_in_redirect_uri false` in production
- Implicit grant enabled in Doorkeeper: `grant_flows %w[implicit]`

**Automatic account linking (any stack):**

The Finding is a sign-in that reaches an existing local account by email alone, from a provider
whose verified-email assertion is missing or unchecked. Three things must be evidenced: the email
lookup that selects an existing account for a caller who is not signed in; the session or identity
row created for that account; and at least one provider reaching that path whose email is not
established as verified.

- A hand-written callback that runs `findUser({ email: profile.email })` when no identity row
  matched, then creates the identity row and the session, with no read of the provider's
  verified-email signal anywhere on the path.
- The verified-email claim read but not enforced: mapped onto the user record, or compared in a
  branch that only logs.
- `allowDangerousEmailAccountLinking: true` on a provider that does not assert a verified email,
  or with no `signIn` callback or `profile()` check that rejects an unverified one. The explicit
  `true` is an opt-in, so the "omitted is not disabled" rule does not apply to it.
- Better Auth `trustedProviders` naming a provider that does not assert a verified email, or a
  provider mapping that sets the verified flag to a constant.
- `SOCIALACCOUNT_EMAIL_AUTHENTICATION = True` globally, or per provider for one that does not
  assert a verified email.
- A provider-verified sign-in linked into a local account whose own email was never verified,
  where such accounts can be created and used before confirmation. Report at Medium: the attacker
  must create the account before the owner arrives.
- An identity lookup by subject alone where more than one issuer can reach it, or where the issuer
  is supplied per tenant. The email is not involved; the missing issuer in the key is the Finding.

### SAML and Enterprise SSO

SAML is where enterprise deals are won and where the failure mode is worst: a successful attack on
an assertion is a silent, full-identity impersonation of any user at the tenant, including
administrators, with a valid-looking audit trail. The protocol is also unusually easy to implement
*almost* correctly — the happy path passes every manual test while the invariant that makes it
secure is absent, because a valid signature on a document says nothing about which part of the
document it covers.

**The invariant that decides most findings: the data you trust must be the data the signature
covered.** A SAML response is signed XML. An implementation that verifies the signature over one
node and then reads the user's identity out of a *separately parsed* copy of the document has
verified nothing. This is XML Signature Wrapping, and in code it looks completely reasonable.

#### What to Search For

**Signature verification disabled, partial, or absent:**
- Explicit opt-outs: `wantAssertionsSigned: false`, `wantAuthnResponseSigned: false`,
  `wantMessagesSigned: False` (python3-saml `security` block), `validateSignature: false`,
  `signatureValidation` turned off, `Sustainsys` `WantAssertionsSigned = false`.
- **An opt-out says which element need not be signed. It does not yet show that an unsigned
  document is accepted.** Establish from the installed version what the service provider accepts
  with the option set, and quote what was read. Read from the released source of the versions
  named, on 2026-12-16, as the question to ask of the installed version: `@node-saml/node-saml`
  5.0.1 and 5.2.0 with both `wantAssertionsSigned` and `wantAuthnResponseSigned` false still
  verify the assertion's signature when the response carries no valid one; python3-saml 1.16.0
  rejects a response in which neither the message nor the assertion is signed, in strict and
  non-strict mode, and applies `wantAssertionsSigned` and `wantMessagesSigned` only in strict
  mode. Another version is not covered by this reading. The disposition follows what the
  installed version does:
  - it accepts an assertion that no valid signature covers → the Critical signature Finding;
  - it still requires a valid signature over the message or the assertion → Low, reported as a
    relaxed signature requirement, and never described as accepting unsigned assertions;
  - it could not be established → keep the Finding at Critical with Low confidence and
    `needs human verification`, and name the version fact to confirm.
- `ruby-saml` with `settings.idp_cert` / `idp_cert_fingerprint` unset, or `response.is_valid?(true)`
  (soft validation) where the boolean suppresses the error rather than failing the login.
- A verification result that is computed and then not branched on: `const ok = validate(...)` with no
  `if (!ok) return 401`, or a `try/catch` around validation whose `catch` continues the login.
- An IdP certificate read from the incoming response or from a field the request controls rather than
  from configuration — self-signed assertions validate perfectly against their own certificate.
- Fingerprint-only trust with a weak digest (`idp_cert_fingerprint` with SHA-1) and no full cert pin.

**XML Signature Wrapping (the shape to look hardest for):**
- Two parses of the same document: the library or a verification helper is handed the raw
  `SAMLResponse`, and a *second* parser (`xml2js`, `fast-xml-parser`, `lxml`, `Nokogiri`, an XPath
  query, a regex) extracts `NameID`, `AttributeValue`, or the email out of the raw string too.
- Identity read by a document-wide XPath — `//saml:NameID`, `//AttributeValue`, `getElementsByTagName("NameID")[0]`
  — rather than from the node the verification step returned.
- Any hand-rolled assertion parsing at all next to a library that already returns a verified profile.
  The library's `profile` object is the trustworthy source; the raw document is not.

**Assertion conditions not enforced:**
- Audience not checked: `audience: false` in node-saml, a missing `sp_entity_id` / `audience`
  setting, or an `Audience` element read but never compared to the SP's own entity id.
- `Destination` / `Recipient` not compared against the ACS URL actually serving the request.
- Validity window not enforced: `NotBefore` / `NotOnOrAfter` unread, or
  `acceptedClockSkewMs: -1` in node-saml, which **disables expiry checking entirely** rather than
  setting a generous skew. A positive value is a normal, correct configuration.
- A library-wide switch that turns the condition checks off together: python3-saml
  `"strict": False`. In the 1.16.0 source, read on 2026-12-16, the destination, audience, issuer,
  validity-window and subject-confirmation checks all sit behind it. Confirm against the installed
  version, and report it as one conditions Finding.

**Replay:**
- `validateInResponseTo` disabled or left at a mode that never validates, with no other request
  tracking.
- No store of consumed assertion IDs — search for a cache, table, or Redis key keyed on the
  assertion `ID`, and for a library option that keeps one (`rejectReplayedAssertions: true` in
  `@node-saml/node-saml` 5.2.0; the option is absent from 5.0.1, so establish it from the installed
  version), and note the absence explicitly.
- A consumed-assertion store keyed on a value the library does not set for a login response. In
  `@node-saml/node-saml` 5.0.1 and 5.2.0 `profile.ID` is assigned only for a logout request, so a
  store keyed on it after `validatePostResponseAsync` holds an undefined key and rejects nothing.
  Quote where the key comes from before counting the store as a replay defence.
- An in-memory request store on a multi-instance deployment, which is a replay gap in practice;
  report it as Medium with the deployment assumption stated.

**Trust bootstrapping:**
- IdP metadata fetched at runtime over plain HTTP, or from a URL a tenant admin supplies with no
  validation.
- Metadata signature not verified when the metadata is fetched rather than checked in.
- A multi-tenant SP that resolves the IdP certificate by an identifier taken from the assertion
  itself instead of from the tenant the login started for, where the account the assertion then
  signs in is not restricted to the tenant that owns that certificate.

**`RelayState` and downgrade:**
- `RelayState` used directly as a redirect target with no allowlist — the SAML dialect of the same
  bug the `redirect_uri` rules above cover.
- `signatureAlgorithm: "sha1"` / `digestAlgorithm: "sha1"`, or an accepted-algorithm list that
  permits SHA-1 or, worse, leaves the algorithm to the incoming document.

#### Actually Vulnerable
- A Node SP calls `saml.validatePostResponseAsync(body)` and then, for convenience, also does
  `parseStringPromise(Buffer.from(body.SAMLResponse, "base64"))` and reads the email from the second
  parse. An attacker wraps the original signed assertion and adds their own unsigned one; the
  signature still verifies and the email comes from the attacker's copy.
- A service provider whose installed library, with its signature requirements switched off,
  accepts an assertion that no valid signature covers — anyone who can reach the ACS URL can log
  in as anyone. The switch alone is not this Finding; the installed version's behavior with the
  switch set is (see the opt-out rule above).
- `python3-saml` settings with `"strict": False` — a correctly signed assertion is accepted for
  any audience, at any destination and after it has expired.
- `new SAML({ cert: idpCert, audience: false, acceptedClockSkewMs: -1 })` — the assertion is signed,
  but it is accepted for any audience and forever. An assertion captured from a different SP that
  shares the IdP logs the attacker in here.
- An ACS handler with no consumed-assertion store and `validateInResponseTo` off: an assertion
  observed once (in a log, a proxy, a browser history) can be posted again.
- A multi-tenant SP that looks up the signing certificate by the `Issuer` in the incoming response
  and then signs in an account that is not limited to the tenant owning that certificate. An
  attacker registers their own tenant, signs an assertion for a victim's `NameID` with their own
  key, and the SP fetches the attacker's certificate to validate it.
- `res.redirect(req.body.RelayState)` in the ACS handler with no allowlist.

#### NOT Vulnerable
- A library call that returns a verified profile, with every identity attribute read from that
  profile object and nothing read from the raw document. Quote the profile access in the Pass.
- Options simply absent where the installed version's default is safe. Context Check 4 in Category 4
  applies here with force: `@node-saml/node-saml` defaults `wantAssertionsSigned` and
  `wantAuthnResponseSigned` to true and defaults `audience` to the configured `issuer` (released
  source of 5.0.1 and 5.2.0, read 2026-12-16), and option names changed across major versions
  (`cert` became `idpCert` in v5). Read the installed package before calling an absent option a
  disabled one — a v5 config using `idpCert` is correctly configured, not missing a cert. The same
  read shows `validateInResponseTo` defaulting to `never`, so an absent `validateInResponseTo` is
  not replay protection: the replay Pass needs a working consumed-assertion store, an explicit
  validating mode backed by a store every instance shares, or the library's own replay option
  where the installed release has one.
- A multi-tenant SP whose certificate is selected by the tenant in the assertion consumer path or
  in the pending login, with the signed-in account required to belong to that tenant. Comparing
  the verified profile's issuer with the stored entity ID afterwards selects nothing and is not
  the trust-bootstrapping Finding.
- An `audience` set to the SP's entity id, a `Destination` compared against the ACS URL, and a
  positive `acceptedClockSkewMs`.
- IdP certificates checked into configuration or loaded from a secrets manager, pinned per tenant.
- SSO delegated wholesale to a provider that owns the assertion handling (WorkOS, Clerk, Auth0,
  Okta's SDKs, Microsoft Entra libraries) where the application only consumes the provider's own
  session. Name the provider and the call.
- Test fixtures containing sample assertions and self-signed certs under `*.test.*`, `__tests__/`,
  or a `fixtures/` directory — a committed IdP certificate is public key material and is not a
  secret finding.

#### Evidence Chain
- The SP configuration object quoted at file:line, with the specific option and its value — or, for
  an absent option, the installed version's default quoted from `node_modules/` or the version's
  documentation, per the "omitted is not disabled" rule.
- The ACS handler quoted at file:line, and the line where the user's identity is read — stating
  explicitly whether that read comes from the verified profile or from a separate parse of the raw
  document. This sentence is the whole finding for a wrapping report.
- For condition findings: which of audience, recipient/destination, validity window, or replay is
  unenforced, and the absence demonstrated (the setting quoted as disabled, or the check searched
  for across the handler and its helpers and confirmed missing).
- For trust-bootstrapping findings: where the signing certificate comes from, traced to its source —
  config, metadata URL, secrets manager, or the incoming document.
- The impact in one sentence, naming the victim class: any user at this tenant, or any user at any
  tenant, and whether administrators are included.

#### Confidence Scoring
- **HIGH**: signature verification explicitly disabled and the installed version's acceptance of an
  unsigned assertion established; identity read from a separate parse of the
  raw response alongside a verification call; the signing certificate resolved from the incoming
  assertion; `acceptedClockSkewMs: -1` or `audience: false` quoted in config.
- **MEDIUM**: a condition check is absent from the handler but could live in a wrapper or a
  framework filter not resolved in scope; or replay defence is missing but the deployment's
  instance count (and therefore the practical exploitability of an in-memory store) is unknown.
- **LOW**: the SP configuration is assembled at runtime from environment values the scan cannot
  read, or the flow terminates in a provider SDK whose behavior is not in the repository — tag
  `needs human verification` and keep the finding.

### NOT Vulnerable
- Authorization code flow with PKCE (`code_challenge_method=S256`) enforced
- State parameter generated, stored in session, and validated on callback
- Nonce sent in OIDC authentication request and verified in ID token
- Redirect URIs validated with exact string match against a registered allowlist
- Refresh token rotation enabled (new refresh token issued on each use, old one invalidated)
- Scopes minimized to only what the application requires
- Client secrets stored server-side only, never exposed to frontend code
- A **confidential** client that omits PKCE but validates the OIDC `nonce` claim in the ID token
  obtained from the token endpoint, and disregards every token until that check succeeds. Current
  best-current-practice recommends PKCE for confidential clients too, and names the OIDC nonce as
  the one sanctioned alternative — so nonce-with-validation is a Pass, and "it's a backend client"
  on its own is not. Record which of the two you found, quoted. (Nonce does not protect a *public*
  client: an attacker can call the token endpoint with the stolen code directly.)
- Proper client secret management in a secrets manager for confidential clients
- Implicit flow disabled; authorization code flow with PKCE used for SPAs and mobile apps
- `provider_ignores_state` absent from an OmniAuth provider block — the default is `false`, so state
  is being validated
- **Account binding by issuer and subject.** The identity lookup is keyed on provider (or issuer)
  and subject, and a sign-in whose email matches an existing account with no identity row is
  refused or sent to an explicit, signed-in linking flow. Quote the lookup and the refusal.
- **Linking by email with the verified assertion enforced.** The callback reads the provider's
  verified-email signal from a validated token or an authenticated provider response, rejects the
  sign-in or skips the link when it is not true, and the local account it links into has a verified
  email of its own. This is a Pass. Linking by email is not a Finding in itself; the Finding is
  linking on an email nobody verified.
- **A linking option that is absent where the installed version's default protects.** An Auth.js
  / NextAuth config with no `allowDangerousEmailAccountLinking` refuses the cross-provider
  sign-in. A Better Auth config with no `accountLinking` block links only on a provider-verified
  email. A django-allauth settings file with no `SOCIALACCOUNT_EMAIL_AUTHENTICATION` does not
  authenticate by email. Each is a Pass only with the installed version and its default quoted;
  the option's absence is the evidence, so state the files searched for it.
- A single sign-in method and no email-and-password accounts in the same user table: there is no
  second account to link to. State how the provider list was established.
- Linking performed only from an authenticated settings route, for the signed-in user, after a
  fresh provider round trip.

### Severity

Each row is decided by what the files and the stated contracts show. Use the first row that
matches the Finding.

| Condition | Severity |
|---|---|
| **SAML.** The application accepts an identity that no valid signature covers: the verification result is not enforced, the identity is read from a second parse of the raw response, the signing certificate comes from the incoming response, or is resolved by its `Issuer` for an account not limited to that certificate's tenant, or an opt-out under which the installed version accepts an unsigned assertion | Critical |
| **Linking.** An outsider with no account in the application can sign in as an existing user they choose: an email match reaches the account from a provider whose email is unverified or unchecked, by hand-written code or by a library opt-in | Critical |
| **Linking.** An identity lookup by subject alone, where the attacker must first control an issuer the application trusts (a tenant's own issuer) | High |
| **SAML.** A validly signed assertion is accepted outside its audience, its recipient or destination, or its validity window (`audience: false`, `acceptedClockSkewMs: -1`, python3-saml `strict: False`) | High |
| **SAML.** IdP metadata fetched over plain HTTP, or fetched from a tenant-supplied URL with no signature check | High |
| **OAuth.** No PKCE on a public client; a registered `redirect_uri` matched by prefix, by wildcard or not at all; a client secret in code delivered to a browser or a device | High |
| **OAuth.** `state` absent, not validated, switched off (`provider_ignores_state: true`) or compared so that two absent values pass, **and** the same callback attaches the provider identity to the account of a user who is already signed in | High |
| **OAuth.** The same `state` defects on a callback that only signs the caller in | Medium |
| **OAuth.** No PKCE on a confidential client and no verified `nonce` | Medium |
| **OAuth.** Implicit flow; a refresh token that is never rotated, never expires or survives logout or a password change | Medium |
| **Linking.** A provider-verified sign-in linked into a local account whose own email was never verified (the attacker must register first) | Medium |
| **SAML.** No replay defence: no consumed-assertion store and `InResponseTo` not validated, or an in-memory store on a multi-instance deployment | Medium |
| **SAML.** `RelayState` used as a redirect target with no allowlist | Medium |
| **SAML.** A signature-requirement opt-out where the installed version still requires a valid signature over the message or the assertion; SHA-1 for signatures the service provider itself produces; fingerprint-only certificate trust | Low |
| **OAuth.** More scopes requested than the application uses | Low |

A Finding is not raised to Critical because administrators might be among the affected users.
The Critical rows already cover every user; the High and Medium rows state the precondition that
keeps them lower.

### Identity

- **Rule IDs.** `oauth-oidc.no-pkce`, `oauth-oidc.no-pkce-no-nonce`, `oauth-oidc.state-not-validated`,
  `oauth-oidc.state-check-disabled`, `oauth-oidc.implicit-flow`, `oauth-oidc.redirect-uri-matching`,
  `oauth-oidc.refresh-token-lifetime`, `oauth-oidc.scope-inflation`, `oauth-oidc.client-secret-exposed`,
  `oauth-oidc.email-link-unverified-provider`, `oauth-oidc.email-link-library-opt-in`,
  `oauth-oidc.email-link-unverified-local-account`, `oauth-oidc.identity-keyed-on-subject-only`,
  `oauth-oidc.saml-signature-not-enforced`, `oauth-oidc.saml-signature-wrapping`,
  `oauth-oidc.saml-certificate-from-response`, `oauth-oidc.saml-condition-disabled`,
  `oauth-oidc.saml-replay`, `oauth-oidc.saml-relaystate-redirect`, `oauth-oidc.saml-metadata-trust`,
  `oauth-oidc.saml-relaxed-signature-requirement`, `oauth-oidc.saml-weak-algorithm`.
- **A check missing from a flow** (PKCE, `nonce`, `state`) is anchored at the function or route
  that receives the callback and redeems the code, because that is where the unchecked value is
  accepted. The function that builds the authorization request is Evidence, not the anchor. One
  Finding per client per rule ID. On a confidential client, missing PKCE and a missing verified
  `nonce` are one Finding (`oauth-oidc.no-pkce-no-nonce`): neither absence is a defect while the
  other protection is present. A `state` defect in the same callback is a second Finding with its
  own rule ID.
- **A library or provider option** is anchored at the binding that holds the configuration
  (`auth.ts::authOptions`, `saml-acs.ts::saml`, `saml_settings.py::SAML_SETTINGS`). In a file with
  no named binding, such as an OmniAuth initializer block, the anchor is the provider registration
  (`config/initializers/omniauth.rb::provider :oauth2`).
- **Account linking** is anchored at the function that performs the lookup and creates the session.
- **SAML signature wrapping, replay and `RelayState`** are anchored at the assertion consumer
  handler; for an anonymous handler that is the route registration (`saml-acs.ts::POST /saml/acs`).
  They are three Findings with three rule IDs when all three are present.
- **SAML conditions on one configuration object.** Each disabled condition that an attacker can
  use while the others are enforced is its own Finding: `audience: false` and
  `acceptedClockSkewMs: -1` are siblings under `oauth-oidc.saml-condition-disabled`, with the
  option name as the `instance`. One switch that turns several conditions off (`strict: False`) is
  one Finding with no instance. Options that open a hole only together are one Finding, with each
  option quoted in the Evidence.

### Context Check
1. Is PKCE used for public clients (SPAs, mobile apps, CLI tools)?
2. Is the `state` parameter generated, stored in session, and validated on callback?
3. Is the `nonce` claim verified in OIDC ID tokens?
4. For a confidential client without PKCE: is the OIDC `nonce` claim verified in the ID token, with tokens disregarded until it passes?
5. Are redirect URIs strictly validated with exact match against a registered allowlist?
6. Is refresh token rotation enabled with reuse detection?
7. Are OAuth scopes minimized to the least privilege needed?
8. Is the client secret kept server-side only (not in frontend code or mobile apps)?
9. Is implicit flow disabled in favor of authorization code flow with PKCE?
10. (SAML) Is the identity read from the verified profile the library returned, or from a second
    parse of the raw response? Answer this before any other SAML check — it decides the most severe
    finding in the category.
11. (SAML) Are the assertion's audience, recipient/destination, and validity window all enforced,
    and is there a store that would reject a replayed assertion id?
12. (SAML) Where does the IdP signing certificate come from, and on a multi-tenant SP, is it
    resolved from the tenant the login started for rather than from the assertion?
13. (Linking) Is a provider identity bound to a local account by issuer and subject, and is there
    any path that falls back to an email match for a caller who is not signed in?
14. (Linking) Which library performs the linking, which version is installed, and what does that
    version do when the linking option is absent?
15. (Linking) For each provider that can reach the email match: does it assert a verified email,
    and where is that assertion checked?
16. (Linking) Can a local account exist with an unverified email, and can a provider sign-in be
    linked into it?

### Evidence Chain
These are separate checks. Before reporting a Finding, verify each item that applies to it:
1. [ ] Determined if the OAuth client is public (SPA, mobile, CLI) or confidential (server-side)
2. [ ] Checked authorization request for `code_challenge` and `code_challenge_method` parameters (PKCE)
3. [ ] Verified `state` parameter is generated, stored in session, and validated on callback
4. [ ] For a confidential client without PKCE, checked whether the OIDC `nonce` is sent AND verified in the ID token
5. [ ] Verified redirect URI validation uses exact string match against a registered allowlist
6. [ ] Confirmed client secret is not exposed in frontend code or client-side configuration
7. [ ] Checked if refresh token rotation is enabled with reuse detection
8. [ ] For account linking, quoted the identity lookup at file:line and stated its key (issuer and
   subject, subject alone, or email)
9. [ ] For account linking through a library, named the library, the installed version and where
   it was read (lockfile or installed package), the linking option's value at file:line, and for
   an absent option the files searched and that version's default
10. [ ] For account linking, listed every provider that reaches the email match, and for each one
    the verified-email read and the branch on it at file:line — or, when there is none, the scope
    searched (the callback, the sign-in hook, the profile mapping, the adapter) and what would
    have counted
11. [ ] For account linking, stated whether the local account's own email must be verified before
    a provider identity is linked into it, with the sign-up path quoted
12. [ ] For an account-linking Finding, named in one sentence who can take over which accounts:
    anyone who can register the victim's address at the named provider, or anyone who signs up
    locally with it first

### Confidence Scoring
- **HIGH**: Authorization code flow without PKCE for a public client (SPA, mobile app). Or redirect URI validation uses prefix matching instead of exact match. Or `provider_ignores_state: true`. Or client secret exposed in frontend code.
- **HIGH** also: a `state` comparison with no presence check, where the session type or contract shows a session that started no flow holds no `state`.
- **MEDIUM**: State parameter is generated but not validated on callback. Or refresh token rotation is not enforced. Or implicit flow is used but the application is being migrated.
- **MEDIUM (not Low)**: PKCE is absent on a confidential client **and** no verified OIDC `nonce` covers it — best current practice recommends PKCE here too, so this is a real gap, not an exemption.
- **LOW**: PKCE is absent on a confidential client but a `nonce` is sent and its verification could not be traced to a specific line — tag `needs human verification`.
- Account linking:
  - **HIGH**: an email match selects an existing account for a caller who is not signed in, and
    no verified-email check exists on the path for a provider that reaches it. Or an explicit
    opt-in (`allowDangerousEmailAccountLinking: true`, `trustedProviders`,
    `SOCIALACCOUNT_EMAIL_AUTHENTICATION = True`) covers a provider the project's own files or the
    provider's contract show does not verify email. Or an identity lookup by subject alone with a
    per-tenant issuer.
  - **MEDIUM**: the explicit opt-in is quoted, no verified-email check exists in the project, and
    what the provider asserts could not be established. Or the link target is a local account
    with an unverified email.
  - **LOW, tagged `needs human verification`**: the linking library's installed version cannot be
    resolved and the option's default differs across versions; or linking is done by a hosted
    service whose setting is not in the repository; or the provider list is assembled at runtime
    from values the scan cannot read; or the email match is delegated to an imported function the
    scan could not open. Keep the item, name the last point the trace reached, and state the one
    fact a human must confirm. Do not record a Pass on an assumed default, and do not record a
    confident Finding on an assumed absence.
- **Not a Finding**: record a Pass with evidence for each check that ran clean, and a Skip with its reason only where the category has no surface in the project. The clean cases: Authorization code flow with PKCE, state validation, nonce verification. Redirect URIs with exact string match. Client secrets server-side only. Auth managed by a provider (Clerk, Auth0) with secure defaults.

### Files to Check
- `**/auth*`, `**/oauth*`, `**/oidc*`, `**/login*`, `**/callback*`
- `**/providers/**`, `**/strategies/**`
- `**/*next-auth*`, `**/*authOptions*`, `**/[...nextauth]*`
- `**/passport*`, `**/omniauth*`, `**/doorkeeper*`
- `**/saml*`, `**/sso*`, `**/acs*`, `**/*metadata*.xml`, `**/idp*`, `**/sp-metadata*`
- `**/SecurityConfig.java`, `**/application.properties`, `**/application.yml`
- `**/settings.py` (Django OAuth Toolkit config)
- `**/token*`, `**/session*`, `**/cookie*`
- Account linking: `**/auth.ts`, `**/auth.config.*`, `**/*adapter*`, `**/accounts/**`,
  `**/*link*`, `**/models/user*`, `**/models/identity*`, `**/schema.prisma`, the account /
  identity migration, and the lockfile for the auth library's installed version
- Frontend code: `**/store/**`, `**/context/**`, `**/hooks/useAuth*`
