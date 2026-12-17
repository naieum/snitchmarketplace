## CATEGORY 48: Race Conditions & Concurrency
> Type: posture · Groups: — · CWE: CWE-362

### Detection
- Non-atomic read-modify-write patterns (check-then-act)
- Module-level mutable state written during request handling (see Cross-Request State Contamination below)
- Missing database transactions around multi-step operations
- TOCTOU (time-of-check-time-of-use) in file operations
- Double-submit patterns in payment or order flows
- Missing optimistic locking or row-level locks
- Shared mutable state accessed from multiple threads or goroutines

### What to Search For

**Node.js/TypeScript:**
- Async check-then-act: `if (await getBalance() >= amount) { await debit(amount); }` without transaction
- Multiple awaits on shared state without a locking mechanism
- Missing `FOR UPDATE` or `FOR SHARE` in SELECT queries before UPDATE
- Payment flows that check balance or stock in one query and debit in another
- Redis `GET` then `SET` instead of atomic `INCR`, `DECR`, or Lua scripts
- File operations: `fs.existsSync()` followed by `fs.readFileSync()` or `fs.writeFileSync()`
- Missing mutex or semaphore around critical sections (e.g., `async-mutex` not used)

**Python:**
- `threading` module without `Lock`, `RLock`, or `Semaphore` on shared state
- Django/SQLAlchemy: `SELECT` then `UPDATE` without `select_for_update()` or `with_for_update()`
- `asyncio` tasks sharing mutable state without `asyncio.Lock`
- File TOCTOU: `os.path.exists()` followed by `open()` without atomic operations
- `check_balance(); debit()` pattern without `@transaction.atomic` in Django

**Cross-request state contamination (a confidentiality bug, not a locking bug):** Classify these Findings as CWE-488 (exposure of data element to wrong session), with CWE-362 as the secondary classification when a timing window is part of the evidence.
Module-level mutable state in a long-lived server process is shared by every concurrent request in
that process. When a handler writes a *per-user* value into it, the next request can read someone
else's data — no lock fixes that, because the state should not have been shared in the first place.
The finding is the scope, not the missing mutex.
- A module-level `let` / `var` / class static / Python module global / Go package-level variable
  assigned from request data (`currentUser = req.user`, `let tenantId; app.use(req => tenantId = ...)`)
- A singleton client, ORM session, or SDK instance reconfigured per request (`client.setAuth(token)`,
  `db.tenant = req.tenant`) rather than constructed or scoped per request
- Caches keyed by something that is not the tenant/user (a memo on resource id alone, in a
  multi-tenant app)
- Framework context objects stashed in a module-level variable "so helpers can reach them"
- The Pass: request-scoped storage (`AsyncLocalStorage`, `contextvars`, a Go `context.Context`
  value, a per-request DI scope), or a value that is genuinely process-wide and identical for every
  caller (a compiled regex, a config constant, a connection pool)
- Severity: **High** when the leaked value is user data, a session, or a tenant identifier — that is
  cross-tenant disclosure reachable by ordinary concurrent traffic, not a rare interleaving
- Confidence follows what separates the per-request write from a read of the value. **High** when a
  read in scope, direct or through a helper or a method of the singleton, runs after an `await`, a
  callback or a timer that follows the write: another request's write can land in between. Quote
  that read and the suspension point. **Low** with `needs human verification` when every read in
  scope runs in the same synchronous run as the write (a middleware that assigns and then calls
  `next()`, a handler that reads before its first `await`): no request can observe another's value
  through the code in scope, the state is still shared, and one added `await` or one caller outside
  the scope makes it leak. Severity stays High in both cases
- Identity: rule ID `race-conditions.cross-request-state` for every shape in this list. One Finding
  per shared binding. The anchor is the binding, in the file that holds the per-request write, under
  the name it has in that file: `routes/tenant.ts::currentTenantId` for a variable declared there,
  `routes/tenant.ts::reportClient` for a singleton that file imports and reconfigures, even though
  another file declares it. When several files write the same binding, use the file that declares
  it. The declaration, the write and the read are Evidence
