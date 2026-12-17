## CATEGORY 43: Infrastructure as Code Security
> Type: posture · Groups: infra-supply-chain, modern-stack · CWE: CWE-16

Static policy checks on Terraform, CloudFormation, Bicep and Kubernetes manifests, and on identity-tenant configuration kept in the repo. Dockerfiles route to Category 42. The cloud / orchestrator IS the attack surface for many AI-generated apps; misconfigured infra ships the blast radius. This category catches high-leverage configuration mistakes before they reach an exploitable runtime.

> **Scope.** Categories 11 (Cloud Security) and 71 (IaC Misconfiguration) were merged into this one.
> Cloud credentials found in source belong to Category 3 (Hardcoded Secrets); an application-code
> path that reaches the metadata endpoint belongs to Category 5 (SSRF). This category owns the
> declared infrastructure: what the IAM policy, security group, bucket, pod spec, and instance
> metadata options actually say.

### Detection
- **Terraform**: `*.tf`, `*.tfvars`. Resource blocks (`resource "type" "name" { ... }`), variable definitions, IAM policy documents (often as heredocs)
- **CloudFormation**: `*.yaml` / `*.yml` / `*.json` with `AWSTemplateFormatVersion` or a `Resources` block whose entries have `Type: "AWS::*"`
- **Kubernetes**: `*.yaml` / `*.yml` with `apiVersion:` + `kind:` at top level (multi-doc files separated by `---` are normal)
- Pulumi, Ansible, or other IaC tool configurations
- **Bicep / ARM**: `*.bicep`, or JSON with a `$schema` naming `deploymentTemplate`
- **Node configuration**: a `KubeletConfiguration` document, kubeadm or k3s configuration, node bootstrap scripts
- **Identity tenant configuration**: `azuread_*` Terraform resources, or exported policy JSON (conditional access, authorization policy)
- **HTTP/2 termination**: listener and proxy configuration that enables HTTP/2 toward clients (`http2 on`, `listen ... http2`, `enable_http2`, an `h2` ALPN entry, HTTP/2 protocol options on a listener), the image tag or package pin of the server or proxy that carries it, and its stream and reset limits

### What to Search For

**Terraform:**
- Public S3 buckets. **Modern Terraform splits this across four resources — the bucket alone tells you almost nothing:**
  - `aws_s3_bucket_public_access_block` — **check what is inside it, never that it exists.** All four arguments (`block_public_acls`, `block_public_policy`, `ignore_public_acls`, `restrict_public_buckets`) are Optional and **default to `false`** in the provider schema. A block declaring only `bucket` enables nothing, and is *worse than absent*: since April 2023 AWS enables Block Public Access on new buckets by default, so an empty resource actively **overrides** that protection. Deleting it would leave the bucket safer than declaring it this way. The finding is any of the four omitted **or** false; the Pass requires all four explicitly `true`, quoted.
  - `aws_s3_bucket_policy` — judged on its **`Principal`**, not on existing. See the policy rule below.
  - `aws_s3_bucket_acl` / inline `acl = "public-read"` / `"public-read-write"` — the legacy shape. The inline argument is deprecated but **still present in the current provider**, so it is live HCL, not a syntax error.
  - `aws_s3_bucket_ownership_controls` — `object_ownership = "BucketOwnerEnforced"` disables ACLs entirely, which makes the whole ACL class unreachable. Credit it in the Pass; its absence is what makes an ACL finding exploitable.
