## CATEGORY 4: Authentication Issues
> Type: posture · Groups: secrets-auth, quick-core · CWE: CWE-287

> **Owns:** route-level auth coverage, session and cookie configuration, open redirect, where the
> session token is stored, and the integrity of the authentication *flows* — password reset, session
> establishment, the second-factor step, and the signals the login surface leaks about which accounts
> exist. It also owns single use of a one-time code, including two verifications that run at the same
> moment, and whether an account identifier stays one identity from registration through storage to
> lookup and to the screens where people read it. **Does not own:** the JWT algorithm and key-confusion class (Category 63), WebSocket
> connection auth (Category 56), provider-specific misconfiguration (Category 14), mass assignment
> (Category 28), rate limiting on any of these endpoints (Category 7), constant-time comparison of a
> token (Category 50), the configured lifetime value of a token or session (Category 39), or whether
> the organization *requires* MFA as a control (Categories 21 and 35 — this category owns whether the
> code can be made to skip the factor it does implement), or lookalike *package* names (Category 66).
> Report a finding under its owner; a
> duplicate across two categories reads to the user as two problems.

### Detection
- Auth libraries: `jsonwebtoken`, `passport`, `express-session`, `next-auth`, `@clerk/nextjs`, `better-auth`
- JWT usage: `jwt.sign`, `jwt.verify`, `jose` imports
- Session/cookie configuration patterns
- Flow surfaces: a `passwordReset` / `verificationToken` / `recoveryCode` table or model, `otplib`,
  `speakeasy`, `@otplib/*`, `@simplewebauthn/*`, `qrcode` next to an auth module, or any route named
  for reset, forgot, verify, confirm, challenge, enroll, or impersonate
- One-time code verifiers in any language: `otplib`, `speakeasy`, `pyotp`, `django_otp`, `rotp`,
  `devise-two-factor`, `otphp`, `pquerna/otp`, or a call named `verify`, `check`, `validate` or
  `verify_token` that takes a secret and a code
- Account identifiers: a `username`, `handle`, `login`, `slug` or `screen_name` column or field, the
  rule that validates it at registration or rename, and every query that looks an account up by it
- Display names: a `displayName`, `full_name`, `nickname` or profile-name field shown to other users

### What to Search For
- Routes without auth middleware
- JWT signing with weak or hardcoded secrets (the algorithm itself — `none`, `alg` confusion, key mix-ups — is Category 63)
- Insecure cookie settings
- Hardcoded session secrets
- Open redirects: `redirect()`, `res.redirect()` using `returnUrl`, `next`, `redirect_to` query params without allowlist validation

### Actually Vulnerable
- Admin routes with no authentication middleware
- JWT secrets that are short or obvious
- Cookies without secure flag in production
- Session secrets hardcoded as simple strings
- `redirect(req.query.returnUrl)` without validating the URL is same-origin or on an allowlist
- `res.redirect(req.body.next)` after login with no URL validation

### NOT Vulnerable
- Routes with auth middleware applied
- Public routes that should be public
- JWT secrets loaded from environment
- Development-only insecure settings with env checks
- Redirect URLs validated against a same-origin check or explicit allowlist
- Auth provider handling redirects (Clerk, Auth0 handle this internally)

### Authentication Flow Integrity

Route-level auth coverage answers "is this door locked". These checks answer the other half: whether
the *procedures* that mint, upgrade, and recover a session can be walked around. They are the
highest-value checks in this category on generated code, because a model reproduces the happy path of
a reset or a 2FA flow far more reliably than its invariants — the token that must be single-use, the
session id that must change, the second step that must not be skippable.

#### What to Search For

**Password reset and other out-of-band tokens:**
- Token generation using a non-cryptographic source: `Math.random()`, `Date.now()`, a counter, a UUIDv1, `crypto.randomUUID()` used where an unguessable secret is needed is fine, but `uuid` v1/v3/v5 are not random.
- A reset record with no expiry column, or a verification path that reads the token row and never compares an `expiresAt` / `createdAt` against now.
- A token that survives use: no `usedAt` write, no delete, no `where: { usedAt: null }` in the consuming query.
- A token marked used in two steps: an unused token is looked up, then a later statement marks it used without repeating the unused condition and without a check of the affected-row count. Two requests that arrive together both pass the lookup.
- A reset that does not invalidate existing sessions, or that returns a logged-in session directly from the reset link.
- The token echoed somewhere it leaks: in a redirect `Location`, in a page the browser will send as a `Referer`, in a URL that gets logged, or in the response body of the request-reset endpoint (the "return the token for testing" shape that survives into production).
- A reset confirmed against an email address taken from the request rather than from the token record (`where: { email: req.body.email }` next to the token lookup).

