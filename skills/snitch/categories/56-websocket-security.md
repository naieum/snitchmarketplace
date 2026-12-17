## CATEGORY 56: WebSocket Security
> Type: posture · Groups: — · CWE: CWE-1385

> **Owns the WebSocket connection boundary**, authentication on the upgrade included. Category 4
> defers here for anything reached through `wss.on('connection', ...)` or a Socket.io handshake.

### Detection
- WebSocket server imports: `ws`, `socket.io`, `@socket.io/redis-adapter`, `uWebSockets.js`, `actioncable`, `channels` (Django), `gorilla/websocket` (Go), `spring-websocket` (Java)
- WebSocket upgrade handling in HTTP servers (Express, Fastify, Koa, net/http)
- Client-side WebSocket connections: `new WebSocket(...)`, `io(...)`, `io.connect(...)`
- WebSocket route definitions and event handlers

### What to Search For

**Missing Origin Validation:**
- WebSocket upgrade handlers without `Origin` or `Sec-WebSocket-Origin` header checking
- Socket.io configuration with no `cors` or `allowedOrigins` restriction
- Django Channels without `ALLOWED_HOSTS` or custom origin validation in consumers
- Go `gorilla/websocket` upgrader with `CheckOrigin` returning `true` unconditionally
- Spring `registerStompEndpoints` with `.setAllowedOrigins("*")`

**No Authentication on WebSocket Connections:**
- WebSocket upgrade without verifying session, token, or cookie
- Socket.io server without authentication middleware in `io.use(...)` or `io.of(...).use(...)`
- Django Channels consumers without `self.scope["user"]` authentication checks
- Go WebSocket handlers with no token/session validation before `upgrader.Upgrade()`
- Spring WebSocket without `HandshakeInterceptor` for auth
- Rails ActionCable without `identified_by` or connection rejection logic

**Missing Message Validation/Sanitization:**
- `ws.on('message', ...)` handlers that parse and use message data without schema validation
- Socket.io event handlers without input validation on received data
- Django Channels `receive()` methods that trust incoming JSON without validation
- Go handlers reading from `conn.ReadMessage()` without checking message type or size
- Spring `@MessageMapping` handlers without `@Validated` or manual validation

**No Rate Limiting on WebSocket Messages:**
- WebSocket message handlers with no throttle, debounce, or rate limiting logic
- Socket.io events processed without per-client rate limits
- No `maxPayload` or message size limits configured on WebSocket server. Establish the installed library's default before calling a missing option "no limit": `ws` 8.18.0 documents a default `maxPayload` of 100 MiB, so an unset option there is a 100 MiB limit, and the Finding is what one message of that size costs the handler
- Missing connection-level or message-level rate limiting middleware

**No Connection Timeout:**
- WebSocket servers without `pingInterval`/`pingTimeout` (Socket.io) or heartbeat configuration
- `ws` servers without `clientTracking` and periodic liveness checks
- No idle connection cleanup or maximum connection duration limits
- Django Channels without `CHANNEL_LAYERS` timeout configuration
- Go WebSocket without `SetReadDeadline`/`SetWriteDeadline`

**Broadcasting Sensitive Data:**
- `io.emit(...)` or `wss.clients.forEach(...)` broadcasting data to all connected clients without filtering
- Sensitive fields (tokens, emails, internal IDs, payment info) included in broadcast payloads
- No per-user or per-room message filtering before broadcast
- Admin-level data broadcasted to non-admin clients

**Missing TLS:**
- WebSocket connections using `ws://` instead of `wss://` in production configuration
- Server configuration binding WebSocket to non-TLS listener
- Client connections to `ws://` URLs (not `wss://`)
- No TLS termination proxy in front of WebSocket server

### Actually Vulnerable
- WebSocket server with `CheckOrigin: func(r *http.Request) bool { return true }` -- allows cross-site WebSocket hijacking
- Socket.io server with no `io.use(...)` auth middleware -- any client can connect and receive events
- `ws.on('message', (data) => { db.query(JSON.parse(data).sql) })` -- unvalidated message used in database query
- `io.emit('update', { users: allUsersWithPasswords })` -- broadcasting sensitive data to all clients
- ActionCable with `def connect; end` (empty) -- no authentication, all connections accepted
- Django Channels consumer with `async def receive(self, text_data): await self.channel_layer.group_send(...)` forwarding raw user input to group
- WebSocket client connecting to `ws://api.example.com/feed` in production code -- no TLS
- Go WebSocket with no `SetReadDeadline` -- client can hold connection open indefinitely, exhausting server resources

### NOT Vulnerable
- Socket.io with `cors: { origin: ["https://example.com"] }` and `io.use(authMiddleware)`
- `gorilla/websocket` with `CheckOrigin` validating against allowed origins list
- WebSocket handler that validates JWT/session before upgrade and validates each message with a schema
- No `Origin` check on a handshake that is authenticated only by a credential the browser does not
  attach by itself: an `Authorization` header from a non-browser client, a token the page puts in
  the URL, in `Sec-WebSocket-Protocol` or in the first message. Cross-site WebSocket hijacking
  needs a credential that rides along without the page's help, such as a cookie, HTTP
  authentication or a client certificate. Confirm that the handler reads none of those