- Overly permissive security groups: ingress `cidr_blocks = ["0.0.0.0/0"]` on sensitive ports — 22 (SSH), 3389 (RDP), 3306 (MySQL), 5432 (Postgres), 6379 (Redis), 27017 (Mongo), 9200 (Elasticsearch)
- Missing encryption at rest (`encrypted = false`, `storage_encrypted = false`, or encryption not specified) on RDS, ElastiCache, EBS
- Hardcoded credentials in `.tf` / `.tfvars` (`AKIA...`, `sk_live_...`, `BEGIN PRIVATE KEY`, `xoxp-`/`xoxb-`)
- Wildcard IAM policies (`"Action": "*"` + `"Resource": "*"` + `Effect = "Allow"` together)
- **Resource policies are judged on `Principal`, and need no wildcard action to be catastrophic.** In an `aws_s3_bucket_policy`, SQS/SNS policy, or any resource policy, `Principal = "*"` (or `{"AWS": "*"}`, or `AllUsers`/`AuthenticatedUsers`) with `Effect = "Allow"` grants the world, even when the Action is a single narrow verb like `s3:GetObject` and the Resource is scoped to one bucket. AWS's own definition of a public policy is a grant to a non-fixed principal. A policy is **not** public when the principal is a fixed account/role/service ARN, or when a condition key genuinely constrains it (`aws:PrincipalOrgID`, `aws:SourceVpce`, `aws:SourceAccount`). The IAM wildcard rule above under-fires badly here — do not reuse it for resource policies.
- Missing logging/monitoring on resources (no CloudTrail, no VPC flow logs)
- Default VPC usage instead of custom VPCs
- Missing state file encryption or remote state without locking
- Instance metadata service left on v1: `metadata_options` absent, or present with `http_tokens = "optional"`, on `aws_instance` / `aws_launch_template` / `aws_launch_configuration`. IMDSv1 answers any request that reaches it, so any SSRF in the workload (Category 5) becomes instance-credential theft. IMDSv2 (`http_tokens = "required"`) needs a PUT for a session token first, which a plain SSRF cannot produce. Also read `http_put_response_hop_limit` — a limit above 1 lets a container reach the host's metadata through the bridge

**CloudFormation:**
- Same S3 / IAM patterns in CFN syntax (`AccessControl: PublicRead`, permissive `PublicAccessBlockConfiguration`, `AWS::IAM::Policy` PolicyDocument with wildcards)
- Security groups with `0.0.0.0/0` ingress on sensitive ports
- Unencrypted resources (missing `KmsKeyId`, `StorageEncrypted`)
- Missing `DeletionPolicy` on stateful resources (RDS, DynamoDB, S3)
- `AWS::EC2::Instance` / `LaunchTemplate` without `MetadataOptions.HttpTokens: required`

**Kubernetes:**
- Containers running as root (missing `runAsNonRoot: true` AND no non-zero `runAsUser`)
- Privileged containers (`privileged: true` — almost always wrong outside kernel-debug pods)
- `hostNetwork: true`, `hostPID: true`, or `hostIPC: true` — break the container isolation boundary
- HostPath mounts to sensitive directories (`/etc`, `/var/run/docker.sock`)
- Missing `resources.limits` for CPU and memory — one bad pod can DoS the node
- Image tags that are `:latest` or unset — non-reproducible deployments
- Missing network policies; default service account usage. A namespace with no `NetworkPolicy` restricting egress lets any pod reach the node's metadata IP (`169.254.169.254`), which on a node with an attached instance profile is the same credential-theft path
- Secrets in plain YAML (`kind: Secret` with base64 values committed — not sealed-secrets or external-secrets)
- **Kubelet API open to unauthenticated callers.** The kubelet's port 10250 runs commands in any pod on the node. Look for `authentication.anonymous.enabled: true` or `authorization.mode: AlwaysAllow` in a `KubeletConfiguration`, and for the flags `--anonymous-auth=true` or `--authorization-mode=AlwaysAllow` in kubeadm, k3s (`kubelet-arg`) or bootstrap scripts. A non-zero `readOnlyPort` exposes pod specs without authentication
- **Kubelet port reachable from workload networks.** A security group, network security group or firewall rule that allows 10250 from application or database subnets, not from the control plane only
- **Service-account token mounted where nothing uses it.** The workload never calls the Kubernetes API, and `automountServiceAccountToken` is not `false` on the pod or its ServiceAccount. Read the RoleBindings: the token is worth what its account can do

