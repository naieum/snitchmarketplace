## CATEGORY 58: Message Queue Security
> Type: posture · Groups: — · CWE: CWE-284

### Detection
- Message broker client imports: `kafkajs`, `kafka-node`, `amqplib`, `amqp-connection-manager`, `bullmq`, `bull`, `bee-queue`, `nats`, `@aws-sdk/client-sqs`, `@aws-sdk/client-sns`, `boto3` (SQS/SNS), `pika` (Python RabbitMQ), `confluent-kafka`, `sarama` (Go Kafka), `go-amqp`, `spring-kafka`, `spring-amqp`, `ioredis` (Pub/Sub)
- Queue/topic producer and consumer definitions
- Message broker connection configuration files
- Dead letter queue and retry policy configuration

### What to Search For

**Queue Connections Without TLS:**
- Kafka `brokers` configuration using plaintext ports (9092) instead of SSL ports (9093)
- KafkaJS with no `ssl: true` or missing SSL certificate configuration
- RabbitMQ connection strings using `amqp://` instead of `amqps://`
- NATS connections using `nats://` instead of `tls://` or without TLS options
- Redis Pub/Sub connections without `tls: {}` option
- Go `sarama.Config` without `Net.TLS.Enable = true`
- Spring Kafka without `spring.kafka.ssl.*` properties

**Default/Weak Credentials for Message Brokers:**
- RabbitMQ connections using `guest:guest` credentials
- Kafka with no SASL authentication configured
- Default credentials in broker connection strings (admin/admin, rabbit/rabbit)
- Credentials hardcoded in source files rather than environment variables
- NATS connections without authentication tokens or user credentials
- Redis Pub/Sub without `password` or `AUTH` configuration

**Missing Message Encryption at Rest:**
- AWS SQS queues with server-side encryption switched off: `sqs_managed_sse_enabled = false` (Terraform) or `SqsManagedSseEnabled: false` with no `KmsMasterKeyId`. A queue that sets neither is not a Finding by itself: Amazon SQS has encrypted newly created queues with SQS-managed keys by default since October 2022 (AWS announcement and SQS developer guide, read 2026-12-16). Where the project's own requirements call for a customer-managed key, report the missing `KmsMasterKeyId` against that requirement and quote it
- SNS topics without `KmsMasterKeyId` encryption
- Kafka topics without encryption-at-rest configuration
- RabbitMQ without disk encryption or message-level encryption
- Sensitive data (PII, credentials, payment info) sent as plaintext message payloads

**No Dead Letter Queue Configuration:**
- SQS queues without `RedrivePolicy` (no DLQ) — availability posture; Low (see Severity)
- BullMQ jobs without `attempts` and `backoff` configuration and no failed job handling
- RabbitMQ queues without `x-dead-letter-exchange` argument
- Kafka consumers without error topic or DLQ pattern for failed messages
- Spring Kafka without `DeadLetterPublishingRecoverer` or error handling configuration
- No alerting or monitoring on dead letter queues

**Unbounded Queue Consumers (No Backpressure):**
- Kafka consumers that raise `maxBytesPerPartition`, `maxBytes` or `partitionsConsumedConcurrently` far above the client defaults with no limit on processing. Leaving them unset is not a Finding: KafkaJS defaults are bounded (1 MB per partition, 10 MB per fetch, one partition at a time)
- BullMQ workers with a high `concurrency` and no `limiter`, on a queue with no cap on what can be enqueued. A missing `concurrency` option is not a Finding: a BullMQ worker without it processes one job at a time
- RabbitMQ consumers with no `prefetch` count (`channel.prefetch(...)`)
- SQS consumers polling with `MaxNumberOfMessages: 10` but no concurrency limit on processing
- NATS subscriptions without `maxMsgs` or pending message limits
- Go consumers processing messages in unbounded goroutine spawning

**Missing Message Validation on Consumer Side:**
- Consumer handlers that deserialize and process messages without schema validation
- No JSON schema, Avro, or Protobuf schema validation on incoming messages
- Missing type checking or field validation after `JSON.parse(message.value)`
- Consumer trusting message content for file paths, URLs, SQL, or shell commands
- No message format versioning or backwards-compatible deserialization

**Topic/Queue ACLs Too Permissive:**
- Kafka ACLs granting `*` (all operations) to broad principal groups
- RabbitMQ vhost permissions with `.* .* .*` (full access to all resources)
- AWS SQS/SNS IAM policies with `sqs:*` or `sns:*` actions
- NATS without subject-level authorization rules
- Any user/service able to publish to or consume from any topic/queue