**Session establishment and fixation:**
- Login handlers that write user identity onto an existing session without regenerating the identifier: `req.session.userId = user.id` with no `req.session.regenerate(...)` / `session.regenerate()` / `reset_session` / `cycle_csrf_token` nearby.
- Privilege changes (role upgrade, impersonation start/stop, "switch organization") that keep the same session id.
- A session identifier accepted from a query parameter, a request body, or a custom header rather than from the cookie the server set.
- Logout that clears client state without destroying the server-side session record.

**Second-factor enforcement:**
- A login flow that issues the full session cookie *before* the second factor, then relies on a client-side redirect to the challenge page.
- A verify-code endpoint that returns a session on success but where the post-MFA endpoint (or the app's other routes) can be called directly with the pre-MFA cookie — search for a session flag like `mfaPending` / `awaitingTotp` that is written but never read by the authorization middleware.
- An enrollment or "remember this device" path that sets a trust cookie the user controls, or that accepts a device token without binding it to the account.
- Recovery/backup codes that are not single-use, or stored unhashed.
- A factor that can be dropped by omitting the field: `if (req.body.totp) { verify(...) }` — absent field, no verification.

**One-time code replay (authenticator codes and backup codes):**

Two kinds of code reach a second-factor verifier, and they are made single use in different ways.
Decide which kind each verifier handles before judging it.

- A **backup or recovery code** is a stored value. It is single use when the consuming step marks or
  deletes the stored row, and the same statement that marks it also proves it was unused.
- An **authenticator code** is computed from a shared secret and the current time step. Nothing is
  stored per code, so the library call that checks it cannot know that the code was already
  accepted. It is single use only when the verifier records the last accepted time step for that
  account and refuses a code at or before it. The specification for time-based codes requires this:
  a verifier must not accept a code a second time after it has accepted it once.

For each authenticator-code verifier, answer in order:

1. **Which library and version checks the code?** Read the lockfile or the installed package. Do
   not answer from the import name alone; the same package name has had different behavior across
   major versions.
2. **Does the library keep the last accepted step, or does the project?** If the library does, find
   the model, column or store it uses and confirm the project calls the entry point that updates
   it. If the project does, find the read of the stored step, the comparison, and the write.
3. **Is the record per account (or per enrolled device)?** A process-wide cache, or a value kept in
   the caller's session, does not stop the same code being used from another session or instance.
4. **Is the compare and the write one atomic step?** Reading the stored step, verifying, then
   writing the new step in a separate statement lets two requests that arrive together both pass.
   Look for a conditional update whose `WHERE` repeats the comparison and whose affected-row count
   is checked, a row lock held across read and write, a unique insert of (account, step), or an
   atomic set-if-absent in a shared store.
5. **How wide is the acceptance window?** Quote the window, tolerance or drift option. A wider
   window lengthens the time a captured code stays usable; it does not change the answers above.

A limit on the number of attempts answers a different question (how many guesses a caller gets).
It never shows that an accepted code is refused the second time. Category 7 owns the limiter.

The same atomicity question applies to every stored one-time value: backup codes, password-reset
tokens, sign-in links, invitation and verification tokens. A lookup of an unused value followed by
a separate update that marks it used is two steps, and two requests can both complete the first.
A transaction around the two statements does not change this under read-committed isolation
(the PostgreSQL default), because both requests can read the row as unused before either writes.
For another database or isolation level, establish the behavior or record it as not established.
The step is atomic when one
statement both requires the value to be unused and marks it used and its affected-row count is
checked, or when the row is locked across the read and the write.

Documented behavior to test the project against. These were read from each project's own
documentation on 2026-12-16. Use the list to know what to look for. The evidence is the project's
own: the version from its lockfile, and the call in its code (for example a verify call with no
lower-bound argument and no stored step). When the installed package is readable, confirm the
behavior there and quote it. When it is not, say that the behavior was taken from the
documentation for the version the lockfile resolves:

- `otplib` 13: verification keeps no state, and a code can be accepted again while it is inside the
  tolerance. The caller passes `afterTimeStep` (an exclusive lower bound) and stores the `timeStep`
  the result returns. The documentation states that `afterTimeStep` does not prevent two concurrent
  verifications from both passing and tells the caller to use a transaction or a lock. The
  documented default `epochTolerance` is 0. The migration notes show version 12's
  `authenticator.verify` returning a boolean; read the installed version for what else it exposes.
- `speakeasy`: `totp.verify` and `totp.verifyDelta` take no state and document none. Default
  `window` is 0. `verifyDelta` returns a `delta` relative to the time used, not an absolute step.
  The repository describes itself as not maintained.
- `pyotp`: `TOTP.verify()` and `TOTP.verify_and_get_timecode()` are documented as stateless. The
  caller persists the last accepted timecode and rejects one that is less than or equal to it.
  Default `valid_window` is 0.
- `django-otp`: the time-based device records `last_t` on each successful verification and verifies
  only tokens at a higher time step afterwards. Static tokens are removed from the database when
  used. Its throttling of failed attempts is a separate mechanism.
- `rotp`: verification keeps no state. The caller passes `after:` with the stored time of the last
  accepted code; `verify` returns a timestamp on success.
- `devise-two-factor`: the generated migration adds a `consumed_timestep` column and the upgrade
  notes direct callers to `validate_and_consume_otp!` in place of `valid_otp?`. The documentation
  does not state the guarantee in full, so read the installed gem and which method the project
  calls.
- `otphp`: the documentation states the library has no memory and that the application stores the
  last accepted timecode and refuses anything not newer.
- `pquerna/otp`: the documentation does not say whether `totp.Validate` keeps state. Establish it
  from the installed source.

A library not listed here has no known behavior. Establish it from the installed package and its
documentation for that version, or record it as not established.

**Account identifier length and uniqueness (truncation):**

An account identifier passes through three stages, and each stage can apply its own rule: the rule
that accepts it at registration or rename, the form that is stored, and the form that lookup
compares. The defect is a difference between two stages that makes two identifiers that
registration treats as different resolve to one account, or one identifier resolve to more than
one account. Collect, for every identifier used to find an account (username, handle, login name,
email where it is the login key):

- **Registration and rename:** the accepted length range, the character rule, and every transform
  applied before the uniqueness check (trim, case change, normalization, slice). Quote the values;
  do not compare against any fixed number.
- **Storage:** the column type and declared length, the collation, whether a unique constraint or
  index exists and on which expression, and any transform between the uniqueness check and the
  write (`slice`, `substring`, `left`, `truncate`, a cast to a shorter type, an ORM length option,
  a hash or key-derivation input that reads only a prefix).
- **Lookup:** every query that resolves the identifier at login, reset, invitation, mention,
  transfer and admin tools, with the transforms applied to the search value and the comparison the
  database performs (case, padding, accent handling follow the collation).

Then compare the stages pairwise. Differences that matter:

- A value is shortened after the uniqueness check, or at storage, and the shortened form is not
  what was checked.
- The database shortens or pads the value itself, and the application never sees it.
- Uniqueness is decided under one comparison (byte-exact, case-sensitive) and lookup uses another
  (case-folded, padded, accent-insensitive), or the reverse, so that two stored rows match one
  lookup.
- A second write path (rename, import, admin create, single sign-on provisioning) stores a value
  that registration's length or uniqueness rule would have treated differently.

These are places to look. Each becomes a Finding only when the collision or the ambiguous lookup
is shown, as described under Actually Vulnerable.

Documented database behavior to test the project against, read from each database's own
documentation on 2026-12-16. The server version, mode and collation are facts of the deployment:
establish them from migrations, schema files and connection settings in the repository, or record
them as not established:

- MySQL 8.4: the default `sql_mode` includes `STRICT_TRANS_TABLES`, and installers may configure the
  mode. With strict mode on, a value longer than a `CHAR` or `VARCHAR` column is rejected with an
  error. With strict mode off it is truncated to fit and a warning is generated. For `VARCHAR`,
  trailing spaces beyond the column length are truncated with a warning in either mode. Most
  collations have the `PAD SPACE` attribute, under which `'a '` equals `'a'` and a unique index
  rejects values that differ only in trailing spaces; collations based on UCA 9.0.0 and later are
  `NO PAD`.
- PostgreSQL (current): storing an over-length string in `varchar(n)` or `char(n)` raises an error
  unless the excess characters are all spaces, in which case it is truncated. An explicit cast to
  `varchar(n)` truncates an over-length value without an error.
- SQLite: the number in `VARCHAR(n)` is ignored. No length is enforced by the column type.

**Lookalike identifiers (Unicode confusables):**

Two identifiers can be different strings to the database and the same word to a person reading
them. That matters only where a person or an operator uses the identifier to decide whom they are
dealing with. Separate three things before judging:

- An **account identifier** is the unique name the system resolves to an account and shows as that
  account's identity: a username, handle, tenant or organization slug.
- A **display name** is free text a user chooses for presentation. It is usually not unique and
  does not resolve to an account.
- **Unicode support** is the ability to store and show characters outside ASCII. It is a normal
  product feature and is never a Finding on its own.

For each account identifier, collect:

1. The character rule at every write path. Does it admit letters from more than one script, or
   compatibility forms (full-width letters, ligatures, mathematical alphabets), or invisible and
   direction-control characters?
2. The uniqueness key. Is uniqueness decided on the raw string, a case-folded form, a normalized
   form, or a confusable "skeleton" form? Normalization and confusable detection are different
   operations. A normalization call is evidence about composed and compatibility forms only. Do
   not credit it with folding letters of different scripts unless the project's code or tests show
   that it does.
3. The reliance surface. Find where another user or a staff member reads the identifier and acts on
   it: a recipient confirmation, an invitation, a mention, a sharing dialog, a support or admin
   lookup, an email or notification that names the sender.
4. Any compensating control: a restriction to one script or to a fixed repertoire, rejection of
   mixed-script identifiers, a confusable or skeleton comparison at registration and rename, a
   reserved-name list checked on the folded form, or a second unambiguous marker shown beside the
   name (an immutable id, a verified mark, the unique handle beside a display name).

For each display name, find whether any surface presents it **alone** as the identity of the actor
in a decision that carries trust (who sent this request, who is asking for access, which staff
member wrote this). A display name shown beside the unique account identifier is not that.

Lookalike package and dependency names are Category 66. Do not report them here.

**Account enumeration on the auth surface:**
- Distinct responses for "no such user" and "wrong password" on login: different status codes, different messages, different response shapes.
- A registration or request-reset endpoint that says "this email is already registered" or returns 409 vs 200 depending on existence.
- An email-availability or username-check endpoint with no auth and no rate limit that answers existence directly.

**Account takeover via the change-of-address path:**
- An email or phone change that takes effect without verifying the new address, or without re-authenticating the current user.
- A change-email handler that updates the record and leaves existing reset tokens valid for the new address.

#### Actually Vulnerable
- `resetToken = Math.random().toString(36).slice(2)` — the token is guessable, and the reset flow is a direct account-takeover path.
- A `passwordReset` row is looked up by token and the new password is written, with no `expiresAt` comparison and no `usedAt` write: the link in an old email works forever and works twice.
- `req.session.userId = user.id` in the login handler with no `regenerate` call anywhere on the path — an attacker who can set a victim's session cookie before login (a subdomain XSS, a fixation link) holds an authenticated session afterward.
- The login handler sets the full session cookie and returns `{ mfaRequired: true }` for the client to act on; `/api/orders` accepts that cookie without checking the pending flag. The second factor is advisory.
- `POST /login` returns 404 "No account with that email" and 401 "Incorrect password" — any list of emails can be sorted into customers and non-customers.
- `PATCH /me { email }` writes the new address directly and sends no confirmation to either address
  (`authentication.email-change-unverified`, CWE-306).
- **Authenticator code accepted twice** (`authentication.totp-code-replayable`, CWE-294). The
  verifier calls a stateless library check and, on success, issues the session or the step-up with
  no stored time step read or written anywhere on the path. Evidence needs the verify call, the
  installed library version and what that version does about reuse, and a stated search showing
  that this verifier's path neither reads nor writes a step or used-code record. A record that a
  different handler maintains does not protect this one. A rate limiter on the same route does not
  change this. Severity is Medium by default: the attacker needs a code captured inside its window.
  Raise it to High when the quoted code shows the code is the only credential on the path (no
  password or session step before it).
- **Step recorded, but not atomically** (`authentication.totp-single-use-not-atomic`, CWE-367). The
  stored step is read, the code is verified against it, and the new step is written by a separate
  unconditional statement with no lock or transaction that covers the read. Sequential replay is
  blocked; two concurrent submissions of one code both pass. Low by default. Medium when the quoted
  code shows that the accepted code directly unlocks a high-value action (a payment, a credential
  change, an export). An action that is not in scope does not raise the severity.
- **Step recorded in the wrong scope.** The last step or used code is kept in the caller's session,
  in process memory on a multi-instance service, or keyed by something other than the account or
  device. Report under `authentication.totp-code-replayable` and name the scope.
- **Backup code consumed in two steps** (`authentication.backup-code-single-use-not-atomic`,
  CWE-367). An unused code is looked up, then marked used by a later statement that does not repeat
  the unused condition. Low by default, on the same terms as the entry above. A backup code with
  no single-use write at all stays under the existing check above.
- **Stored one-time token consumed in two steps**
  (`authentication.one-time-token-single-use-not-atomic`, CWE-367). A password-reset token, sign-in
  link, invitation or verification token is looked up as unused, then marked used by a later
  statement that does not repeat the unused condition. Sequential reuse is blocked; two concurrent
  submissions of one token both pass. Severity follows what each accepted submission gives. Medium
  when the quoted code shows the token is the only credential on the path and every accepted
  submission issues a session or a grant (a sign-in link, an invitation that adds a member, a
  credit): a second holder of the token gets a session of their own and the intended user's
  request still succeeds. Low when a second accepted submission only repeats the same write (a
  password reset, an email verification). A
  token with no single-use write at all is not this entry: it stays under the reset-token entry
  above. Do not report both for one consuming step.
- **Identifier collision from a stage mismatch** (`authentication.identifier-truncation-collision`,
  CWE-222). The colliding pair is identified by its property: two inputs that the registration or
  rename rule accepts as different, and the stage that makes them one stored or looked-up
  identity. Example shape: the
  rule accepts a longer value than is stored, the uniqueness check runs on the full value, the write
  stores a shortened value, and the column has no unique constraint, so a second account can be
  stored under an existing identifier and every lookup by that identifier is ambiguous. Severity
  follows what a quoted lookup does with the colliding identity. High when a lookup in scope signs
  in, resets, pays, shares with or messages an account chosen by that identifier, so that one
  account can receive what was meant for the other. Medium when the collision is stored and no
  lookup in scope acts on it.
- **Lookalike account identifier** (`authentication.confusable-account-identifier`, CWE-1007). All
  three are evidenced: the character rule admits a lookalike of another account's identifier; the
  uniqueness key treats the two as different accounts; and a quoted surface has a person rely on
  the identifier to choose or trust an account. No compensating control was found in a stated
  search scope. Medium by default.
- **Display name presented alone as identity**
  (`authentication.confusable-display-name-as-identity`, CWE-1007). A quoted surface shows only the
  free-text display name as the actor in a trust decision, with no unique identifier or other
  unambiguous marker beside it. Low by default, Medium when staff or security notices are imitated.

#### NOT Vulnerable
- Tokens from `crypto.randomBytes(32)`, `crypto.getRandomValues`, `secrets.token_urlsafe`, or `SecureRandom.urlsafe_base64`, stored hashed, compared with an expiry condition in the query.
- Flows delegated to an auth provider that owns the invariant: Clerk, Auth0, Supabase Auth, Better Auth, Django's `PasswordResetTokenGenerator`, Rails' `generates_token_for` and `reset_session`, Laravel's broker. Name the provider and the specific call in the Pass — the invariant is theirs, not missing.
- Framework session middleware that regenerates by default on login when the framework's own login helper is used (`request.session.cycle_key()` inside Django's `login()`, Devise's `bypass_sign_in`/`sign_in`, `passport`'s `req.logIn` with `keepSessionInfo` left at its default false). Quote the helper call; this is the common false positive.
- Uniform login responses (same status, same message, same shape) — these are the control, not a finding.
- A registration endpoint that reveals existence *by design* on a product where accounts are public (a social handle check), where the code or config says so.
- Test fixtures, seed scripts, and local dev helpers.
- **Stored one-time token made single use.** One statement both requires the token to be unused
  (and unexpired) and marks it used, and its affected-row count is checked before the password is
  written or the session is issued. A row lock across the read and the write is the same control.
