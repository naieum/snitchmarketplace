# Optional data sources — DataForSEO, OpenSEO, PostHog

None of these is required. A run without them is complete: the checks that need their data Skip
with the reason, exactly as before. This file says when to **offer** one, how to tell one is
**already connected**, and how to **use** it if the user opts in. Facts checked 2026-12-06.

Each source stands alone. DataForSEO works with just its own key or MCP; OpenSEO works through its
own MCP with its own credits; PostHog works by itself. Never require a second source to finish a
check, and never tell the user they need one to use another.

## 1. Detect first (free, silent)

| Source | Connected when | Read-only tools to use |
|---|---|---|
| OpenSEO | MCP tools from an OpenSEO server are in the session (e.g. `whoami`, `get_keyword_metrics`, `get_backlinks_overview`, `list_projects`) — hosted at `https://app.openseo.so/mcp` or self-hosted | `get_keyword_metrics`, `research_keywords`, `get_ranked_keywords`, `get_domain_overview`, `find_serp_competitors`, `get_serp_results`, `get_backlinks_overview`, `get_backlinks_profile`, `get_search_console_performance`, `get_ai_visibility_results` / `_sources` / `_trend` (saved data, no credits) |
| DataForSEO | the official MCP's tools are present (v3: `api_request`, `docs_search`; older v2: `backlinks_summary`, `kw_data_google_ads_search_volume`, …) **or** `DATAFORSEO_LOGIN` (alias `DATAFORSEO_USERNAME`) + `DATAFORSEO_PASSWORD` are set | REST / `api_request` on the endpoints in §3 |
| PostHog | the PostHog MCP is connected (`https://mcp.posthog.com/mcp`) | read-only: `query-web-overview`, `query-web-stats`, `query-trends`, `query-funnel`, `event-definition-*` |

Never print or write a credential. Never call a source's setup, write, or scheduling tools
(OpenSEO `create_*`, `save_*`, `set_*`, `run_rank_tracker`, `set_ai_visibility_schedule`; PostHog
anything that creates or edits) unless the user explicitly asks for that action.

## 2. Offer once, then respect the answer

Offer when at least one in-scope check would Skip for data one of these sources supplies, and
none is connected. One consolidated offer per run, at the point the first such Skip appears —
never one per category:

> Some checks need data the site itself can't show — {what, e.g. "keyword search volume and your
> referring domains"}. I can use any one of these if you'd like to set it up: **OpenSEO** (hosted
> or self-hosted, connects as an MCP), **DataForSEO** (pay-as-you-go API, your own key), or
> **PostHog** (for conversion and funnel data). Want help setting one up, or continue without?

- Declined → don't ask again this run; Skip as written, reason plus "unblock: connect DataForSEO,
  OpenSEO, or a paid SEO tool's export".
- Accepted → walk the setup steps in §4 for the chosen source, then resume where the run paused.
- A user who names a different tool they already pay for (a paid suite's export, a Search Console
  export) is equally fine — use what they hand over.

## 3. What each unlocks

| Check | OpenSEO tool | DataForSEO endpoint (POST, JSON array of tasks) | PostHog |
|---|---|---|---|
| Cat 86 keyword research — volume, CPC, difficulty, ideas | `get_keyword_metrics`, `research_keywords`, `get_suggested_keywords` | `keywords_data/google_ads/search_volume/live`; `dataforseo_labs/google/keyword_ideas/live`, `keyword_overview/live` | — |
| Cat 86 / 132 — what the domain already ranks for | `get_ranked_keywords`, `get_domain_overview` | `dataforseo_labs/google/ranked_keywords/live`, `domain_rank_overview/live` | — |
| Cat 131 / 132 — live SERP shape, SERP competitors | `get_serp_results`, `find_serp_competitors` | `serp/google/organic/live/advanced`; `dataforseo_labs/google/serp_competitors/live` | — |
| Cat 82 Layer 2/3 — AI Overview presence | `get_serp_results` | `serp/google/organic/live/advanced` (item `type: "ai_overview"` with `references[]`; set `load_async_ai_overview: true`) | — |
| Cat 82 Layer 3 — AI-assistant mentions at scale | `get_ai_visibility_results`, `get_ai_visibility_sources`, `get_ai_visibility_trend` (tracked prompts) | `ai_optimization/llm_mentions/search_mentions/live` (Google AI Overviews + ChatGPT, US/English for ChatGPT) | — |
| Cat 69 backlink profile — referring domains, spam score, history | `get_backlinks_overview`, `get_backlinks_profile` | `backlinks/summary/live`, `backlinks/referring_domains/live`, `backlinks/history/live` (no separate subscription needed) | — |
| Cat 79 local — Maps / local pack position | `get_local_serp_results`, `get_local_rank_grid` | `serp/google/maps/live/advanced` | — |
| Cat 53 analytics — do the tracked events actually arrive | — | — | `event-definition-*`, `query-trends` |
| Cat 73 CRO — where the funnel drops | — | — | `query-funnel` (break down by `utm_source`) |
| Cat 82 Layer 3 — AI-assistant referral traffic | — | — | web analytics "AI" channel (`chatgpt.com`, `claude.ai`, `perplexity.ai`, `gemini.google.com`, or matching `utm_source`) |

