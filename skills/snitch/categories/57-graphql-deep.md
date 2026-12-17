## CATEGORY 57: GraphQL Deep Security
> Type: posture · Groups: — · CWE: CWE-862

> **Owns everything GraphQL-configuration-shaped:** introspection, query depth and complexity,
> aliasing and batching, field-level authorization, persisted queries. Categories 44 (API Security)
> and 51 (Debug Endpoints) detect a GraphQL surface and defer here rather than restating these rules
> — only this file carries the framework-default readings that keep them from firing on correct code.

### Detection
- GraphQL server imports: `apollo-server`, `@apollo/server`, `graphql-yoga`, `mercurius`, `express-graphql`, `graphql-go`, `gqlgen`, `strawberry`, `ariadne`, `graphene`, `spring-boot-starter-graphql`, `hasura`
- GraphQL schema definitions (`.graphql`, `.gql` files, `typeDefs`, `gql` template literals)
- Resolver implementations and context configuration
- GraphQL middleware and plugin registrations

### What to Search For

**Introspection Enabled in Production:**
- Apollo Server without `introspection: false` in production configuration
- graphql-yoga without disabling introspection via plugin or configuration
- Mercurius without `graphiql: false` and introspection restriction
- Spring GraphQL without `spring.graphql.graphiql.enabled=false`
- Hasura without `HASURA_GRAPHQL_ENABLE_ALLOWLIST` in production
- gqlgen without introspection middleware restriction
- Any GraphQL server responding to `__schema` queries in production

**No Query Depth Limiting:**
- Apollo Server without `depthLimit` plugin or validation rule
- Missing `graphql-depth-limit` or equivalent depth-limiting library
- graphql-yoga without depth limit plugin
- Mercurius without `queryDepth` option
- gqlgen without depth middleware
- Spring GraphQL without `QueryComplexityInstrumentation` or depth limiting
- Strawberry without depth limit extension

**No Query Complexity Analysis:**
- No cost analysis plugin (e.g., `graphql-query-complexity`, `graphql-cost-analysis`)
- No field-level cost directives or annotations on expensive fields
- Missing complexity calculation for list fields, connections, and nested queries
- No maximum complexity threshold configured
- Spring GraphQL without `MaxQueryComplexityInstrumentation`

**Circular Fragment References:**
- No validation rule for circular fragment detection
- Missing `NoFragmentCyclesRule` or equivalent in custom validation rules
- Schemas that allow deeply nested types referencing each other without depth control

**Alias-Based Batching Attacks:**
- No limit on the number of aliases in a single query
- Missing alias count validation (allows multiplying mutations via aliases)
- No per-operation rate limiting (only per-request rate limiting)
- Mutations without idempotency keys that can be batched via aliases

**No Field-Level Authorization:**
- Resolvers returning data without checking the requesting user's permissions
- Sensitive fields (email, payment info, admin flags) accessible to all authenticated users
- No `@auth` directive, `AuthScope` decorator, or resolver-level permission checks
- Hasura without column-level permissions per role
- Missing field-level authorization in Strawberry `@strawberry.type` permission classes
- gqlgen resolvers without context-based authorization checks

**Mutation Rate Limiting Missing:**
- Mutations (create, update, delete, password reset, send email) without rate limiting
- No per-user or per-IP throttling on mutation operations
- Rate limiting only applied at HTTP level (not at GraphQL operation level)
- Subscription endpoints without connection limits

**Persisted Queries Not Enforced:**

An enforced operation allowlist and enforced depth-plus-cost limits are two ways to bound what a
caller can ask for. A server that enforces either one is a Pass for the other: arbitrary queries
under depth and cost limits are not a Finding, and neither is a missing depth limit on a server
that runs only allowlisted operations. The Finding is a production server with neither.

- Apollo Server without `persistedQueries` configuration in production
- Accepting arbitrary query strings instead of only persisted query hashes
- No allowlist of approved operations in production
- `allowBatchedHttpRequests: true` without operation allowlisting

**N+1 in Resolvers Without DataLoader (a note, not a Finding of its own):** an unbatched resolver is a performance matter. Mention it only as Evidence for a depth or complexity Finding, where it multiplies the cost of a nested query.
- Nested resolvers that query the database individually per parent record
- No `DataLoader` usage for batching related entity lookups
- Django/Strawberry resolvers without `django-dataloader` or prefetch optimization
- gqlgen resolvers without generated dataloaders
- Spring GraphQL without `BatchLoaderRegistry`

### Actually Vulnerable
- Apollo Server in production with an explicit `introspection: true` and no query depth limit -- allows schema extraction and deeply nested denial-of-service queries. Note the default is `NODE_ENV !== 'production'`, so introspection is already off in a correctly-configured production deploy; the finding is the explicit override, or a deploy where `NODE_ENV` is unset or is overridden by Apollo's `nodeEnv` option
- Resolver that returns `User` with `passwordHash` field, no `@auth` directive -- any authenticated user can query sensitive fields
- Mutation resolver for `transferFunds(amount, to)` with no rate limiting and no alias restriction -- attacker sends 100 aliased mutations in one request
- GraphQL endpoint accepting arbitrary queries in production with no persisted query enforcement and no depth and cost limits -- allows any crafted query
- Nested resolver: `posts -> comments -> author -> posts -> comments` with no depth limit and no DataLoader -- exponential database queries and N+1 performance degradation
- Hasura deployment with admin secret but no role-based column permissions -- all fields accessible to the `user` role

