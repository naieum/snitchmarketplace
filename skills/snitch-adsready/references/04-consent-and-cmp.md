# 04 — Consent + CMP

Read when wiring Consent Mode v2 or auditing why pixels are firing without consent. Pair with `references/recommendations/cmp.md` to pick a CMP. Checked against regulator, IAB and platform docs 2026-12-06.

## Consent Mode v2

Google's consent signaling for its tags. Google's EU user consent policy covers end users in the EEA, UK and Switzerland. For **EEA** traffic, advertisers must send consent signals (Consent Mode or TCF). Google does not expect a verified signal for UK or Swiss traffic, but consent is still legally required there. EEA traffic without signals can lose audience features (remarketing, personalization) and conversion measurement. Other platforms do not read Consent Mode — each uses its own call (table below).

Four ad/analytics signals (plus `functionality_storage`, `security_storage`):

| Signal | Controls |
|---|---|
| `ad_storage` | Ad cookies (gclid, _gcl_*) for measurement / remarketing |
| `ad_user_data` | User data sent to Google for advertising |
| `ad_personalization` | User data used for personalized ads |
| `analytics_storage` | GA4 cookies (_ga, _gid) |

Set defaults BEFORE any `config` / `event` call, then upgrade per user choice. Scope the strict default to the regions where you show a banner (ISO 3166-2 `region` codes); when a region and a subregion both have defaults, the more specific one wins.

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
  gtag('consent', 'default', { /* global default per the site's posture */ });
  // TCF CMP instead of a CM bridge: window['gtag_enable_tcf_support'] = true;
