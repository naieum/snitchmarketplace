# Microsoft Advertising (Bing Ads, Copilot)

| Field | Value |
|---|---|
| Web tag | UET (Universal Event Tracking) — `uetq` global |
| Identifiers | UET tag id (numeric), customer id, account id; click id `msclkid` (auto-tagging, 90-day retention) |
| Server-side | **UET Conversions API** (real-time, `capi.uet.microsoft.com`), **offline conversion import** (`OfflineConversions/Apply`, CSV, Bulk) |
| Account model | Customer → account → campaign |
| Marketing API | Microsoft Advertising API v13 — **REST binding** at `campaign.api.bingads.microsoft.com/CampaignManagement/v13/<Entity>/QueryBy…` (latest revision 2026-11-09; no v14 announced) |
| Auth | OAuth2 Bearer + `DeveloperToken` + `CustomerId` + `CustomerAccountId` headers. UET CAPI uses its own per-tag bearer token |
| Consent | UET's own consent mode (`ad_storage` only) — **required for EEA, UK and CH visitors since 2025-05-05**. It does not read Google's consent calls |

Universal: pixel basics in `02-pixel-foundations.md`; consent in `04-consent-and-cmp.md`. Copilot ads and Copilot Checkout: below and `19-ai-surfaces.md`.

**SOAP → REST transition (checked 2026-12-06):** SOAP keeps full support, new features included,
through **January 31, 2027**, then is deprecated. The earlier October 2026 feature-freeze date was
withdrawn. This skill's `state platform microsoft` already uses the REST binding; custom integrations
still on `CampaignManagementService.svc` SOAP need migrating before February 2027. REST path
convention: SOAP operation `Get<Entity>By<X>` → `POST /<Entity>/QueryBy<X>` with the same JSON body
fields.

## Setup

1. Log in at <https://ads.microsoft.com>.
2. Apply for a developer token: <https://developers.ads.microsoft.com/Account>. Defaults to Sandbox until approved.
3. Create an Azure AD app registration; configure the redirect URI; mint OAuth2 tokens (refresh tokens roll on use — store the new one).
4. Create the UET tag: Tools → Conversion Tracking → UET tag.
5. Install the snippet (`templates/pixel-snippets/microsoft.html`) with the consent default before it (EEA/UK/CH).
6. Define Conversion Goals (Destination URL, Event, Duration, Pages Viewed, or Custom).
7. Turn on enhanced conversions and the Conversions API on the tag (Edit UET tag → Use Conversions API → Copy Token).
8. (Optional) Import LinkedIn audiences for B2B targeting.

## Conversion taxonomy

UET supports auto-tracked goals + JS-tracked custom events:

- **Goal types (auto)**: Destination URL, Duration on site, Pages Per Visit, Event.
- **Custom Events**: `window.uetq.push('event', 'event_action', { event_category, event_label, event_value, revenue_value, currency })`.
- **Variable revenue**: pass `revenue_value` for ROAS bidding.
- **Enhanced conversions (UET)**: `window.uetq.push('set', { 'pid': { 'em': '<email or sha256>', 'ph': '<E.164 or sha256>' } })` before the conversion event.

## Server-side

- **UET Conversions API** — `POST https://capi.uet.microsoft.com/v1/{tagId}/events`, `Authorization: Bearer <UET tag token>` (UI: Edit UET tag → Use Conversions API → Copy Token, or `POST /CampaignManagement/v13/UetTagAuthKey/Query {TagId}`). Body `{data:[{eventType:"pageLoad"|"custom", eventId, eventName, eventTime (epoch seconds, ≤ 90 days old), eventSourceUrl (required for pageLoad), adStorageConsent:"G"|"D", userData:{msclkid (no hyphens), em, ph, anonymousId, externalId, clientIpAddress, clientUserAgent}, customData:{value, currency, transactionId, items}}]}`, at most 1,000 events per batch. Hash rules: email trimmed, dots and `+alias` removed from the local part, lowercased; phone in E.164; SHA-256 lowercase hex. **Dedup**: the same tagId + `eventId` + `eventName` as the browser UET event. Events default to consent *granted* — always send `adStorageConsent` explicitly. Restate / retract need a `transactionId`. Microsoft's help says not every account has the feature yet: keep offline import as the fallback.
- **Offline conversion import** — `OfflineConversions/Apply` (v13 REST), CSV in the UI, or Bulk. `MicrosoftClickId` is optional when `HashedEmailAddress` or `HashedPhoneNumber` is sent.
- **MSCLKID retention**: capture from `?msclkid=...`, persist to first-party storage / CRM, replay on conversion. Safari's link-tracking protection strips it on some surfaces, so hashed email/phone is the fallback match.

