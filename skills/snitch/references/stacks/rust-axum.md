# Stack hardening: Rust / Axum

Load on `axum` in `Cargo.toml` or `Cargo.lock`, usually beside `tower`, `tower-http`, `tokio`, and
`sqlx` or `diesel`. Content signals that work when the layout is unconventional: `use axum::`,
`Router::new()`, `axum::serve(`, `tower_http::`, `impl FromRequestParts`, `sqlx::query`,
`QueryBuilder`, and `diesel::` imports in `.rs` files. More than one stack guide can load for one
project (for example a SvelteKit front end beside this service); read each that matches.

This guide informs framework-default checks only. The category file owns the detailed
unsafe-argument rules. When the two disagree, read the installed version and configuration, record
both rules, and never drop a check silently.

## Establish first

- **Versions.** Read `Cargo.lock` for `axum`, `tower-http`, `sqlx`, `diesel` and `serde_json`. The
  defaults below were checked for axum 0.8, tower-http 0.7, SQLx 0.8 and 0.9, Diesel 2 and
  serde_json 1. For another version, establish each one from the installed crate.
- **Router assembly.** Find where the final `Router` is built and every `.merge(`, `.nest(`,
  `.layer(` and `.route_layer(` on the way. Order in that chain decides coverage.
- **Cargo features.** Read the `features` lists; for example serde_json's `unbounded_depth`.

| Search candidates | Category | Verify |
|---|---|---|
| `sqlx::query(`, `query_as(`, `query_scalar(`, `raw_sql(`, `AssertSqlSafe(`, `QueryBuilder` with `.push(`, `format!(` feeding SQL, `diesel::sql_query(`, `diesel::dsl::sql` | 01 | whether the value is a bind argument or part of the query text |
| `.layer(`, `.route_layer(`, `middleware::from_fn`, `from_extractor`, `impl FromRequestParts`, `.merge(`, `.nest(` | 28, 04 | the guard wraps the route under review, and rejects instead of passing through |
| handler parameters: `Json<`, `Form<`, `Query<`, `Path<`, and the same wrapped in `Option<` or `Result<` | 30, 28 | what a failed extraction does for this parameter |
| `DefaultBodyLimit::disable()`, `DefaultBodyLimit::max(`, `RequestBodyLimitLayer`, `Body`, `Multipart`, `into_data_stream` | 30 | the effective limit on this route's body |
| `CorsLayer::permissive()`, `very_permissive()`, `allow_origin(`, `AllowOrigin::mirror_request()`, `AllowOrigin::predicate(`, `allow_credentials(` | 08 | the effective origin rule together with credentials |
| `serde_json::from_`, `bincode`, `rmp_serde`, `serde_yaml`, `ciborium`, `disable_recursion_limit` | 65 | input source, size bound and depth bound |
| `unsafe {`, `unsafe fn`, `transmute`, `from_utf8_unchecked`, `get_unchecked`, `from_raw_parts` | 10 | whether request data reaches the unchecked operation |
| `Command::new(` with `sh`, `bash` or `-c` | 10 | shell use and argument construction |
| `File::open(` or `fs::read(` with a request value, `PathBuf::join(` | 30 | containment of the resolved path |
| `ServeDir`, `ServeFile` | 51 | what the served directory holds |
| `reqwest::` or `hyper` client calls with a caller-supplied URL | 05 | destination control |
| `jsonwebtoken`, `Validation::`, `insecure_disable_signature_validation` | 63 | algorithm, key source and claim checks |
| a state-changing handler that relies on a session cookie | 47 | the origin or token control that covers this route |

## Protection defaults