</script>
<!-- CMP loads here, then upgrades on user accept: -->
<!-- gtag('consent','update',{ad_storage:'granted',analytics_storage:'granted',...}); -->
```

`wait_for_update` matters only when the CMP loads asynchronously: tags wait up to N ms for an update, then fire with the default.

**Basic vs advanced.** Basic: Google tags are blocked until consent — no data at all is sent on decline. Advanced: tags load with denied defaults and send **cookieless pings** while consent is denied (this feeds conversion modeling). Both are legitimate; the Pass test differs (Audit checks below).

**Google changes in 2026:**
- Since 2026-06-15 Consent Mode is the single control for GA4 passing Google Ads cookies and ids; turning off Google signals no longer limits it.
- From August 2026 Google uses IP addresses for ads measurement and personalization for EEA/UK/CH users. Consent banners should disclose it.

## IAB TCF v2.3

Most enterprise CMPs ship TCF; programmatic publishers need it.

- **TCF** is the EU signal protocol — vendors read a TC string from `__tcfapi`.
- **Consent Mode v2** is Google's first-party gtag protocol. A TCF CMP can feed it via `gtag_enable_tcf_support`.
- **TCF v2.3** made the `disclosedVendors` segment mandatory: TC strings created after 2026-02-28 without it are invalid. IAB Europe's 2026 policy update (TCF v2.4 disclosures) set further CMP deadlines — web 2026-10-23, apps and CTV 2027-02-23 per IAB Europe's July 2026 notice; check iabeurope.eu before quoting.

Custom-built consent UIs (Klaro, a hand-rolled banner) ship Consent Mode directly and skip TCF unless the site sells programmatic inventory.

## IAB GPP (US multi-state)

The Global Privacy Platform (`__gpp`, US National section `usnat` plus state sections) matters only when the site **sells** ad inventory or its vendors read it. Google's publisher products extend restricted-data-processing handling to OK, LA, AL and VT from 2027-01-01, and accept the signal via GPP. A site that only *buys* ads needs GPC and an opt-out path instead.

## When you need a CMP

| Regime | Model | Needs |
|---|---|---|
| EEA + UK + CH (GDPR, UK GDPR, ePrivacy/PECR, FADP) | opt-in | CMP + banner before non-essential tags |
| Quebec Law 25 (s. 8.1) | opt-in for tracking / profiling tech | off by default since 2023-09-22 |
| Brazil LGPD | consent or another legal basis | treat like GDPR for ad tracking |
| India DPDP | notice + consent | DPDP Rules notified 2025-11-14 with 18 months of phased compliance; core consent duties land ~May 2027 |
| US comprehensive state laws | opt-out | a "Do Not Sell or Share" / targeted-ads opt-out path; GPC honored in signal states |

**Opt-in regions with no CMP = 🔴 FAIL. US states are opt-out regimes: FAIL only when there is no sale/share/targeted-ads opt-out path, or when a signal state ignores GPC.** Never write tracking pixels into a page when no consent banner / CMP is detected — `fix pixel-install` enforces this and points at `recommend cmp` (SKILL.md, Guardrails).

### US states (as of 2026-12)

| Status | States |
|---|---|
| In force | CA, VA, CO, CT, UT, FL (only $1B-revenue companies), OR, TX, MT, DE, IA, NE, NH, NJ, TN, MN, MD, IN, KY, RI |
| 2027-01-01 | OK, LA |
| 2027-05-01 | AL |
| 2028-01-01 | VT |
| Must honor GPC / an opt-out preference signal | CA, CO, CT, DE, MD, MN, MT, NE, NH, NJ, OR, TX; LA from 2027-01; VT from 2028-01 (CPPA, Aug 2026) |
| No signal duty | VA, UT, IA, TN, IN, KY, RI, FL, OK, AL |

- **California:** since 2026-01-01 a business must display whether it processed the consumer's opt-out preference signal (e.g. "Opt-Out Request Honored", 11 CCR §7025(c)(6)). AB 566 (the Opt Me Out Act) requires browsers to offer an opt-out signal from 2027-01-01 — expect more GPC traffic. ADMT rules (from 2027-01-01) cover significant decisions, not ad tracking. Google's `restricted_data_processing` does not cover cross-context behavioral advertising in California.
- **Maryland (MODPA, in force 2025-10-01):** no sale of sensitive data even with consent; sensitive data only where strictly necessary; no targeted ads to anyone the controller knew or should have known is under 18. Ad pixels on sensitive-category pages (health, etc.) for MD traffic are a Finding regardless of consent.

### UK and EU changes

- **UK:** the Data (Use and Access) Act 2025 PECR changes took effect 2026-02-05, with new consent exceptions for aggregate statistics/analytics, appearance/functionality and emergencies. None covers advertising, ad measurement or conversion tracking — the ICO: online advertising purposes "are not exempt from PECR's consent requirements".
- **EU:** the Digital Omnibus (2025/0360(COD)) is still in negotiation: the Council's position keeps ePrivacy Art. 5(3) and adds purposes that don't need consent; Parliament has no position yet. Don't pre-implement.

## Per-platform consent integration

| Platform | Consent integration |
|---|---|
| Google (GA4 / Ads) | `gtag('consent','default'/'update',…)`. With a TCF CMP: `window['gtag_enable_tcf_support'] = true` |
| Meta | `fbq('consent','revoke')` before `fbq('init')` on every page, then `fbq('consent','grant')`. Does **not** read Google Consent Mode. CAPI: `data_processing_options` for LDU |
| Microsoft (UET) | `window.uetq.push('consent','default',{'ad_storage':'denied'})` before UET loads, then `'update'`. Only `ad_storage`; unset = granted. Required for EEA/UK/CH since 2025-05-05. UET Conversions API events carry `adStorageConsent:"G"\|"D"` and default to granted |
| TikTok | `ttq.holdConsent()` before `ttq.load()`, then `ttq.grantConsent()` / `ttq.revokeConsent()`. There is no `ttq.consent()` |
| Pinterest | `pintrk('setconsent', true/false)`; `false` stops events and deletes first-party cookies |
| OpenAI (ChatGPT ads) | `oaiq('consent', false)` before `oaiq('init', {pixelId})`, then `oaiq('consent', true)` on grant. Defaults to **true** unless set; `false` removes `__oppref` / `__obref`; blocked events are not replayed |
| Snap, Reddit, X, LinkedIn | no documented consent call — gate the script load and any queued track calls behind the CMP's marketing category |
| Apple Ads | iOS App Tracking Transparency — OS-handled, not web |
| PostHog (analytics) | writes its cookie and localStorage at `init`, before opt-in, by default; `cookieless_mode: 'on_reject'` or `opt_out_capturing_by_default` + `opt_out_persistence_by_default` prevents it — `20-optional-data-sources.md` |

Most CMPs wire Google, Meta and Microsoft automatically; check the vendor list rather than assuming.

## Regional consent defaults

| Region | Consent default behavior |
|---|---|
| EEA + UK + CH | denied (must opt in); Google requires signals for the EEA, Microsoft for EEA/UK/CH |
| Brazil (LGPD) | similar to GDPR |
| Quebec | denied for tracking tech; rest of Canada notice-based (federal reform bill still before Parliament; PIPEDA applies) |
| US opt-out states | granted by default; treat GPC (`navigator.globalPrivacyControl` / `Sec-GPC: 1`) as an opt-out of sale, sharing and targeted ads in the signal states |
| Australia, NZ, most of Asia | granted, with opt-out support |

Most CMPs auto-detect region by IP and apply the right default. Verify the CMP in use does this rather than assuming it — a single global default is the common failure.

## Audit checks

Each one is a Finding only with the quoted call or the network record behind it. "Consent may not be wired" is not a finding; the `gtag('consent', ...)` line at `file:line`, or its absence across the whole tree, is.

| Check | Finding when | Evidence to quote |
|---|---|---|
| Banner present | site serves an opt-in region and no CMP / consent library loads | absence across the tree, plus the region signal (locale routes, currency, `hreflang`, stated market) |
| Default state | `gtag('consent','default', ...)` sets any ad signal to `granted` for an opt-in region | the default call and the granted key |
| Default ordering | the default call runs after `gtag.js` config / a pixel init | both `file:line`s and their order in `<head>` |
| Banner actually blocks | ad or analytics cookies are set, or requests carry granted state, before the choice / after decline | the cookie list or the request with its consent state |
| Tag manager wiring | a GTM container loads pixels and consent state is not bound to the firing rules | container snippet + missing consent trigger/variable |
| Choice persistence | the saved choice is not replayed before tags on a return visit | the storage read (or its absence) relative to the first tag |
| Signal completeness | v1-shaped default with no `ad_user_data` / `ad_personalization` | the default call's key set |
| Non-Google pixels gated | a Meta / TikTok / Pinterest / OpenAI pixel with no consent call or load gate | the init `file:line` + the missing call (table above) |
| UET consent default | UET loads for EEA/UK/CH traffic with no `uetq.push('consent','default',…)` | the UET snippet `file:line` |
| TCF version | the CMP writes TC strings without `disclosedVendors` (pre-v2.3) | the decoded TC string or the CMP version |
| GPC honored | a signal state is served and `Sec-GPC: 1` / `navigator.globalPrivacyControl` does not suppress sale/share/targeted-ad tags | a request with the header set and the tags that still fired |
| Opt-out status shown (CA) | California traffic and no "opt-out preference signal honored" display | the page with GPC on, showing no status |
| CMP vs advanced mode | advanced mode was chosen but the CMP blocks the Google tag or UET entirely, so cookieless pings never send | the CMP's blocking rule + the missing pings |

**Sanity path.** Load with a clean profile, decline all, and record every request to a platform domain and every cookie written.
- **Pass (advanced mode):** no ad or analytics cookies are set or read, and every Google / UET request carries the denied state (Tag Assistant's consent view). Cookieless pings are expected.
- **Pass (basic mode, and platforms with no consent call):** zero requests to that platform's domains.
Quote the recorded list either way.

## Not a finding

- A US-only site with no EU/UK traffic can skip full Consent Mode; state privacy laws still
  apply through opt-out and GPC, so check that path instead of reporting a missing banner.
- Cookieless, no-ad-pixel analytics (the privacy-first hosted kind that sets no cross-site
  identifier) does not need Consent Mode v2. Confirm no ad pixel is also installed before
  granting this.
- A CMP that ships TCF only, on a site running no Google ad products, is a deliberate choice —
  Skip with that reason, not a Finding.
- Cookieless pings after decline under advanced Consent Mode — expected behavior, not leakage.

## Verifying consent reaches the platforms

| Platform | Tool |
|---|---|
| Google | Tag Assistant (consent view per tag) |
| Meta | Meta Pixel Helper (Chrome ext) |
| Microsoft | UET Tag Helper |
| LinkedIn | LinkedIn Insight Tag Helper |
| TikTok | TikTok Pixel Helper |
| Pinterest | Pinterest Tag Helper |
| Reddit | Reddit Pixel Helper |
| Snapchat | Snap Pixel Helper |
| OpenAI | Ads Manager → Conversions → Data Source → Test (Event Stream) |
| X | network panel (no official helper) |

The inspector should show the consent state reflecting the user's choice — never `granted` when declined.

## See also

- `references/recommendations/cmp.md` — vendor comparison.
- `references/setup/consent-mode.md` — setup walkthrough.
- `02-pixel-foundations.md` — browser limits on click ids and cookies.
- Google Consent Mode: <https://developers.google.com/tag-platform/security/guides/consent>
- Basic vs advanced: <https://support.google.com/google-ads/answer/10000067>
- EU user consent policy FAQ: <https://www.google.com/about/company/user-consent-policy-help/>
- Consent Mode as the GA ads-data control: <https://support.google.com/analytics/answer/17016975>
- Google + TCF: <https://developers.google.com/tag-platform/security/guides/implement-TCF-strings>
- TCF v2.3: <https://iabeurope.eu/all-you-need-to-know-about-the-transition-to-tcf-v2-3/>
- GPP: <https://iabtechlab.com/gpp/>
- Microsoft UET consent mode: <https://help.ads.microsoft.com/#apex/ads/en/60119>
- Meta pixel consent: <https://developers.facebook.com/docs/meta-pixel/implementation/gdpr>
- Pinterest consent: <https://help.pinterest.com/en/business/article/install-the-base-code>
- OpenAI pixel consent: <https://developers.openai.com/ads/measurement-pixel#control-measurement-consent>
- CPPA opt-out preference signals: <https://cppa.ca.gov/meetings/materials/20260806_07_02.pdf>
- Maryland MODPA: Md. Code, Commercial Law §14-4601 et seq.
- Google publisher RDP for 2027 states: <https://support.google.com/adsense/answer/18821562>
- UK DUAA s.112: <https://www.legislation.gov.uk/ukpga/2025/18/section/112>
- ICO exceptions: <https://ico.org.uk/for-organisations/direct-marketing-and-privacy-and-electronic-communications/guidance-on-the-use-of-storage-and-access-technologies/what-are-the-exceptions/>
