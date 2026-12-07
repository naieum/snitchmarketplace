# 02 — Pixel foundations

Read when adding a first pixel, troubleshooting "pixel doesn't fire," or auditing why every platform registers zero events.

## What a pixel is

A small JS snippet (sometimes paired with a 1×1 GIF beacon) the ad platform asks the publisher to embed in `<head>`. On every page load it:

1. Initializes the platform's global function (`gtag`, `fbq`, `uetq`, `_linkedin_partner_id`, `ttq`, `twq`, `pintrk`, `rdt`, `snaptr`, `oaiq`).
2. Loads a small JS library from the platform's CDN.
3. Records a page-view tied to the platform's identifier (first-party cookies, click ids such as gclid / fbclid / msclkid / ttclid / oppref).
4. Listens for `track` calls fired on user actions (`AddToCart`, `Purchase`, `Lead`).

Pixels work on first-party visits and post-click attribution from ads.

## Init order

Canonical order in `<head>`:

```
1. dataLayer = window.dataLayer || []; define the gtag queue helper
2. Consent defaults for every platform that has a consent call, before its init:
     gtag('consent','default',{…denied…})            Google
     uetq.push('consent','default',{ad_storage:'denied'})  Microsoft UET
     fbq('consent','revoke')                          Meta (every page)
     ttq.holdConsent()                                TikTok (before ttq.load)
     pintrk('setconsent', false)                      Pinterest
     oaiq('consent', false)                           OpenAI (defaults to true otherwise)
3. CMP / consent banner script and its consent updates
4. Tag manager bootstrap (gtag.js or GTM container)
5. Per-platform pixels (fbq init, ttq load, oaiq init, ...); Snap / Reddit / X / LinkedIn
   have no consent call — load them only after the marketing category is granted
6. Page-specific tracking
```

If a pixel loads before its consent default, the platform may record the page-view as consented — GDPR / PECR / state-law risk and platform penalties. Google requires consent signals for EEA traffic; Microsoft UET requires them for EEA, UK and Switzerland (since 2025-05-05). Per-platform calls and sources: `04-consent-and-cmp.md`.

## dataLayer pattern

`dataLayer` is a global array on `window` that ad-platform tag managers read:

```js
window.dataLayer = window.dataLayer || [];
window.dataLayer.push({
  event: "purchase",
  ecommerce: { value: 49.99, currency: "USD", transaction_id: "TX-1234" }
});
```

Google (gtag/GTM) and Adobe Launch read this. Other platforms have their own track-call shapes — fire each platform's track call from the same click handler that pushes to dataLayer.

## Pixel + CAPI deduplication

The same conversion fires client-side (pixel) and server-side (CAPI) so the platform recovers from ad-blockers, ITP, ETP. Both events ship with a shared dedup ID:

The per-platform dedup-field table is in `03-conversion-tracking.md` — one copy, read it there.

If reporting shows 2× expected, dedup is broken — usually a different `event_id` between client and server.

## Browser limits on click ids and cookies

Checked 2026-12-06. These decide how long a browser-side pixel can remember a click, and why server-side events plus hashed user data (CAPI, enhanced conversions) carry the match when the click id is gone.

| Browser | What it does | What it means for ad tracking |
|---|---|---|
| Chrome | Third-party cookies stay on by default; Google dropped the standalone user-choice prompt (2025-04-22). Incognito blocks them. On 2025-10-17 Google retired most Privacy Sandbox APIs — Attribution Reporting, Topics, Protected Audience, IP Protection, Private Aggregation / Shared Storage, Related Website Sets; CHIPS, FedCM and Private State Tokens remain | Never recommend Privacy Sandbox APIs for measurement |
| Safari (ITP) | Script-set cookies and other script storage expire after 7 days without interaction; 24 hours when the visit arrived via link decoration from a classified tracker. Server-set cookies behind CNAME cloaking or a third-party IP are capped at 7 days | A server-side tag endpoint on a CNAME or third-party IP does not escape the 7-day cap — serve same-origin (`16-tag-manager-server-side.md`) |
| Safari 26 | Advanced Fingerprinting Protection is on in all browsing: known fingerprinting scripts cannot read query parameters or `document.referrer`, and cannot set long-lived cookies or LocalStorage | Capture click ids with first-party code or on the server, not in a third-party script |
| Safari Link Tracking Protection | Strips known tracking parameters in Mail, Messages and Private Browsing; campaign-only parameters (UTMs) pass. Regular browsing only if the user turns it on | Expect gclid / fbclid / msclkid loss from those surfaces; keep UTMs; use gbraid / wbraid and CAPI or enhanced conversions |
| Firefox | Query-parameter stripping only in Enhanced Tracking Protection "Strict" mode | Small share of traffic |