- Whether a callback runs synchronously inside the call that schedules it (a framework's `next()`,
  an event emitter) decides the Low tier above. Establish it from the installed framework version
  or its documentation and quote what was read. When it cannot be established, use the Low tier
  with `needs human verification` and name it as the fact to confirm

**Go:**
- Goroutines accessing shared variables without `sync.Mutex`, `sync.RWMutex`, or channels
- Map access from multiple goroutines without synchronization (causes panic)
- `if value, ok := map[key]; ok { ... }` followed by `map[key] = newValue` without lock
- Missing `sync.Once` for one-time initialization in concurrent code
- File operations without `flock` or advisory locking
- Database operations without `SELECT ... FOR UPDATE` in concurrent handlers

**Java:**
- Shared mutable state without `synchronized`, `ReentrantLock`, or `AtomicReference`
- `HashMap` used instead of `ConcurrentHashMap` in multi-threaded context
- `if (map.containsKey(key)) { map.get(key) }` pattern (non-atomic check-then-act)
- Database operations without `@Transactional` or `LockModeType.PESSIMISTIC_WRITE`
- Double-checked locking without `volatile` keyword
- `SimpleDateFormat` shared across threads (not thread-safe)

**Ruby:**
- ActiveRecord: `find` then `update` without `lock` or `with_lock`
- Missing `ActiveRecord::Base.transaction` around multi-step database operations
- Thread-shared variables without `Mutex` in Rails (especially in Puma/multi-threaded servers)
- Sidekiq workers that read-modify-write shared database records without locks

**Database-Level (All Languages):**
- `SELECT` followed by `UPDATE` without `FOR UPDATE` clause
- Missing database transactions around operations that must be atomic
- Inventory/balance checks separated from deductions by application logic
- Missing unique constraints that could prevent duplicate inserts in race windows

### Actually Vulnerable
- Payment flow: check balance with `SELECT balance FROM accounts WHERE id=$1`, then debit with `UPDATE accounts SET balance=balance-$2 WHERE id=$1` without `FOR UPDATE` or transaction
- Coupon redemption: check if coupon is used, then mark as used in separate queries
- User registration: check if email exists, then insert -- allows duplicate accounts in race window
- File upload: check if filename exists, then write -- TOCTOU allows overwrite
- Inventory: `SELECT stock FROM products`, check `if stock > 0`, then `UPDATE stock = stock - 1` without row lock
- Go map shared between goroutines with no mutex protection
- Node.js: two concurrent requests both read balance as $100, both debit $80, final balance is $20 instead of insufficient funds
- Python Flask global variable incremented in request handler without lock
- Java `HashMap` shared between servlet threads without synchronization
- Redis `GET key`, check value, `SET key newvalue` instead of using `WATCH`/`MULTI` or Lua script

### NOT Vulnerable
- Read-only operations (no state modification)
- Idempotent operations (same result regardless of how many times executed)
- Single-row atomic updates: `UPDATE accounts SET balance = balance - $1 WHERE id = $2 AND balance >= $1`
- Database operations wrapped in `BEGIN`/`COMMIT` with `SELECT ... FOR UPDATE`
- Go code using `sync.Mutex` or channels to protect shared state
- Python code using `asyncio.Lock` or `threading.Lock` around critical sections
- Java code using `ConcurrentHashMap`, `AtomicInteger`, or `synchronized` blocks
- Redis atomic operations: `INCR`, `DECR`, `SETNX`, Lua scripts
- Operations protected by database unique constraints (duplicate inserts fail safely)
- Optimistic locking with version columns (`WHERE version = $1` on UPDATE)

### Context Check
1. Is shared state modified by concurrent requests, threads, or goroutines?
2. Is there a check-then-act pattern where the check and action are not atomic?
3. Are database operations that must be atomic wrapped in a transaction with appropriate locks?
4. Does the operation involve financial transactions, inventory, or other data where double-processing is harmful?
5. Is file access protected against TOCTOU with atomic operations or advisory locks?
6. Could this code be called concurrently by multiple users or workers?

