# Stack hardening: ASP.NET Core

Load on a `.csproj` with `Sdk="Microsoft.NET.Sdk.Web"` or a `Microsoft.AspNetCore.*` package
reference, `Program.cs` or `Startup.cs`, `appsettings*.json`, or `.cshtml` and `.razor` files.
Content signals that work when the layout is unconventional: `WebApplication.CreateBuilder(`,
`using Microsoft.AspNetCore`, classes deriving from `ControllerBase`, `Controller` or `PageModel`,
`[ApiController]`, `app.MapGet(` and `app.MapPost(`, `@page`, and `Microsoft.EntityFrameworkCore`.
More than one stack guide can load for one project (for example this API behind a SvelteKit or
Next.js front end); read each that matches.

This guide informs framework-default checks only. The category file owns the detailed
unsafe-argument rules. When the two disagree, read the installed version and configuration, record
both rules, and never drop a check silently.

## Establish first

- **Target framework.** Read `<TargetFramework>` in every web `.csproj`. CSRF defaults changed in
  .NET 11. The defaults below were checked against the .NET 10 and .NET 11 documentation; for an
  earlier target, establish each one from the installed version.
- **App model per endpoint.** MVC controller action, Razor Page handler, minimal API endpoint or
  Blazor endpoint. Antiforgery and binding defaults differ between them.
- **The pipeline in `Program.cs`.** Read the order of `Use...` calls and every `Add...` option
  block, then `appsettings*.json` and deployment environment variables, which can override both.

| Search candidates | Category | Verify |
|---|---|---|
| `[ValidateAntiForgeryToken]`, `[AutoValidateAntiforgeryToken]`, `[IgnoreAntiforgeryToken]`, `.DisableAntiforgery()`, `UseAntiforgery()`, `DisableCsrfProtection`, `[FromForm]`, `IFormFile` | 47 | which control validates this endpoint's request, by app model and target framework |
| `[Authorize]`, `[AllowAnonymous]`, `RequireAuthorization(`, `.AllowAnonymous()`, `FallbackPolicy`, `SetFallbackPolicy(`, `UseAuthentication()`, `UseAuthorization()` | 28, 04 | the policy that applies to this endpoint after every attribute and convention |
| `FindAsync(id)`, `FirstOrDefault(x => x.Id == id)` with no owner or tenant predicate | 28 | the ownership check on the loaded object |
| an entity type as an action parameter, `[Bind(`, `[BindNever]`, `TryUpdateModelAsync(`, `[FromBody]` | 28 | which properties the caller can set and whether any carries privilege |
| `Html.Raw(`, `HtmlString`, `MarkupString`, `@` expressions inside `<script>` | 02 | the origin of the value and the output context |
| `FromSqlRaw(`, `ExecuteSqlRaw(`, `SqlQueryRaw(`, `FromSql(`, `FromSqlInterpolated(`, `ExecuteSql(`, `SqlCommand` with concatenation | 01 | whether the value is a parameter or part of the SQL string |
| `UseForwardedHeaders(`, `ForwardedHeadersOptions`, `KnownProxies`, `KnownNetworks`, `KnownIPNetworks`, `ForwardLimit`, `RemoteIpAddress`, direct reads of `X-Forwarded-For` | 07 | which peer may set the client address the code relies on |
| `AddDataProtection(`, `PersistKeysTo...`, `ProtectKeysWith...`, a `DataProtection-Keys` directory | 09, 03 | where the key ring is stored and what protects it at rest |
| `UseHttpsRedirection()`, `UseHsts()`, `AddHsts(`, `[RequireHttps]` | 32 | the effective transport policy in production |
| `AddCors(`, `AllowAnyOrigin()`, `SetIsOriginAllowed(`, `AllowCredentials()` | 08 | the effective origin rule together with credentials |
| `Redirect(` with a caller-supplied URL, `LocalRedirect(`, `Url.IsLocalUrl(` | 04 | a local-URL check on the target |
| `UseDeveloperExceptionPage()`, `MapOpenApi(`, `UseSwagger`, `IsDevelopment()` | 51 | the environment gate on the diagnostic surface |
| `BinaryFormatter`, `TypeNameHandling` | 65 | the input source and type binding |
| `<TargetFramework>` | 27 | support status of the runtime; .NET 8 and .NET 9 reached end of support on 2026-11-10 |

## Protection defaults