- **A reset or verification token stored as issued, not hashed, is not a Finding of this category
  on its own.** Mention it as an observation inside the Finding or Pass for that flow. Hashed
  storage is part of the Pass shape above; its absence does not create a second Finding here.
- **Authenticator code made single use.** A Pass names all of these with source locations: the
  library and installed version; where the last accepted step is stored and that it is per account
  or per device; the comparison that refuses a step at or before the stored one; and the atomic
  mechanism (a conditional update with its affected-row count checked, a row lock across read and
  write, a unique insert, or an atomic set-if-absent). When a library owns the record, quote the
  project's call to the entry point that updates it and the model or migration that holds it, and
  say whether the library's behavior under concurrent calls was read from the installed source or
  was not established.
- **Backup code made single use.** One statement both requires the code to be unused and marks it
  used (a conditional update or a delete whose affected-row count is checked), or the row is locked
  across the read and the write. A backup-code path needs no time-step record; do not ask for one.
- A verifier with no rate limiter in the scanned file is not a replay Finding. The limiter is a
  separate check under Category 7.
- A wide acceptance window alone is not a replay Finding when the step record and atomic update are
  present. Report the window only when it is set far beyond what clock drift needs, as an
  observation in the Pass.
- **Identifier stages agree.** A Pass quotes the accepted length and character rule, the column
  length and its unique constraint, and each lookup, and states that the same canonical form is
  used at all three (one shared function is the strongest evidence). A stage that *rejects* an
  over-length value (a validation error, or a database error under the mode and type the project
  configures) is agreement, not a collision.
