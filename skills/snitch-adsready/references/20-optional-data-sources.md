# 20 — Optional data sources: PostHog, DataForSEO, OpenSEO

None of these is required for an ads-readiness audit. This file covers when to **offer** each,
how to tell one is **already connected**, how to **use** it if the user opts in, and — for
PostHog — what to check when it is **already on the site**. Facts checked 2026-12-06.

Each source stands alone: PostHog answers "do conversions arrive and from which ad source";
DataForSEO or OpenSEO (either one) answers "what will the keywords we plan to buy cost, and who
else bids on them". Never require a second source to finish a check. The skill informs paid
campaigns; it never creates, edits, or pauses one.

## 1. Detect (free, silent)

| Source | Connected / present when | Read-only tools to use |
|---|---|---|
| PostHog on the site | `detect` → `.pixel_libs` has `posthog-js` / `posthog-node`, or `.pixel_snippets` has `posthog`; served HTML carries the loader fetching `…-assets.i.posthog.com/static/array.js`, a `phc_…` token, `api_host` `https://us.i.posthog.com` / `https://eu.i.posthog.com` (or a first-party path with `ui_host` set — a reverse proxy) | — |
| PostHog MCP | its tools are in the session (`https://mcp.posthog.com/mcp`) | `event-definition-*`, `query-trends`, `query-funnel`, `query-web-overview`, `execute-sql` (read-only mode) |
| OpenSEO | its MCP tools are in the session (e.g. `whoami`, `get_keyword_metrics`, `get_ranked_keywords`) — hosted `https://app.openseo.so/mcp` or self-hosted | `get_keyword_metrics`, `research_keywords`, `get_suggested_keywords`, `get_ranked_keywords` (organic + paid rows by default), `get_serp_results`, `find_serp_competitors` |
| DataForSEO | the official MCP's tools are present (v3: `api_request`, `docs_search`; older v2: `kw_data_google_ads_search_volume`, …) or `DATAFORSEO_LOGIN` (alias `DATAFORSEO_USERNAME`) + `DATAFORSEO_PASSWORD` are set | the endpoints in §3 |

A `phc_` PostHog token is public by design; a `phx_` personal API key in client code is a leaked
secret — report it and stop. Never print or write any credential. Never call a source's write,
setup, or scheduling tools (OpenSEO `create_*`, `save_*`, `run_rank_tracker`; PostHog anything
that creates or edits) unless the user asks for that action.

## 2. PostHog already on the site

