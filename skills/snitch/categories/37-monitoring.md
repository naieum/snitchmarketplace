## CATEGORY 37: Infrastructure Monitoring & Observability
> Type: posture · Groups: governance · CWE: CWE-778

> **Maps to common trust-center control language:** infrastructure performance monitored, log management utilized, intrusion detection utilized, vulnerability and system monitoring procedures established.

### Detection
- APM/monitoring packages: `@sentry/node`, `@datadog/datadog-api-client`, `dd-trace`, `newrelic`, `@elastic/apm-node`
- Metrics packages: `prom-client`, `@opentelemetry/*`, `hot-shots` (StatsD)
- Logging packages: `winston`, `pino`, `bunyan` (structured), vs raw `console.log`
- Alerting integrations: PagerDuty, OpsGenie, Slack webhook for alerts

### What to Search For
- APM/monitoring integration (Datadog, New Relic, Sentry, Grafana, Prometheus)
- Structured logging vs raw `console.log` in production
- Alert/notification configuration (PagerDuty, OpsGenie, Slack webhooks for alerts)
- Metric collection (StatsD, Prometheus client, custom metrics)
- Error tracking integration (Sentry DSN, Bugsnag, Rollbar)
- Uptime/health check endpoint existence
- Log levels configured (not all debug in production)
- Distributed tracing (OpenTelemetry, Jaeger, Zipkin)

### Actually Vulnerable

**Severity ceiling for observability posture: Medium.** Nothing in this category is a Critical or a
High on its own. Absent error tracking, logging, metrics or alerting does not hand an attacker
anything: it delays the moment someone notices, which is a detection property. This skill
reserves Critical for remote code execution, authentication bypass, and mass data exposure
(`references/standards-table.md`). Raise a finding here above Medium only when you can name an
attacker-reachable impact and evidence it at file:line, and say which. A debug log level that
writes a credential or personal data is that kind of impact, and Category 12 rates it on the
quoted log call; the log-level item here stays Medium. The two lists below are this category's
tiers, and they are final: do not apply the adjustments in `references/standards-table.md` on top
of them.

#### Medium
- No error tracking or APM integration in a production application (no Sentry, Datadog, New Relic, or equivalent)
- No structured logging library — production code relies entirely on `console.log` / `console.error`
- No alerting integration — errors captured but no notification channel (PagerDuty, OpsGenie, Slack)
- No metric collection for application performance (no Prometheus, StatsD, or cloud metrics)
- Log level set to `debug` or `trace` in production configuration
- No distributed tracing in a microservices architecture

#### Low
- Structured logging library installed but no log correlation IDs (request tracing across services)
- Error tracking DSN hardcoded instead of environment variable
- No custom application metrics beyond default framework metrics

### NOT Vulnerable
- Sentry, Datadog, or New Relic properly configured with DSN from environment variables
- Structured logging with `winston` or `pino` producing JSON output
- AlertManager, PagerDuty, or OpsGenie integration for critical errors
- OpenTelemetry or equivalent distributed tracing configured
- Prometheus metrics endpoint exposed for scraping
- Log levels properly configured per environment (debug in dev, info/warn in prod)

### Context Check
1. Is this a production application or a prototype/hobby project?
2. Is monitoring handled at infrastructure level (cloud provider monitoring, Vercel analytics)?
3. Does the structured logging library produce JSON or plain text?
4. Are alerts routed to an on-call system or just logged?

### Evidence Chain
- What was searched: APM/logging/metrics/alerting packages in the manifest and init/instrumentation files, with file:line for whatever exists
- For absences: the manifest and entry points checked, showing no monitoring, logging, metrics, or alerting integration was found
- For misconfigurations: the config snippet at file:line (log level `debug` in production config, hardcoded DSN, missing correlation IDs)
- The impact link: the production signal (errors, latency, intrusions) that goes unobserved or unalerted because of the gap
- A note on whether infrastructure-level monitoring (cloud provider, Vercel analytics) was ruled in or out per the Context Check

### Confidence Scoring
- **High**: the configuration is unambiguous at file:line — log level `debug`/`trace` in a production config, a hardcoded DSN — or no monitoring package anywhere in the manifest of a clearly production application whose deployment, shown in the repository or stated for the scan, attaches no agent, sidecar or platform monitor.
- **Medium**: no in-repo monitoring found in a clearly production application whose deployment configuration names a platform that has monitoring of its own, configured outside the files read; or a structured logger or error tracker is present while alerting/correlation cannot be verified from code alone.
- **Low**: cannot establish that the application is production, or how it is deployed is not in the repository and not stated, so monitoring injected at deploy time (sidecars, agents, environment) cannot be ruled out — tag `needs human verification`.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/instrument*.{ts,js}`, `**/tracing*.{ts,js}`, `**/telemetry*.{ts,js}`
- `**/logger*.{ts,js}`, `**/logging*.{ts,js}`
- `**/sentry*.{ts,js}`, `**/datadog*.{ts,js}`, `**/newrelic*.{ts,js}`
- `**/metrics*.{ts,js}`, `**/monitoring*.{ts,js}`
- `.env*` (check for `SENTRY_DSN`, `DD_API_KEY`, `NEW_RELIC_LICENSE_KEY`)