### Evidence Chain
These are separate checks. Before reporting a Finding, verify each item that applies to it:
1. [ ] Identified a check-then-act pattern where the check and action are not atomic
2. [ ] Confirmed the operation involves shared state that can be accessed concurrently (multiple requests, threads, goroutines)
3. [ ] Verified no transaction wrapping with appropriate isolation level or row-level locks
4. [ ] Checked if the operation involves financial data, inventory, or other data where double-processing is harmful
5. [ ] Confirmed no database unique constraints that would prevent duplicate inserts in race windows
6. [ ] Verified no optimistic locking (version columns) that would catch concurrent modifications

For cross-request state contamination this checklist does not apply. Show instead: the shared
binding at file:line, the per-request write at file:line, a read of the value at file:line, and
whether a suspension point lies between that write and that read.

### Severity

Rate the Finding by what two overlapping requests gain or break, read from the quoted check and
the quoted write, and not by which lock or transaction is missing. Use the first row that the
quoted evidence meets. These tiers are final: do not apply the adjustments in
`references/standards-table.md` on top of them.

| Evidence | Severity |
|---|---|
| Cross-request state contamination where the shared value is user data, a session, a credential or a tenant identifier (the subsection above) | **High** |
| A check and a separate write on a value that is spent: a balance or credit, stock, a quota, or a single-use entitlement such as a coupon, a voucher or a gift code. Two requests that both pass the check both spend, so the caller gets more than the check allows | **High** |
| A check and a separate write that decide who holds a unique thing (an email address, a handle, a seat, a booking slot, a file name another user owns), with no unique constraint or lock behind the write, so two callers both get it or one overwrites the other | **Medium** |
| A file checked and then opened by path in a directory that another local user or another tenant can write, so the path can be swapped between the two calls | **Medium** |
| Unsynchronized shared memory whose quoted failure stops the process for every caller (concurrent writes to a Go map) | **Medium** |
| A read-modify-write that can lose an update to a value nobody gains from: a view counter, a last-seen time, a status flag that the next write corrects | **Low** |
| Unsynchronized shared memory whose effect is a wrong in-memory value for the same caller, with no crash and no other caller's data | **Low** |

- **Money and entitlements are rated by the row, not by the amount.** The second row applies
  whether the value is a balance or a single coupon.
- **A one-time credential is not this table.** A sign-in code, backup code, reset token or sign-in
  link consumed in two steps belongs to Category 4, which has its own tiers.
- **A rate limit, a small window or "it would need precise timing" does not lower the tier.**
  They lower confidence, as Confidence Scoring says. An idempotent write is a Pass, not a lower
  tier.
- **Signed-in callers.** The rows already assume an ordinary signed-in caller; being signed in
  does not lower them. A check-then-act that only an administrator's own requests can reach is
  one tier lower.
- A Low-confidence Finding keeps the tier of its row.
- **Counting.** One Finding per check-then-act pair, anchored at the function or route that holds
  the write (`race-conditions.check-then-act`). The check and the write are its two quoted halves
  and are not two Findings. The same unguarded pair in two handlers is two Findings.

### Confidence Scoring
- **HIGH**: Financial transaction (payment, balance debit, inventory deduction) uses separate SELECT-then-UPDATE queries without `FOR UPDATE`, transaction wrapping, or optimistic locking. Or shared mutable state accessed from multiple concurrent threads/goroutines without synchronization.
- **MEDIUM**: Check-then-act pattern exists but the operation is not financial (e.g., duplicate user registration). Or Redis `GET`-then-`SET` used instead of atomic operations but the data is not highly sensitive.
- **LOW**: Code has a potential race condition but the endpoint is rate-limited or the operation is idempotent. Or the pattern looks racy but is single-threaded in practice (Node.js event loop with no concurrent await).
- Cross-request state contamination uses its own two tiers, stated in that subsection above.
- **Not a Finding**: record a Pass with evidence for each check that ran clean, and a Skip with its reason only where the category has no surface in the project. The clean cases: All state-modifying operations use atomic database updates, proper transactions with row locks, or optimistic locking with version columns. Read-only operations have no race condition risk.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/services/**`, `**/handlers/**`, `**/controllers/**`
- `**/payments/**`, `**/billing/**`, `**/checkout/**`
- `**/workers/**`, `**/jobs/**`, `**/tasks/**`
- `**/models/**`, `**/repositories/**`
- `**/*queue*`, `**/*worker*`, `**/*consumer*`
- Database migration files (check for missing unique constraints)