- A length difference between stages with no collision shown is not this Finding. If the longer
  value is refused with an error, the result is a failed request. Say so in the Pass.
- A uniqueness check done only by a prior read, with no unique constraint, lets two requests that
  arrive together store the same identifier. With no stage mismatch that is a concurrency defect,
  and Category 48 owns it. It may be cited as supporting evidence for a stage-mismatch Finding; it
  is not a second Finding here.
- An identifier with a stage that is not in the scanned scope (no write path for it, or no schema)
  is a Skip for this check on that identifier. Name the missing stage.
- Truncation of a field that is not used to find or distinguish an account (a biography, a display
  name, a label) is not this Finding.
- **Unicode in identifiers or names is not a Finding by itself.** Record it as a Pass, or as not
  applicable, in these cases: the account identifier is limited to a repertoire with no cross-script
  lookalikes (quote the rule); the project compares a confusable or skeleton form at every write
  path (quote the call and the unique key); the identifier is never shown to or chosen by another
  person; or the name is a display name and each surface that shows it also shows the unique
  account identifier.
- Lookalikes inside one script and case (`rn` and `m`, `l` and `1`) in an ASCII identifier are a
  typography matter. Do not report them under this check.

#### Severity

Each tier below is decided by a condition that is quoted in the Finding. An entry under Actually
Vulnerable that states its own severity keeps it. Use the rule ID in the first column. A flow
defect that is not listed here takes its severity from `references/standards-table.md`.