**No Message TTL:**
- SQS queues without `MessageRetentionPeriod` or set to maximum (14 days) without reason
- RabbitMQ queues without `x-message-ttl` argument
- BullMQ jobs without `removeOnComplete` or `removeOnFail` TTL configuration
- Kafka topics with infinite retention (`retention.ms: -1`) storing sensitive data
- No cleanup policy for processed or stale messages

### Actually Vulnerable
- KafkaJS configuration with `brokers: ['kafka:9092']` and no `ssl` or `sasl` options -- plaintext connection with no authentication
- RabbitMQ connection: `amqp://guest:guest@rabbitmq:5672` -- default credentials over unencrypted connection
- Consumer handler: `const data = JSON.parse(msg.content); exec(data.command)` -- arbitrary command execution from queue message
- Kafka ACL granting `Allow` on `Topic:*` to `User:*` -- any authenticated user can read/write all topics
- BullMQ queue that an unauthenticated endpoint can enqueue to with no rate limit or size cap -- attacker-controlled backlog and worker cost. The defect is the uncapped enqueue path, not a missing `concurrency` option
- SNS topic without `KmsMasterKeyId` publishing PII in plaintext -- data at rest not encrypted
- RabbitMQ consumer with no `prefetch` count -- broker can flood consumer, causing OOM

### NOT Vulnerable
- KafkaJS with `ssl: true` and `sasl: { mechanism: 'scram-sha-256', username: process.env.KAFKA_USER, password: process.env.KAFKA_PASS }`
- RabbitMQ with `amqps://` connection, credentials from vault/secret manager, and `prefetch(10)`
- SQS queue with `KmsMasterKeyId`, `RedrivePolicy` pointing to DLQ, and `MessageRetentionPeriod` set appropriately
- Consumer that validates messages against Avro/Protobuf schema before processing
- Kafka ACLs with per-topic, per-service-account granular permissions
- BullMQ with `concurrency: 5`, `limiter: { max: 100, duration: 60000 }`, and `removeOnComplete: { age: 3600 }`
- Local development message brokers without TLS (explicitly for local dev)
- Queues within the same VPC with network-level isolation and security groups, and broker authentication over TLS. The same isolation with a plaintext broker connection is the Low row in Severity, not a Pass

### Context Check
1. Are broker connections using TLS/SSL in production?
2. Are broker credentials sourced from environment variables or a secret manager (not hardcoded)?
3. Are dead letter queues configured for handling failed messages?
4. Is there backpressure/concurrency control on consumers (prefetch, concurrency limits)?
5. Are incoming messages validated against a schema before processing?
6. Are topic/queue ACLs following least-privilege principles?
7. Is message TTL and retention configured appropriately for the data sensitivity?

### Evidence Chain
A Finding rests on the items below that belong to its own check. It does not need all seven. Establish each item that applies and quote it:
1. [ ] Transport: the broker connection is plaintext (the URL scheme or the absent TLS option quoted)
2. [ ] Credentials: default or hardcoded credentials quoted, or the absent authentication option named
3. [ ] Dead letters: the queue or consumer definition searched for a dead letter target (`RedrivePolicy` for SQS, `x-dead-letter-exchange` for RabbitMQ), with the result
4. [ ] Validation: what the consumer does with the message before it reaches a sink, and the schema check quoted or shown absent
5. [ ] Backpressure: the prefetch count or concurrency limit quoted or shown absent
6. [ ] Encryption at rest: the queue or topic encryption setting quoted, where the payload carries sensitive data
7. [ ] Every Finding: the evidence that this is a production broker (not a local development docker-compose service)

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them. A broker the repository does not
show to be local development is rated as production.

