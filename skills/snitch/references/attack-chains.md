# Attack Chain Correlation

After generating all findings, analyze them for attack chains before finalizing the report.

## Common Chain Patterns

Check if multiple findings combine into a higher-severity exploit:

| Chain | Finding A | Finding B | Combined Impact | Escalated CVSS |
|-------|-----------|-----------|-----------------|----------------|
| Unauth DB Access | Missing auth on endpoint | SQL injection on same endpoint | Full database compromise without login | 9.8 |
| Session Hijack | XSS vulnerability | Missing CSP headers | Attacker steals session cookies via injected script | 9.1 |
| Cloud Takeover | SSRF vulnerability | Cloud credentials in env | Attacker reaches cloud metadata via SSRF, steals IAM credentials | 9.8 |
| RCE via Upload | File upload no validation | Path traversal | Attacker uploads malicious file to executable path | 9.8 |
| Credential Theft | Hardcoded secret in code | Public repository | Secret exposed to anyone with repo access | 9.5 |
| Brute Force | Missing rate limiting | Weak auth config | Attacker brute-forces login without throttling | 8.5 |
| Data Exfil | IDOR vulnerability | Missing logging | Attacker accesses other users' data undetected | 8.8 |
| Supply Chain | Vulnerable dependency | No SBOM/audit | Known exploit in unmonitored package | 8.0 |
| DB Host Takeover | SQL injection | Superuser runtime role, host-reaching grant, or stacked-statement driver option | Injection reads server files and runs programs on the database host | 9.9 |
| Web Shell via Upload | Extension deny-list or other type-check bypass | Upload directory where the server executes scripts | Attacker uploads a script and runs it on the web server | 9.8 |
| Cloud Access via Served File | Backup or configuration file in a served directory | Long-lived cloud or service credential inside that file | Anyone who requests the file can sign in to the cloud control plane | 9.8 |
| Cluster Takeover | Any finding or chain that gives code execution on a host inside the network | Kubelet API open to unauthenticated callers and reachable from that host | Attacker runs commands in every pod on the node and reads their service-account tokens | 9.9 |

## Process

1. After all individual findings are collected, check each pair for chain relationships
2. Two Findings form a chain only when all of these hold:
   - both are confirmed Findings in this report, at Medium or High confidence and not suppressed;
   - they act on the same component: the same route, the same connection or data store, the
     same file, or the same host;
   - the pair matches a row of the table above, or one Finding removes a precondition the other
     needs (sign-in, a network position, a secret, a role) or carries its effect to an asset or
     host the other alone cannot reach. State that in one sentence. Two Findings that each do
     harm on their own, on the same component, with neither enabling the other, are not a
     chain.
   Two Findings in different deployments that share no connection, credential or host are not a
   chain.
3. Only report chains where ALL links exist as confirmed findings
4. A chain's CVSS is the HIGHER of: the escalated score, or the maximum individual score. Only a
   table row has an escalated score. A chain that matches no row keeps the highest link's
   severity and score, and its Severity line reads `[that severity] (not escalated; no table
   row)`. It is still reported when step 2 holds, because the path is what the reader acts on
5. A chain can extend. When a chain's combined impact is code execution on a host, treat that
   chain as Finding A of any row whose Finding A is code execution on a host, and check the
   remaining Findings for that row's Finding B. A Finding from a category that was not scanned
   cannot be a link. Report the longer chain in place of the shorter one, and list every link
   under **Path**

## Report Format

Add this section after individual findings, before Validation Signals (`references/report-template.md` holds its place):

```
## Attack Chains

### Chain 1: [Chain Name]
- **Severity:** Critical (escalated from High + High)
- **Path:** [Finding A title] (file:line) + [Finding B title] (file:line)
- **Scenario:** [1-2 sentence description of how an attacker would exploit this chain]
- **Combined CVSS:** 9.8
- **Fix priority:** P1 -- fix [which finding] first to break the chain
```

## Rules
- Only report chains where every link is a real finding (not hypothetical)
- When more than one Finding fills the same slot of a row, report one chain and list each of them under **Path**
- Maximum 5 chains per report (focus on highest severity)
- If no chains found, omit this section entirely (don't say "no chains found")
- Chains raise the overall risk rating only when they escalate severity, which only a table row
  does