| Rule ID | Defect | Severity and the condition that decides it |
|---|---|---|
| `authentication.reset-token-guessable` | A reset token or sign-in token from a non-cryptographic source | **Critical** when the consuming handler accepts the token alone and then sets a password or issues a session: no current password and no signed-in session is required. **High** when the consuming handler also requires a second secret that the attacker does not hold. |
| `authentication.reset-token-no-expiry-no-single-use` | The consuming step does not enforce expiry, single use, or both | **High** when no expiry comparison exists, with or without a single-use write: a token from any earlier message stays usable. **Medium** when expiry is enforced and only the single-use write is missing: reuse is limited to the lifetime. |
| `authentication.reset-token-disclosed` | The token is returned in the response to the request-reset call, or the reset is confirmed against an email address taken from the request | **Critical**: the caller needs no access to the mailbox. A token that leaks only through a `Referer` header or a logged URL is **Medium**. |
| `authentication.reset-sessions-not-invalidated` | A completed reset leaves the account's existing sessions valid | **Low**: it matters only after a session was already stolen. |
| `authentication.session-not-regenerated-on-login` | Identity written onto an existing session with no new session identifier | **Medium** when the only carrier of the session identifier is a cookie the server sets, so the attacker first needs a separate way to plant a cookie in the victim's browser. **High** when quoted code accepts the session identifier from a URL, a request body or a request header. |
| `authentication.mfa-pending-flag-never-enforced` | The full session is issued before the second factor, and the routes behind the session check do not read the pending state | **High**: the password alone reaches those routes. The same tier applies to a factor that is skipped when its field is omitted. |
| `authentication.second-factor-not-enforced` | An alternative sign-in method (social or OAuth sign-in, magic link, emailed code, passkey) issues a full session without the second-factor challenge that the credential sign-in applies | **High**: an account that enrolled a second factor is reached through the method that skips it. |
| `authentication.unverified-identity-header` | Identity is taken from a request header, and nothing in the repository shows that a trusted proxy sets the header or strips the caller's copy | **Critical** when the header selects the account or the role: the caller writes the identity. The same tier at Low confidence with `needs human verification` when a proxy is named and its configuration is not in the repository. |
| `authentication.email-change-unverified` | An email or phone change takes effect without confirmation from the new address, or without re-authenticating the caller | **High** when neither control exists and the address is the one used to sign in or to receive a reset: a session held for a moment becomes a lasting takeover. **Medium** when one of the two controls is present. The handler needs a session by definition, so the signed-in caller does not lower either tier. |
| `authentication.account-enumeration` | The response differs for an existing and an unknown account | **Medium** on a sign-in, request-reset or registration route that needs no session. **Low** when the caller must already be signed in. |