- Broadcasting only to specific rooms/channels with appropriate access control
- WebSocket behind TLS-terminating reverse proxy (nginx, Cloudflare) with `wss://` client URLs
- Django Channels with `TokenAuthMiddleware` and input validation in `receive()`
- Internal-only WebSocket services not exposed to external networks
- WebSocket connections behind an authenticated API gateway or proxy

### Context Check
1. Is the WebSocket endpoint exposed to external clients or only used internally?
2. Is there authentication enforced at the connection (handshake) level?
3. Are incoming messages validated against a schema before processing?
4. Is there per-client rate limiting or message size limits?
5. Are heartbeats/pings configured for connection liveness detection?
6. Does the broadcast logic filter data based on the recipient's authorization level?
7. Is TLS terminated at the WebSocket server or at a proxy in front of it?

### Evidence Chain
These are separate checks. Before reporting a Finding, verify each item that applies to it:
1. [ ] Confirmed the WebSocket endpoint is exposed to external clients (not internal-only)
2. [ ] Checked for origin validation on the WebSocket upgrade handler
3. [ ] Verified authentication is enforced at connection (handshake) level (session, token, or cookie)
4. [ ] Checked if incoming messages are validated against a schema before processing
5. [ ] Verified broadcast logic filters data based on recipient authorization level
6. [ ] Confirmed WebSocket connections use `wss://` (TLS) in production configuration
7. [ ] Checked for rate limiting or message size limits on the WebSocket server

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them. An endpoint the repository does not
show to be internal is rated as externally reachable.

| Evidence | Severity |
|---|---|
| An upgrade with no authentication, where a quoted handler then sends data that belongs to a user or an account the client names, or passes message data to a SQL string, a shell command or another code-executing sink | **Critical** |
| An upgrade with no authentication, where a quoted handler accepts messages that change stored state | **High** |
| Message data reaches a SQL string, a shell command or another code-executing sink on an authenticated connection | **High** |
| A handshake authenticated by a cookie, HTTP authentication or a client certificate, with no origin check or a check that admits every origin, where the session cookie is quoted with `SameSite=None` | **High** |
| The same handshake where the cookie's `SameSite` attribute is `Lax`, `Strict`, unset or not in scope; or an origin check that admits a broad wildcard | **Medium** |
| A broadcast to every client whose payload carries a credential: a password, a password hash, a session or API token | **High** |
| A broadcast that sends personal, payment or administrator-only fields to clients with no per-recipient filter | **Medium** |
| An upgrade with no authentication, where the handlers send only data that is the same for every client, or what they send is not in scope | **Medium** |
| A `ws://` client URL in production configuration, or a non-TLS listener with no TLS-terminating hop shown | **Medium** |
| No message rate limit or no payload size limit, on a connection that needs no authentication | **Medium** |
| The same missing limit on an authenticated connection | **Low** |
| A message handler that uses message data with no schema or type check, where the data reaches none of the sinks above; raw input forwarded to a group | **Low** |
| No heartbeat, idle timeout or read deadline | **Low** |

- **One handler, one Finding.** A missing origin check on an upgrade that has no authentication at
  all is part of the unauthenticated-upgrade Finding, as `references/finding-identity.md` counts
  it. That Finding takes the highest tier it meets.
- **Name the field.** The two broadcast rows need the fields quoted. "Broadcasts user data" meets
  neither row.
- **Low confidence.** An upgrade that relies on a gateway the repository does not show takes the
  tier of the row it would meet if that hop were absent, at Low confidence with
  `needs human verification`.
- A missing payload option is rated only after the installed library's default is established
  (see What to Search For).

### Confidence Scoring
- **HIGH**: The deciding code is in the repository and unambiguous — an upgrade with no authentication; a cookie-authenticated upgrade with no origin check (or `CheckOrigin` returning `true` unconditionally); a message handler that uses message data with no validation; or sensitive data (passwords, tokens) included in broadcast payloads.
- **MEDIUM**: Authentication exists at connection level but incoming messages are not validated against a schema. Or origin validation is partial (allows broad wildcard origins). Or no rate limiting on messages.
- **LOW**: The code relies on a gateway or reverse proxy for authentication or origin checking, or is meant to be internal-only, and the repository does not show that hop or that every route to the service passes through it → tag `needs human verification` and name the fact to confirm.
- **Not a Finding**: record a Pass with evidence for each check that ran clean — for example Socket.io with a strict CORS origin allowlist, authentication middleware in `io.use()`, message schema validation and per-client rate limiting. The same holds when the repository shows the service is not reachable from external networks (a loopback bind, an unpublished port). This is a Pass, not a Skip: a Skip is a check that did not run.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/ws/**`, `**/websocket/**`, `**/socket/**`, `**/realtime/**`
- `**/gateway*.ts`, `**/gateway*.py`, `**/hub*.cs`
- Socket.io configuration files, ActionCable connection/channel files
- `**/consumers.py` (Django Channels), `**/routing.py`
- `**/channels/**`, `**/cable/**` (Rails ActionCable)
- WebSocket upgrade handlers in HTTP server configuration
- Nginx/reverse proxy configuration for WebSocket proxying