`apply_capi.sh` for `microsoft` produces a Node / Python endpoint with both senders: UET Conversions API for real-time events and `OfflineConversions/Apply` for CRM-confirmed outcomes.

## Consent integration

UET has its own consent mode, `ad_storage` only. If it is never set, UET treats it as granted:

```js
window.uetq = window.uetq || [];
window.uetq.push('consent', 'default', { 'ad_storage': 'denied' });
// after the visitor opts in:
window.uetq.push('consent', 'update', { 'ad_storage': 'granted' });
```

Microsoft has required consent signals for visitors from the EEA, the UK and Switzerland since **2025-05-05**. Under UET's advanced consent mode the tag still sends cookieless pings while denied — a CMP that blocks UET from loading at all breaks that mode. Server events carry `adStorageConsent`.

## Copilot (AI surfaces)

- **Ads in Copilot are automatic**: every eligible campaign serves there; there is no opt-out and no Copilot-specific reporting. Eligible: Multimedia ads, Product ads (Shopping, PMax), and Search ads **with a logo extension** (including DSA, RSA, PMax search). A Search account without a logo extension doesn't serve in Copilot.
- **Copilot Checkout** (US buyers, USD, English) runs on the Universal Commerce Protocol: a Microsoft Merchant Center account with a checkout-eligible feed, Shopify (auto-enrolled, opt-out), or a payment-provider route. Conversions arrive through the commerce provider, not UET — see `19-ai-surfaces.md`.
- **Brand Agents** (beta): Shopify / WooCommerce stores plus Microsoft Clarity; Microsoft requires a privacy-policy statement when it is enabled.
- **Crawlers**: `bingbot` feeds Bing and Copilot (a robots.txt group naming bingbot overrides `*`); `AdIdxBot` checks ad landing pages.
- **2027**: Bing reads new AI Training / AI Grounding preferences from 2027-02-01 (`<meta name="bingbot" content="ai-grounding:disallow">`); `noarchive` / `nocache` stop counting for those purposes after 2027-03-01. Grounding is an organic question — call the Skill tool with "snitch-marketing" — but quote the directive if it sits on product pages that feed ads.

## Notable extras

- **LinkedIn audience integration**: major B2B differentiator — LinkedIn profile dimensions overlay the targeting UI.
- **Sandbox vs production developer token**: sandbox doesn't work against production; surface in `doctor`.
- **Customer header**: every API call requires `CustomerId` (numeric); some need `CustomerAccountId`.
- **Bing Webmaster verification**: `<meta name="msvalidate.01" content="...">` at site root.

## Cited URLs

- Get started: <https://learn.microsoft.com/en-us/advertising/guides/get-started>
- Campaign Management v13: <https://learn.microsoft.com/en-us/advertising/campaign-management-service/campaign-management-service-reference>
- UET Conversions API integration (updated 2026-12-04): <https://learn.microsoft.com/en-us/advertising/guides/uet-conversion-api-integration>
- Offline conversion entity (hashed email / phone): <https://learn.microsoft.com/en-us/advertising/campaign-management-service/offlineconversion>
- UET install: <https://help.ads.microsoft.com/apex/index/3/en/56684>
- UET consent mode: <https://help.ads.microsoft.com/apex/index/3/en/60119>
- Offline Conversion Import: <https://help.ads.microsoft.com/apex/index/3/en/60024>
- Developer token: <https://developers.ads.microsoft.com/Account>
- Bulk service: <https://learn.microsoft.com/en-us/advertising/bulk-service/bulk-service-reference>
- LinkedIn profile targeting: <https://help.ads.microsoft.com/apex/index/3/en/60022>
- SOAP → REST migration guide (2026-09-29): <https://learn.microsoft.com/en-us/advertising/guides/migrate-to-rest?view=bingads-13>
- Agentic commerce / Copilot Checkout: <https://about.ads.microsoft.com/en/solutions/technology/agentic-commerce>
- Bing training and grounding preferences (2026-10-30): <https://blogs.bing.com/search/2026/10/your-content-your-choice-clearer-preferences-for-training-and-grounding/>
- ads.txt: not generally required for advertisers