**Web application firewall:**
- A firewall that logs and does not block. The policy exists, the rules match, and every request passes:
  - Azure, firewall policy: `mode = "Detection"` in `policy_settings` of `azurerm_web_application_firewall_policy`
  - Azure, application gateway: `firewall_mode = "Detection"` in `waf_configuration`
  - Azure, Bicep: `mode: 'Detection'` or `firewallMode: 'Detection'`
  - AWS: an `aws_wafv2_web_acl` whose managed rule groups all carry `override_action { count {} }`, or whose own rules all use `action { count {} }`
  - Other providers: the managed ruleset's action is log-only. Check the property name against the provider's documentation before reporting

**Identity tenant configuration** (only when these files are in the repo):
- A conditional access policy that requires MFA and excludes locations: `excluded_locations` in `azuread_conditional_access_policy`, or `conditions.locations.excludeLocations` in exported JSON, where `grantControls.builtInControls` contains `mfa`. A sign-in from an excluded network needs a password only, and that network includes every compromised host inside it
- `defaultUserRolePermissions.allowedToCreateApps: true` in an exported authorization policy. Any signed-in user can register an application and give it a credential that outlives a password reset

**HTTP/2 termination and stream-reset floods** (a deployment check; this is where the HTTP/2 Rapid Reset check lives, since Category 11 merged into this one):

A client that opens HTTP/2 streams and resets them at once can make a server do request work
faster than its concurrent-stream limit accounts for (CVE-2023-44487). A later variant gets the
server to send the resets itself (CVE-2025-8671). Both are properties of the software that
terminates HTTP/2 and of its limits, so the question is never "is HTTP/2 on". Establish, in order:

1. **The termination layer.** Which component speaks HTTP/2 to the client: a proxy or ingress
   controller the repo deploys, an application runtime that binds the public port itself, or a
   provider-operated load balancer or CDN. A layer behind the terminator that receives HTTP/1.1 is
   not exposed to client resets. Where HTTP/2 is forwarded to the next hop as well, repeat the
   check for that hop.
2. **Its version.** The image tag, package pin or runtime pin, quoted. A floating tag (`latest`, a
   bare major) does not resolve to a version.
3. **The fixed version for that product.** Read it from the vendor's advisory or changelog during
   the audit and cite it with the date read. The entries below were checked on 2026-12-16; for any
   other product, any other release line, or the later variant, read the advisory. A version that
   fixes the first issue says nothing about the second. A release later than a listed fixed
   version, on a line that descends from it, carries that fix: when the advisory cannot be read,
   a Pass may rest on this list, and it says so.
   - Node.js: 18.18.2 and 20.8.1
   - Go `net/http`: 1.20.10 and 1.21.3; `golang.org/x/net`: 0.17.0
   - nginx: 1.25.3 ("improved detection of misbehaving clients when using HTTP/2")
   - Apache Tomcat 10.1 line: 10.1.14; the later variant, 10.1.44
   - HAProxy: the vendor states its products are not affected, crediting code present since 1.9
   - Envoy: the advisory's two version lists do not agree; read it and use the pinned release line's entry
4. **Limits.** Concurrent-stream, requests-per-connection and reset-rate settings, compared with
   the documented default for the pinned version. For nginx the documented defaults are
   `http2_max_concurrent_streams 128` and `keepalive_requests 1000` (100 before 1.19.10). Envoy
   counts premature resets with a runtime key, `overload.premature_reset_total_stream_count`,
   default 500. A value far above the default, or a limit switched off, removes mitigation.
5. **Managed edge.** When a provider operates the terminating layer, its version and reset handling
   are not in the repository and cannot be read from the resource that enables HTTP/2.

Dockerfile security is owned by Category 42; record detections without duplicating its Findings.