**Counting.** One consuming step that lacks both the expiry comparison and the single-use write is
one Finding that names both. They are two missing conditions of one query and one rule. Enumeration
is counted per route: a sign-in route and a request-reset route that both disclose existence are
two Findings, one at each anchor. A missing session invalidation is its own rule and is a separate
Finding from the expiry and single-use Finding, even at the same anchor. A change-of-address
handler that lacks both the confirmation and the re-authentication is one Finding that names
both: they are two conditions of one check and one write. Reset tokens left valid after the
change are named in that Finding and are not a second one; when the change itself is confirmed
and re-authenticated, leftover reset tokens are reported under the same rule ID at Medium. An
enumeration Finding on the same handler is a separate Finding, because it is a different rule.

#### Evidence Chain
- The flow's entry point and its consuming step, both quoted at file:line — for a reset, the generate call and the verify/consume query; for fixation, the login handler and the session write; for MFA, the place the session is issued and the place the pending flag is (or is not) read.
- The specific invariant checked and found absent, named: unguessable source, expiry comparison, single-use write, session regeneration, pending-factor check, uniform response. "Weak reset flow" without naming which invariant is missing is not a finding.
- For provider-delegated flows, the provider call that owns the invariant, quoted — this is what turns the surface into a Pass rather than a gap.
- The concrete takeover path in one sentence: what the attacker holds at the start, what they hold at the end.
- For a one-time code check: which kind of code the verifier handles; the verify call at file:line;
  the library version and the file it was read from (lockfile or installed package); the read, the
  comparison and the write of the stored step or used mark, each at file:line, or a statement that
  none exists.
