# 05 — Quality + engagement signals

Read when ad platforms report low Quality Scores, Relevance Diagnostics, or Optimization Score and you need to distinguish creative problems from landing-page problems.

## Why this matters

Most platforms fold landing-page experience into how they rate an ad, so a slow or mismatched page costs reach or price. None publishes a speed threshold or a CPC effect: Google rates landing page experience only as Above average / Average / Below average, and says Quality Score itself "is not an input in the ad auction" — it is a diagnostic. Report the measured page problem; never promise a CPC change.

## Per-platform signal model

| Platform | Signal name | Components | Where you see it |
|---|---|---|---|
| Google Ads | Quality Score (1-10) | Expected CTR, Ad relevance, Landing page experience | Keywords tab |
| Google Ads | Optimization Score | Bidding, Targeting, Ads + assets, Auto-applied | Recommendations tab |
| Meta | Quality + Engagement Rate + Conversion Rate Rankings | engagement / conversion vs similar audiences | Ads Manager → Delivery |
| Microsoft | Quality Score | CTR, Ad Relevance, Landing Page UX | Keywords tab |
| LinkedIn | Quality Score (relative) | bid + relevance from member responses | Performance Forecast |
| TikTok | Ad Score | engagement + completion + retention | Ad-set reporting |
| Pinterest | Pin score | engagement (saves, clicks), CTR | Pin Analytics |
| X | Post engagement quality | engagement vs similar audiences | X Ads Manager |
| Snap | Snap DR score | swipe-up rate vs benchmark | Ads Manager → Insights |
| Apple Ads | Relevance (App Store metadata ↔ query) | metadata + query relevance | Campaigns → Insights |

## Landing-page experience checklist

The signal name varies; the checklist is the same:

1. **Match between ad copy and landing page.** "Free trial" ad → free trial above the fold.
2. **Mobile-first.** Mobile is usually most of the paid traffic — confirm with the platform's device split, then test on a real low-end Android.
3. **LCP under 2.5s.** See `06-core-web-vitals.md`.
4. **CLS under 0.1.** Layout shift cuts clicks.
5. **HTTPS.** Required everywhere — mixed content blocks pixel fires.
6. **No intrusive interstitials.** Legally required consent banners are exempt from Google's interstitial guidance; overlay them instead of redirecting to a consent page, and keep the offer visible.
7. **One clear CTA.** Multiple CTAs above the fold dilute conversion intent.
8. **Trust signals.** Reviews, certifications, customer logos.
9. **Fast time-to-interactive.** Long tasks > 50ms hurt INP.

## De-ranking triggers

- Landing page unreachable to the platform's ad crawler (AdsBot-Google, AdIdxBot, OAI-AdsBot): ads get disapproved or fail review — see `17-ai-crawler-access.md`.
- Cloaked landing pages (different content for bots vs users).
- Adult / illegal content (auto-suspension).
- Misleading offers / bait-and-switch.
- Excessive ads above the fold.
- Broken pixels (no signal = poor-quality bid).
- Cookie banner blocking primary content.

## Quick wins for low quality score

1. Fix the measured LCP / INP / CLS bottleneck (`06-core-web-vitals.md`) — page weight is a proxy, not the target.
2. Add the canonical event for the funnel stage the ad bids for (`Purchase`, `Lead`, `Sign up`).
3. Send hashed user data server-side (CAPI / enhanced conversions) so more conversions match — check the platform's match-quality readout rather than assuming a lift.
4. Wire Consent Mode v2.
5. Use the platform's auto-event (e.g., scroll depth) — trains faster than custom events alone.
6. Match ad copy to H1 verbatim where reasonable.

## See also

- `06-core-web-vitals.md` — LCP/INP/CLS targets and fixes.
- `03-conversion-tracking.md` — GA4 events and conversion imports.
- `references/platforms/<name>.md` — per-platform interpretation.
