---
name: snitch-adsready
description: Audit and set up paid-ad readiness on Google, Meta, Microsoft, LinkedIn, TikTok, X, Pinterest, Reddit, Snapchat, Apple Ads and ChatGPT (OpenAI) ads, plus paid and feed-driven AI surfaces (ads in AI Overviews, AI Mode and Copilot; ChatGPT shopping feeds; AI-agent orders). Checks pixels, conversion APIs, consent wiring, ads.txt, ad-crawler access, landing-page Core Web Vitals, pixel CSP, and shopping-feed Product/Offer markup; offers idempotent fixes and tool picks. Use for: audit my ads readiness, is my Meta Pixel installed, set up Google Ads or ChatGPT ads conversion tracking, is consent mode wired up, verify tag firing, ads.txt audit, is my site ready for ChatGPT ads or AI shopping, is my site and budget ready for this paid-search campaign, track orders from AI agents. Do NOT use for security review (use snitch-security), SEO or being recommended by AI assistants for free, llms.txt, hreflang, local listings (use snitch-marketing), app-store declarations (use snitch-storeready), or general code review.
license: MIT with Commons Clause
compatibility: Standalone skill — runs in any AI coding tool that loads Agent Skills. The bundled shell tools need bash, curl, and jq; platform API reads are optional and env-gated.
metadata:
  author: Snitch
  version: 0.6.0
  homepage: https://snitchplugin.com
---

# snitch-adsready

The `ads-ready.sh` beside this SKILL.md exposes thin tools. Read tools emit JSON on stdout;
`doctor` and the proposal-generating `fix` tools emit status badges instead. Run
`bash "${CLAUDE_SKILL_DIR}/ads-ready.sh" help` for the full surface.

Eleven platforms are tool-backed: Google, Meta, Microsoft, LinkedIn, TikTok, X, Pinterest, Reddit,
Snapchat, Apple, OpenAI (ChatGPT ads — Measurement Pixel, Conversions API, Advertiser API). The paid
and feed-driven AI surfaces that ride on those accounts — ads in Google AI Overviews / AI Mode and
Copilot, ChatGPT shopping feeds, UCP / Copilot checkout, agent-placed orders — are in
`references/19-ai-surfaces.md`.

## Setup

- No mandatory secrets. Public-URL audits use curl + jq.
- Optional, raises quotas / unlocks platform reads:
  - `PSI_API_KEY` — PageSpeed Insights (CrUX + Lighthouse scores). Treat it as required in
    practice: keyless calls were refused with a zero quota when checked on 2026-12-06, and
    `state crux` then returns `E_PSI` with status 429.
  - `lighthouse` CLI — `npm i -g lighthouse` for full audit JSON.
  - `GOOGLE_GSC_AUTH`, `GA4_AUTH` — Search Console / GA4 refresh-token JSON.
  - Per-platform Marketing API env (see `prereqs` for the exact names): `GOOGLE_ADS_*`,
    `META_ACCESS_TOKEN` + `META_AD_ACCOUNT_ID`, `MICROSOFT_ADS_*`, `LINKEDIN_ADS_*`,
    `TIKTOK_ADS_*`, `X_ADS_*`, `PINTEREST_ADS_*`, `REDDIT_ADS_*`, `SNAPCHAT_ADS_*`,
    `APPLE_ADS_*`, `OPENAI_ADS_API_KEY` (the Advertiser API key — never the general
    `OPENAI_API_KEY`). Google needs no developer token since 2026-09-09.
- Refuses any global / legacy `API_KEY` env — see Guardrails.
- Runtime state (findings, the API call log, snapshots, the `refresh-docs` cache) is written to
  `${XDG_STATE_HOME:-$HOME/.local/state}/snitch-adsready`, never into the skill folder.

## Tools

Read-only, JSON on stdout, errors as JSON on stderr:

| Subcommand | Returns |
|---|---|
| `detect` | cwd signals: `stacks[]`, `pixel_libs[]`, `pixel_snippets[]`, `consent_libs[]`, `vertical_hints[]`, `hostnames[]`, `package_managers[]`, `current_host_provider`, `project_kind` |
| `state site <url> [slice]` | site fetch + parse for all 11 platforms in one pass. Slices: `digest` (default), `html`, `headers`, `pixels`, `consent`, `structured-data`, `robots`, `sitemap`, `ads-txt`, `lead-capture`, `full` |
| `state crux <url> [mobile\|desktop]` | CrUX field data + Lighthouse lab scores via PSI |
| `state lighthouse <url>` | full Lighthouse audit JSON if the CLI is installed; a nested `state crux` document otherwise |
| `state platform <name> [account-id]` | per-platform Marketing API state. `<name>` ∈ `google\|meta\|microsoft\|linkedin\|tiktok\|x\|pinterest\|reddit\|snapchat\|apple\|openai`. Emits `{locked:"<platform>-api"}` when the auth env is unset — that is a Skip, not a Finding |
| `state gsc [property]` | Search Console state if `GOOGLE_GSC_AUTH` is set |
| `analytics ga4 <property-id>` | GA4 Data API report if `GA4_AUTH` is set |
| `fit-matrix [stack]` | stack integration hints; not measured readiness |
| `stack-docs [stack]` | canonical doc URLs (for WebFetch) |
| `score <url>` | heuristic composite: pixel × CWV × consent × structured data × headers × ads.txt |

