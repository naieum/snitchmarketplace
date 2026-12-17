## CATEGORY 9: Cryptography
> Type: posture · Groups: — · CWE: CWE-327

### Detection
- Crypto libraries: `crypto`, `bcrypt`, `argon2`, `scrypt`, `jose`
- Hashing functions: `createHash`, `md5`, `sha1`, and **`sha256`/`sha512` — do not skip the SHA-2 family at detection.** Whether a SHA-2 hash is a finding depends on what is being hashed, which you cannot know without matching it first
- Encryption patterns: `createCipheriv`, `encrypt`, `decrypt`
- Decryption of a value that arrives from outside: `createDecipheriv` and its equivalents in other stacks (`Cipher.getInstance` with `Cipher.DECRYPT_MODE`, `Cipher(...).decryptor()`, `openssl_decrypt`, `cipher.NewCBCDecrypter`), with the mode named in the algorithm string or the mode object
- Padding removal and its failure signal: the `final()` / `doFinal()` / `finalize()` call, an unpadder, `BadPaddingException`, a "bad decrypt" or "invalid padding" error, and the `catch` / `except` that receives it

### What to Search For
- MD5/SHA1 for password hashing
- Math.random for security tokens
- Hardcoded encryption keys
- Weak cipher modes

**Padding oracles.** A padding oracle needs three things at once. Check each one; none is enough
alone.

1. **Padding-sensitive decryption.** A block mode that removes padding on decrypt, for example CBC
   with PKCS#7. Stream and counter modes have no padding to check. Where padding removal is a
   library default (auto padding), read whether the code turns it off.
2. **Ciphertext the caller controls, not authenticated before decryption.** Trace the ciphertext to
   its source: a cookie, query parameter, header, request body, or a message from another party.
   Then read the order of operations. Authentication that runs first and stops the request (a MAC
   over the IV and ciphertext, compared in constant time, or an AEAD mode whose tag check fails
   before any plaintext is released) closes the oracle. A MAC computed over the plaintext and
   checked after decryption does not, because padding is removed first.
3. **A failure the caller can tell apart.** Follow the padding error from the decrypt call to the
   response. Look for a different status code, error code or body for a padding failure than for
   the failures that come after a successful decrypt (parse error, unknown record, expired value),
   an error message passed through to the response, or work that runs only after padding succeeds
   and takes observable time (a database lookup, a remote call).

Cipher choice alone is not evidence. CBC that verifies a MAC first is a standard construction, and
CBC over ciphertext no caller can supply has no oracle.

**Anchor and rule ID.** Use `crypto.padding-oracle`. Anchor it on the function that sends the
responses a caller can tell apart, which is normally the request handler. That pair of responses is
the deciding statement. Do not anchor on a decrypt helper the handler calls: one helper can serve a
handler that is an oracle and a handler that is not. Quote the helper's decrypt call in the
Evidence. A Low-confidence entry for an unresolved case uses the same rule ID and the same choice
of anchor. One handler is one Finding, however many decrypt calls or failure branches it has.

### Actually Vulnerable
- Weak hashes for password storage
- Predictable random for security purposes
- Encryption keys in source code
- ECB mode or deprecated ciphers
- Padding oracle: caller-supplied ciphertext reaches padding-sensitive decryption with no authentication before it, and the handler answers a padding failure differently from a later failure (status, error code, body or message). The same oracle that reads a value can also be used to build one the server accepts. CWE-203, with CWE-649 for the missing integrity check

### NOT Vulnerable
- MD5/SHA1 for checksums only
- Secure random functions for tokens
- bcrypt/argon2/scrypt for passwords
- Keys from environment variables
- SHA-256, SHA-384, SHA-512 over a **high-entropy** value — a checksum, content address, HMAC, signature, or the digest of a randomly generated API key / session token / reset token (>=128 bits from a CSPRNG). The value is unguessable, so no work factor is needed and a bare digest is correct, standard design
- CBC decryption that runs only after a MAC over the IV and ciphertext verifies in constant time, with one response for every failure. Quote the comparison, the early exit and the decrypt call in that order
- An AEAD mode (GCM, ChaCha20-Poly1305) where the tag is set before finalisation and a tag failure releases no plaintext
- Padding-sensitive decryption of ciphertext no caller can supply or alter, for example a value the server wrote and reads back from its own store with no request-controlled path into it. There is no oracle to query; a missing integrity check on stored data is a separate question and not this Finding

**Strength of primitive is not fitness for purpose.** SHA-2 is a strong *digest* and an unfit
*password KDF*; both statements are true at once. The discriminator is **the entropy of the input**,
never the strength of the hash:

| Input being hashed | Disposition |
|---|---|
| Random secret from a CSPRNG (API key, session/reset token) | **Pass** — bare SHA-2 digest is correct |
| Checksum, content address, HMAC, signature | **Pass** |
| A user-chosen password, passphrase, or PIN | **Finding, High** — CWE-916 (+ CWE-759 when unsalted). Single-pass fast hash on a guessable secret, whatever the algorithm |
| A **presented** credential hashed to look up or compare with a stored digest | Classify by the entropy of the value that was *stored*, traced to where it was minted, not by the parameter in front of you. **Pass** when the stored value is a random secret. **Finding, High** under the row above when the stored value is a password, passphrase or PIN |

Trace the hashed value to its source before deciding — two calls to the same hash function on the
same line of code get opposite dispositions purely from where their input came from.