- For a stage-mismatch check: the three stages quoted (accepting rule, column definition and
  constraint, lookup query), the transform that differs, and the colliding pair described by its
  property ("two accepted values that share the stored prefix"). Do not include a ready-made value.
- For a lookalike check: the character rule, the uniqueness key, and the reliance surface, each at
  file:line.
- **An absence is a claim and needs a scope.** "No step store", "no unique constraint", "no
  confusable check" and "no surface shows the name alone" are each stated with what was searched
  (the terms, the directories, the schema and migration files) and what would have satisfied the
  search. An absence asserted from the handler file alone is not established.

#### Confidence Scoring
- **High**: the invariant's absence is provable in the quoted code — a non-crypto token source, a consume query with no expiry or single-use condition, a login handler whose whole path contains no regeneration, a pending-MFA flag written and never read anywhere in the repo.
- **Medium**: the invariant is absent from the handler but could live in a framework helper, an ORM hook, or middleware not resolved in scope — name which layer was not reachable.
- **Low**: the flow crosses into a provider or service whose behavior is not in the repository, or the enumeration difference could not be confirmed to be caller-visible — tag `needs human verification`.
- **One-time code replay.** High: the verify call, the installed version and the empty search for a
  step store are all in evidence, or the non-atomic read, verify and write are quoted in order.
  Medium: the handler shows no step record but a wrapper, ORM hook or library model that could hold
  one was found and not fully read. Low with `needs human verification`: the verifier is a helper
  or service whose source is not in scope; the library version cannot be established and the
  answer depends on it; or the step is recorded but whether the update is atomic depends on
  database or driver behavior the repository does not settle. Report these as
  `authentication.totp-code-replayable` at Low confidence with the tag, name the last point that
  could be traced, and say what would settle it. Record what the caller passes to the helper and
  whether the caller itself stores a step, as observations. Do not Pass, and do not raise
  confidence, on the helper's name or its signature. High also requires the library version to
  come from the project's lockfile or installed package; a version taken from anywhere else caps
  confidence at Medium.
- **Identifier stage mismatch.** High: the differing transform and the missing or differently keyed
  constraint are both quoted from the repository. Medium: the application-side mismatch is quoted
  but one write path or lookup was not read. Low with `needs human verification`: the collision
  depends on a server mode, collation or column definition that is not in the repository (a managed
  database, migrations kept elsewhere), or on ORM or driver truncation behavior that could not be
  read for the installed version.
- **Lookalike identifiers.** High: rule, uniqueness key and reliance surface are all quoted and the
  search for a compensating control is stated. A label or message text built in the scanned code
  counts as a quoted surface. Medium: the rule and key are quoted and the scanned code returns
  only raw fields whose rendering lives in another repository. An internal id carried in the same
  response is not a marker shown to the person. Low with
  `needs human verification`: no rendering surface is in scope, or the comparison is delegated to a
  helper or provider whose source is not in scope.