| Check | Finding when | Pass when | Evidence |
|---|---|---|---|
| Storage before consent | the site serves an opt-in region and `posthog.init` uses the defaults — posthog-js writes its `ph_<token>_posthog` cookie and localStorage **at init, before any opt-in**; `opt_out_capturing_by_default: true` alone stops events but not storage | `cookieless_mode: 'on_reject'` (plus "Enable cookieless tracking" in the project's web-analytics settings, or events are discarded), or `opt_out_capturing_by_default` **with** `opt_out_persistence_by_default: true`, or init only after consent | the `init` call `file:line` / served snippet |
| Consent wiring | the CMP callback never calls `posthog.opt_in_capturing()` / `opt_out_capturing()` | the callback is wired | the CMP handler `file:line` |
| Double counting via destinations | PostHog data-pipeline destinations forward conversions to an ad platform (Meta, Google Ads, Microsoft, Reddit, Snapchat, TikTok, LinkedIn, Pinterest, OpenAI — all alpha) **and** the site also sends that platform's pixel / Conversions API, while the destination's event id (default `{event.uuid}`) doesn't match the pixel's | ids are wired to match, or only one path sends | the destination config (PostHog UI or MCP) + the site's own CAPI `file:line`. Without access → Skip and ask |
| Click ids masked | `mask_personal_data_properties: true` is set while the site relies on PostHog for offline-conversion joins — it masks every click id | not set, or click ids come from elsewhere | the `init` option |

PostHog has no Google Consent Mode integration; it follows its own opt-in / opt-out calls. Its
docs advise against blocking the snippet outright (a common cause of sudden event drops) and
recommend driving opt-in / opt-out from the CMP callback — either pattern can pass the checks above.

## 3. Paid-search readiness with keyword data

Use when the user is planning or running paid search and shares (or wants) the keywords, the
landing pages, the budget, or the bid strategy. Keyword data turns "is the site ready" into "is
the site ready **for this campaign**".

| Check | Data | Finding when | Otherwise | Evidence to quote |
|---|---|---|---|---|
| Budget vs bidding floor | forecast clicks / CPC / cost at the user's max bid and match type for the next month (DataForSEO `keywords_data/google_ads/ad_traffic_by_keywords/live`; or CPC from OpenSEO `get_keyword_metrics` / DataForSEO `search_volume/live`) × the site's **measured** conversion rate | projected monthly conversions fall below what the chosen strategy needs — Google: Target ROAS on Search / Shopping wants ≥15 conversions in 30 days; Target CPA can start with none but is best judged over ≥30 | without a measured conversion rate (analytics, PostHog, or Google Ads history) present it as a labeled **scenario**, never a Finding | the request (keywords, bid, match, location, period), the returned `clicks` / `average_cpc` / `cost`, and the source of the conversion rate |
| Landing page per keyword group | the planned (or researched) keyword → landing-URL map | a landing URL in the plan fails a readiness check: blocked to `AdsBot-Google`, no Google tag, no conversion event for the action the campaign will bid on, poor field CWV | Pass with the per-URL `state site` evidence | the keyword group, the URL, the failing field |
| Conversion action coverage | the campaign's goal + `state platform google` → `conversion_goals` | the action the campaign optimizes toward doesn't exist, isn't primary (`primary_for_goal`), or never fires (PostHog `query-trends` or Google Ads data) | Skip on `{locked:"google-api"}` with no analytics access | the conversion action row / the event count |
| Restricted-category signal | Google Ads keyword data comes back empty for the core keywords | — never a Finding by itself; DataForSEO notes Google Ads returns no data for restricted categories (e.g. weapons, tobacco). Say: check Google Ads policy for the category before launch | — | the empty response for the named keywords |
| Who bids on the brand name | DataForSEO `serp/google/ads_advertisers/live/advanced` (keyword = brand), or `paid` items in `serp/google/organic/live/advanced`; OpenSEO `get_ranked_keywords` paid rows for a competitor domain | information only — report which advertisers appear on the brand's own terms and since when (`ads_search`: `first_shown` / `last_shown`) | — | advertiser names, `verified`, dates |

Keyword *research* for its own sake, competitor ad-copy analysis, and defensive brand-bidding
strategy are not readiness checks: report the data the user asked for and stop.

## 4. When to offer

One consolidated offer per run, only when it would close a question the audit otherwise can't:

- Planning or running paid search and no keyword source is connected → offer **DataForSEO or
  OpenSEO** (either works alone).
- "Are conversions actually arriving / which ad source converts?" and no analytics the user can
  show → offer **PostHog**.

> A few of these questions need data the site itself can't show — {e.g. "what your planned
> keywords will cost per click, and whether the budget can feed Target ROAS"}. I can use
> **OpenSEO** or **DataForSEO** for keyword and ad data, or **PostHog** for conversion data, if
> you'd like to set one up. Want help with that, or continue without?

Declined → don't ask again this run; mark the dependent check Skip with "unblock: connect
DataForSEO / OpenSEO / PostHog, or share an export". Never present PostHog as a replacement for a
platform's own pixel or Conversions API — destinations are alpha and add a second sending path to
deduplicate.

## 5. Setup steps

**OpenSEO** (open-source keyword / rank / backlink tool; works without a DataForSEO account):
1. Hosted: sign up at <https://openseo.so> (no card; $0.50 starter credit; plans from $10/month include credits). Self-hosted: Docker or Cloudflare per its repo docs, with the operator's own data key inside OpenSEO.
2. Connect the MCP: `https://app.openseo.so/mcp` (or the self-hosted `/mcp` URL) and approve the login. Headless: Settings → API keys, then `claude mcp add --transport http --scope user openseo https://app.openseo.so/mcp --header "Authorization: Bearer oseo_…"`.

**DataForSEO** (pay-as-you-go data API):
1. Create a free account (no card; $1 trial credit). API login and **API password** (not the account password) are at <https://app.dataforseo.com/api-access>. Minimum top-up $50; spending limits in the dashboard.
2. Connect the official MCP — remote `https://mcp.dataforseo.com/v3/mcp`, or local `npx dataforseo-mcp-server@latest` with `DATAFORSEO_LOGIN` / `DATAFORSEO_PASSWORD` — or just export those two variables for direct calls.
3. Test free on `https://sandbox.dataforseo.com/v3/` (same paths, dummy data).

**PostHog** (analytics):
1. Connect the MCP read-only: `claude mcp add --transport http posthog https://mcp.posthog.com/mcp -s user`, sign in, use `?readonly=true` or the `x-posthog-read-only: true` header. Headless: a personal API key with the "MCP Server" preset. US / EU region comes from the account.
2. Installing it on the site is tracking setup, so consent comes first — EU Cloud for GDPR traffic, the free managed reverse proxy (a CNAME through Cloudflare; not HIPAA-compliant), and:

```js
posthog.init('phc_…', {
  api_host: 'https://t.example.com',      // managed reverse proxy
  ui_host: 'https://eu.posthog.com',
  defaults: '2026-08-30',
  cookieless_mode: 'on_reject',           // also enable cookieless tracking in project settings
})
onConsentChange((ok) => ok ? posthog.opt_in_capturing() : posthog.opt_out_capturing())
```

Don't combine `cookieless_mode: 'on_reject'` with `opt_out_capturing_by_default: true` — PostHog
documents that cookieless events then start immediately.

## 6. Using PostHog (read-only)

| Question | MCP tool | What to quote |
|---|---|---|
| Does the conversion event exist and fire? | `event-definition-*`, `query-trends` | event name, last-seen time, daily counts |
| Which ad sources drive conversions? | `query-trends` / `execute-sql` broken down by `$initial_utm_source`, `$initial_gclid`, `$initial_fbclid`, `$initial_msclkid`, `$initial_oppref` … | the breakdown rows and the date range |
| Measured conversion rate for §3 | `query-funnel` from landing to the conversion event, by `utm_source` | step counts, rate, date range |
| AI-assistant referrals | web analytics channel "AI" (`chatgpt.com`, `claude.ai`, `perplexity.ai`, `gemini.google.com`, or matching `utm_source`) | channel row and date range |
| Spend and CPA by campaign | marketing analytics (opt-in beta; imports Google, Meta, Microsoft, LinkedIn, Reddit, TikTok, Pinterest, Snapchat, Apple, OpenAI and other ad spend, joined on `utm_campaign` / `utm_source`) | campaign rows |

PostHog auto-captures UTM parameters and click ids — `gclid`, `gbraid`, `wbraid`, `dclid`,
`fbclid`, `msclkid`, `ttclid`, `li_fat_id`, `twclid`, `rdt_cid`, `epik`, `sccid`, `oppref`, and
more — on the event, as `$initial_<param>` on the person, and as `$entry_<param>` on the session.
PostHog's counts never override the ad platform's or the order database's totals (different
attribution and dedup). MCP limits: 480 requests/min, 4,800/hour. Free tier: 1M events / month;
destinations 10k trigger events / month.

