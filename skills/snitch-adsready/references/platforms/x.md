# X (Twitter) Ads

| Field | Value |
|---|---|
| Web tag | X Universal Website Tag — `twq` (a.k.a. "X Pixel") |
| Identifiers | Pixel id (lowercase alphanumeric, ~6 chars), Ads account id |
| Server-side | **X Conversion API** — `ads-api.x.com/12/measurement/conversions/<pixel_id>`; app events `…/12/accounts/<account_id>/measurement/app_conversions` (2026-10-29) |
| Account model | X Account → Ads account → campaign |
| Marketing API | `ads-api.x.com/12` (REST; still the only version, deprecation TBD). First-party X Ads MCP server at `https://ads-api.x.com/mcp` (OAuth 2.0 `ads.read` / `ads.write`; read-only mode since 2026-11-10) |
| Auth | **OAuth 1.0a** (consumer key/secret + access token/secret) for custom code; the Conversion API also accepts an Events Manager token in `X-Pixel-Token` (the official server-side GTM path) |
| Consent | No documented consent call — gate the pixel load via the CMP |

Universal: pixel + CAPI dedup in `02-pixel-foundations.md`; consent in `04-consent-and-cmp.md`.

## Setup

1. Apply for X Ads at <https://ads.x.com>.
2. Apply for X Ads API: <https://developer.x.com/en/docs/x-ads-api/getting-started>. Approval gated, can take weeks.
3. Create developer app at <https://developer.x.com/en/portal/dashboard>; enable OAuth 1.0a.
4. Create Pixel: Tools → Conversion Tracking → Create new website tag.
5. Install snippet (`templates/pixel-snippets/x.html`).
6. Configure Conversion Events: Tools → Conversion Tracking → Add new event.
7. (Recommended) Implement CAPI for deduplicated server events.

## Conversion taxonomy

Event types: `Purchase`, `Sign Up`, `Site Visit`, `Page View`, `Custom`, `Add To Cart`, `Add To Wishlist`, `Subscribe`, `Start Trial`, `Initiate Checkout`, `Add Payment Info`, `Search`, `View Content`, `Lead`, `Complete Registration`, `Contact`, `Customize Product`, `Donate`, `Find Location`, `Schedule`, `Submit Application`.

Set event-type when creating in the Ads UI. The pixel event carries `value`, `currency` and `conversion_id` (the legacy UWT `tw-sale-amount` is superseded); `twclid` is captured from the landing URL.

## CAPI

- Endpoint: `POST https://ads-api.x.com/12/measurement/conversions/<pixel_id>`
- Auth: OAuth 1.0a signed request (or `X-Pixel-Token` from Events Manager).
- Body: `{ "conversions": [ { "conversion_time": "<ISO8601>", "event_id": "<Events Manager event id, fixed per conversion type>", "identifiers": [ { "twclid": "<click-id>" }, { "hashed_email": "<sha256 of trimmed lowercase email>" }, { "hashed_phone_number": "<sha256 of E.164 incl. +>" } ], "number_items": 1, "value": "99.00", "price_currency": "USD", "conversion_id": "<per-occurrence dedupe key>" } ] }`
- At least one of `twclid`, email or phone; IP address or user agent only count alongside a second identifier.
- **TWCLID**: capture from `?twclid=...` — primary match identifier.
- **Dedup**: same `conversion_id` between pixel + CAPI. `event_id` is the conversion *type*, not a dedup key.

## Consent integration

X has no runtime consent API on the pixel:

- Gate `static.ads-twitter.com/uwt.js` load behind CMP `marketing` category.
- For CAPI: only send when consented; X's API doesn't enforce a consent flag.

## Audiences + targeting

- **Custom (Tailored) Audiences**: hashed email / phone / X handle list upload.
- **Web-Based**: from pixel events.
- **Engager Audiences**: from on-platform engagement (likes, replies, follows).
- **Keyword targeting**: target by tweets / searches matching keywords (X-distinctive).
- **Conversation Topics**: target users active in specific ongoing conversations.

## Notable extras

- **OAuth 1.0a complexity**: most engineers expect bearer-only auth; almost all writes + most reads require OAuth 1.0a HMAC-SHA1. Skill includes inline signer in `lib/platforms/x.sh`. Confirm with `state platform x` that the signature path works.
- **Conversion windows**: configurable per event in Events Manager; confirm the options there (not verified against a current official page).
- **API access**: the X API moved to pay-per-use pricing on 2026-02-06. Ads API access is a per-app application at "Conversion Only" or "Standard" level — apply before building.

## Cited URLs

- X Ads API: <https://developer.x.com/en/docs/x-ads-api>
- Getting started: <https://developer.x.com/en/docs/x-ads-api/getting-started>
- Web conversions (Conversion API): <https://docs.x.com/x-ads-api/measurement/web-conversions>
- Server-side GTM field mapping: <https://docs.x.com/x-ads-api/measurement/gtm-server-side>
- X Ads MCP: <https://docs.x.com/x-ads-api/mcp>
- Ads API access levels: <https://docs.x.com/x-ads-api/getting-started/step-by-step-guide>
- Pixel install: <https://business.x.com/en/help/campaign-measurement-and-analytics/conversion-tracking-for-websites>
- Custom audiences: <https://developer.x.com/en/docs/x-ads-api/audiences/api-reference/custom-audiences>
- OAuth 1.0a: <https://developer.x.com/en/docs/authentication/oauth-1-0a>
- ads.txt: not generally required for advertisers