**On a verification path, trace to the mint site, not to the parameter.** A lookup function hashes
whatever the caller presented, so that argument is attacker-controlled and low-entropy *by
construction* — an attacker can present anything. Judging it as "input" grades every credential
check as a password-hashing finding. The question is what the digest it is compared against was
minted from: find where the stored value is created (usually a sibling function writing the same
table) and classify from there. If the mint site is outside the scan scope, say so and drop to
Medium confidence rather than assuming either way.

**Counting a fast password hash** (`crypto.password-fast-hash`). Count per function, as
`references/finding-identity.md` does: the function that mints the stored digest (sign-up,
password change, reset) is one Finding, and each function that recomputes the same fast hash to
verify a password is another, at its own anchor. They share one rule ID, and each names the other
in its Evidence. One migration fixes them together; they are still separate call sites that must
change. Do not fold the verification function into the mint site's Finding.

### Context Check
1. Is the weak hash used for password storage or non-security purposes (checksums)?
2. Is Math.random used for security tokens or UI randomization?
3. Are encryption keys loaded from environment or hardcoded?
4. For each decrypt call: where does the ciphertext come from, and can a caller supply or alter it?
5. Is the ciphertext authenticated before decryption, and does a failed check stop the request before the decrypt call runs?
6. What does the caller receive for a padding failure, and what for the next failure after it? Are they the same status, body and code path?

### Evidence Chain
- Quote the weak-crypto call site file:line (e.g. `createHash('md5')`, `Math.random()`, `createCipheriv` with ECB/deprecated cipher, or the hardcoded key literal)
- Show what the primitive protects: link the hash/random/cipher output to its downstream use (password storage, session/reset token, encrypted data at rest)
- For hardcoded keys: quote the key literal in source and confirm it is not a placeholder or test fixture
- For weak hashes/random: state why the use is security-relevant (not a checksum, cache key, or UI randomization)
- Note the absence of a strong alternative on the same path (no bcrypt/argon2/scrypt wrapping, no `crypto.randomBytes` fallback)
- For a padding-oracle Finding, each at file:line: the decrypt call with its mode and padding setting; the trace of the ciphertext back to a caller-controlled source; the absence of authentication before the decrypt call, stated with the scope searched (the decrypt function, its callers up to the handler, and any middleware on the route); the two distinguishable outcomes quoted side by side, the padding-failure branch and the later-failure branch, each with the response it sends
- For a padding-oracle Pass: the control that closes it, quoted in execution order (verification, early exit, decrypt), or the trace showing no caller can supply the ciphertext. "Uses CBC with an HMAC" is not Pass evidence until the order and the comparison are quoted

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| A single-pass or fast hash (MD5, SHA-1, the SHA-2 family, with or without a salt) over a user-chosen password, passphrase or PIN, at the mint site or at a verification site | **High** |
| A non-cryptographic random source (`Math.random`, `random.random`, `rand()`) produces a value that authenticates a caller: a session identifier, a reset or verification token, an API key, a one-time code | **High** |
| A non-cryptographic random source produces any other security value: an anti-forgery token, a nonce, an IV, a salt, an unguessable file or object name | **Medium** |
| An encryption or signing key written as a literal in a tracked source file | **High** |
| A padding oracle where the handler uses the decrypted plaintext to identify the caller, to authorize a request or to restore session, cart or order state, or where the plaintext holds a credential | **High** |
| Any other padding oracle | **Medium** |
| ECB mode, or a deprecated cipher (DES, 3DES, RC4), used to encrypt application data | **Medium** |

- The algorithm name does not change the tier of a password-hash Finding: unsalted MD5 and salted
  SHA-512 over a password are both High.
- A padding-oracle entry at Low confidence is reported as unknown and keeps
  `needs human verification`. It takes the tier its plaintext would meet in the rows above.
- A weak hash used only for a checksum, and a weak random source used only for display, are
  Passes under NOT Vulnerable, not lower tiers.

### Confidence Scoring
- **High**: Weak primitive with unambiguous security use — MD5/SHA1 hashing a password before storage, Math.random generating a session/reset token, a real encryption key string committed in source, or ECB mode encrypting sensitive data.
- **Medium**: Weak primitive present but its purpose is only partially clear from context — the hashed or encrypted value's downstream use can't be fully confirmed, or the key literal might be a test/dev placeholder.
- **Low**: Crypto library usage detected but the data being protected and the code path are un-traceable from the audited files — tag `needs human verification`.
- **Padding oracle — High**: all three conditions quoted from code, including both distinguishable responses.
- **Padding oracle — Medium**: conditions 1 and 2 are quoted and the only evidenced difference is costly work a caller could time (a database lookup, a remote call, a key derivation) that runs after padding succeeds and before the next failure exit, with no distinct status or body. An in-memory parse is not such work.
- **Padding oracle — Low, `needs human verification`**: caller-supplied, unauthenticated ciphertext reaches padding-sensitive decryption, but every failure visibly produces one identical response and no later work is evident; or the decrypt call or its error handling is in a dependency or service the scan could not open; or the library's failure behaviour for this mode could not be established from the code or its documentation. Record what was read and what a person must check (measured response timing for padding failures against other failures; the unopened handler). Report it as unknown. It is not a confirmed Finding and not a Pass. Recommending authenticated encryption in the note is correct.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- Do not rely on filename globs alone here — credential handling routinely lives in files named for
  the *domain* (`accounts`, `users`, `session`, `signup`, `members`) rather than for crypto. The
  Detection greps above are the reliable path; treat the globs below as a starting set, not a scope
- `**/auth*.ts`, `**/crypto*.ts`, `**/hash*.ts`
- `**/token*.ts`, `**/password*.ts`
- Request handlers and middleware that read an encrypted cookie, state parameter, token or message, and the error handler that shapes their failure responses
- Encryption and key management utilities
