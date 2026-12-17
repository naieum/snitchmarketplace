## CATEGORY 55: Microservices & Service Mesh Security
> Type: posture · Groups: — · CWE: CWE-284

### Detection
- Multi-service architectures with inter-service communication
- Service mesh configurations (Istio, Linkerd, Envoy, Consul Connect)
- Kubernetes deployments with multiple services
- gRPC service definitions and configurations
- Internal API endpoints without authentication

### What to Search For

**Service-to-Service Authentication:**
- Internal HTTP/gRPC calls without mTLS or any authentication
- Services calling other services over plaintext HTTP inside the cluster
- Missing service identity verification (no client certificates, no JWT service tokens)
- Shared static API keys used across all services instead of per-service credentials
- Services trusting requests based solely on network location (e.g., "it's internal, no auth needed")
- Hardcoded service URLs without TLS: `http://user-service:8080/api/users`

**Kubernetes Network Policies:**
- Missing `NetworkPolicy` resources (default Kubernetes allows all pod-to-pod traffic)
- Overly permissive policies: `spec.ingress[].from: []` or `spec.egress[].to: []` (allow all)
- No default-deny policy in namespace
- Services in the same namespace with no network segmentation
- Pods with `hostNetwork: true` (bypasses network policies)

**Istio/Linkerd/Envoy Configuration:**
- Istio `PeerAuthentication` with `mtls.mode: DISABLE` or `PERMISSIVE` in production
- Missing Istio `AuthorizationPolicy` (all traffic allowed by default)
- Istio `AuthorizationPolicy` with `action: ALLOW` and a rule that matches every request: `rules: - {}`, or a rule with no `from`, `to` or `when`. An ALLOW policy with no `rules` at all (`spec: {}`) is the opposite: it matches nothing, and it is the deny-by-default baseline, not a Finding
- Linkerd without `linkerd.io/inject: enabled` annotation on deployments
- Envoy configuration with `transport_socket` missing TLS context
- Istio `DestinationRule` that turns mutual TLS off toward an in-mesh workload: `trafficPolicy.tls.mode: DISABLE`, or `SIMPLE` where the server side expects mesh certificates. A `DestinationRule` with no `tls` block is not a Finding by itself: with automatic mutual TLS (on by default in Istio; `meshConfig.enableAutoMtls: false` turns it off) client sidecars send mutual TLS to workloads that have a sidecar, and a `DestinationRule` that does set client TLS is always used in its place. Establish the mesh setting and the Istio version from the repository; when neither is in scope, say so and leave the missing `tls` block as an observation (Istio 1.24 documentation and API reference, read 2026-12-16)
- Service mesh bypass: pods communicating directly instead of through the sidecar proxy

**gRPC Security:**
- gRPC server without TLS: `grpc.NewServer()` in Go or `Server()` in Python without credentials
- gRPC channel without TLS: `grpc.insecure_channel()` in Python, `grpc.Dial(addr, grpc.WithInsecure())` in Go
- Missing gRPC interceptors for authentication/authorization
- gRPC reflection enabled in production (`grpc.EnableServerReflection`)
- No deadline/timeout on gRPC calls (resource exhaustion risk)

**Shared Secrets & Credentials:**
- Same database credentials shared across multiple services
- Single API key used for all service-to-service communication
- Shared JWT signing key across services (compromise of one compromises all)
- Service account tokens shared between services instead of per-service accounts

**Circuit Breaker & Resilience:**
- External API calls without circuit breaker pattern
- No timeout on outbound HTTP/gRPC calls (can hang indefinitely)
- Missing retry limits (unbounded retries can cascade failures)
- No bulkhead pattern isolating external dependencies

**Service Discovery & Access Control:**
- Service registry (Consul, Eureka, etcd) accessible without authentication
- DNS-based service discovery without access control
- Service registry allowing any service to register (spoofing risk)

**Language-Specific Patterns:**

*Node.js/TypeScript:*
- `axios.get('http://internal-service/api/...')` without auth headers
- Missing `@grpc/grpc-js` TLS configuration: `grpc.credentials.createInsecure()`
- No circuit breaker library (e.g., `opossum`) on external calls

*Python:*
- `requests.get('http://internal-service/api/...')` without auth
- `grpc.insecure_channel('service:50051')` in production code
- Missing `pybreaker` or `circuitbreaker` on external service calls

*Go:*
- `http.Get("http://internal-service/api/...")` without auth headers or mTLS
- `grpc.Dial(addr, grpc.WithInsecure())` or `grpc.WithTransportCredentials(insecure.NewCredentials())`
- No context timeout on outbound requests: missing `context.WithTimeout()`

