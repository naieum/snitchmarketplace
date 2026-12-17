## CATEGORY 63: JWT Algorithm & Key Attacks
> Type: posture · Groups: secrets-auth · CWE: CWE-347

> **Owns the JWT algorithm and key class** — `none`, unpinned `algorithms`, HS/RS confusion, `kid`
> and `jku` handling. Category 4 defers here; it keeps weak *secret material* and session config.

### Detection
- JWT libraries: `jsonwebtoken`, `jose`, `jwt-decode`, `pyjwt`, `python-jose`, `jjwt`, `golang-jwt/jwt`, `@fastify/jwt`
- Custom JWT verification code (base64-decoding header, manually checking signature)
- OAuth/OIDC implementations that trust tokens from external IdPs

### What to Search For
- `verify` calls that accept `algorithms: ['none']` or do not pin the `algorithms` option at all
- `decode` used in place of `verify` for anything beyond logging or display
- Verifier that trusts `header.alg` from the token instead of pinning it server-side
- Verifier that selects the signing key by `header.kid` without validating `kid` against an allowlist
- Symmetric HS256 verification where the "secret" is the public RSA/EC key used elsewhere for RS256/ES256 (HS↔RS confusion)
- JWKS fetchers that follow `jku` or `x5u` header URLs from the token itself (attacker-controlled key source)
- Hardcoded, short (<32 bytes), or default HS256 secrets

### Actually Vulnerable
- `jwt.verify(token, key)` with no `algorithms` option in `jsonwebtoken`. What the call accepts depends on the installed release, so read it from the lockfile or manifest before writing the claim (see "Unpinned `algorithms`, by release" below)
- Verifier accepting HS256 while configured with an asymmetric public key
- `kid` used as a file path or DB lookup with no validation (kid injection / path traversal)
- `jku` trusted for key discovery with no host allowlist

### Unpinned `algorithms`, by release

A `verify` call with no `algorithms` option leaves the allowed list to the library. The missing pin
is a Finding in every case below. What the Finding may claim, and its severity and confidence,
follow the installed release.

| Installed `jsonwebtoken` release | What the library does with no `algorithms` | Finding |
|---|---|---|
| Before 9.0.0 | Two published advisories cover this call shape: an unsigned token is accepted when the key is falsy (GHSA-qwph-4952-7xr6), and HS/RS confusion is possible through a key-retrieval function that serves both key kinds (GHSA-hjrf-2m68-5959) | **High**, High confidence. Quote the pin of the release and say which advisory precondition the code meets: a key read from the environment is falsy when the variable is unset |
| 9.0.0 or later | It chooses the allowed list from the key type, rejects an asymmetric key for an HS algorithm, and rejects unsigned tokens unless `none` is listed | **Low**, High confidence. The control the code owns is absent and the library default stands in for it. Do **not** claim that a forged or unsigned token is accepted |
| Not stated by any manifest or lockfile in scope | Unknown | **High**, Low confidence, `needs human verification`. Write the forgery claim as conditional on the release and say which file would settle it |

The same reading applies to other libraries: establish from the installed release whether the
allowed list comes from the token header or from the key, and quote the pin. Releases and
advisories above were checked on 2026-12-16 against the library's README, its v8-to-v9 migration
notes and the two advisory pages.

### NOT Vulnerable
- `algorithms` option pinned to a specific non-`none` algorithm (e.g., `['RS256']`)
- Keys selected by `kid` with an allowlist + strict format check
- Verifier rejects tokens whose `alg` does not match configured expectation
- HS256 used only with a high-entropy secret loaded from env/KMS, never alongside an asymmetric key

### Context Check
1. Is `algorithms` explicitly pinned, and does it exclude `none`?
2. Is the signing algorithm decided by server config, not by `header.alg`?
3. For asymmetric verifiers, is there any path by which HS256 verification could be accepted?
4. How is `kid` resolved — allowlist, or string-concatenated lookup?
5. Are `jku` / `x5u` headers ignored or allowlisted?

### Evidence Chain
- The `verify` call at file:line and the state of its `algorithms` option (absent, unpinned, or including `none`)
- For an absent `algorithms` option: the installed release quoted from the manifest or lockfile at file:line, or a statement that no file in scope gives it
- The reachability-to-impact link: where the verified token is trusted for an authentication or authorization decision
- For HS/RS confusion: the key-material at file:line showing an asymmetric public key handed to a symmetric (HS256) verifier
- For `kid` / `jku` / `x5u` attacks: the key-selection code at file:line showing the header value used without an allowlist or strict format check
- Whether `decode` is used at file:line where `verify` is required (a signature that is never actually checked)

### Severity

A `verify` call with no `algorithms` option is rated by the table under "Unpinned `algorithms`, by
release" and by nothing else. For every other shape, use the first row below that the quoted
evidence meets. These tiers are final: do not apply the adjustments in
`references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| A token is trusted for an authentication or authorization decision with no signature check that an attacker cannot satisfy: `algorithms` includes `none`; `decode` stands where `verify` is needed; the verifier takes the algorithm from the token header; an HS algorithm is verified with an asymmetric public key; a `jku` or `x5u` URL from the token is fetched with no host allowlist | **Critical** |
| The `kid` header is placed in a file path, a query string or a command with no allowlist and no format check | **High** |
| An HS secret that is hardcoded, a known default, or shorter than 32 bytes | **High**. Category 4 owns the Finding when it is selected |
| The algorithm is pinned and a `kid`, `jku` or `x5u` check exists that admits more than the configured keys (a prefix or substring match, a host pattern with a wildcard) | **Medium** |
| The Low-confidence case: the verification configuration is not fully in the repository | The tier of the row the visible code would meet, at Low confidence with `needs human verification` |

- The Critical row needs the trust decision quoted: where the token's claims are used to sign a
  caller in or to authorize a request. A `decode` used only for logging or display is not a
  Finding.
- Do not raise the by-release Low row because the token guards something valuable. On those
  releases the library refuses the forged token, and the Finding is the missing pin.

### Confidence Scoring
- For a verification call with no `algorithms` option, the by-release table above decides the confidence. The tiers below apply to every other shape and never lower a confidence that table gives.
- **High**: `algorithms` includes `none`, a public key is used for HS256 verification, or `algorithms` is absent and a manifest or lockfile in scope states the installed release, on a code path that authenticates requests.
- **Medium**: the algorithm is pinned but `kid` / `jku` handling or secret strength is questionable, or the authentication impact is only partially established.
- **Low**: verification configuration is not fully visible, or `algorithms` is absent and no manifest or lockfile in scope states the installed release — tag `needs human verification`.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/auth*.ts`, `**/middleware/auth*`, `**/jwt*.ts`, `**/verify*.ts`
- Session / token issuance handlers
- OIDC callback handlers

### Reference
- CWE-347: Improper Verification of Cryptographic Signature
- CWE-327: Use of a Broken or Risky Cryptographic Algorithm
- OWASP Top 10:2025 — A07 Identification and Authentication Failures