Badges on stdout, not JSON — never pipe these into `jq`:

| Subcommand | Behavior |
|---|---|
| `doctor` | env health (curl, jq, lighthouse, PSI key, per-platform auth), one badge per check |
| `fix <area> [platform]` | apply one area for one platform (or all detected). Areas: `pixel-install consent-mode capi-stub ads-txt robots structured-data security-headers mobile-meta verification-meta all`. No flags — `fix structured-data` emits the `Product`/`Offer` feed starter and takes `ecommerce` as a positional to force it |

Setup help:

| Subcommand | Behavior |
|---|---|
| `setup <area> [platform]` | stepped JSON walkthrough: pre-checks → ordered steps (auto via `fix`, manual dashboard, external-tool installs) → verification |
| `recommend <area>` | tool catalogs: `cmp`, `gtm-server`, `capi-helpers`, `lighthouse-runner`, `cwv-monitoring`. Each option: name, vendor, pricing, install, pros, cons, recommended-for |
| `prereqs` | local CLI / platform accounts needed, with per-OS install hints |

Utility: `export <url>`, `verify <url>`, `refresh-docs`, `help`. `export` and `verify` both
require a URL and fail with `E_USAGE` without one.

## Evidence rule

Three outcomes per check — Finding, Pass, or Skip — and each one carries its proof.

1. **Every row cites where the verdict came from.** In crawl mode that is the URL plus the exact
   JSON field and its value (`.pixels.meta.detected = false`). In source mode it is `file:line`
   plus the matched snippet. Quote the field, not a paraphrase of it.
2. **A Pass carries evidence too** — what was read and what came back clean. A bare "OK" is not
   a Pass.
3. **A Skip carries the reason and what would unblock it** — `{locked:"meta-api"}` means "set
   `META_ACCESS_TOKEN`", not "N/A".

**Interpret the evidence before grading.** Missing initial-HTML pixel/CMP signatures do not
prove absent runtime wiring. Inspect the relevant consent states, tag-manager configuration,
network events, navigation, and deduplication before reporting a behavioral defect. An installed
tag does not prove conversions reach the intended account. Cite supplied traces as supplied,
not as tests you ran. Select required platforms from the user's plan; unused platforms and
publisher-only ads.txt on an advertiser site are Skip, not missing features.

`score` is a heuristic composite, not a Finding: report the components and weights so the
reader can check the arithmetic, and never let a letter grade stand in for evidence.
`references/30-recipes.md` carries the full report format.

## How to use

1. Classify intent (audit, set up tracking, verify a fix, recommend a tool, plan a migration).
2. Call the smallest set of tools. Prefer `state site <url>` digest first — it covers all 11
   platforms in one fetch. Add `state crux` and `score` only when CWV or a composite is needed.
3. Lazy-load the reference for each finding — see the area map below.
4. Synthesize the report per `references/30-recipes.md`. Group by area; sort
   🔴 FAIL → 🟡 WARN → ⚪ SKIP → 🟢 PASS.
5. **Optional data sources.** When a question needs data the site can't show — keyword CPC, a budget forecast, or who bids on the brand for a paid-search plan (DataForSEO or OpenSEO, either alone); whether conversions arrive and from which ad source (PostHog) — offer once per run, use a source only if it's connected or the user opts in, and ask before any paid call — `references/20-optional-data-sources.md`. If PostHog is already on the site, run that file's consent and double-counting checks.
6. **For every FAIL, offer to set it up.** The mandated prompt is: "Want help setting this up? I
   can run `setup <area> [platform]` for a stepped plan."
7. When the user accepts, call `setup <area> [platform]` for the JSON plan, present each step in
   order, get confirmation per step, chain `fix` calls for auto steps, link to dashboards for
   manual ones.
8. For project file changes (`fix pixel-install`, `fix consent-mode`, `fix capi-stub`,
   `fix ads-txt`, `fix robots`, `fix structured-data`, `fix security-headers`,
   `fix mobile-meta`, `fix verification-meta`), the tool emits proposed contents + a diff:

   ```
   === FILE: <relative-path> ===
   === DIFF ===
   <unified diff>
   === CONTENT ===
   <full proposed file body>
   === END ===
   ```

   Apply with `Edit` / `Write` after the user confirms. The skill never writes inside the user's
   project. For platform-side secrets (CAPI tokens, MP secrets), the tool emits the dashboard
   URL and the env-var name — never type secret values yourself.

## Area → reference map

Read the file whose area produced a finding. Nothing else.

