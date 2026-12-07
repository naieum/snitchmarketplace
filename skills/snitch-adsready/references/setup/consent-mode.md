# Setup — Consent Mode v2

Walkthrough for `setup consent-mode`. Goal: install the v2 default-deny snippet plus integration glue with a CMP, so pixels respect EEA/UK/CH opt-in rules and US state opt-out + GPC rules.

## Pre-checks

1. **Run `bash ads-ready.sh state site <url> consent`.** Reports CMP detection (Cookiebot, OneTrust) and CMv2 default state.
2. **Identify regional scope.** EEA → Google requires consent signals (Consent Mode or TCF); EEA/UK/CH → Microsoft UET requires them, and consent is legally required in all three. US opt-out states → a sale/share/targeted-ads opt-out path, and GPC honored in the signal states (`04-consent-and-cmp.md` has the list).
3. **Confirm no existing CMP that conflicts.** Two CMPs at once = chaos.

## Steps

### 1. Pick a CMP if none installed (external-tool)

```bash
bash ads-ready.sh recommend cmp
```

Catalog: OneTrust (enterprise), Cookiebot (mid-market), CookieYes (free tier), Klaro (open-source), Termly (small biz), Osano (mid-market).

- **Budget**: Klaro (free, self-hosted) → CookieYes free / Cookiebot ($11+) → Termly ($15+) → Osano ($199+) → OneTrust (enterprise quote).
- **Compliance scope**: IAB TCF v2.3 (v2.4 disclosures) + multi-jurisdiction → OneTrust / Cookiebot / Osano. Single-region GDPR → CookieYes / Klaro / Termly.
- **DevOps**: managed (auto cookie scan) → Cookiebot / OneTrust / CookieYes / Termly / Osano. Self-hosted → Klaro.

### 2. Install the chosen CMP (manual / external-tool)

- **OneTrust**: Sign up → publish DataMap → embed SDK script in `<head>`.
- **Cookiebot**: Sign up → grant scan access → paste auto-blocking script as the FIRST `<script>` in `<head>`.
- **CookieYes**: Sign up → install via WordPress plugin (if WP) or paste embed snippet.
- **Klaro**: `npm install klaro`; configure services in JS; serve klaro.js + klaro.css.
- **Termly**: Sign up → embed Termly CMP script.
- **Osano**: Sign up → embed Osano script in `<head>`.

CMP must load BEFORE any pixels.

### 3. Set Consent Mode v2 defaults to denied (manual / auto)

Default-deny snippet — first inline script in `<head>`, before the CMP:

```html
<script>
  window.dataLayer = window.dataLayer || [];
  function gtag(){dataLayer.push(arguments);}
  gtag('consent', 'default', {
    ad_storage: 'denied',
    ad_user_data: 'denied',
    ad_personalization: 'denied',
    analytics_storage: 'denied',
    wait_for_update: 500,
    region: [/* EEA + GB + CH, or wherever the banner shows */]
  });
</script>
```

If the CMP loads asynchronously, tags wait up to 500 ms for `gtag('consent','update',...)`; with no update by then they fire with the default. Scope the strict default to the regions that see the banner — the starter template carries the full EEA + GB + CH list.

Pick the mode deliberately: **basic** (the CMP blocks Google tags until consent; nothing is sent on decline) or **advanced** (tags load denied and send cookieless pings that feed conversion modeling). The verification step depends on which one you chose.

### 4. Apply integration glue (auto)

```bash
bash ads-ready.sh fix consent-mode
```

The apply step:
- Adds default-deny snippet to host file `<head>`.
- For platforms not natively wired by the CMP, add the platform's own call (none of them read Consent Mode):
  - Meta: `fbq('consent','revoke')` before `fbq('init')` on every page; `fbq('consent','grant')` on accept.
  - Microsoft UET: `window.uetq.push('consent','default',{'ad_storage':'denied'})` before UET loads; `'update'` on accept.
  - TikTok: `ttq.holdConsent()` before `ttq.load()`; `ttq.grantConsent()` / `ttq.revokeConsent()`.
  - Pinterest: `pintrk('setconsent', false)`; `true` on accept.
  - OpenAI: `oaiq('consent', false)` before `oaiq('init', …)`; `oaiq('consent', true)` on accept (it defaults to true).
  - Snap, Reddit, X, LinkedIn: no consent call — load the script only after the marketing category is granted.
- Skips the default snippet when the project already has a `gtag('consent', …)` call or a detected CMP that injects Consent Mode itself.

Most paid CMPs (Cookiebot, OneTrust, CookieYes, Termly, Osano) wire automatically. Klaro requires manual config of the `services` list.

### 5. Verify consent signals reach platforms (manual)

Click "Decline All" in a clean profile. In DevTools → Network and Application → Cookies confirm:
- **Advanced mode**: Google and UET requests may still appear — they must carry the denied state (Tag Assistant's consent view) and no `_ga` / `_gcl_*` / `_uet*` cookies are written. Cookieless pings are expected.
- **Basic mode**: no requests to googletagmanager.com / google-analytics.com at all.
- Platforms with a consent call or a load gate (Meta, TikTok, Pinterest, OpenAI, Snap, Reddit, X, LinkedIn): no requests to their domains and none of their cookies.

Click "Accept All" and confirm the requests and cookies appear.

For finer verification, use Tag Assistant (shows consent state per tag) or Meta Pixel Helper (shows consent_state field).

### 6. Re-run state site (auto)

```bash
bash ads-ready.sh state site <url> consent
```

The `consent` slice reports three fields:
- `.consent.platform` — the detected CMP vendor, or `"none"`
- `.consent.consent_mode_v2` — `true` once the v2 signals are present
- `.consent.has_data_layer` — `true` when a `dataLayer` is on the page

If `.consent.platform` is `"none"` but you installed a CMP, the vendor's signature may not be in
the skill's detector — `references/04-consent-and-cmp.md` lists what it recognizes. The tool
does not report a default state; read the `html` slice and check the `'default'` call yourself.

## Common failures

| Symptom | Cause |
|---|---|
| Tags fire with granted state BEFORE the prompt closes | default-deny script below the CMP or the tags in source order; `wait_for_update` too short for an async CMP |
| Banner appears every page reload | CMP cookie not being set; check CMP host domain matches site apex |
| Consent state ignored on "Accept All" | CMP not calling `gtag('consent','update',...)` — wire manually if your CMP doesn't |
| Google Ads conversions still down post-fix | Conversion modeling needs ≥700 ad clicks over 7 days per country and domain grouping, then a training period; basic mode gets a general model, advanced an advertiser-specific one |
| Banner "declines" but Meta / TikTok still fire | the CMP gates Google only; add the platform's own call or a load gate (step 4) |

## See also

- `04-consent-and-cmp.md` — full reference.
- `references/recommendations/cmp.md` — vendor catalog.
- Google CMv2: https://developers.google.com/tag-platform/security/guides/consent
- Basic vs advanced: https://support.google.com/google-ads/answer/10000067
- Conversion modeling thresholds: https://support.google.com/google-ads/answer/10548233