| Default | Version and setting | Applies | Does not apply |
|---|---|---|---|
| A failed extractor rejects the request | axum extractors; the handler body does not run when a plain extractor parameter fails | `async fn h(user: AuthUser, Json(b): Json<Body>)` | A parameter typed `Result<T, T::Rejection>`: the handler runs and holds the error. A parameter typed `Option<T>`: in axum 0.8 the outcome is decided by that type's `OptionalFromRequestParts` or `OptionalFromRequest` implementation; for earlier versions establish it from the installed crate |
| Request bodies are limited to 2 MB | `DefaultBodyLimit`, for `Bytes` and the extractors built on it: `String`, `Json`, `Form`, and `Multipart`. `DefaultBodyLimit::max(n)` changes it; `DefaultBodyLimit::disable()` removes it | A handler that takes `Json<T>` with no limit configuration | An extractor or handler that consumes `Body` directly. A route under `DefaultBodyLimit::disable()` with no `RequestBodyLimitLayer` |
| Bound values are sent apart from the query text | SQLx `.bind(...)`, the `query!` macro family, `QueryBuilder::push_bind`; Diesel `sql_query(...).bind::<T, _>(v)` | `sqlx::query("SELECT * FROM t WHERE id = $1").bind(id)` | `QueryBuilder::push(value)`, which does no sanitization. Text assembled with `format!` or `+`. Diesel `sql_query(text)` sends `text` as written |
| Dynamic SQL text must be marked | SQLx 0.9.0 and later: `query*()` accept only `&'static str` or `AssertSqlSafe(...)`. SQLx 0.8 and earlier accept any `&str` | A `&'static str` literal query | `AssertSqlSafe(format!(...))`. The wrapper asserts safety; it does not sanitize. It marks the place to trace |
| JSON nesting depth is limited | serde_json 1: a recursion limit, 128 in the crate source; `disable_recursion_limit()` needs the `unbounded_depth` feature | `serde_json::from_slice` and axum's `Json` extractor | Other formats; establish their limits from the installed crate |
| No CORS headers are sent | tower-http `CorsLayer::new()` sends none until configured. `permissive()` allows any origin without credentials. `very_permissive()` mirrors the request origin and allows credentials | A service with no `CorsLayer` | `very_permissive()`, or `mirror_request()` or an always-true `predicate` combined with `allow_credentials(true)` |

**Layer coverage follows order.** `Router::layer` and `route_layer` wrap only the routes added before
the call. A route added after the call is outside the middleware. Sequential `.layer` calls run
bottom to top; layers inside one `tower::ServiceBuilder` run top to bottom. A layer on a router that
is later merged or nested covers that router's routes only (28).

**`allow_credentials(true)` with `allow_origin(Any)` is not a running configuration.** tower-http
panics when the layer is built with credentials and a wildcard. Report the mirrored-origin and
always-true-predicate forms, which do run (08).

**No default exists for authorization, CSRF, security headers or rate limits.** Their absence on a
specific route is judged by the category file, with the route quoted. `unsafe` blocks have no
framework default either; category 10 decides whether request data reaches them.

## Forbidden claims

- Flagging a query as injection because `format!` appears nearby. Read whether the formatted value
  is the query text or a bind argument (01).
- Passing dynamic SQL because it compiles under SQLx 0.9 with `AssertSqlSafe` (01).
- Calling a route authenticated because the router has an auth layer, without reading the order of
  `.route(` and `.layer(` and every merge (28).
- Calling a handler authenticated because its signature names an auth extractor, when the parameter
  is wrapped in `Option` or `Result` and the body never rejects the empty case (28, 04).
- Reporting a missing body limit on a `Json`, `Form` or `String` extractor with default settings (30).

Docs checked 2026-12-16: axum 0.8 [extract](https://docs.rs/axum/latest/axum/extract/index.html),
[middleware](https://docs.rs/axum/latest/axum/middleware/index.html),
[`Router::layer` and `route_layer`](https://docs.rs/axum/latest/axum/struct.Router.html),
[`DefaultBodyLimit`](https://docs.rs/axum/latest/axum/extract/struct.DefaultBodyLimit.html) and the
[axum changelog](https://github.com/tokio-rs/axum/blob/main/axum/CHANGELOG.md); tower-http 0.7
[`CorsLayer`](https://docs.rs/tower-http/latest/tower_http/cors/struct.CorsLayer.html); SQLx
[`query`](https://docs.rs/sqlx/latest/sqlx/fn.query.html),
[`QueryBuilder`](https://docs.rs/sqlx/latest/sqlx/struct.QueryBuilder.html),
[`SqlSafeStr`](https://docs.rs/sqlx/latest/sqlx/trait.SqlSafeStr.html) and the
[SQLx changelog](https://github.com/launchbadge/sqlx/blob/main/CHANGELOG.md); Diesel
[`sql_query`](https://docs.rs/diesel/latest/diesel/fn.sql_query.html); serde_json
[`Deserializer`](https://docs.rs/serde_json/latest/serde_json/struct.Deserializer.html). This is
guidance, not evidence of the scanned project's crate versions or router assembly; quote its
`Cargo.lock` and source for every Pass.