*Java (Spring):*
- `RestTemplate` or `WebClient` calling internal services over HTTP without auth
- Missing `@LoadBalanced` with service discovery (direct URL instead of service name)
- gRPC `ManagedChannelBuilder.forAddress(...).usePlaintext()` in production
- No Resilience4j or Hystrix circuit breaker on external service calls

*Ruby:*
- `Net::HTTP.get(URI('http://internal-service/api/...'))` without auth
- Missing circuit breaker gem (`stoplight`, `circuit_breaker`) on external calls

### Actually Vulnerable
- Microservice calling another service over plaintext HTTP with no authentication: any pod in the cluster can impersonate the caller
- Kubernetes namespace with no `NetworkPolicy` -- all pods can communicate with all other pods across all namespaces
- Istio `PeerAuthentication` set to `PERMISSIVE` in production -- mTLS is optional, allowing plaintext connections
- gRPC server started without TLS in production: `grpc.NewServer()` with no `grpc.Creds()`
- Same `JWT_SECRET` used across all microservices -- compromising one service's secret allows forging tokens for all services
- Consul service registry accessible without ACL tokens -- any client can register or deregister services
- External API calls without timeout or circuit breaker -- one slow dependency can cascade failures across all services
- Kubernetes pod with `hostNetwork: true` -- bypasses network policies and can access host network interfaces
- Istio `AuthorizationPolicy` with `action: ALLOW` and an empty rule (`rules: - {}`) -- allows all traffic
- gRPC reflection enabled in production -- allows enumeration of all service methods and message types

### NOT Vulnerable
- Services within the same trust boundary with network-level isolation (VPC, security groups) and mutual authentication
- Development and local environments (Docker Compose for local dev)
- Istio with `STRICT` mTLS mode and `AuthorizationPolicy` restricting traffic to specific source principals
- Istio `AuthorizationPolicy` with no `rules` (`spec: {}`): it allows nothing, so a request that no other ALLOW policy matches is denied
- Kubernetes namespace with default-deny `NetworkPolicy` and explicit allow rules for required communication
- gRPC with TLS and per-RPC authentication interceptors
- Per-service credentials managed by a secrets manager with automatic rotation
- Circuit breakers configured with fallback responses and reasonable timeout values
- Service mesh with sidecar injection enforced and direct pod-to-pod communication blocked
- Service registry with ACLs restricting which services can register and discover
- AWS VPC security groups restricting traffic between service instances

### Context Check
1. Is service-to-service communication authenticated (mTLS, service tokens, or per-service API keys)?
2. Are Kubernetes `NetworkPolicy` resources defined with a default-deny posture?
3. Is the service mesh configured with strict mTLS (not permissive)?
4. Are gRPC connections using TLS in production?
5. Are credentials unique per service, or shared across multiple services?
6. Are external dependencies wrapped with circuit breakers and timeouts?
7. Is the service registry protected with access control?
8. Is this a development/local environment where these controls are not expected?

### Evidence Chain
A Finding rests on the items below that belong to its own check. It does not need all seven. Establish each item that applies and quote it:
1. [ ] Transport: the call or listener is plaintext (`http://`, an insecure gRPC channel or server), and no mesh sidecar carries it over mTLS
2. [ ] Authentication: no authentication header, token or client certificate on the inter-service request, and no mesh `AuthorizationPolicy` restricting the callee to named principals
3. [ ] Segmentation: the namespace's manifests searched for `NetworkPolicy` resources, with the result (none, allow-all, or no default-deny)
4. [ ] Istio: the `PeerAuthentication` mode quoted, and the `AuthorizationPolicy` quoted or shown absent
5. [ ] gRPC: the channel or server credentials quoted (`insecure`, `WithInsecure`, `usePlaintext`, or none)
6. [ ] Shared credentials: the same key or secret quoted in two or more services
7. [ ] Every Finding: the evidence that this is a production path (not local docker-compose development)

### Severity

Most Findings here need an attacker who already has a position inside the cluster or the private
network, so most rows are Medium. Use the first row that the quoted evidence meets. These tiers
are final: do not apply the adjustments in `references/standards-table.md` on top of them. A path
the repository does not show to be local development is rated as production.

