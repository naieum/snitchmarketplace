# Stack hardening: Ruby / Rails

Loaded when stack detection identifies Rails (`rails` in `Gemfile`, `config/application.rb`,
`app/controllers/`, `config/routes.rb`). Rails is "secure by default" on more axes than almost any
other framework — parameterized ORM, auto-escaping templates, CSRF protection, strong parameters,
signed/encrypted cookies — and nearly all of those defaults are **switched on by a single line in
`config/application.rb`**. That makes Rails the stack where the same code is safe or unsafe
depending on a file you have not opened, so read the config first.

## Read this before grading any controller

`config.load_defaults <version>` in `config/application.rb` selects a whole generation of framework
defaults. It is the single highest-value line in a Rails audit, and several categories give
opposite answers on either side of it.

| Threshold | What it turns on | Affects |
|---|---|---|
| **5.2+** | `action_controller.default_protect_from_forgery = true` — CSRF protection registered on every `ActionController::Base` subclass with no explicit line in any controller | 47 |
| **5.2+** | Encrypted credentials (`config/credentials.yml.enc` + `master.key`) become the idiom | 03 |
| **6.1+** | `action_view.form_with_generates_remote_forms = false` (no CSRF consequence — helpers inject the token either way); stricter cookie serialization | 39 |
| **6.1+** | `action_dispatch.cookies_same_site_protection = :lax` — cookies, the session cookie included, are sent `SameSite=Lax` unless a cookie or `config.session_store` sets another value | 47 |
| **7.0+** | `active_record.encryption` available; `cookies_serializer = :json` | 12, 65 |

Overrides beat the generation default and live in more than one place — check
`config/initializers/*.rb` and `config/environments/*.rb` as well as `application.rb`.
`config.action_controller.default_protect_from_forgery = false` under a 7.0 default is a real,
easily-missed unprotected state.

**Reporting a disabled default (47).** Category 47 owns it and gives the severity. It is one
Finding, anchored at the construct that holds the deciding setting
(`config/application.rb::Shop.Application` for a line inside `class Application` in
`module Shop`), not one Finding per controller or action. The Evidence quotes the override line,
states that no `protect_from_forgery` was found in the ancestor chain of the affected controllers,
and lists the state-changing routes left unprotected. The confidence follows the session cookie:
when a file sets `same_site: :none` on the session cookie, the cookie travels on cross-site
requests and the Finding is High confidence; when nothing sets it and `load_defaults` is 6.1 or
later, the cookie is `SameSite=Lax`, which is category 47's Low confidence case. Quote the
`session_store` line, or state the search that found none.

**Callbacks are inherited.** `protect_from_forgery`, `before_action :authenticate_user!`, and every
other callback declared in `ApplicationController` applies to every subclass. From Rails 4.0 to 5.1
the generators emitted `protect_from_forgery` in `ApplicationController` *and nowhere else*, so a
controller with no such line is usually protected. **Walk the ancestor chain to
`ActionController::Base` before reporting anything as missing** — grading a controller on its own
text is the most common false-positive generator in this stack.

## Where the sinks are (trace these — Rule 7)