## 7. Spending and evidence rules

- **Ask before any paid call** — name the calls and the rough cost, wait for a yes. DataForSEO
  (2026-12, confirm on its pricing page): Google Ads keyword endpoints ≈ $0.09 per Live task (up to
  1,000 keywords; the standard queue is cheaper but takes hours); SERP ≈ $0.002 per 10 results;
  Ads Transparency endpoints bill per SERP of up to 40 results. Balance is free:
  `GET /v3/appendix/user_data` → `money.balance`. OpenSEO shows credits per action. PostHog MCP
  reads are free within its plan.
- **Forecasts are estimates.** Google Ads forecasts are account-agnostic here and move with the bid
  you send; DataForSEO notes the `impressions` field is deprecated (always null). Quote the request
  parameters with every number; never round a forecast into a promise.
- **No source? The Skip stands.** Never infer CPC, volume, competitor bidding, or conversion rates.

```bash
# Balance (free)
curl -s -u "$DATAFORSEO_LOGIN:$DATAFORSEO_PASSWORD" https://api.dataforseo.com/v3/appendix/user_data \
  | jq '.tasks[0].result[0].money.balance'
# CPC + competition (~$0.09/task)
curl -s -u "$DATAFORSEO_LOGIN:$DATAFORSEO_PASSWORD" -H 'Content-Type: application/json' \
  -d '[{"location_code":2840,"language_code":"en","keywords":["emergency plumber","plumber near me"]}]' \
  https://api.dataforseo.com/v3/keywords_data/google_ads/search_volume/live
# Forecast at a bid (clicks, average_cpc, cost, ctr) for next month
curl -s -u "$DATAFORSEO_LOGIN:$DATAFORSEO_PASSWORD" -H 'Content-Type: application/json' \
  -d '[{"location_code":2840,"language_code":"en","keywords":["emergency plumber"],"bid":12,"match":"exact","date_interval":"next_month"}]' \
  https://api.dataforseo.com/v3/keywords_data/google_ads/ad_traffic_by_keywords/live
# Who advertises on the brand name
curl -s -u "$DATAFORSEO_LOGIN:$DATAFORSEO_PASSWORD" -H 'Content-Type: application/json' \
  -d '[{"location_code":2840,"language_code":"en","keyword":"acme plumbing"}]' \
  https://api.dataforseo.com/v3/serp/google/ads_advertisers/live/advanced
```

