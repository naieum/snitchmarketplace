# Snapchat Ads

| Field | Value |
|---|---|
| Web tag | Snap Pixel — `snaptr` global |
| Identifiers | Pixel id (UUID-style), ad account id |
| Server-side | **Snap Conversions API v3** — `tr.snapchat.com/v3/<pixel-id>/events?access_token=<token>` |
| Account model | Business → ad account → campaign → ad squad → ad |
| Marketing API | `adsapi.snapchat.com/v1` |
| Auth | Marketing API: OAuth2, scope `snapchat-marketing-api` (short-lived access token). CAPI: a separate non-expiring Conversions API token |
| Consent | No documented consent call — gate the pixel behind the CMP; CAPI `data_processing_options: ["LMU"]` for iOS 14.5+ opt-outs |

Universal: pixel + CAPI dedup in `02-pixel-foundations.md`; consent in `04-consent-and-cmp.md`.

## Setup

1. Sign up at <https://ads.snapchat.com>.
2. Create / join Business Manager: <https://business.snapchat.com>.
3. Create developer app at <https://kit.snapchat.com>.
4. OAuth2 flow against `https://accounts.snapchat.com/login/oauth2/access_token`.
5. Create Pixel: Events Manager → Pixels → Create.
6. Install snippet (`templates/pixel-snippets/snapchat.html`).
7. Configure Standard Events.
8. (Recommended) Set up CAPI for iOS 14.5+ resilience — Snap's audience is heavily iOS, ATT impact is severe without server events.

## Conversion taxonomy

Standard events (UPPERCASE_SNAKE_CASE): `PAGE_VIEW`, `VIEW_CONTENT`, `SEARCH`, `ADD_CART`, `ADD_BILLING`, `START_CHECKOUT`, `PURCHASE`, `SIGN_UP`, `SUBSCRIBE`, `COMPLETE_TUTORIAL`, `INVITE`, `LOGIN`, `SHARE`, `RESERVE`, `ACHIEVEMENT_UNLOCKED`, `ADD_TO_WISHLIST`, `SPENT_CREDITS`, `RATE`, `START_TRIAL`, `LIST_VIEW`, `SAVE`, `LEVEL_COMPLETE`, `AD_CLICK`, `AD_VIEW`, `APP_OPEN`, `APP_INSTALL`, and `CUSTOM_EVENT_1` … `CUSTOM_EVENT_5`.

Recommended properties: `currency`, `price`, `transaction_id`, `item_ids`, `item_category`, `description`, `search_string`, `number_items`.

## CAPI

- Endpoint: `POST https://tr.snapchat.com/v3/<pixel_id>/events?access_token=<capi-token>` (token as a query parameter — Snap's documented form). Validate first: `POST …/v3/<pixel_id>/events/validate`.
- Body: `{ "data": [ { "event_name": "PURCHASE", "event_time": <unix>, "event_id": "<dedupe-key>", "event_source_url": "https://...", "action_source": "WEB", "user_data": { "em": ["<sha256>"], "ph": ["<sha256>"], "sc_click_id": "<ScCid>", "sc_cookie1": "<_scid>", "client_ip_address": "<ip>", "client_user_agent": "<ua>", "external_id": ["<sha256>"] }, "custom_data": { "currency": "USD", "value": 99.00, "order_id": "<order-id>", "content_ids": ["SKU-1"] } } ] }`. `action_source` is `WEB`, `OFFLINE` or `MOBILE_APP`; `value` is a number.
- **Click id vs cookie**: `sc_click_id` is the `&ScCid=` landing-page parameter; `sc_cookie1` is the pixel's `_scid` first-party cookie. Send both, unhashed; passing the full landing URL in `event_source_url` also lets Snap read the click id.
- **Normalization before SHA-256**: email trimmed + lowercased; phone digits with country code, `+`, a leading `00` and a leading `0` removed (`+44 844 412 4653` → `448444124653`). Omit empty fields.
- **Dedup**: CAPI `event_id` ↔ pixel `client_dedup_id`; for `PURCHASE` also pixel `transaction_id` ↔ CAPI `custom_data.order_id`. Window 48h.
- **CAPI token**: Ads Manager → Business Details → Conversions API Tokens → Generate (Organization Admin only). It does not expire and is separate from the OAuth2 token used for the Marketing API. Up to 2,000 events per batch.

## Consent integration

No documented consent call:

- Gate the `sc-static.net/scevent.min.js` load and any queued `snaptr` calls behind the CMP's marketing category.
- CAPI: send only events your consent state allows. For iOS 14.5+ users who opted out, set `data_processing_options: ["LMU"]`; otherwise omit the field.

## Audiences + targeting

- **Custom Audiences**: hashed email/phone/IDFA upload via `/segments`.
- **Lookalike**: from custom audience or pixel audience.
- **Interest categories**: Snap-curated lifestyle segments (heavy on Gen-Z affinities).
- **AR Lens audiences**: from users who interacted with brand AR Lens (Snap-distinctive).
- **Mobile App Custom Audiences**: from in-app events via Snap App SDK / MMP.

## Notable extras

- **AR-aware conversions**: AR Lens engagement → click → purchase funnel; lens engagement events can become custom audiences.
- **Mobile-app installs**: top app-install channel — SKAdNetwork postbacks (iOS) + Snap App SDK / MMP (Adjust / AppsFlyer / Singular).
- **iOS ATT impact**: without ATT opt-in, app attribution is SKAdNetwork / AdAttributionKit only (aggregate). CAPI helps web-side measurement.
- **Attribution**: 28-day swipe / 1-day view is the commonly reported default — confirm per objective in Ads Manager (not verified against a current Snap page).

## Cited URLs

- Snap Marketing API: <https://marketingapi.snapchat.com/docs/>
- Conversions API — using the API (endpoint, dedup, validate): <https://developers.snap.com/api/marketing-api/Conversions-API/UsingTheAPI>
- Conversions API — parameters (click id, cookie, normalization): <https://developers.snap.com/api/marketing-api/Conversions-API/Parameters>
- Conversions API — get started (token): <https://developers.snap.com/api/marketing-api/Conversions-API/GetStarted>
- Snap Pixel: <https://businesshelp.snapchat.com/s/article/snap-pixel-about>
- Standard events: <https://businesshelp.snapchat.com/s/article/standard-events>
- OAuth2: <https://marketingapi.snapchat.com/docs/#authentication>
- ads.txt: not required for advertisers
