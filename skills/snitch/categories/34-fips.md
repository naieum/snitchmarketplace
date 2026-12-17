## CATEGORY 34: FIPS 140-3 / Cryptographic Compliance
> Type: compliance · Groups: governance · CWE: CWE-327

> **Cross-reference:** Overlaps with Category 9 (Cryptography). Report at High or Medium confidence here only when there is specific FIPS compliance context (regulated environment, government contract, healthcare, finance). When no such context can be established, keep the item at Low confidence tagged `needs human verification` (see Confidence Scoring) and leave the general crypto weakness to Cat 9.

> **What this category cannot decide:** approved algorithm names do not show that the cryptographic module is FIPS 140-3 validated. Validation belongs to the module build that is deployed and its certificate, which an assessor checks. Never report a codebase as FIPS compliant or validated.

### Detection
- `crypto`, `node:crypto`, `openssl`, `crypto-js`, `forge`, `jose` imports
- TLS/SSL config files, nginx/haproxy configs with cipher suite settings
- `.env` files with `TLS_*`, `SSL_*`, `CIPHER_*` vars
- Files containing `createCipheriv`, `createDecipheriv`, `createHash`

### What to Search For
- Hash function usage: `md5`, `sha1`, `sha-1` in security contexts (signing, auth)
- Cipher names: `RC4`, `DES`, `3DES`, `Blowfish`, `RC2`, `IDEA`
- TLS version strings: `TLSv1`, `TLSv1.1`, `TLSv1.0`, `SSLv3`
- Key size parameters: RSA modulus < 2048, EC curves < 224-bit (secp192r1, prime192v1)
- FIPS mode disabled: `crypto.setFips(false)`, `OPENSSL_NO_FIPS`, absence of `fips: true` in regulated context
- Custom crypto: manual XOR operations, custom PRNG, seed-based random used for tokens or IVs

### Actually Vulnerable

**Severity.** The two lists below are this category's tiers, and they are final: do not apply the
adjustments in `references/standards-table.md` on top of them. Nothing in this category is
Critical. A non-approved algorithm is a compliance gap and a weakness an attacker must still
exploit; it is not by itself unauthenticated compromise. High is kept for the items where a
practical attack on the primitive is known or the check that protects the connection is switched
off. Each item is decided by the algorithm, key size or setting quoted in the Finding. Missing
regulated scope lowers confidence (see Confidence Scoring), not severity.

#### High
- RC4 or single DES used for data encryption
- MD5 or SHA-1 used for digital signatures or password hashing in production
- RSA key < 2048 bits generated or hardcoded
- `Math.random()` used as initialization vector (IV) or for token generation
- `rejectUnauthorized: false` in production TLS client (not gated to dev)

#### Medium
- 3DES, Blowfish or another non-FIPS symmetric cipher not named in the High list (RC2, IDEA) used for data encryption
- TLS 1.0 or 1.1 explicitly permitted in production TLS config
- SHA-1 used for HMAC in authentication contexts
- Elliptic curve < 224-bit (e.g., secp192r1)
- FIPS mode explicitly disabled (`crypto.setFips(false)`) with no compensating control
- SHA-1 where the code does not show whether the use is a security function or a plain checksum (flag with note to confirm context). A use that is shown to be a non-security checksum is NOT Vulnerable, below
- Cipher suites not in NIST-approved list for TLS 1.2

### NOT Vulnerable
- MD5 used only for cache keys or non-security ETags. Say in the Pass that a provider restricted to approved algorithms refuses MD5 at run time, so the call can fail where FIPS mode is enforced: an operational note, not a Finding
- SHA-1 used only for git object IDs or non-security checksums
- TLS 1.0/1.1 configuration in files clearly marked as test-only / local dev
- FIPS-approved algorithms: AES-128-GCM, AES-256-GCM, SHA-256, SHA-384, SHA-512, ECDSA P-256/P-384, RSA-2048+

### Context Check
1. Is this a regulated environment (government, federal contractor, healthcare, finance)?
2. Is the algorithm used for security (auth, signing, encryption) or just checksums/cache keys?
3. Is `rejectUnauthorized: false` or TLS 1.0 gated to dev/test environments only?

### Evidence Chain
- The exact algorithm/cipher/TLS setting quoted at file:line (e.g., `createHash('md5')`, `TLSv1` in `nginx.conf`, `crypto.setFips(false)`)
- Classification of the usage context — security function (signing, auth, encryption, token/IV generation) vs non-security (cache key, checksum) — with the surrounding code that proves it quoted
- FIPS applicability established: the evidence the codebase is in regulated scope (env vars, docs, contract markers, or scope the user stated for the scan). Where none is found, say what was searched; the item is then Low confidence
- Absence of gating shown: the weak setting is not confined to dev/test config (quote the environment guard checked, or its absence)
- Cross-reference note when the same weakness also belongs in Category 9 (general crypto)

### Confidence Scoring
- **High**: non-approved algorithm or disabled FIPS mode at file:line in an unambiguous security context (password hashing, digital signature, production TLS config), with regulated scope established.
- **Medium**: weak algorithm present but the security-vs-checksum context is ambiguous, or the regulated environment is inferred rather than documented.
- **Low**: the algorithm string appears only in comments, tests, or vendored code, or FIPS applicability cannot be established at all — tag `needs human verification`.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/crypto*.{ts,js}`, `**/tls*.{ts,js}`, `**/ssl*.{ts,js}`
- `nginx.conf`, `haproxy.cfg`, `*.pem`, `.env*`
- Any file with `createCipheriv`, `createHash`, `generateKeyPair`