| Pattern | Risk | Cat |
|---|---|---|
| Interpolation **inside the SQL fragment** — `where("ref = '#{x}'")`, `find_by_sql`, `exec_query` | SQL injection | 01 |
| `Arel.sql(params[:sort])` passed to `.order` / `.pluck` — the sanitizer's escape hatch | SQL injection | 01 |
| `.order(params[:sort])`, `.pluck(params[:col])` bare — a category 01 Finding on every Rails version; the version decides whether an expressivity constraint counts, see "`order` / `reorder` / `pluck`" below | constrained SQL injection on 6.1+ (rated by category 01's table) | 01 |
| `raw`, `html_safe`, `sanitize` with a permissive allow-list, `<%== %>` | XSS | 02 |
| `system`, backticks, `%x()`, `Open3` with input | command injection | 10 |
| `Marshal.load`, `YAML.load` (pre-Psych-4), `Oj` in compat mode | insecure deserialization | 65 |
| `redirect_to params[:url]` without allow-list | open redirect | 05 |
| `Net::HTTP` / `HTTParty` / `Faraday` to a user-supplied URL | SSRF / cloud metadata | 05 |
| `Nokogiri::XML` with a config block enabling `noent` on untrusted XML | XXE | 49 |
| `Model.find(params[:id])` / `where(id: params[:id])` with no `current_user` or tenant scope | IDOR — the most common Rails authz bug | 28 |
| `.permit!` anywhere on a params object, or `update(params[:user])` without `permit` | mass assignment | 28 |
| `skip_before_action :verify_authenticity_token` | CSRF | 47 |
| `config.force_ssl = false` in production; `/rails/info` reachable | transport / debug endpoint | 32 / 51 |

## Framework auto-protections (do NOT flag these)

- **Active Record parameterizes.** `where(email: x)`, `where("email = ?", x)`, and `where("email = :e", e: x)`
  are safe. Do not flag a hash condition as SQLi (01).
  **Which argument the `#{}` sits in decides it — not whether `#{}` appears on the line:**

  | | |
  |---|---|
  | **Pass** | `where("name ILIKE ?", "%#{term}%")` — the fragment is a literal; the interpolation builds argument 2, which `?` binds |
  | **Finding** | `where("customer_ref = '#{params[:ref]}'")` — the interpolation is inside the fragment itself |

  Ruby resolves `#{}` before `where` is ever called, so an interpolated *bind value* is just a
  String by the time it is bound. The wildcard idiom `"%#{term}%"` is near-universal for LIKE and
  looks more like string-building than the genuinely unsafe case does — read the argument position,
  not the punctuation.
- **ERB auto-escapes.** `<%= value %>` is escaped; the escape hatches are `raw`, `html_safe`,
  `<%== %>`, and `sanitize` with a widened allow-list (02). Each escape hatch on a value a user
  can write is its own Finding. Trace who writes the attribute: a column that any signed-in user
  can set through a controller is stored XSS under category 02's tiers.
- **CSRF protection is on** under `load_defaults` 5.2+, or wherever `protect_from_forgery` appears
  anywhere in the ancestor chain. Absence of the call is not evidence of absence of protection (47).
  **Before passing on this basis, grep for `default_protect_from_forgery` across `application.rb`,
  `config/initializers/*.rb` and `config/environments/*.rb`.** A single
  `config.action_controller.default_protect_from_forgery = false` disables it under any
  `load_defaults`, and it is commonly two lines below the `load_defaults` you just read. Passing an
  app because the generation default is modern, without checking for the override, is the one way
  this file will make you miss a live vulnerability.
- **Strong parameters drop unpermitted keys.** `action_on_unpermitted_parameters` defaults to
  `:log` in development/test and `false` in production, so unpermitted keys are **filtered
  silently** rather than raising — do not treat the absence of a raise, or an explicit `false`, as a
  finding. Mass assignment is a finding when `permit!` is used, when the whole params hash is
  passed, or when a privilege attribute (`role`, `admin`, `user_id`) sits inside `permit` (28).
- **Session cookies are signed, and encrypted by default** since Rails 4 — a cookie's contents are
  not attacker-forgeable unless `secret_key_base` leaked (03, 39).
- `has_secure_password` uses **bcrypt**. Do not flag it as a fast-hash finding (09).
- **`order` / `reorder` / `pluck` check their argument since 6.1.** A string argument that is not
  a plain column reference with optional `ASC`/`DESC`/`NULLS FIRST` raises
  `ActiveRecord::UnknownAttributeReference`. So `.order(params[:sort])` does **not** splice
  arbitrary SQL on Rails 6.1 or later. It is still a Finding, and category 01 owns it (ruleId
  class `sql-injection`, CWE-89): the caller chooses the column, and can order by one the
  response never shows. Rate it by the `### Severity` table in `categories/01-sql-injection.md`,
  which this guide does not replace. This guide decides only whether the framework check counts
  as one of that table's constraints:
  - **Rails 6.1 or later is evidenced** (`Gemfile.lock`, or a `Gemfile` constraint whose whole
    range is 6.1 or later, such as `~> 7.0`): the framework check is category 01's framework column
    check (constraint 4), one constraint, because the caller can change the statement and cannot append SQL.
    Count it with the other constraints the Finding quotes: **High** when it is the only one,
    **Medium** when a sign-in check is quoted on the path as well. Do not refuse the constraint
    because category 01 says an identifier position alone is not one. That sentence is about a
    raw splice; here the framework rejects everything but a column reference. Quote the version
    evidence in the Finding.
  - **The version is earlier, or not evidenced:** the expressivity limit is not established.
    Rate it as any other splice, by the constraints that are quoted.
  - **`Arel.sql(...)` around request input** switches the check off and is the full splice on
    every version: no expressivity limit, so **Critical** unless another constraint is quoted.

  The fix in every case is an allow-list, never a bind parameter — identifier positions cannot be
  bound. An argument taken from an allow-list lookup with a default
  (`SORTABLE.fetch(params[:sort], :created_at)`) is a Pass.
- **Form helpers inject the CSRF token at render time.** `form_with`, `form_tag` and `button_to`
  emit `authenticity_token` themselves, so it will never appear in the `.erb` source. Do not report
  "form with no hidden CSRF token field" from reading a template (47) — that fires on every
  correctly-built Rails form.
- **CSP and security headers** may come from `config/initializers/content_security_policy.rb`;
  check there before reporting missing headers (32).

## Anchors and counting in a Rails project

`references/finding-identity.md` owns anchors and counting. Applied to Rails:

- A controller action or model method is `path::Class.method`
  (`app/controllers/invoices_controller.rb::InvoicesController.show`), joined with `.` for class
  and instance methods alike. Do not anchor on the route or on `ApplicationController`.
- An `.erb` template has no named construct, so its anchor is `path::<module>`. Two escape
  hatches on two attributes in one template are two sibling Findings; the `instance` is the
  attribute name (`customer_note`, `memo`).
- The same defect in two actions is two Findings, one per action: an unscoped
  `Model.find(params[:id])` in `show` and in `update` is two. Two different defects in one action
  (an unscoped `find` and a `permit!` in `update`) are two Findings at the same anchor with
  different rule IDs. Two tainted values reaching two positions of one query chain
  (`where("... #{params[:ref]} ...").order(params[:sort])`) are two Findings at the action's
  anchor.
- A setting in `config/application.rb` anchors at the class that holds it
  (`config/application.rb::Shop.Application`); a setting in an initializer with no enclosing
  class or method anchors at `path::<module>`.

## Hardening checklist

- `secret_key_base` and credentials from `credentials.yml.enc` or ENV, never in source; confirm
  `master.key` is gitignored (03).
- `config.force_ssl = true` in production; secure/httponly/samesite cookie settings (32, 47).
- Object-level authorization on every action that loads by an id from params — Pundit/CanCan
  policies, or an ownership scope on the query. Rails has **no** default authorization (28).
  Before rating an unscoped `find(params[:id])`, **open the model**: a `default_scope` there can
  legitimately scope every query, and it is the one mechanism that makes a bare `find` safe. If the
  model is outside the scan scope, say so and drop to Medium confidence rather than assuming either
  way. Note `current_user.orders.find(...)` is safe because the association generates
  `WHERE user_id = ?` in SQL — the scope, not the `find`, is what protects it.
- Never `permit!`; enumerate permitted keys and keep privilege attributes out of them (28).
- `YAML.safe_load` on untrusted input; never `Marshal.load` (65).
- Pin and audit gems (`bundle audit`); check `Gemfile.lock`, not the `Gemfile` range (27).

## Forbidden claims

- Reporting a controller as CSRF-unprotected without reading `config.load_defaults` **and** the
  ancestor chain. Both are required; either alone gets it wrong (47, Rule 1).
- Flagging `where(id: params[:id])` or any hash/placeholder condition as SQL injection (01).
- Flagging `<%= %>` as XSS — it escapes; the sink is `raw`/`html_safe`/`<%== %>` (02).
- Calling authorization "present" because `authenticate_user!` is present. Authentication is not
  authorization, and Rails ships no default authorization at all (28).
- Reporting a missing security header without checking `config/initializers/` and
  `config/environments/production.rb` (32).

---

*Per-stack reference, evidence-first and cross-referenced to snitch's category numbers.
Internal reference.*
