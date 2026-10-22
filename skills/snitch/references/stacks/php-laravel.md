# Stack hardening: PHP / Laravel

Load on Laravel dependencies, `artisan` or Laravel imports. Read `composer.lock`, route middleware, bootstrap and exception configuration. Version-specific middleware names are discovery hints, not mandatory spellings.

| Search candidates | Category | Verify |
|---|---|---|
| `DB::raw`, `whereRaw`, interpolated SQL | 01 | bindings versus query text |
| Blade `{!! !!}`, `echo` in HTML | 02 | taint and output escaping |
| policies, gates, `authorize`, route middleware | 28 | caller and object permission |
| `PreventRequestForgery`, `ValidateCsrfToken`, exclusions | 47 | effective web group and browser authority |
| `Http::get`, Guzzle requests, redirects | 05 | attacker-controlled destination |
| `composer.json` `require.php`, `.php-version`, `FROM php:` in the Dockerfile, the PHP setup action in CI | 27 | runtime line still receiving security releases and at its latest security release; the web SAPI (`php-fpm`, `mod_php`, `php-cgi`) is unauthenticated-reachable, so an unfixed runtime bug is every route at once |

Laravel 13's web group includes request-forgery middleware by default; absence of a route-local CSRF call is not a Finding. Inspect route grouping and exclusions. Current protection includes origin verification with a token fallback; do not require a token when an effective origin-only configuration protects the mutation. Older projects require their installed version's behavior. For Blade, verify that the actual expression uses escaping rather than raw output.

Docs checked 2026-10-06: [Laravel 13.x CSRF](https://laravel.com/framework/docs/13.x/csrf). Tests can disable forgery protection; test behavior alone does not establish production settings. Never infer a disabled middleware from an obsolete class name being absent.
