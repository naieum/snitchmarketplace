# Recommendations — Core Web Vitals monitoring (RUM)

Catalog for `recommend cwv-monitoring`. Real-user-monitoring tools that capture CWV from production traffic.

## Pick by need

| Need | Pick |
|---|---|
| Free, DIY, just CWV | web-vitals JS → GA4 |
| Free for Cloudflare-fronted sites | Cloudflare Web Analytics |
| Vercel-native, low setup | Vercel Speed Insights |
| Errors + performance combined | Sentry |
| Backend + RUM single pane | Datadog RUM |

## web-vitals JS (DIY)

- **Pricing**: Free.
- **URL**: https://github.com/GoogleChrome/web-vitals
- **Install**: `npm i web-vitals`; ship a small beacon to GA4 / your endpoint.
- **Pros**: Tiny library; no vendor. Pipes into GA4 as events. Edge-runtime compatible.
- **Cons**: You own the dashboard / alerting. Sample-rate decisions are yours.
- **Best for**: Everyone. Start here.

GA4 wiring (the library's own pattern, web-vitals 6.x):

```ts
import { onLCP, onINP, onCLS } from "web-vitals";

function send({ name, delta, value, id, navigationURL }) {
  if (typeof gtag !== "function") return;
  gtag("event", name, {
    value: delta,            // delta, so the value can be summed — never Math.round(): CLS is a fraction
    metric_id: id,           // needed to aggregate one page view's reports
    metric_value: value,
    metric_delta: delta,
    page_location: navigationURL, // metrics can arrive late, after a soft navigation
  });
}

const opts = { reportSoftNavs: true }; // per-view metrics for SPA route changes (Chromium 151+)
onLCP(send, opts); onINP(send, opts); onCLS(send, opts);
```

`reportSoftNavs` matters because CrUX now publishes experimental soft-navigation CWV and Google
aims to fold them into the headline metrics (`06-core-web-vitals.md`). Drop `non_interaction` from
older snippets — it is a Universal Analytics parameter with no GA4 meaning.

## Vercel Speed Insights

- **Pricing**: Free on every plan, but shows only a single Real Experience Score. Per-metric CWV (LCP, INP, CLS, FCP, TTFB) and Poor / country / element breakdowns need Speed Insights Plus; on Pro, events beyond the included amount bill at $0.65 per 10k. Check current pricing: https://vercel.com/docs/speed-insights/limits-and-pricing
- **URL**: https://vercel.com/docs/speed-insights
- **Install**: `npm i @vercel/speed-insights`; render `<SpeedInsights />` in root layout.
- **Pros**: Zero config on Vercel. First-party dashboard.
- **Cons**: Vercel-only. The free tier hides the per-metric numbers an audit needs.
- **Best for**: Vercel-native projects.

## Cloudflare Web Analytics

- **Pricing**: Free for sites on Cloudflare.
- **URL**: https://www.cloudflare.com/web-analytics/
- **Install**: Free + cookieless beacon — paste snippet in `<head>` or use Cloudflare zone setting.
- **Pros**: Cookieless; no consent banner needed. Free.
- **Cons**: Lighter dashboard than paid tools. Not as deep on INP attribution.
- **Best for**: Cloudflare-fronted sites wanting privacy-first RUM.

## Sentry Performance

- **Pricing**: Team and Business tiers (Business $80/mo billed annually); tracing priced by spans (5M included). Check current pricing: https://sentry.io/pricing/
- **URL**: https://sentry.io/for/performance/
- **Install**: `npm i @sentry/browser` (tracing ships inside the browser SDK; the separate `@sentry/tracing` package was folded in and is no longer published).
- **Pros**: Errors + performance combined. Trace-level INP attribution.
- **Cons**: Cost climbs with traffic. Heavier client JS than web-vitals alone.
- **Best for**: Teams already on Sentry for errors.

## Datadog RUM

- **Pricing**: RUM Measure from $0.15 per 1k sessions/month; RUM Investigate (session retention + replay) from $3 per 1k retained sessions (annual billing). Check current pricing: https://www.datadoghq.com/pricing/
- **URL**: https://www.datadoghq.com/product/real-user-monitoring/
- **Install**: `npm i @datadog/browser-rum`.
- **Pros**: Single pane with backend metrics. Strong session replay.
- **Cons**: Most expensive at scale. Privacy review needed.
- **Best for**: Enterprise on Datadog for everything else.

## Honest framing

For 90% of sites, **web-vitals JS → GA4 + occasional Lighthouse CI runs** is the right answer. Paid RUM is worth it when:

- You have a dedicated performance engineer.
- INP attribution at the trace level is on the team's roadmap.
- Backend latency + frontend latency need to live in the same dashboard.

If those don't apply, paid RUM tools usually become "we set it up and never look at the dashboard."

## See also

- `06-core-web-vitals.md` — CWV mechanics.
- `references/recommendations/lighthouse-runner.md` — synthetic monitoring (complementary).
