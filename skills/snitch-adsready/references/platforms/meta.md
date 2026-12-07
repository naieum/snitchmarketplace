# Meta (Facebook + Instagram + WhatsApp + Messenger)

| Field | Value |
|---|---|
| Web tag | Meta Pixel (`fbq`) |
| Identifiers | Pixel / dataset id (15-16 digits), App ID, Ad Account `act_<digits>`, Business Manager id |
| Server-side | **Conversions API (CAPI)** — `graph.facebook.com/<version>/<pixel-id>/events` |
| Account model | Business Manager → ad account → campaign → ad set → ad |
| Marketing API | `graph.facebook.com/${ADSSEC_META_VERSION}` — `v27.0` (checked 2026-12-06) |
| Auth | OAuth2 user/page/system-user tokens; `appsecret_proof` strongly recommended |
| Consent | NOT a Google Consent Mode partner and does not read it — uses `fbq('consent', ...)` |

Universal: pixel + CAPI dedup in `02-pixel-foundations.md`; consent in `04-consent-and-cmp.md`.

## Setup

1. Create Business Manager at <https://business.facebook.com>.
2. Create / claim Pixel: Events Manager → Connect Data Sources → Web.
3. Create system user under Business Settings → Users → System Users; assign Pixel + Ad Account.
4. Mint long-lived access token.
5. (Recommended) Generate `appsecret_proof = HMAC-SHA256(access_token, app_secret)` and pass on every API call.
6. Install pixel snippet (`templates/pixel-snippets/meta.html`); fire standard events.
7. Set up CAPI for deduplicated events; pair each browser event with a CAPI event using the same event id. Three routes, simplest first:
   - **"Conversions API with Meta"** — one-click setup in Events Manager for website events; no code, needs the Pixel already installed.
   - **Conversions API Gateway** — a Meta-provided server you host in your cloud account.
   - **Direct integration** (`fix capi-stub meta`). Meta's open-source Parameter Builder library (client JS plus PHP, Java, Python, Node.js, Ruby; bundled in Business SDK v26+) builds `fbc` / `fbp` / IP and normalizes PII — use `processRequestFromContext`; `processRequest` is deprecated.
8. Aggregated Event Measurement (AEM) now runs automatically for web events: no 8-event limit, no event-priority setup, and the AEM tab is gone from Events Manager. Domain verification is no longer required for event configuration (it is still used for other purposes, e.g. link-editing permissions).

## Conversion taxonomy

Standard events: `PageView`, `ViewContent`, `Search`, `AddToCart`, `AddToWishlist`, `InitiateCheckout`, `AddPaymentInfo`, `Purchase`, `Lead`, `CompleteRegistration`, `Contact`, `CustomizeProduct`, `Donate`, `FindLocation`, `Schedule`, `StartTrial`, `SubmitApplication`, `Subscribe`.

Custom events require manual configuration as a custom conversion before they're usable for optimization.

## CAPI

- Endpoint: `POST https://graph.facebook.com/${ADSSEC_META_VERSION}/<pixel-id>/events?access_token=<TOKEN>&appsecret_proof=<PROOF>`
- The version is pinned in one place — `ADSSEC_META_VERSION` in `lib/platforms/meta.sh` (`v27.0`, released 2026-11-04); the CAPI stub templates read `META_GRAPH_VERSION` from the environment with the same default. Marketing API versions (CAPI included) last about a year and ship about every four months — v24.0 ended 2026-11-10, v25.0 ends 2027-02-23. Re-pin at each release.
- Body: `{ "data": [ { "event_name": "Purchase", "event_time": <unix>, "event_id": "<dedupe-key>", "action_source": "website", "event_source_url": "<url>", "user_data": { "em": ["<sha256>"], "ph": ["<sha256>"], "external_id": ["<sha256>"], "client_ip_address": "<ip>", "client_user_agent": "<ua>", "fbp": "<fbp>", "fbc": "<fbc>" }, "custom_data": { "currency": "USD", "value": 99.0 } } ] }`. Website events require `event_source_url`, `client_ip_address` and `client_user_agent`.
- **Normalization before SHA-256**: email trimmed + lowercased; phone digits only, country code included, symbols / letters / leading zeros removed. Never hash an empty string — omit the field.
- **`fbc`**: read the `_fbc` cookie; when it is missing, build it from the landing-page `fbclid` as `fb.1.<ms-timestamp>.<fbclid>` (case-sensitive) and keep it ~90 days.
- **Event Match Quality (EMQ)** ≥7/10 target. Strongest: hashed email + phone + external_id + fbp + fbc + IP + UA.
- **Dedup**: Pixel `eventID` (the 4th `fbq` argument) must equal CAPI `event_id`, and the pixel event must equal `event_name`. Duplicates are dropped within 48h of the first event; when browser and server copies arrive within 5 minutes of each other, the browser event is kept.
- **Offline**: the legacy Offline Conversions API is retired — send store / CRM events through CAPI with `action_source: "physical_store"` (or `"system_generated"` / `"other"` as fits).
- **Test events**: Events Manager Test Events tab with `test_event_code` field.