| Area | Reference |
|---|---|
| orchestration, report format, evidence rule | `references/30-recipes.md` |
| the JSON each subcommand emits | `references/31-tool-contracts.md` |
| auth, tokens, per-platform API versioning | `references/01-auth-and-tokens.md` |
| pixel install, load order, dedup | `references/02-pixel-foundations.md` |
| conversion events, CAPI, offline import | `references/03-conversion-tracking.md` |
| consent, CMP, Consent Mode v2 | `references/04-consent-and-cmp.md` |
| Quality Score and engagement signals | `references/05-quality-and-engagement-signals.md` |
| Core Web Vitals targets and fixes | `references/06-core-web-vitals.md` |
| `Product`/`Offer` markup a shopping feed reads | `references/07-structured-data.md` |
| ads.txt / app-ads.txt | `references/08-ads-txt.md` |
| where a setting lives in each platform UI | `references/09-platform-dashboards.md` |
| what is free vs paid vs API-gated | `references/10-capability-matrix.md` |
| Google API specifics | `references/11-google-apis-cheatsheet.md` |
| tracking incidents, status pages | `references/13-incident-response.md` |
| API quotas and where the bill lands | `references/14-cost-and-budgets.md` |
| per-framework install patterns | `references/15-stack-best-practices/<stack>.md` |
| server-side tag manager | `references/16-tag-manager-server-side.md` |
| ad and AI crawler access (OAI-AdsBot, AdsBot, Storebot, bingbot) | `references/17-ai-crawler-access.md` |
| paid and feed-driven AI surfaces, agent-placed orders | `references/19-ai-surfaces.md` |
| PostHog on the site; offering / using PostHog, DataForSEO or OpenSEO; paid-search readiness (budget vs bidding floor, landing page per keyword group) | `references/20-optional-data-sources.md` |
| mobile meta, per-region ad rules | `references/18-mobile-and-international.md` |
| per-vertical expectations | `references/25-verticals/<vertical>.md` |
| one platform's specifics | `references/platforms/<name>.md` |
| a stepped setup walkthrough | `references/setup/<area>.md` |
| a tool catalog | `references/recommendations/<area>.md` |

## Guardrails

- Refuses generic / global API key shapes (`API_KEY=` without a platform prefix,
  `*_GLOBAL_KEY`); redirects to scoped OAuth refresh tokens or service-account credentials per
  platform.
- **No pixel before consent.** `fix pixel-install` refuses to propose a tracking pixel into a
  project with no consent banner / CMP signal — it FAILs and points at `fix consent-mode` and
  `recommend cmp` instead. `fix all` runs consent before pixels for the same reason.
- **Never lowers posture in a `fix`.** No removing an existing CSP, no overwriting an existing
  `ads.txt` with fewer lines. A fix adds or it stops.
- **Never mutates ad campaigns.** No pausing, no bid changes, no creative. The skill reads, sets up
  tracking, and informs paid-search plans with keyword and forecast data when the user opts in.
  Campaign management belongs in the platform UI.
- **Never verifies billing.** It audits readiness, not whether a charge succeeded.
- **Search surfaces are not judged here.** Schema beyond the `Product`/`Offer` a shopping feed
  reads, llms.txt and AI-search content, hreflang and localized landing pages, AI-crawler
  policy for the non-ad assistants, and free business-listing profiles all belong to the
  marketing audit — when a finding lands there, call the Skill tool with "snitch-marketing"
  instead of grading it.
- `fix` is idempotent — a re-run no-ops when the target state is already met.
- Site-side parsers don't store fetched HTML on disk; the `html` slice prints the body but does
  not cache it.
- Respects `robots.txt` on the audited site; identifies as `ads-ready-skill/1`.
- A framework name cannot prove tracking or CWV failure. `fit-matrix` is integration context,
  not a migration gate. Recommend stack changes only against measured problems and the user's
  constraints; never install extra pixels, schema blocks, or sellers merely to raise a score.
- Missing performance evidence is unknown, not zero performance. Keep lab, URL field, and
  origin field data distinct; do not describe a lab score as field CWV conformance.
- Apple Ads (App Store) and AdAttributionKit / SKAdNetwork are iOS-only; with no iOS app, mark
  `apple` ⚪ SKIP with the reason — don't manufacture work. Apple's Campaign Management API v5
  sunsets 2027-01-26; `state platform apple` uses the Apple Ads Platform API.
- **Training crawlers are never an ads finding.** `GPTBot`, `Google-Extended`,
  `Applebot-Extended` and the like are policy; `fix robots` never proposes overriding a training
  opt-out. Ad and feed crawlers (`OAI-AdsBot`, `AdsBot-Google`, `Storebot-Google`, `bingbot`,
  `AdIdxBot`) are what readiness depends on.
- **AI surfaces split by what's being bought.** Paid placements, product feeds that switch on AI
  shopping or checkout, and agent-order measurement are judged here; being cited or recommended
  for free belongs to the marketing audit (call the Skill tool with "snitch-marketing").
- For an actual ad-account compromise, use the platform's native security tooling. Tracking
  incidents (conversions stopped, pixel stopped firing) are in scope — see
  `references/13-incident-response.md`.
