## CATEGORY 50: Timing Attacks
> Type: posture · Groups: — · CWE: CWE-208

### Detection
- Non-constant-time string comparison for secrets, tokens, API keys, or MACs
- Password or HMAC verification using `==`, `===`, `.equals()`, or `!=`
- Token comparison in authentication or authorization middleware
- Signature verification without constant-time comparison functions

### What to Search For

**Node.js/TypeScript:**
- `if (token === expectedToken)` or `if (secret == storedSecret)` for auth tokens, API keys, HMAC digests
- `Buffer.compare()` used for secret comparison (returns early on mismatch)
- Missing `crypto.timingSafeEqual()` in token/HMAC verification code
- Webhook signature verification using `===` instead of `crypto.timingSafeEqual()`
- `string1 === string2` where either value is a secret, token, or hash

**Python:**
- `if token == expected_token:` for secret comparison
- `if hmac_digest == computed_digest:` instead of `hmac.compare_digest()`
- `if password_hash == stored_hash:` instead of using a proper password verification function
- Missing `hmac.compare_digest()` or `secrets.compare_digest()` in authentication code
- Webhook signature verification using `==` instead of `hmac.compare_digest()`

**Go:**
- `if token == expectedToken` or `bytes.Equal(mac1, mac2)` for secret comparison
- `strings.EqualFold()` used for secret comparison (not constant-time)
- Missing `subtle.ConstantTimeCompare()` from `crypto/subtle` package
- HMAC verification using `bytes.Equal()` instead of `hmac.Equal()` or `subtle.ConstantTimeCompare()`
- `reflect.DeepEqual()` used for comparing secret byte slices

**Java:**
- `if (token.equals(expectedToken))` for secret comparison
- `Arrays.equals(mac1, mac2)` for HMAC comparison
- Missing `MessageDigest.isEqual()` in token or digest verification
- `String.compareTo()` or `String.contentEquals()` for secret values
- Webhook signature verification using `.equals()` instead of `MessageDigest.isEqual()`

**Ruby:**
- `if token == expected_token` for secret comparison
- Missing `Rack::Utils.secure_compare()` or `ActiveSupport::SecurityUtils.secure_compare()`
- `Digest::SHA256.hexdigest(a) == Digest::SHA256.hexdigest(b)` instead of `secure_compare`
- Webhook signature verification using `==` instead of `secure_compare`

### Actually Vulnerable
- API key validation: `if (req.headers['x-api-key'] === process.env.API_KEY)` -- timing leak reveals key length and character matches
- HMAC webhook verification: `if (computedSig == receivedSig)` in any language
- Token comparison in auth middleware: `if token == stored_token` in Python
- JWT signature verification implementing custom comparison with `==`
- Go HMAC check: `if bytes.Equal(expectedMAC, messageMAC)` instead of `hmac.Equal()`
- Java API token validation: `if (request.getHeader("Authorization").equals(expectedToken))`
- Password reset token verification using direct string comparison
- CSRF token validation using `===` instead of `crypto.timingSafeEqual()`
- Ruby webhook handler: `if Digest::SHA256.hexdigest(payload) == signature`

### NOT Vulnerable
- Comparisons of non-secret values (user IDs, public identifiers, enum values)
- `crypto.timingSafeEqual(Buffer.from(a), Buffer.from(b))` in Node.js
- `hmac.compare_digest(computed, received)` in Python
- `subtle.ConstantTimeCompare([]byte(a), []byte(b))` in Go
- `MessageDigest.isEqual(a, b)` in Java
- `Rack::Utils.secure_compare(a, b)` in Ruby
- Password verification using bcrypt, scrypt, or argon2 libraries (these are constant-time internally)
- Comparisons where the value being compared is not a secret (e.g., content types, HTTP methods)
- A rate limit on the endpoint does **not** make a variable-time comparison of a secret a Pass. It is still a Finding, reported at Medium confidence (see Confidence Scoring), because the limit lowers how practical the measurement is and does not remove the leak
- Comparisons of values that are already public (e.g., user email lookup before password check)

### Context Check
1. Is the value being compared a secret (token, API key, HMAC, signature, hash)?
2. Is a constant-time comparison function available in the language being used?
3. Could an attacker make repeated requests to measure timing differences?
4. Is the comparison in an authentication, authorization, or signature verification path?
5. Is rate limiting in place that would make timing attacks impractical?

### Evidence Chain
These are separate checks. Before reporting a Finding, verify each item that applies to it:
1. [ ] Confirmed the value being compared is a secret (token, API key, HMAC, signature, hash) — not a public identifier
2. [ ] Verified a non-constant-time comparison operator is used (`===`, `==`, `.equals()`, `bytes.Equal()`)
3. [ ] Confirmed the comparison is in an authentication, authorization, or signature verification code path
4. [ ] Checked whether rate limiting exists on the endpoint and quoted it or the search that found none (a limit lowers confidence to Medium; it does not turn the Finding into a Pass)
5. [ ] Verified no constant-time comparison function is used anywhere in the same flow
6. [ ] Confirmed the attacker can make repeated requests to measure timing differences

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| A variable-time comparison of a secret, on a route or handler that carries a rate limit quoted in the Finding | **Low** |
| A variable-time comparison of a CSRF token or of another value that is issued for one session and discarded with it | **Low** |
| A variable-time comparison of any other secret (an API key, a bearer or service token, a password-reset token, a password hash, an HMAC or a webhook signature), with no rate limit on the path | **Medium** |
| The Low-confidence case: a secret compared by a helper whose body is not in the repository, or a compared value whose source cannot be traced | **Medium**, Low confidence, `needs human verification` |

- No row is High or Critical. A timing difference is measured over many requests and recovers the
  secret a few bits at a time. It is not a direct bypass.
- The rate limit changes two fields. Severity is Low by the first row, and confidence is Medium by
  Confidence Scoring. The Finding stays a Finding.
- What the secret unlocks does not change the tier. Only the three conditions above do.

### Confidence Scoring
- **HIGH**: Secret value (API key, HMAC digest, token, signature) compared using `===`, `==`, `.equals()`, or `bytes.Equal()` in an authentication or signature verification path with no rate limiting.
- **MEDIUM**: Non-constant-time comparison on a secret value, but the endpoint has rate limiting that makes timing attacks impractical. Or the comparison is in a secondary validation path (not the primary auth check).
- **LOW**: A secret is compared, and the files read do not show how: the comparison is made by a helper whose body is outside the repository, or the compared value's source cannot be traced far enough to say whether it is a secret — tag `needs human verification` and name the file or package that would settle it.
- **SKIP** (a Pass with evidence, not a Finding): All secret comparisons use constant-time functions (`crypto.timingSafeEqual`, `hmac.compare_digest`, `subtle.ConstantTimeCompare`, `MessageDigest.isEqual`). Or the values compared are not secrets (user IDs, content types, HTTP methods, event names). Or password verification uses bcrypt, scrypt or argon2 (constant-time internally). Or no custom secret comparison exists (auth delegated to a provider).

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/auth*.ts`, `**/auth*.js`, `**/auth*.py`, `**/auth*.go`, `**/auth*.java`, `**/auth*.rb`
- `**/middleware/**`, `**/verify*`, `**/validate*`
- `**/webhook*`, `**/callback*`, `**/signature*`
- `**/hmac*`, `**/token*`, `**/api-key*`
- `**/crypto*`, `**/security*`