## Data restrictions (health, wellness, finance)

Meta may categorize a dataset as Health and wellness, Financial service, or another restricted category, and then applies one of:

1. **Core setup** — strips custom parameters and everything in URLs after the domain.
2. **Restriction on certain standard events** — blocks sharing of specific mid- and lower-funnel events (Meta does not publish the exact list).
3. **Full restriction.**

Custom events stay blocked until reviewed. Check Events Manager → Dataset → Settings → Data restrictions; a Meta-applied categorization can't be turned off. Audit implication: on a health / finance advertiser, a lower-funnel event missing from Events Manager may be a restriction, not a broken pixel — quote the restriction screen before reporting a tracking defect.

## Consent integration

1. `fbq('consent', 'revoke')` **before** `fbq('init')` on every page; `fbq('consent', 'grant')` after the user opts in.
2. **Limited Data Use (LDU)** — US state privacy laws: `fbq('dataProcessingOptions', ['LDU'], 0, 0)` before `fbq('init')` (`0, 0` = Meta geolocates the user).
3. CAPI: per event `data_processing_options: ["LDU"]` plus `data_processing_options_country: 0` and `data_processing_options_state: 0` (country is required whenever LDU is sent).

## Notable extras

- **Pixel-CAPI dedup**: #1 thing to get right. Audit at Events Manager → Diagnostics → "Browser and Server events without deduplication".
- **AAM (Automatic Advanced Matching)**: Events Manager → Settings → Automatic Advanced Matching.
- **iOS app campaigns**: SKAdNetwork / AdAttributionKit postbacks via the Meta SDK or an MMP; web events need no AEM configuration (see Setup 8).

## Cited URLs

- Marketing API: <https://developers.facebook.com/docs/marketing-api/get-started>
- Marketing API changelog (versions + expiry): <https://developers.facebook.com/docs/marketing-api/marketing-api-changelog>
- Versioning: <https://developers.facebook.com/docs/marketing-api/overview/versioning>
- Conversions API: <https://developers.facebook.com/docs/marketing-api/conversions-api/>
- CAPI customer-information parameters: <https://developers.facebook.com/documentation/ads-commerce/conversions-api/parameters/customer-information-parameters>
- Deduplicate pixel and server events: <https://developers.facebook.com/documentation/ads-commerce/conversions-api/deduplicate-pixel-and-server-events>
- Parameter Builder library: <https://developers.facebook.com/docs/marketing-api/conversions-api/parameter-builder-library>
- Data processing options (LDU): <https://developers.facebook.com/documentation/ads-commerce/marketing-api/overview/data-processing-options>
- Meta Pixel: <https://developers.facebook.com/docs/meta-pixel/reference>
- Pixel consent (GDPR): <https://developers.facebook.com/docs/meta-pixel/implementation/gdpr>
- AEM changes: <https://www.facebook.com/business/help/721422165168355>
- Dataset data restrictions: <https://www.facebook.com/business/help/511197658391698>
- System User tokens: <https://developers.facebook.com/docs/marketing-api/system-users>
- ads.txt / app-ads.txt entry (Audience Network app publishers only — Meta ended web placements): `facebook.com, <pub-id>, RESELLER, c3e20eee3f780d68`
