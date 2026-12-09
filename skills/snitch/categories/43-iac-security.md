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
- Workload namespace with no egress NetworkPolicy, on a cluster whose nodes carry an instance profile
- Kubelet anonymous authentication enabled, or kubelet authorization set to `AlwaysAllow`. Critical when 10250 is also reachable from a workload network, High otherwise
- A default-mounted service-account token whose account can read Secrets or is bound to `cluster-admin`: High. With no binding beyond the defaults, Medium
- A production firewall policy in detection or count-only mode: Medium. The finding is that the control does not enforce, not that an attack succeeded
- MFA policy with a location exclusion that covers office or data-center ranges: Medium, or High when the excluded range includes servers that run internet-facing applications
- Non-administrators allowed to register applications: Medium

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

### Context Check
1. Is this infra production, staging, or dev? A wide-open Postgres on `0.0.0.0/0` is critical in prod, acceptable in a sandbox VPC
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

### Evidence Chain
A finding's Evidence block must show:
- The offending resource block / manifest snippet quoted with file:line (the exact `acl`, `cidr_blocks`, PolicyDocument, `securityContext`, line)
- The resource identity and its exposure context — what the resource is (S3 bucket, security group, pod spec) and whether it is production-facing, internet-reachable, or scoped to a private VPC/sandbox
- The absent **or ineffective** mitigation checked for. State which: a control that is *declared but not configured* is a distinct and more misleading case than one that is missing, because it reads as protection. For S3: no **effective** public-access block — the resource absent, **or** present with any of the four arguments omitted or `false`, given the provider defaults them to `false`. Likewise no KMS/`storage_encrypted`, no `runAsNonRoot`/resource limits, credentials not sourced from Vault/SSM. Quote the arguments you read, not the resource name you matched.
- Confirmation that no `# snitch-allow: <rule-id>` exception or deliberate-public naming convention covers the resource
- For generated files (CDK output, rendered Helm): the source template file:line, since the fix belongs there — not in the rendered output

### Confidence Scoring
- **HIGH**: The configuration is unambiguous in the file — literal `0.0.0.0/0` ingress on a sensitive port, `"Action": "*"` + `"Resource": "*"` + `Allow` together, `privileged: true`, `acl = "public-read"` on an app-data bucket, or a hardcoded `AKIA...` key — and the environment context (prod / public-facing) is established.
- **MEDIUM**: The pattern is present but context is partial — the value comes through one level of variable indirection, or encryption is merely unspecified (provider defaults may apply) rather than explicitly disabled.
- **Undetermined environment does not cap severity when the config is unsafe in every environment.** A bucket policy granting `Principal = "*"`, `0.0.0.0/0` to a database port, or a hardcoded long-lived key is a finding at full confidence whether it lands in prod or a sandbox — there is no environment in which it is correct. Reserve the environment-context downgrade for patterns whose risk genuinely depends on where they run (a permissive security group between private subnets, debug logging, a relaxed retention policy). A world-readable data bucket rated Medium because no `provider` block was in scope is a rubric failure, not a calibrated finding.
- **LOW**: The value cannot be resolved statically — HCL interpolation, `var.`/`local.` chains sourced outside the repo, subtle multi-doc YAML structure, or Helm templating that obscures the final rendered value. Tag `needs human verification`.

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

### Reference
Walk every `*.tf` / CFN template / K8s manifest against the checks above (S3 / IAM / RDS / SG / secret-in-TF for Terraform + CloudFormation; runAsRoot / privileged / host-network / no-resource-limits / latest-tag for Kubernetes), reporting a rule ID and a per-resource fix for each. Precision is lower on subtle YAML structure and HCL interpolation, so calibrate confidence accordingly. If the project already runs a dedicated IaC scanner (tfsec, checkov, trivy), run it and reconcile against these checks rather than duplicating them.
