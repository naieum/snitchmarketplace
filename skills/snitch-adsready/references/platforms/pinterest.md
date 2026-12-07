# Pinterest Ads

| Field | Value |
|---|---|
| Web tag | Pinterest Tag — `pintrk` global |
| Identifiers | Tag id (numeric, ~12 digits), ad account id |
| Server-side | **Pinterest Conversions API** — `api.pinterest.com/v5/ad_accounts/<id>/events` |
| Account model | Business → ad account → campaign → ad group → Promoted Pin |
| Marketing API | `api.pinterest.com/v5` |
| Auth | OAuth2; scopes `ads:read`, `ads:write`, `pins:read`, `user_accounts:read`, `catalogs:read`. CAPI also accepts a **conversion token** generated in Ads Manager (no developer app needed) |
| Consent | `pintrk('setconsent', true\|false)`; CAPI `opt_out` + `opt_out_type: "LDP"`; not a Google Consent Mode partner |

Universal: pixel + CAPI dedup in `02-pixel-foundations.md`; consent in `04-consent-and-cmp.md`.

## Setup

1. Convert / create a Pinterest **business** account: <https://business.pinterest.com>.
2. Apply for ads access; configure billing.
3. Create developer app at <https://developers.pinterest.com>; OAuth2 flow.
4. Create Pinterest Tag: Ads → Conversions → Tag manager → Create.
5. Install snippet (`templates/pixel-snippets/pinterest.html`).
6. Configure Standard / Custom Events.
7. (Optional) Set up Conversions API for server-side dedup + iOS 14.5+ resilience. Simplest auth: a conversion token from Ads Manager; test with `?test=true`.
8. Submit a **product catalog** for Catalog / Shopping ads.

## Conversion taxonomy

Standard events. Tag (`pintrk('track', …)`, lowercase, no separator): `pagevisit`, `viewcategory`, `viewcontent`, `search`, `addtocart`, `addtowishlist`, `initiatecheckout`, `checkout`, `signup`, `lead`, `subscribe`, `watchvideo`, `custom`. **`checkout` means a completed purchase**; the checkout-start step is `initiatecheckout`.

Conversions API uses snake_case: `page_visit`, `view_category`, `view_content`, `search`, `add_to_cart`, `add_to_wishlist`, `add_payment_info`, `initiate_checkout`, `checkout`, `signup`, `lead`, `subscribe`, `contact`, `customize_product`, `find_location`, `schedule`, `start_trial`, `submit_application`, `watch_video`, `app_install`, `app_open`, `custom`.

Required + recommended properties: `value`, `order_quantity`, `order_id`, `currency`, `line_items` (array of `{ product_name, product_id, product_category, product_quantity, product_price }`).

## CAPI

- Endpoint: `POST https://api.pinterest.com/v5/ad_accounts/<account-id>/events`
- Headers: `Authorization: Bearer <token>`, `Content-Type: application/json`.
- Body: `{ "data": [ { "event_name": "checkout", "action_source": "web", "event_time": <unix>, "event_id": "<dedupe-key>", "event_source_url": "https://...", "user_data": { "em": ["<sha256>"], "ph": ["<sha256>"], "client_ip_address": "<ip>", "client_user_agent": "<ua>", "click_id": "<epik>" }, "custom_data": { "currency": "USD", "value": "99.00", "content_ids": ["SKU-1"] } } ] }`
- **EPIK click id**: capture from `?epik=...` (the tag stores it as the `_epik` cookie); send as `user_data.click_id`.
- **Required**: `action_source`, `event_id`, `event_name`, `event_time`, `user_data`.
- **Normalization before SHA-256**: email trimmed + lowercased; phone digits only with country code, symbols removed. Omit a field rather than hashing an empty string.
- **Dedup**: match on `event_id` + `event_name` between tag and CAPI (`event_time` is not a dedup key). Offline events can't be deduped.
- **Test**: append `?test=true` — events are validated, not recorded.

## Consent integration

- `pintrk('setconsent', true|false)` — `false` stops events and deletes the tag's first-party cookies.
- Or gate the `s.pinimg.com/ct/core.js` load behind the CMP's marketing category.
- CAPI: Limited Data Processing opt-out per event — `opt_out: true` plus `custom_data.opt_out_type: "LDP"`. Send only events your consent / opt-out state allows.
- **Enhanced Match** (hashed email/phone) is the recommended ID-resilience play for iOS / 3PCD — `pintrk('load', '<id>', { em: '<sha256>' })`.

## Audiences + targeting

- **Customer List**: hashed email upload.
- **Engagement audiences**: from Pin saves / clicks / outbound clicks (Pinterest-distinctive).
- **Actalike**: Pinterest's lookalike (1-10%).
- **Visitor audiences**: from website tag.
- **Catalog-driven**: dynamic retargeting via Catalog feeds.

## Notable extras

- **Visual conversions**: a "save" (user pinning your image) is a conversion-eligible event distinct from click. Configure carefully to avoid inflating CPA.
- **Product catalog feed**: required for Shopping ads. TSV / CSV / XML; updated daily.
- **Idea Pin / Video Pin**: track `watchvideo` event with `video_view_threshold` property.
- **Verification meta**: `<meta name="p:domain_verify" content="...">` required for Pin claiming.

## Cited URLs

- API v5: <https://developers.pinterest.com/docs/api/v5/>
- Conversions API (send events): <https://developers.pinterest.com/docs/api/v5/events-create>
- OpenAPI spec (event_name enum, required fields): <https://github.com/pinterest/api-description>
- Tag base code + `setconsent`: <https://help.pinterest.com/en/business/article/install-the-base-code>
- Tag install: <https://help.pinterest.com/en/business/article/install-the-pinterest-tag>
- Tag reference: <https://developers.pinterest.com/docs/web-features/conversion-tracking/>
- Catalog feed: <https://help.pinterest.com/en/business/article/product-catalog-feed>
- ads.txt: not generally required