### Actually Vulnerable
- `acl = "public-read"` on an S3 bucket containing application data
- Security group allowing `0.0.0.0/0` ingress on port 22, 3389, 3306, 5432, 6379, 27017, or 9200
- IAM policy with `"Action": "*"` and `"Resource": "*"` — full admin; critical when attached to a role for code that processes user input (injection there becomes account-wide compromise)
- `encrypted = false` / missing storage encryption on RDS, EBS, or ElastiCache — an unencrypted RDS with PII fails most compliance frameworks immediately
- Hardcoded AWS keys or database passwords in `.tf` files
- Kubernetes pod running as root with `privileged: true` and no resource limits — on a multi-tenant cluster, node escape reaches all tenants
- HostPath mount to `/var/run/docker.sock` — container can control the Docker daemon
- Secrets defined as plain `kind: Secret` with base64-encoded values in committed YAML
- EC2 instance or launch template with IMDSv1 allowed (`http_tokens` unset or `"optional"`) in a workload that makes outbound requests on behalf of users — pair the finding with the Category 5 sink when one is in scope
- Workload namespace with no egress NetworkPolicy, on a cluster whose nodes carry an instance profile. Where the repository does not show what the nodes carry, report it at Low confidence with `needs human verification`
- Kubelet anonymous authentication enabled, or kubelet authorization set to `AlwaysAllow`. Critical when 10250 is also reachable from a workload network, High otherwise
- A default-mounted service-account token whose account can read Secrets or is bound to `cluster-admin`: High. With no binding beyond the defaults, Medium
- A production firewall policy in detection or count-only mode: Medium. The finding is that the control does not enforce, not that an attack succeeded
- MFA policy with a location exclusion that covers office or data-center ranges: Medium, or High when the excluded range includes servers that run internet-facing applications
- Non-administrators allowed to register applications: Medium
- An internet-reachable HTTP/2 termination layer deployed from the repo whose pinned version predates the vendor's fix for stream-reset floods: Medium with limits at their documented defaults, High when the same configuration raises concurrent-stream or requests-per-connection limits far above those defaults or switches a reset limit off. The finding is the unpatched terminator, with CWE-400; **HTTP/2 being enabled is never the finding**

### NOT Vulnerable
- S3 bucket with `acl = "private"` and a restrictive bucket policy; deliberately public buckets (static site assets, public datasets) — often marked `# snitch-allow: public-bucket` or named `*-public-assets-*`
- Security group with 80/443 ingress from `0.0.0.0/0` (public web server / load balancer)
- IAM wildcards scoped to the org's own ARNs (`Resource = "arn:aws:s3:::myaccount-internal-*"`) — wildcard within a tight scope
- Encrypted resources with KMS key references; Terraform variables sourcing `var.db_password` from Vault or SSM
- Kubernetes pods with `runAsNonRoot: true`, resource limits, read-only root filesystem; root-by-necessity system DaemonSets that drop capabilities
- Sealed Secrets or External Secrets Operator; `.tfvars` files listed in `.gitignore`
- Kubelet with `authentication.anonymous.enabled: false` and `authorization.mode: Webhook`, quoted
- `automountServiceAccountToken: false`, or a mounted token in a workload that calls the API with a narrowly bound account
- A firewall in prevention or block mode, quoted. One new rule in count mode beside rules that block is a tuning step, not a finding
- A conditional access policy with no location exclusion, or an exclusion limited to a break-glass account's documented path
- `http_tokens = "required"` with `http_put_response_hop_limit = 1`, or an egress NetworkPolicy / firewall rule that blocks the metadata address — quote the argument, not the resource name
- HTTP/2 terminated by a component the repo deploys, at a version at or after the vendor's fix, with stream and reset limits at their documented defaults or stricter. Quote the version pin and state the fixed version relied on and where it was read. The Pass covers the issue whose fix was established; where the later variant could not be established for the product, say so in the Pass as a scope note
- No listener in the repo enables HTTP/2 toward clients, where the product's documented default for the pinned version is off. Quote the listeners and name the files searched
- HTTP/2 support on its own, at any layer, is not a Finding

