# TikTok for Business

| Field | Value |
|---|---|
| Web tag | TikTok Pixel — `ttq` global |
| Identifiers | Pixel id (alphanumeric), advertiser id, app id (BC ID) |
| Server-side | **TikTok Events API** — `business-api.tiktok.com/open_api/v1.3/event/track/` |
| Account model | Business Center → advertiser → campaign → ad group → ad |
| Marketing API | `business-api.tiktok.com/open_api/v1.3` |
| Auth | OAuth2 long-term access token; scopes per-API |
| Consent | Own pixel consent mode (`holdConsent` / `grantConsent` / `revokeConsent`); LDU flag on Events API |

Universal: pixel + CAPI dedup in `02-pixel-foundations.md`; consent in `04-consent-and-cmp.md`.

## Setup

1. Sign up at <https://ads.tiktok.com>.
2. Create / join Business Center.
3. Create developer app: <https://business-api.tiktok.com/portal/apps>.
4. Events API token: generate it in Events Manager (Pixel → Settings → Events API) — the recommended route. Marketing API reads still use the OAuth2 flow (`/oauth2/access_token/`).
5. Create Pixel: Assets → Events → Web Events → Set Up Web Events → TikTok Pixel.
6. Install snippet (`templates/pixel-snippets/tiktok.html`).
7. (Recommended) Configure Events API for server-side dedup.
8. Set up Standard / Custom Events.

## Conversion taxonomy

Standard events (case-sensitive): `Purchase`, `InitiateCheckout`, `AddPaymentInfo`, `AddToCart`, `AddToWishlist`, `ViewContent`, `Search`, `CompleteRegistration`, `Contact`, `Download`, `Lead`, `Subscribe`. Page views: `ttq.page()` (fired by the base code).

Renamed May 2025: `CompletePayment` → `Purchase`, `SubmitForm` → `Lead` — old names are still accepted on existing pixels; new pixels should use the new names. `ClickButton` and `PlaceAnOrder` are soft-deprecated (supported until 2027, history does not carry over) — map them to `Purchase` / `Lead` / `ViewContent` as fits.

Recommended properties: `content_id`, `content_type`, `quantity`, `price`, `value`, `currency`, `description`.

## CAPI

- Endpoint: `POST https://business-api.tiktok.com/open_api/v1.3/event/track/`
- Headers: `Access-Token: <token>`, `Content-Type: application/json`.
- Body: `{ "event_source": "web", "event_source_id": "<pixel_id>", "data": [ { "event": "Purchase", "event_time": <unix>, "event_id": "<dedupe-key>", "user": { "email": ["<sha256>"], "phone": ["<sha256>"], "ttclid": "<click-id>", "ttp": "<_ttp>", "ip": "<ip>", "user_agent": "<ua>" }, "properties": { "currency": "USD", "value": 99, "content_id": "SKU-1" } } ] }`
- **Dedup**: key is `event_source_id` + `event` + `event_id` (pixel `event_id` = Events API `event_id`). The first event is kept and later copies within 48h are dropped; a duplicate arriving within 5 minutes is merged into the first. Fallback when the server event has no `event_id`: `user.ttp` (`_ttp` cookie) dedup with a 5-minute window.
- **Phone**: E.164 (`+12133734253`) before SHA-256; email trimmed + lowercased. Omit a field rather than hashing an empty string.
- **Version**: Events API 2.0 lives on Marketing API `v1.3`; the Marketing API `v2.0` launched 2026-10-23 is Reporting only.
- **TTCLID**: capture from `?ttclid=...`, store first-party, replay in Events API for highest match.

## Consent integration

TikTok Pixel built-in consent helpers:

- `ttq.holdConsent()` — call **before** `ttq.load()`; defers all events until grant.
- `ttq.grantConsent()` — release queued events.
- `ttq.revokeConsent()` — block all subsequent events; also deletes that user's historical website data.
- There is no `ttq.consent()` call.
- **LDU** (US state privacy laws): Events API `"limited_data_use": true` per event, which requires `user.ip`. No pixel-side LDU call is documented.

## Audiences + targeting

- **Custom Audiences**: hashed email/phone/IDFA upload via `/dmp/custom_audience/create/`.
- **Lookalike**: from custom audience or pixel event.
- **Engagement Audiences**: video-view (10s, 25%, 50%, 75%, 95%, 100% completion) — TikTok-distinctive given video-first surface.
- **Spark Ads**: native ad format using existing organic posts; conversion still flows through pixel/CAPI.

## Notable extras

- **Advanced Matching**: pass hashed `email` / `phone` in `ttq.identify({ email: '...', phone: '...' })` after init.
- **Video-view audiences**: 25%-completion is TikTok's most predictive engagement signal.
- **iOS app installs**: SKAdNetwork / AdAttributionKit via the TikTok SDK or an MMP.

## Cited URLs

- Marketing API portal: <https://business-api.tiktok.com/portal/docs>
- Events API 2.0: <https://business-api.tiktok.com/portal/docs/events-api-2.0/v1.3>
- Report web / offline / CRM events (payload, normalization): <https://business-api.tiktok.com/portal/docs/report-app-web-offline-or-crm-events/v1.3>
- Event deduplication: <https://business-api.tiktok.com/portal/docs/event-deduplication/v1.3>
- Pixel consent mode: <https://business-api.tiktok.com/portal/docs/pixel-cookie-consent-mode/v1.3>
- LDU: <https://business-api.tiktok.com/portal/docs/events-api-v2-limited-data-use/v1.3>
- Updated standard events (2025 renames): <https://ads.tiktok.com/help/article/how-to-adopt-tiktoks-updated-standard-events>
- app-ads.txt (Pangle app publishers only): `pangleglobal.com, <id>, DIRECT` — not for advertisers
