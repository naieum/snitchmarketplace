# 14 — Cost + budgets

Read when the user asks about API quotas, monthly costs of CAPI / sGTM hosting, or where the bill lands.

## What costs money

Pixels and every platform's Conversions API are free at the platform; what you pay for is the
compute and the third-party tools around them.

Per-vendor pricing lives in one place — `references/recommendations/*.md`, which
`templates/recommendations.json` feeds and `recommend <area>` emits as JSON. Read it there
rather than from a second table here, so the numbers rot in one file instead of three:

- CMP vendors — `recommend cmp`
- Server-side GTM hosting — `recommend gtm-server`
- CAPI helper libraries — `recommend capi-helpers`
- CI Lighthouse runners — `recommend lighthouse-runner`
- RUM / CWV monitoring — `recommend cwv-monitoring`

## API quotas (read-only)

Rows marked *unpublished* or *check* have no current official number we could confirm (checked
2026-12-06) — read the platform's own rate-limit page before planning around a figure.

| API | Limit | Notes |
|---|---|---|
| PageSpeed Insights | use an API key; check Cloud Console → Quotas | Google publishes no per-day number; keyless calls hit 429 quickly. One audit ≈ 1 query/strategy |
| Search Console (Search Analytics) | 1,200 QPM per site and per user; 30M QPD per project | URL Inspection: 2,000/day per site |
| GA4 Data API | 200,000 core tokens/day, 40,000/hour, 10 concurrent per standard property | GA4 360: 2M/day, 50 concurrent |
| GA4 Measurement Protocol | rate-limited at high QPS | Use exponential backoff |
| Google Ads API | Explorer: 2,880 ops/day on production accounts; Basic: 15,000/day; Standard: unlimited | Access level belongs to the Google Cloud project (no developer token since 2026-09-09) |
| Meta Marketing API | varies by app access tier | App Review required for production |
| Microsoft Ads API | rate-limited per second | check the developer-token tier |
| LinkedIn Marketing API | *unpublished* — per app and per member, shown in Developer Portal → Analytics, reset at midnight UTC | Partner approval for many endpoints |
| TikTok Marketing API | *check* the developer portal | |
| X Ads API | *check* the app's access level | OAuth 1.0a |
| Pinterest Ads API | *check* | |
| Reddit Ads API | *check* | |
| Snapchat Marketing API | *check* | |
| Apple Ads | *check* | JWT auth overhead |
| OpenAI Ads (Advertiser API) | 600 req/min per endpoint, 1,200/min overall | https://developers.openai.com/ads/api-overview |

`state platform <name>` calls fewer than 10 endpoints per invocation — quotas rarely hit during routine audits.

## Budget cliffs

1. **GA4 360.** Event volume crossing 10M/mo may push to 360 with no flexible middle tier. BigQuery export reduces urgency.
2. **Server-side GTM at scale.** Google sizes Cloud Run at about $45 per server per month, recommends at least 2 instances, and expects 2–10 autoscaled servers to handle roughly 35–350 requests per second. Google tag gateway (`16-tag-manager-server-side.md`) costs nothing extra on most CDNs when Google is the only platform.
3. **CMP tier thresholds.** Most CMP free and entry tiers are metered on sub-pages or monthly page views; crossing the threshold moves you a tier, and teams routinely sit on a tier above what their traffic needs. Which vendor charges at which threshold is in `recommend cmp`.
4. **RUM at scale.** Datadog RUM Measure starts at $0.15 per 1k sessions and RUM Investigate at $3 per 1k retained sessions (annual billing) — × millions of sessions = real money. web-vitals JS to GA4 is free.

## Fixed vs variable cost

Spiky traffic (campaign launches): Cloudflare Workers (per-request), Stape Free, PSI free, web-vitals + GA4.

Steady traffic: Cloud Run (sGTM), Vercel Speed Insights, a flat-rate managed CMP (`recommend cmp`).

## Not cost-justified for most

- Datadog RUM for sub-100k MAU (use web-vitals JS).
- An enterprise-tier CMP below enterprise scale — the compliance scope it prices for (multi-region frameworks, DSAR workflows, audit logs) is not what a single-region site uses. `recommend cmp` picks the tier by scope.
- SpeedCurve's higher tiers without a dedicated performance engineer.
- Calibre + SpeedCurve + DebugBear concurrently — pick one.

## See also

- `references/recommendations/cmp.md`, `gtm-server.md`, `lighthouse-runner.md`, `cwv-monitoring.md` — pricing in vendor cards.