### Context Check
1. Is this infra production, staging, or dev? It matters only for a pattern whose risk depends on where it runs (see Confidence Scoring and Severity). A database port open to `0.0.0.0/0` is the same Finding in every environment
2. Is the resource scoped to a private VPC / cluster? Public-facing IaC needs tighter rules than internal-only
3. Are credentials stored in variables with values sourced from a secret manager?
4. Is the S3 bucket intentionally public (static website hosting) or a misconfiguration?
5. Are Kubernetes pods running with the minimum required privileges?
6. Is state file encryption and locking configured for Terraform?
7. Does the org have a documented exception? `# snitch-allow: <rule-id>` inline comments suppress flagged rules
8. Is the misconfig in a generated file (CDK output, Helm template render)? Flag at the source (the CDK / Helm template), not the rendered output
9. Does the workload carry an instance profile or service account worth stealing, and is its metadata endpoint reachable — IMDSv2 required, hop limit 1, or egress blocked?
10. Is the firewall policy attached to a production listener, and is any rule set to block?
11. For kubelet settings: is the file a node's real configuration or an example? Which networks reach 10250?
12. For identity policies: which networks does the exclusion name, and do application servers sit inside them?
13. For HTTP/2: which component terminates it, and is that component deployed from this repo or operated by a provider? What version is pinned, what is the vendor's fixed version, and which limits does the configuration override?

### Evidence Chain
A finding's Evidence block must show:
- The offending resource block / manifest snippet quoted with file:line (the exact `acl`, `cidr_blocks`, PolicyDocument, `securityContext`, line)
- The resource identity and its exposure context — what the resource is (S3 bucket, security group, pod spec) and whether it is production-facing, internet-reachable, or scoped to a private VPC/sandbox
- The absent **or ineffective** mitigation checked for. State which: a control that is *declared but not configured* is a distinct and more misleading case than one that is missing, because it reads as protection. For S3: no **effective** public-access block — the resource absent, **or** present with any of the four arguments omitted or `false`, given the provider defaults them to `false`. Likewise no KMS/`storage_encrypted`, no `runAsNonRoot`/resource limits, credentials not sourced from Vault/SSM. Quote the arguments you read, not the resource name you matched.
- Confirmation that no `# snitch-allow: <rule-id>` exception or deliberate-public naming convention covers the resource
- For generated files (CDK output, rendered Helm): the source template file:line, since the fix belongs there — not in the rendered output
- For an HTTP/2 stream-reset Finding, each at file:line: the listener line that enables HTTP/2; the evidence that this listener faces clients (the Service, load-balancer or port mapping in front of it); the version pin; the vendor's fixed version with the advisory named and the date it was read; every limit override, or the search that found none, with the files searched
- For an HTTP/2 Pass: the same chain ending in a fixed version and non-raised limits. An absence claim ("no limit is overridden", "no listener enables HTTP/2") names the directives searched for and the files searched

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them. An environment the repository does
not show is rated as production. Only a row that names production changes with the environment.

**Storage and resource policies**

| Evidence | Severity |
|---|---|
| A resource policy (bucket, queue, topic) with `Effect = "Allow"`, a wildcard principal and no constraining condition key, on a resource that is not deliberately public | **Critical** |
| `acl = "public-read-write"` or `AccessControl: PublicReadWrite`, with no `BucketOwnerEnforced` ownership controls declared for the bucket | **Critical** |
| `acl = "public-read"` or `AccessControl: PublicRead` on a bucket that is not deliberately public, with no `BucketOwnerEnforced` ownership controls declared for it | **High** |
| A public access block with any of the four arguments omitted or `false`, where a public policy or public ACL on the same bucket is in scope | **High**. The block is the control that would have stopped the grant. The exposure itself is rated on the grant's own Finding |
| The same ineffective public access block with no public grant on that bucket in scope | **Medium** |
| Encryption at rest off or unspecified on RDS, EBS or ElastiCache | **Medium** |
| No `DeletionPolicy` on a stateful resource | **Low** |

**Network and logging**

| Evidence | Severity |
|---|---|
| A security group, network security group or firewall rule that allows `0.0.0.0/0` or `::/0` on 22, 3389 or a datastore port | **High** |
| A rule that lets a workload network reach kubelet port 10250, where a kubelet configuration in scope enables anonymous authentication or `AlwaysAllow` | **High** |
| The same rule where the kubelet configuration in scope enforces both, or none is in scope | **Medium** |
| Default VPC in use; no CloudTrail; no VPC flow logs | **Low** |

