# Recommendations — Lighthouse runner

Catalog for `recommend lighthouse-runner`. Synthetic CWV + Lighthouse audits in CI / monitoring.

## Pick by need

| Need | Pick |
|---|---|
| Per-PR check, free, full control | lighthouse CLI in CI |
| History + diff, free, self-hosted | Lighthouse CI Server (lhci-server) |
| Field + lab combined, alerts, Slack | Calibre |
| Best UI / filmstrip diff | SpeedCurve |
| Best price-feature, INP-focused | DebugBear |

## Lighthouse CLI (local / CI)

- **Pricing**: Free.
- **URL**: https://github.com/GoogleChrome/lighthouse
- **Install**: `npm i -g lighthouse` — Lighthouse 13.x (13.7.0 as of 2026-12) needs Node ≥ 22.19.
- **Pros**: Local control. Full audit JSON. Same engine PSI uses.
- **Lighthouse 13 audit ids**: many performance audits were consolidated into `*-insight` audits (e.g. `render-blocking-resources` → `render-blocking-insight`, `third-party-summary` → `third-parties-insight`, `uses-long-cache-ttl` → `use-cache-insight`) and some legacy audits were removed. Scripts or CI budgets that read old audit ids silently get nothing — re-map them. The PWA category is gone.
- **Cons**: Single-machine results vary; aggregate with multiple runs. No field data.
- **Best for**: Per-PR CI checks; local audits.

GitHub Actions sample:

```yaml
- run: npm i -g lighthouse
- run: lighthouse https://example.com --output=json --quiet --chrome-flags="--headless" > lh.json
- run: jq '.categories.performance.score' lh.json
```

## Lighthouse CI Server (self-hosted)

- **Pricing**: Free; you pay the host.
- **URL**: https://github.com/GoogleChrome/lighthouse-ci
- **Install**: Deploy lhci-server via Docker; @lhci/cli in CI uploads runs.
- **Pros**: History + diff. Self-hosted; data stays yours.
- **Cons**: You maintain the host. No field-data aggregation.
- **Best for**: Teams with budget for the host but not SaaS.

## Calibre

- **Pricing**: tiered up to $1,500/mo (Company, paid yearly). Check current pricing: https://calibreapp.com/pricing
- **URL**: https://calibreapp.com/
- **Install**: Sign up; CLI: `npm i -g calibre` (the package is `calibre`; there is no `@calibre/cli`).
- **Pros**: Field + lab combined. Slack/PR integrations. Excellent budgets/alerts.
- **Cons**: Pricier than self-hosted.
- **Best for**: Mid-market with performance as a KPI.

## SpeedCurve

- **Pricing**: check current pricing: https://www.speedcurve.com/pricing/
- **URL**: https://www.speedcurve.com/
- **Install**: Sign up; CLI for synthetic + LUX RUM beacon for field.
- **Pros**: Best-in-class waterfall + filmstrip UI. Filmstrip diff between deploys. RUM + synthetic.
- **Cons**: Premium pricing. Setup more involved than Calibre.
- **Best for**: Enterprise/marketing where every percentile matters.

## DebugBear

- **Pricing**: check current pricing: https://www.debugbear.com/pricing
- **URL**: https://www.debugbear.com/
- **Install**: Sign up; CLI for CI; pixel beacon for RUM.
- **Pros**: Strong INP analysis. Good price-feature ratio. Real-user CrUX integration.
- **Cons**: Less flashy UI than SpeedCurve.
- **Best for**: Small/mid teams who want SpeedCurve features at lower price.

## Honest framing

For most users, **lighthouse CLI in GitHub Actions + PageSpeed Insights API** covers 80% of the value at $0/mo. Paid tools (Calibre, SpeedCurve, DebugBear) are worth it when:

- Performance is a tracked KPI with monthly review.
- The team has someone responsible for CWV.
- The site sees high enough traffic that field data + percentile drilldowns drive decisions.

For a SaaS marketing site or small ecommerce shop, the free path is fine.

## See also

- `06-core-web-vitals.md` — CWV targets + fixes.
- Lighthouse audits → insights: https://developer.chrome.com/blog/moving-lighthouse-to-insights
- `30-recipes.md`, "Run `score` in CI" — the three-line step, for a runner that already has the skill.