| Default | Version and setting | Applies | Does not apply |
|---|---|---|---|
| Razor Pages validate antiforgery tokens | Razor Pages, automatic | A page handler for an unsafe method | A page or convention carrying `[IgnoreAntiforgeryToken]` |
| MVC forms carry a token; validation is opt-in | The form tag helper and `Html.BeginForm` emit the token for non-GET forms. Validation runs only under `[ValidateAntiForgeryToken]` or `[AutoValidateAntiforgeryToken]` on the action, the controller or as a global filter | An action covered by one of those filters | An MVC action with neither filter in a target before .NET 11. The token in the rendered form proves nothing about validation |
| Minimal API form endpoints require a token | With `AddAntiforgery()` and `UseAntiforgery()`, an endpoint that binds form data fails before application code when validation fails. The middleware validates `POST`, `PUT` and `PATCH` only | A `MapPost` that binds `[FromForm]` or `IFormFile` | `.DisableAntiforgery()`. `DELETE` and other methods. An endpoint that binds JSON |
| Automatic CSRF middleware | .NET 11 and later, added by `WebApplication.CreateBuilder`. It reads `Sec-Fetch-Site` and `Origin`, and a component that consumes form data rejects a cross-origin request with `400`. Off with configuration key `DisableCsrfProtection` (`ASPNETCORE_DisableCsrfProtection=true`) | Razor Pages, MVC actions that bind a form, Blazor server-rendered forms and minimal API form binding, with no token code | An endpoint that never reads form data, such as one that binds JSON: the documentation states it is not rejected. `.DisableAntiforgery()` and `[IgnoreAntiforgeryToken]`, which opt out of both systems. A host not built with `WebApplication`. An origin a credentialed CORS policy trusts |
| Endpoints are anonymous unless marked | `AuthorizationOptions.FallbackPolicy` is `null` by default. `[Authorize]` with no arguments requires an authenticated user | An endpoint under `[Authorize]`, `RequireAuthorization()` or a configured fallback policy | `[AllowAnonymous]`, which overrides every `[Authorize]` on the same controller or action. Static files served before the authorization middleware |
| Razor encodes output | `@value` in `.cshtml` and `.razor` | HTML element and attribute contexts | `Html.Raw`, `HtmlString`. A value written into a `<script>` block, where HTML encoding is the wrong encoding |
| Interpolated SQL becomes parameters | EF Core `FromSql`, `FromSqlInterpolated`, `ExecuteSql` and `SqlQuery` take a `FormattableString`; each interpolated value is sent as a `DbParameter` | `FromSql($"... WHERE Id = {id}")`. `FromSqlRaw("... WHERE Id = {0}", id)`, where the value is a separate argument | `FromSqlRaw($"... {id}")`, `ExecuteSqlRaw` or `SqlQueryRaw` with interpolation or concatenation inside the string. A variable holding a pre-built string |
| Forwarded headers are ignored | The middleware is off unless `UseForwardedHeaders()` runs, `ASPNETCORE_FORWARDEDHEADERS_ENABLED=true` is set, or IIS out-of-process hosting adds it. Defaults: `ForwardedHeaders.None`, loopback-only known proxies and networks, `ForwardLimit` of `1` | `RemoteIpAddress` is the socket peer, or the right-most forwarded entry from a listed proxy | Cleared `KnownProxies` and known-network lists. The environment variable, which does not restrict which peers are trusted. Code that reads `X-Forwarded-For` itself |
| Data protection keys are managed automatically | Azure App Service: persisted, not protected at rest. Windows user profile: encrypted with DPAPI. IIS: registry, DPAPI. Otherwise in memory only and lost on shutdown. Naming a key repository turns off automatic at-rest encryption | An unmodified app on Windows or IIS | A container with no mounted key volume or external provider. `PersistKeysToFileSystem` with no `ProtectKeysWith...` call |
| HTTPS redirection and HSTS are opt-in | `UseHttpsRedirection()` answers with `307` by default. `UseHsts()` sends `max-age` of 30 days unless `AddHsts` changes it, and skips loopback hosts. The default API template omits HSTS | An app that calls both outside Development | Behind a TLS-terminating proxy without forwarded headers processed before `UseHsts()` |

**`[Bind]` does not cover JSON.** `[Bind]` limits form model binding. It does not affect input
formatters, so an entity bound with `[FromBody]` accepts every settable property in the JSON body.
Judge over-posting by the type the endpoint binds, not by the presence of the attribute (28).

**Identity is not ownership.** `[Authorize]` proves the caller is signed in. It does not scope a
query to the caller's rows (28).

## Forbidden claims

- Reporting a Razor Page or a .NET 11 form endpoint as CSRF-unprotected because it has no
  antiforgery attribute (47).
- Passing an MVC action for CSRF because the view renders a token, or because the project is
  "on .NET 11" when the endpoint binds JSON, opts out, or the key `DisableCsrfProtection` is set (47).
- Calling an endpoint authorized because its controller carries `[Authorize]`, without reading for
  `[AllowAnonymous]` on the action and the controller (28).
- Flagging `FromSql($"...")` or a `{0}` placeholder with a separate argument as injection (01).
- Passing `FromSqlRaw($"...")` because "EF Core parameterizes" (01).
- Calling a client address trustworthy or spoofable without reading the forwarded-headers options
  and the deployment topology (07).

Docs checked 2026-12-16: [antiforgery](https://learn.microsoft.com/aspnet/core/security/anti-request-forgery),
[Razor Pages XSRF](https://learn.microsoft.com/aspnet/core/razor-pages/#xsrfcsrf-and-razor-pages),
[policy-based authorization](https://learn.microsoft.com/aspnet/core/security/authorization/policies),
[simple authorization in MVC](https://learn.microsoft.com/aspnet/core/mvc/security/authorization/simple),
[model binding](https://learn.microsoft.com/aspnet/core/mvc/models/model-binding),
[XSS](https://learn.microsoft.com/aspnet/core/security/cross-site-scripting),
[proxy and load balancer configuration](https://learn.microsoft.com/aspnet/core/host-and-deploy/proxy-load-balancer),
[data protection defaults](https://learn.microsoft.com/aspnet/core/security/data-protection/configuration/default-settings),
[enforce HTTPS](https://learn.microsoft.com/aspnet/core/security/enforcing-ssl),
[open redirects](https://learn.microsoft.com/aspnet/core/security/preventing-open-redirects),
[EF Core SQL queries](https://learn.microsoft.com/ef/core/querying/sql-queries),
[`FromSqlRaw`](https://learn.microsoft.com/dotnet/api/microsoft.entityframeworkcore.relationalqueryableextensions.fromsqlraw) and the
[.NET release index](https://github.com/dotnet/core/blob/main/release-notes/releases-index.json), for
ASP.NET Core in .NET 10 and .NET 11. This is guidance, not evidence of the scanned project's target
framework or pipeline; quote its project file, `Program.cs` and configuration for every Pass.