**Identity, credentials and state**

| Evidence | Severity |
|---|---|
| An IAM policy that allows `"Action": "*"` on `"Resource": "*"`, attached in scope to a role that a workload assumes (instance profile, function, task or service-account role) | **Critical** |
| The same policy attached to any other principal, or with no attachment in scope | **High** |
| A credential value hardcoded in `.tf` or `.tfvars`, or a committed `kind: Secret` with base64 values | **High**. Category 3 owns the Finding when it is selected |
| A committed `terraform.tfstate` that holds a credential attribute. Name the attribute and redact the value | **High** |
| A committed `terraform.tfstate` with no credential attribute found; a remote state backend with encryption off | **Medium** |
| A remote state backend without locking | **Low** |
| IMDSv1 allowed (`http_tokens` unset or `"optional"`) on a workload for which a request path that fetches a caller-chosen URL is in scope | **High** |
| IMDSv1 allowed with no such request path in scope | **Medium** |
| `http_tokens = "required"` with `http_put_response_hop_limit` above 1 | **Low** |
| An MFA policy with a location exclusion, where the repository shows the excluded range holds servers that run internet-facing applications | **High** |
| The same exclusion where the excluded range is office or data-center addresses, or the repository does not show what it holds | **Medium** |
| Non-administrators allowed to register applications | **Medium** |

**Kubernetes workloads and nodes**

| Evidence | Severity |
|---|---|
| Kubelet anonymous authentication enabled or authorization `AlwaysAllow`, and a rule in scope lets a workload network or an outside network reach 10250 | **Critical** |
| The same kubelet settings with no such rule in scope | **High** |
| A non-zero kubelet `readOnlyPort`, and a rule in scope lets a workload network or an outside network reach that port | **Medium** |
| A non-zero kubelet `readOnlyPort` with no such rule in scope | **Low** |
| `privileged: true`; `hostNetwork`, `hostPID` or `hostIPC` set to `true`; a `hostPath` mount of `/var/run/docker.sock` or of a sensitive host directory | **High** |
| A default-mounted service-account token nothing uses, whose account can read Secrets or is bound to `cluster-admin`. Quote the binding | **High** |
| The same token with no binding beyond the defaults, or with the binding not in scope | **Medium** |
| A container that runs as root (no `runAsNonRoot: true` and no non-zero `runAsUser`) | **Medium** |
| An image tag that is `:latest` or unset | **Medium** |
| A workload namespace with no egress NetworkPolicy, on a cluster whose nodes carry an instance profile | **Medium** |
| No `resources.limits`; a workload on the default service account | **Low** |

**Edge**

| Evidence | Severity |
|---|---|
| An internet-reachable HTTP/2 terminator deployed from the repo, pinned before the vendor's fix, whose configuration raises a concurrent-stream or requests-per-connection limit far above the documented default or switches a reset limit off | **High** |
| The same terminator with limits at their documented defaults | **Medium** |
| An HTTP/2 item at Low confidence: a provider-operated terminator, a floating tag, a terminator that cannot be identified, or raised limits on a version that carries the fix | **Medium**, Low confidence, `needs human verification`. It is a Finding and is counted with the unconfirmed Findings in the Summary. It is not a confirmed Finding and not a Pass |
| A production firewall policy in detection or count-only mode | **Medium**. **Low** when the repository shows the policy guards a non-production listener only |

- **Two resources, two Findings.** A public access block and a bucket policy are different
  resources with different anchors, so an ineffective block and a public policy on one bucket are
  two Findings. The rows above keep them from both being rated as the exposure.
- **Kubelet keys.** `authentication.anonymous.enabled: true` and `authorization.mode: AlwaysAllow`
  in one kubelet configuration are one Finding that names both keys: together they are one way in.
  A non-zero `readOnlyPort` in the same configuration is a second Finding at the same anchor, with
  the key as its instance. It serves a different port and is fixed by a different key. The rule
  that opens 10250 is a different resource and a Finding of its own.
