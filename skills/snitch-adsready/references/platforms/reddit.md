# Reddit Ads

| Field | Value |
|---|---|
| Web tag | Reddit Pixel — `rdt` global |
| Identifiers | Pixel id (advertiser id, e.g., `a2_xxxxxxxxxxxx`), ad account id |
| Server-side | **Reddit Conversions API v3** — `ads-api.reddit.com/api/v3/pixels/<pixel-id>/conversion_events` (v2.0 still accepts events, no sunset date published) |
| Account model | Account → ad account → campaign → ad group → ad |
| Marketing API | `ads-api.reddit.com/api/v3` |
| Auth | Marketing API: OAuth2 (`adsread`, `adsedit`). CAPI: a **conversion access token** created by a business admin in Events Manager, sent as `Authorization: Bearer` |
| Consent | No documented consent call — gate the pixel behind the CMP; LDU via `data_processing_options` on CAPI |

Universal: pixel + CAPI dedup in `02-pixel-foundations.md`; consent in `04-consent-and-cmp.md`.

## Setup

1. Open Reddit Ads at <https://ads.reddit.com>.
2. Create app: <https://www.reddit.com/prefs/apps> (script type for personal, web for delegated).
3. OAuth2 flow against `https://www.reddit.com/api/v1/access_token`.
4. Create Pixel: Events Manager → Pixel → Create new Pixel. From 2027-02-08 Reddit no longer auto-creates a Pixel with a new ad account, so this step is always explicit.
5. Install snippet (`templates/pixel-snippets/reddit.html`).
6. Configure Conversion Events.
7. (Recommended) Implement the Conversions API v3 (`fix capi-stub reddit`) with a conversion access token.

## Conversion taxonomy

Standard events — pixel (PascalCase) ↔ CAPI v3 (`type.tracking_type`, UPPER_SNAKE): `PageVisit`/`PAGE_VISIT`, `ViewContent`/`VIEW_CONTENT`, `Search`/`SEARCH`, `AddToCart`/`ADD_TO_CART`, `AddToWishlist`/`ADD_TO_WISHLIST`, `Purchase`/`PURCHASE`, `Lead`/`LEAD`, `SignUp`/`SIGN_UP` (also covers subscriptions and registrations), `Custom`/`CUSTOM` (+ `custom_event_name`). There is no checkout-start event — use a custom event.

Recommended properties: `value`, `currency`, `itemCount`, `transactionId`, `products` (array of `{ id, name, category }`).

## CAPI

- Endpoint: `POST https://ads-api.reddit.com/api/v3/pixels/<pixel-id>/conversion_events` — the path the bundled stubs use (`templates/capi-stubs/reddit/`). The pixel id comes from Events Manager.
- Headers: `Authorization: Bearer <conversion-access-token>`, `Content-Type: application/json`. Rate limit 1,000 requests/second.
- Body: `{ "data": { "test_id": "<optional>", "events": [ { "event_at": <epoch-ms integer>, "action_source": "WEBSITE", "event_source_url": "<url incl. click id>", "type": { "tracking_type": "PURCHASE" }, "click_id": "<rdt_cid>", "metadata": { "conversion_id": "<dedupe-key>", "currency": "USD", "value": 99.0, "item_count": 1, "products": [{ "id": "SKU-1", "name": "Foo", "category": "bar" }] }, "user": { "email": "<sha256>", "phone_number": "<sha256>", "external_id": "<sha256>", "uuid": "<_rdt_uuid>", "ip_address": "<ip>", "user_agent": "<ua>" } } ] } }`
- **v2.0 → v3 changes**: payload wrapped in `data`; `test_mode` → `test_id`; `event_at` is epoch milliseconds; `action_source` required; `event_type` → `type`; `event_metadata` → `metadata`; `value_decimal` → `value` (double); `user.opt_out` → `user.data_processing_options`. Don't dual-send the same event to v2 and v3.
- **Normalization before SHA-256**: email lowercased, the first `+` and everything after it dropped from the local part, periods stripped from the local part; phone in E.164 (`+15554441234`). Omit empty fields.
- **RDT click id**: query param `?rdt_cid=<id>`; the pixel's first-party id is the `_rdt_uuid` cookie (`user.uuid`).
- **Dedup**: `metadata.conversion_id` on both pixel and CAPI is preferred; without it Reddit dedups per session on `uuid` / `external_id`, and the event name must match. Events must arrive within two days.

## Consent integration

No documented consent call: gate the `www.redditstatic.com/ads/pixel.js` load and any queued `rdt('track', …)` calls behind the CMP's marketing category. CAPI: Limited Data Use per event via `user.data_processing_options: { modes: ["LDU"], country, region }` (country and region optional). The pixel also supports LDU, but its exact syntax isn't confirmed here — check Reddit's LDU help page before writing it.

## Audiences + targeting

- **Custom Audiences**: hashed email upload.
- **Lookalike**: from custom audience.
- **Subreddit targeting**: target by subreddit subscription / engagement (Reddit-distinctive).
- **Interest targeting**: Reddit-curated affinity.
- **Engagement audiences**: from upvotes / comments / shares on promoted posts.

## Notable extras

- **Conversion windows**: default 7d click / 1d view; longer windows are configurable — choose them from the measured purchase lag, not by default.
- **Promoted Posts vs Standard Ads**: Promoted Posts (organic-style) tend to have higher engagement → cheaper CPM.

## Cited URLs

- Reddit Ads API v3: <https://ads-api.reddit.com/docs/v3/>
- Conversions API v3 (post conversion events): <https://ads-api.reddit.com/docs/v3/api/post-conversion-events>
- CAPI direct integration (auth, matching, dedup, LDU): <https://ads-api.reddit.com/docs/v3/guides/programs/capi/direct-integration>
- v2.0 → v3 migration: <https://ads-api.reddit.com/docs/v3/guides/programs/capi/migration>
- API history (2027 pixel auto-creation change): <https://ads-api.reddit.com/docs/v4/history>
- Supported conversion events: <https://business.reddithelp.com/s/article/supported-conversion-events>
- Reddit Pixel: <https://business.reddithelp.com/s/article/reddit-pixel>
- ads.txt: not required for advertisers