| Evidence | Severity |
|---|---|
| An inter-service listener with no caller authentication, or a service registry with no access control, that an `Ingress`, a `LoadBalancer` or `NodePort` Service, or a gateway route in scope exposes outside the cluster | **High** |
| A pod with `hostNetwork: true` | **High**, the tier Category 43 gives the same setting. Category 43 owns the Finding when it is selected |
| An inter-service call or listener with no caller authentication in code or mesh, where the repository shows network isolation that admits only the named peer services (security groups, firewall rules) | **Low** |
| An inter-service call or listener with no caller authentication: no token, key or client certificate on the request, and no mesh policy that restricts the callee to named principals | **Medium** |
| Mesh mutual TLS that is optional or off on a production workload: `PeerAuthentication` `PERMISSIVE` or `DISABLE`, a `DestinationRule` that turns mutual TLS off toward an in-mesh workload, a workload with no sidecar or injection annotation in a meshed system | **Medium** |
| An `AuthorizationPolicy` with `action: ALLOW` and a rule that matches every request; a workload in a mesh with no `AuthorizationPolicy` | **Medium** |
| A namespace with no `NetworkPolicy`, with no default-deny policy, or with an allow-all policy | **Medium** |
| A service registry (Consul, Eureka, etcd) with no access control, reachable only inside the cluster | **Medium** |
| The same token-signing key quoted in two or more services | **Medium** |
| A plaintext call or listener (`http://`, an insecure gRPC channel or server, an Envoy listener with no TLS context) that no mesh carries over mutual TLS, where the request does carry a caller credential | **Low** |
| Another credential shared by two or more services: a database account, a static API key, a service-account token | **Low** |
| gRPC reflection enabled in production | **Low** |
| An outbound call with no timeout or deadline, no retry limit, no circuit breaker or no bulkhead | **Low** |
| Service discovery with no access control and no registry in scope; a direct URL where a discovered service name is expected | **Low** |

- **One call, one Finding.** A plaintext channel that also carries no caller credential is one
  Finding at its anchor, at Medium by the fourth row. The plaintext-only row is for a call that
  authenticates the caller and still sends it in the clear.
- **Isolation is evidence, not an assumption.** The Low row for an isolated network needs the
  rule quoted that admits only the peers. "It runs in a VPC" with no rule in scope does not meet
  it. That case is rated by the row it would otherwise meet, at Low confidence (see Confidence
  Scoring).
- **Two resources, two Findings.** A permissive `PeerAuthentication` and an allow-all
  `AuthorizationPolicy` in one namespace are two Findings, each at Medium.
- A Low-confidence item takes the tier of the row it would meet if the missing control were
  confirmed absent.

### Confidence Scoring
- **HIGH**: Microservices communicate over plaintext HTTP with no authentication. Kubernetes namespace has no `NetworkPolicy`. Istio mTLS set to `PERMISSIVE`. gRPC server started without TLS in production. Same JWT secret shared across all services.
- **MEDIUM**: Service-to-service auth exists but uses a shared static API key instead of per-service credentials. Or network policies exist but are overly permissive. Or circuit breakers are missing on some external calls.
- **LOW**: The control that would decide the Finding (mesh policy, namespace `NetworkPolicy`, network isolation) is managed outside the repository and was not read, or the files do not show whether the path is production: tag `needs human verification` and name what to read. A call with no caller authentication inside a network whose isolation rules are quoted from the repository is not a Low-confidence item: everything about it is known. It is a Finding at the confidence its evidence supports and at Low severity (see Severity). A setup the repository shows to be local development only is a Pass (see NOT Vulnerable), not a Low Finding.
- **Not a Finding**: record a Pass with evidence for each check that ran clean, and a Skip with its reason only where the category has no surface in the project. The clean cases: Services use mTLS via Istio STRICT mode with AuthorizationPolicy. Kubernetes has default-deny NetworkPolicy. Per-service credentials from secrets manager. Circuit breakers on all external calls. Or application is monolithic (not microservices).

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/k8s/**`, `**/kubernetes/**`, `**/deploy/**`, `**/manifests/**`
- `**/networkpolicy*.yaml`, `**/networkpolicy*.yml`
- `**/istio/**`, `**/linkerd/**`, `**/envoy/**`
- `**/peerauthentication*.yaml`, `**/authorizationpolicy*.yaml`, `**/destinationrule*.yaml`
- `**/*.proto` (gRPC service definitions)
- `**/grpc*`, `**/rpc*`, `**/client*`
- `**/docker-compose*.yml` (multi-service local setup)
- `**/consul*`, `**/eureka*`, `**/etcd*`
- `**/circuit*`, `**/resilience*`, `**/retry*`