- **Several rows on one resource.** When one resource meets several rows and
  `references/finding-identity.md` counts it as one Finding, that Finding takes the highest tier it
  meets.
- **Deliberately public** has the meaning given under NOT Vulnerable.

### Confidence Scoring
- **HIGH**: The configuration is unambiguous in the file — literal `0.0.0.0/0` ingress on a sensitive port, `"Action": "*"` + `"Resource": "*"` + `Allow` together, `privileged: true`, `acl = "public-read"` on an app-data bucket, or a hardcoded `AKIA...` key — and the environment context (prod / public-facing) is established.
- **MEDIUM**: The pattern is present but context is partial — the value comes through one level of variable indirection (a variable whose name and use make the deciding fact literal, such as a subnet CIDR where the rule requires a security-group source, is this case and not the Low one), or encryption is merely unspecified (provider defaults may apply) rather than explicitly disabled.
- **Undetermined environment does not cap severity when the config is unsafe in every environment.** A bucket policy granting `Principal = "*"`, `0.0.0.0/0` to a database port, or a hardcoded long-lived key is a finding at full confidence whether it lands in prod or a sandbox — there is no environment in which it is correct. Reserve the environment-context downgrade for patterns whose risk genuinely depends on where they run (a permissive security group between private subnets, debug logging, a relaxed retention policy). A world-readable data bucket rated Medium because no `provider` block was in scope is a rubric failure, not a calibrated finding.
- **LOW**: The value cannot be resolved statically — HCL interpolation, `var.`/`local.` chains sourced outside the repo, subtle multi-doc YAML structure, or Helm templating that obscures the final rendered value. Tag `needs human verification`.
- **HTTP/2 — HIGH / MEDIUM**: HIGH when the termination layer, its client-facing listener, the version pin and the vendor's fixed version are all quoted. MEDIUM when the pin is exact but the vendor's advisory could not be read during the audit, so the fixed version rests on the list in this file.
- **HTTP/2 — LOW, `needs human verification`**: the terminating layer is a provider-operated load balancer or CDN, or is otherwise not deployed from this repository; or the version is a floating tag; or the termination layer cannot be identified; or limits are raised on a version that carries the fix. Name the layer as far as the repo shows it, and state what a person must verify: the product and version that terminates HTTP/2, the provider's published statement on stream-reset floods including the later variant, any reset or stream limits the provider exposes, and whether the origin can be reached around the edge. Report it as unknown. Do not report a confirmed Finding from HTTP/2 support, and do not record a Pass on the provider's reputation.

### Files to Check
- `*.tf`, `*.tfvars`, `terraform.tfstate` (should not be committed)
- `*.yaml`, `*.yml` (Kubernetes manifests, CloudFormation templates)
- `kustomization.yaml`, `helmfile.yaml`, `values.yaml`
- `.github/workflows/*.yml` (IaC deployment steps)
- `metadata_options` / `MetadataOptions` blocks in Terraform and CloudFormation; `NetworkPolicy` manifests
- `*.bicep` files
- `KubeletConfiguration`, kubeadm and k3s configuration, node bootstrap and user-data scripts
- ServiceAccount, Role and RoleBinding manifests
- Identity tenant files: `azuread_*` Terraform resources and exported conditional access or authorization policy JSON
- Proxy and ingress configuration (`nginx.conf`, ConfigMaps that carry one, `envoy.yaml`, `haproxy.cfg`, ingress-controller Deployments and Helm values), load-balancer and CDN resources, and the manifests that pin their images

### Reference
Walk every `*.tf` / CFN template / K8s manifest against the checks above (S3 / IAM / RDS / SG / secret-in-TF for Terraform + CloudFormation; runAsRoot / privileged / host-network / no-resource-limits / latest-tag for Kubernetes), reporting a rule ID and a per-resource fix for each. Precision is lower on subtle YAML structure and HCL interpolation, so calibrate confidence accordingly. If the project already runs a dedicated IaC scanner (tfsec, checkov, trivy), run it and reconcile against these checks rather than duplicating them.