| Evidence | Severity |
|---|---|
| Message content reaches a shell command, a SQL string, a file path or an outbound URL with no validation between the parse and the sink, and the quoted evidence shows a caller with no authentication can put that content on the queue | **Critical** |
| The same flow where the content comes from a signed-in user, from another service, or from a producer that is not in scope | **High** |
| A consumer whose error path goes on to process a message whose authorization or validation check threw | **High** |
| A broker credential hardcoded in source | **High**, the tier Category 3 gives it. Category 3 owns the Finding when it is selected |
| A broker listener with no authentication or with default credentials, where configuration in scope publishes it outside the private network (a public load balancer, a firewall rule open to `0.0.0.0/0`, a public port mapping in a production deployment file) | **High** |
| A plaintext or unauthenticated broker connection, or a broad ACL, where the repository shows network isolation that admits only the named client services | **Low** |
| A production broker connection with no authentication or with default credentials (`guest:guest`, no SASL, no NATS credentials, no Redis password), with or without TLS | **Medium** |
| A production broker connection that authenticates and has no TLS | **Medium** |
| An ACL or policy that grants every operation on every topic or queue to a broad principal: Kafka `Allow` on `Topic:*` to `User:*`, RabbitMQ `.* .* .*`, `sqs:*` or `sns:*`, NATS with no subject authorization | **Medium** |
| An endpoint with no authentication that can enqueue with no rate limit and no size cap | **Medium** |
| A consumer with no bound on what it takes at once: no `prefetch`, unbounded goroutines, raised fetch limits with no processing limit, high `concurrency` with no `limiter` on an uncapped queue | **Medium** |
| Encryption at rest switched off on a queue or topic whose quoted payload carries personal, credential or payment data | **Medium** |
| Encryption at rest switched off with no such payload in scope; infinite or maximum retention | **Low** |
| No dead letter target, no retry policy, no failed-job handling, no alert on the dead letter queue | **Low** |
| No message TTL or cleanup policy; no format versioning | **Low** |
| A consumer with no schema validation whose message content reaches none of the sinks in the first row | **Low** |

- **Dead letters.** A message that is dropped or retried forever is a reliability defect with no
  attacker in it. The tier is Low and never above Medium.
- **Isolation is evidence, not an assumption.** The Low row for an isolated network needs the
  rule quoted that admits only the clients. With no rule in scope, rate the Finding by the row it
  would otherwise meet. Whether the broker is production at all is a confidence question (see
  Confidence Scoring).
- **One call, one Finding.** A client with neither TLS nor authentication is one Finding at
  Medium. Missing validation at the anchor of a message-to-sink Finding is part of that Finding.
- **One message, one sink, one Finding.** Several fields of one consumed message that reach one
  sink (three fields interpolated into one command string, two into one query) are one Finding,
  with each field named in the Evidence. They are not siblings under
  `references/finding-identity.md` Counting: the rule that fails is the consumer's trust in the
  message, and validating the message or replacing the sink fixes every field at once. The same
  message reaching two different sinks is two Findings.
- A Low-confidence item takes the tier of the row it would meet if the unknown were confirmed.

### Confidence Scoring
- **HIGH**: Broker connection uses plaintext protocol with default credentials (`guest:guest`, no SASL). Or consumer processes message content directly in shell commands or SQL queries. Or a consumer that fails open — an error path that goes on to process a message whose authorization or validation check threw. Acknowledging and dropping such a message is fail-closed and belongs to the Medium reliability case.
- **MEDIUM**: Broker uses TLS but credentials are hardcoded in source. Or a missing DLQ / retry policy, which is availability posture — a silently dropped message is a reliability defect, not attacker impact. Or consumers lack schema validation but the message payloads are simple and from trusted producers.
- **LOW**: The files do not show whether the broker is production, or the setting that would decide the Finding (a broker-side ACL, a listener's TLS configuration) is managed outside the repository and was not read: tag `needs human verification` and name what to read. A plaintext connection or a broad ACL inside a network whose isolation rules are quoted from the repository is not a Low-confidence item: everything about it is known. It is a Finding at the confidence its evidence supports and at Low severity (see Severity). A broker the repository shows to be local development only is a Pass (see NOT Vulnerable), not a Low Finding.
- **Not a Finding**: record a Pass with evidence for each check that ran clean, and a Skip with its reason only where the category has no surface in the project. The clean cases: Broker with TLS, SASL authentication from secrets manager, DLQ configured, consumers validating messages against Avro/Protobuf schemas, per-topic ACLs, and appropriate message TTLs.

### Files to Check
- Also search relevant source across present ecosystems: `**/*.{py,go,rb,java,kt,php,cs,rs}` and their service/config/template directories; verify by content when filenames differ.
- `**/queue/**`, `**/jobs/**`, `**/workers/**`, `**/consumers/**`, `**/producers/**`
- `**/kafka/**`, `**/rabbitmq/**`, `**/sqs/**`, `**/sns/**`, `**/nats/**`
- `**/bull*.ts`, `**/bull*.js`, `**/processor*.ts`
- `docker-compose.yml`, `docker-compose.yaml` (broker service definitions)
- `**/config/queue*`, `**/config/broker*`, `**/config/messaging*`
- Terraform/CloudFormation files defining SQS, SNS, or MSK resources
- `application.yml`, `application.properties` (Spring Kafka/AMQP configuration)