### Context Check
1. Is middleware applied at router level?
2. Should this route be public?
3. Is insecure setting guarded by environment check?
4. **An omitted option is not a disabled option.** Before reporting a missing auth, session, password
   or cookie setting, confirm the library's default in the *installed* package — read
   `node_modules/<pkg>/` or the version's docs, not your recollection. Modern auth libraries ship
   safe defaults (password length floors, session expiry, `httpOnly` / `sameSite` cookies), so a
   config object that simply doesn't mention a setting is usually inheriting a sound value, not
   turning it off. The finding is an option **explicitly set** to a weak value, or a default you
   verified is genuinely unsafe — quote the default you found and where you found it. Reporting
   every unset option produces a wall of false positives on a correctly configured app.
5. Where is the session token stored? A token or role written to `localStorage` / `sessionStorage` is
   readable and writable by any script on the origin — client-writable authorization state is a
   privilege-escalation primitive regardless of how well the token itself was issued. (Cat 14 owns
   provider specifics; the storage location is in scope here.)
6. For any flow finding, has the invariant been delegated rather than dropped? Auth providers and
   mature framework helpers own reset-token generation, session regeneration, and factor sequencing.
   Search for the provider call on the path before concluding the check is missing — a delegated
   invariant is a Pass with the call named, and reporting it is the most expensive false positive in
   this category because it tells a team their correct integration is broken.
7. Is the difference actually observable to the caller? An enumeration finding needs the two
   responses to differ in something the client receives — status, body, shape, or a redirect target.
   A difference in server-side logging or in an internal branch that converges on the same response
   is not a leak. Quote both response paths.
8. For a one-time code, which kind is it, and who keeps the record of use? A backup code is a stored
   row; an authenticator code needs a stored last step. Establish what the installed library
   version does from the lockfile and the package, not from memory, and never treat a rate limiter
   as the record of use.
9. For an account identifier, do registration, storage and lookup apply the same length, case,
   padding and normalization? Read the schema or migration that defines the column and its
   constraint. A mismatch is a Finding only with a collision or an ambiguous lookup shown; a
   mismatch that ends in a rejected request is not.
10. For a non-ASCII name, is it an account identifier or a display name, and does anyone rely on it
    to decide whom they are dealing with? Accepting Unicode is not the defect. Package-name
    lookalikes belong to Category 66.

### Evidence Chain
- The route handler, session/cookie config, or redirect handler quoted at file:line
- For missing-auth findings: the absence demonstrated — the router/middleware registration checked (route level AND router/app level) and quoted or confirmed absent
- The reachability/impact link: what the unprotected route or weak config exposes (admin action, account takeover via open redirect, session forgery)
- For weak secrets/insecure settings: the config value quoted and any environment guard checked and found absent
- Why the route is judged non-public (path name, handler behavior, data accessed)

### Confidence Scoring
- **High** — sensitive route or config with the weakness unambiguous in code (e.g. admin route with middleware confirmed absent at both route and router level; a literal short session secret; `res.redirect(req.query.next)` with no allowlist)
- **Medium** — pattern present but protection could exist elsewhere not fully confirmed (e.g. possible platform-level middleware, framework defaults, or an env guard whose deployment value is unknown)
- **Low** — cannot determine whether the route is intentionally public or whether auth is applied via an untraceable mechanism (custom decorator, infra proxy) → tag `needs human verification`

### Files to Check
- `middleware.ts`, `**/auth/**`, `**/session/**`
- `pages/api/**`, `app/api/**`, `**/routes/**`
- JWT and session configuration files
- Reset and recovery flows: `**/reset*`, `**/forgot*`, `**/recover*`, `**/verify*`, `**/confirm*`
- Second-factor flows: `**/mfa/**`, `**/2fa/**`, `**/totp*`, `**/otp*`, `**/challenge*`, `**/enroll*`
- Login, logout, registration and impersonation handlers, plus any "switch account / switch org" route
- The schema or migrations defining the token tables (`passwordReset`, `verificationToken`,
  `recoveryCode`) — the missing `expiresAt` or `usedAt` column is visible there first
- The lockfile and the installed one-time-code package, for the version that decides library behavior
- The user or account model and its migrations: the identifier column's type, length, collation and
  unique constraint, and any last-step or used-code column
- Registration, rename, import and provisioning handlers, and the shared function (if any) that puts
  an identifier into canonical form
- Surfaces that show an account to another person: recipient lookup, invitations, mentions, member
  lists, sharing dialogs, notification and email templates, admin and support tools