### NOT Vulnerable
- Apollo Server with `introspection: false`, `depthLimit(10)`, and `createComplexityLimitRule(1000)` in production
- Field-level authorization via `@auth` directive or resolver middleware checking user roles
- Persisted queries enforced via allowlist; arbitrary queries rejected in production
- DataLoader used for all nested entity resolution, preventing N+1
- Alias count limited via custom validation rule or complexity cost accounting
- Mutations rate-limited per user via Redis-backed throttle middleware
- Introspection enabled only in development/staging environments
- Public API where introspection is intentionally enabled and the repository itself publishes the schema (a committed SDL file served or linked from public documentation). A comment or README that only claims the API is public is the Low case below
- Hasura with granular role-based permissions on all tables and columns

### Context Check
1. Is introspection explicitly disabled in the production configuration?
2. Are query depth and complexity limits configured with reasonable thresholds?
3. Is field-level authorization enforced on sensitive fields (not just type-level)?
4. Are mutations rate-limited at the GraphQL operation level (not just HTTP level)?
5. Are persisted queries or an operation allowlist enforced in production?
6. Are DataLoaders used for nested resolvers that fetch related entities?
7. Is alias count or per-operation cost accounted for in rate limiting?

### Evidence Chain
These are separate checks. Before reporting a Finding, verify each item that applies to it:
1. [ ] Checked GraphQL server configuration for `introspection` setting in production
2. [ ] Verified query depth limiting is configured (not just imported but actually applied)
3. [ ] Checked for query complexity analysis plugin or cost directives on expensive fields
4. [ ] Verified field-level authorization on sensitive fields (email, payment info, admin flags)
5. [ ] Checked if alias count or per-operation cost is accounted for in rate limiting
6. [ ] Verified DataLoader usage for nested resolvers that fetch related entities
7. [ ] Confirmed persisted queries or operation allowlist is enforced in production

### Severity

Use the first row that the quoted evidence meets. These tiers are final: do not apply the
adjustments in `references/standards-table.md` on top of them.

**Field-level authorization**

| Evidence | Severity |
|---|---|
| A resolver that needs no authentication returns a credential field (a password hash, an API or session token) or the personal fields of any user | **Critical** |
| A resolver returns a credential field of another user to any signed-in caller. Name the field | **High** |
| A resolver returns personal, payment or privilege fields of another user (email, phone, payment data, admin flags) to any signed-in caller, and no credential field | **Medium** |
| Hasura with no column permissions for a role | The tier of the row above that the readable columns meet |

**Operation limits**

| Evidence | Severity |
|---|---|
| A mutation that checks a one-time code, a password or a reset token can be repeated by aliases or batching in one request, with no attempt count per account or per code in the resolver | **High** |
| Any other mutation that can be repeated by aliases or batching with no per-operation limit, or a mutation with no rate limit at all, on an endpoint that needs no authentication | **Medium** |
| The same on an endpoint that needs authentication | **Low** |
| A production server with neither an enforced operation allowlist nor depth and cost limits, where every operation needs authentication and an HTTP rate limit on the endpoint is quoted | **Low** |
| A production server with neither an enforced operation allowlist nor depth and cost limits | **Medium** |
| A depth limit with no cost, complexity or alias bound, and no allowlist | **Low** |
| No fragment-cycle validation where custom rules replace the defaults; a subscription endpoint with no connection limit | **Low** |

**Schema exposure**

| Evidence | Severity |
|---|---|
| Introspection on in production: an explicit `introspection: true`, or a deploy where the environment default leaves it on | **Low** |
| Introspection on, with only a comment or README saying the API is public | **Low**, Low confidence, `needs human verification` |

- **Two rules at one anchor.** Introspection and missing operation bounds on one server
  constructor are two Findings with two tiers. Missing depth, complexity and alias limits on one
  server are one Finding.
- **Authentication alone does not lower the bounds row.** A session anyone can register for is not
  a limit. The Low row needs both halves quoted: authentication on every operation and the HTTP
  rate limit.
- **Aliased code checks.** An HTTP rate limit and a depth limit do not meet the attempt-count
  condition. Neither counts aliases.
- An unbatched resolver is not a Finding and has no tier.

### Confidence Scoring
- **HIGH**: GraphQL server in production with introspection enabled, no query depth limit, no complexity analysis, and sensitive fields accessible without field-level authorization. Or mutations can be batched via aliases with no alias count restriction.
- **MEDIUM**: Some protections exist (depth limit) but complexity analysis is missing. Or field-level auth exists on some fields but not all sensitive ones.
- **LOW**: Introspection is enabled and only a comment or README claims the API is public, or the limit that would decide the Finding (an allowlist, a rate limit, a depth rule) is applied by a gateway the repository does not contain: tag `needs human verification` and name what to read. An endpoint with no depth or cost limit that is behind authentication and a quoted HTTP rate limit is not a Low-confidence item: everything about it is known. It is a Finding at the confidence its evidence supports and at Low severity (see Severity).
- **Not a Finding**: record a Pass with evidence for each check that ran clean — for example Apollo Server with introspection off in production, `depthLimit()` and complexity limit rules (or an enforced operation allowlist), field-level authorization on sensitive fields, and DataLoaders for nested resolvers. This is a Pass, not a Skip: a Skip is a check that did not run.

### Files to Check
- `**/graphql/**`, `**/schema/**`, `**/resolvers/**`, `**/typeDefs/**`
- `**/schema.graphql`, `**/schema.gql`, `**/*.graphql`
- `**/dataloaders/**`, `**/loaders/**`
- GraphQL server configuration and plugin setup files
- `**/directives/**` (custom auth directives)
- `**/permissions/**`, `**/guards/**` (field-level auth)
- Hasura metadata directory (`metadata/`, `migrations/`)
- `graph/schema.resolvers.go`, `graph/model/` (gqlgen)