## 4. Setup steps to walk the user through

**OpenSEO** (open-source keyword / rank / backlink / AI-visibility tool):
1. Hosted: sign up at <https://openseo.so> (no card; $0.50 starter credit; plans from $10/month include credits — lookups spend credits at data cost plus a margin). Self-hosted: Docker or Cloudflare per its repo docs, with the operator's own data key inside OpenSEO.
2. Connect the MCP: `https://app.openseo.so/mcp` (or the self-hosted `/mcp` URL), approve the login. Headless: Settings → API keys, then e.g. `claude mcp add --transport http --scope user openseo https://app.openseo.so/mcp --header "Authorization: Bearer oseo_…"`.
3. Optional: connect Search Console / Google Analytics inside OpenSEO (Settings → Integrations) — its `get_search_console_performance` then gives first-party query data.

**DataForSEO** (pay-as-you-go SEO data API):
1. Create a free account (no card; $1 trial credit). API login and **API password** (not the account password) are at <https://app.dataforseo.com/api-access>. Minimum top-up is $50; spending limits can be set in the dashboard.
2. Either connect the official MCP — remote `https://mcp.dataforseo.com/v3/mcp`, or local `npx dataforseo-mcp-server@latest` with `DATAFORSEO_LOGIN` / `DATAFORSEO_PASSWORD` — or just export those two variables for direct calls.
3. Free test first: the same paths on `https://sandbox.dataforseo.com/v3/` return dummy data in the real format.

**PostHog** (product + web analytics) — only when the user wants conversion or funnel evidence:
1. Connect the MCP: `claude mcp add --transport http posthog https://mcp.posthog.com/mcp -s user` (OAuth; or a personal API key with the "MCP Server" preset). Use read-only mode for audits: `?readonly=true` or the `x-posthog-read-only: true` header.
2. If PostHog isn't installed on the site yet, that is a tracking-setup job, not an audit — offer it as a separate step and keep consent in front of it (by default posthog-js writes its cookie and localStorage at init, before any opt-in; `cookieless_mode: 'on_reject'` avoids that).

## 5. Spending and evidence rules

- **Ask before any paid call.** Name the calls and the rough cost, then wait for a yes. Rough DataForSEO prices (2026-12): search volume ≈ $0.09 per Live task (up to 1,000 keywords); Labs ≈ $0.012 per task + $0.00012 per row; SERP ≈ $0.002 per 10 results; backlinks ≈ $0.024 per task + $0.000036 per row; LLM mentions ≈ $0.10 per task + $0.001 per row (the expensive one). Balance check is free: `GET /v3/appendix/user_data` → `money.balance`. OpenSEO shows credit cost per action; its `estimate_*` tools are free. PostHog MCP reads are free within its plan.
- **Third-party data is an estimate, labeled as such.** Quote the tool or endpoint, the parameters (location, language, date), and the returned fields: `DataForSEO keywords_data/google_ads/search_volume (US, en, 2026-12-06): "running shoes" search_volume 74,000`. Never round an estimate into a fact, and never present a third-party authority score as a ranking factor.
- **Data never upgrades a Finding's evidence class on its own.** A volume number explains priority; the Finding still rests on the page or source evidence the category requires.
- **No source? The Skip stands.** Never infer volume, backlinks, AI mentions, or funnel drop-off without one of these (or a user-supplied export).

## Manual fallback (no MCP)

```bash
# Balance (free)
curl -s -u "$DATAFORSEO_LOGIN:$DATAFORSEO_PASSWORD" https://api.dataforseo.com/v3/appendix/user_data \
  | jq '.tasks[0].result[0].money.balance'
# Keyword volume (~$0.09/task)
curl -s -u "$DATAFORSEO_LOGIN:$DATAFORSEO_PASSWORD" -H 'Content-Type: application/json' \
  -d '[{"location_code":2840,"language_code":"en","keywords":["running shoes"]}]' \
  https://api.dataforseo.com/v3/keywords_data/google_ads/search_volume/live
# Backlinks summary (~$0.024); target without scheme or www
curl -s -u "$DATAFORSEO_LOGIN:$DATAFORSEO_PASSWORD" -H 'Content-Type: application/json' \
  -d '[{"target":"example.com"}]' https://api.dataforseo.com/v3/backlinks/summary/live
```

Success is `status_code: 20000` at the top level and per task. Swap the host for
`sandbox.dataforseo.com` to test for free.

## Sources

- OpenSEO MCP: <https://openseo.so/docs/mcp> · tools and credit use: <https://openseo.so/docs/mcp-tools> · plans: <https://openseo.so/docs/billing>
- DataForSEO auth: <https://docs.dataforseo.com/v3/auth/> · sandbox: <https://docs.dataforseo.com/v3/appendix/sandbox/> · balance: <https://docs.dataforseo.com/v3/appendix/user_data/> · MCP: <https://github.com/dataforseo/mcp-server-typescript> · pricing: <https://dataforseo.com/pricing> · LLM mentions: <https://docs.dataforseo.com/v3/ai_optimization/llm_mentions/overview/>
- PostHog MCP: <https://posthog.com/docs/model-context-protocol> · channel types: <https://posthog.com/docs/data/channel-type> · persistence: <https://posthog.com/docs/libraries/js/persistence>