OpenAI's `oppref` (ChatGPT ads) is a click id too: its pixel stores it in a first-party `__oppref` cookie for 30 days, and the Conversions API takes it per event — capture it server-side as well when ChatGPT ads are in scope.

Audit use: a click-id capture path that exists only inside a third-party script (no first-party read of the landing URL, no server-side storage on the lead / order) is a measurement-durability gap to report with the script's `file:line` — not a compliance finding.

## Pixel inventory audit

`state site <url> pixels` returns the installed set per platform; in source mode `detect`'s
`pixel_snippets[]` plus a grep for each platform's init call gives the same inventory with
`file:line`. Read the whole inventory once, then run these checks against it — never report
one platform in isolation.

| Check | Finding when | Evidence to quote |
|---|---|---|
| CAPI pair | an agreed or required server-side conversion path is demonstrably missing/broken; browser-only tracking alone is not a defect | requirement + effective event path and scoped absence evidence |
| Duplicate init | two `init` calls for the same platform | both `file:line`s |
| Loaded but silent | the library loads and no `track` / `event` call exists anywhere | init `file:line` + the empty grep for that platform's track call |
| Orphan pixel | a pixel for a platform with no active ad program | pixel `file:line` + the platform's own dashboard or transparency surface showing no activity |
| Hardcoded ID | the pixel ID is a literal in the client bundle while the codebase uses env vars elsewhere | the literal + a sibling env-var read |
| Consent gating | the pixel fires before the consent decision | the ordering, per `04-consent-and-cmp.md` |
| Dedup | client and server both fire with no shared id | the two call sites and the missing id field (`03-conversion-tracking.md` has the per-platform field) |

Redact pixel IDs to a trailing-digits form in anything the user may forward. The ID is not
secret, but a report that travels does not need it.

An orphan pixel is a Medium at most — it costs third-party script weight, not measurement.
Browser-only tracking can lose events under browser restrictions or blockers. CAPI is a
possible improvement when justified by measurement needs and cost, not a mandatory counterpart
or proof of a particular spend error. Inspect existing integrations before proposing one.

## Common failure modes

| Symptom | Cause | Fix |
|---|---|---|
| Pixel "no fires" in dashboard | snippet in `<body>` not `<head>`; CSP blocks platform domain | move to `<head>`; check console for `Refused to load`; update CSP per `templates/security-headers-for-ads.template.txt` |
| Inflated conversions | client + server both fire without dedup ID | populate `event_id` in both with the same value (UUID per order works) |
| Works in dev, broken in prod | consent default = denied, CMP not loaded in prod | check CMP script tag URL; ensure `gtag('consent','update', ...)` runs after grant |
| Mobile conversions missing | Safari ITP / Link Tracking Protection dropping click ids; no CAPI | add CAPI per platform with hashed user data; capture click ids first-party; for iOS apps, see `references/platforms/apple.md` |
| Conversions drop after consent banner launch | pixels now correctly gated; advanced Consent Mode modeling not yet trained | expected — see `references/setup/consent-mode.md` Common failures |

## Sources (browser limits)

- Chrome third-party cookies: <https://privacysandbox.google.com/blog/privacy-sandbox-next-steps>
- Privacy Sandbox retirement (2025-10-17): <https://privacysandbox.google.com/blog/update-on-plans-for-privacy-sandbox-technologies>
- Safari tracking prevention: <https://webkit.org/tracking-prevention/>
- Safari 26 fingerprinting protection: <https://webkit.org/blog/17333/>
- Safari 17 Link Tracking Protection: <https://webkit.org/blog/15697/>
- OpenAI pixel cookies: <https://developers.openai.com/ads/measurement-pixel#cookie-expiry>