Success is `status_code: 20000` at the top level and per task. Swap the host for
`sandbox.dataforseo.com` to test for free.

## Sources

- PostHog JS + persistence: <https://posthog.com/docs/libraries/js> · <https://posthog.com/docs/libraries/js/persistence> · consent patterns: <https://posthog.com/docs/privacy/data-collection> · reverse proxy: <https://posthog.com/docs/advanced/proxy/managed-reverse-proxy> · destinations: <https://posthog.com/docs/data-pipelines/destinations/meta-ads> · marketing analytics: <https://posthog.com/docs/web-analytics/marketing-analytics> · channel types: <https://posthog.com/docs/data/channel-type> · MCP: <https://posthog.com/docs/model-context-protocol> · pricing: <https://posthog.com/pricing>
- DataForSEO auth: <https://docs.dataforseo.com/v3/auth/> · search volume: <https://docs.dataforseo.com/v3/keywords_data/google_ads/search_volume/live/> · ad traffic forecast: <https://docs.dataforseo.com/v3/keywords_data/google_ads/ad_traffic_by_keywords/live/> · Ads Transparency: <https://docs.dataforseo.com/v3/serp/google/ads_advertisers/live/advanced/>, <https://docs.dataforseo.com/v3/serp/google/ads_search/live/advanced/> · MCP: <https://github.com/dataforseo/mcp-server-typescript> · pricing: <https://dataforseo.com/pricing>
- OpenSEO MCP: <https://openseo.so/docs/mcp> · tools and credits: <https://openseo.so/docs/mcp-tools> · plans: <https://openseo.so/docs/billing>
- Google bid-strategy guidance: <https://support.google.com/google-ads/answer/6268637>, <https://support.google.com/google-ads/answer/6268632>
