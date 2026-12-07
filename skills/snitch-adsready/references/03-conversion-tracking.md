# 03 — Conversion tracking

Standard events, custom events, dedup, attribution windows. For per-platform event names + payload schemas, see `references/platforms/<name>.md`.

## Standard events (cross-platform mapping)

| Funnel stage | Google Ads / GA4 | Meta | TikTok | Microsoft | LinkedIn | X | Pinterest (tag / CAPI) | Reddit (pixel / CAPI) | Snapchat | OpenAI |
|---|---|---|---|---|---|---|---|---|---|---|
| Page view | `page_view` | `PageView` | `ttq.page()` (auto) | `pageLoad` | (auto) | `pageView` | `pagevisit` / `page_visit` | `PageVisit` / `PAGE_VISIT` | `PAGE_VIEW` | `page_viewed` |
| Search | `search` | `Search` | `Search` | `search` | n/a | n/a | `search` | `Search` / `SEARCH` | `SEARCH` | custom |
| View product | `view_item` | `ViewContent` | `ViewContent` | `viewContent` | n/a | `Content View` | `viewcontent` / `view_content` | `ViewContent` / `VIEW_CONTENT` | `VIEW_CONTENT` | `contents_viewed` |
| Add to cart | `add_to_cart` | `AddToCart` | `AddToCart` | `addToCart` | n/a | `Add to cart` | `addtocart` / `add_to_cart` | `AddToCart` / `ADD_TO_CART` | `ADD_CART` | `items_added` |
| Initiate checkout | `begin_checkout` | `InitiateCheckout` | `InitiateCheckout` | `beginCheckout` | n/a | n/a | `initiatecheckout` / `initiate_checkout` | custom (no standard event) | `START_CHECKOUT` | `checkout_started` |
| Purchase | `purchase` | `Purchase` | `Purchase` | `purchase` | conversion event | `Purchase` | `checkout` (= purchase) | `Purchase` / `PURCHASE` | `PURCHASE` | `order_created` |
| Lead | `generate_lead` | `Lead` | `Lead` | `signupCompleted` | LeadGen Form | `Sign up` | `lead` | `Lead` / `LEAD` | `SIGN_UP` | `lead_created` |
| Sign up | `sign_up` | `CompleteRegistration` | `CompleteRegistration` | `signupCompleted` | LeadGen Form | `Sign up` | `signup` | `SignUp` / `SIGN_UP` | `SIGN_UP` | `registration_completed` |
| Subscribe | `subscribe` | `Subscribe` | `Subscribe` | `subscribe` | n/a | n/a | `subscribe` | `SignUp` / `SIGN_UP` | `SUBSCRIBE` | `subscription_created` |
| Add to wishlist | `add_to_wishlist` | `AddToWishlist` | `AddToWishlist` | n/a | n/a | n/a | `addtowishlist` / `add_to_wishlist` | `AddToWishlist` / `ADD_TO_WISHLIST` | `ADD_TO_WISHLIST` | n/a |

Send the platform's exact name. The `apply_pixel` snippets fire the canonical ones; custom funnel stages use the platform's `track`/`event` API with a custom name.

Notes on the table:

- GA4 calls the events that count "key events" (renamed from conversions in 2024).
- TikTok renamed `CompletePayment` → `Purchase` and `SubmitForm` → `Lead` in May 2025; the old names still work on existing pixels. `ClickButton` / `PlaceAnOrder` are soft-deprecated (supported until 2027).
- Pinterest `checkout` is the completed purchase; the checkout-start step is `initiatecheckout`.
- Reddit has eight standard events; `SignUp` covers subscriptions and registrations.
- OpenAI also has `trial_started` and `appointment_scheduled`; custom events are `oaiq("measure", "custom", {type:"custom"}, {custom_event_name})`.

## Custom events

Beyond standard names, every platform supports a custom event (e.g., `fbq('trackCustom','TrialStarted',{...})`).

- Prefer a standard event whenever one fits — most platforms optimize most readily on standard events, and some restrict what a custom event can be used for until it is configured as a custom conversion.
- Name rules differ: Snap offers fixed `CUSTOM_EVENT_1` … `CUSTOM_EVENT_5`; OpenAI custom names are 1-64 letters, digits, `_` or `-`, starting and ending with a letter or digit, never a standard name; Reddit and Pinterest use a `custom` type plus a custom name.
- Meta health / finance datasets may block custom events until reviewed (`references/platforms/meta.md`).

## Deduplication

Two valid conversion sources:

1. **Client pixel fire** — browser, captures cookies, click IDs (gclid / fbclid / ttclid / msclkid / ScCid / rdt_cid / oppref).
2. **Server CAPI fire** — backend after the order/lead commits, captures hashed PII, IP, UA.

Dedup key per platform:

| Platform | Dedup key | Window / rule |
|---|---|---|
| Google Ads | tag conversions: transaction ID within one conversion action; Data Manager multi-source backfill (beta) matches the same transaction ID; offline uploads: gclid + conversion action + time | — |
| GA4 | `transaction_id` (never send it empty — empty ids dedupe together) | — |
| Meta | pixel `eventID` (4th `fbq` argument) = CAPI `event_id`, and same event name | 48h; within 5 min the browser copy wins |
| TikTok | pixel + `event` + `event_id` | 48h; `_ttp` cookie fallback (5 min) when no `event_id` |
| Pinterest | `event_id` + `event_name` (`event_id` is required in CAPI) | offline events can't be deduped |
| Microsoft | UET `event_id` = UET Conversions API `eventId`, same tag id + event name | — |
| LinkedIn | `eventId` | — |
| X | `conversion_id` on both pixel and Conversion API (X's `event_id` is the conversion *type* from Events Manager, not a dedup key) | — |
| Snap | CAPI `event_id` = pixel `client_dedup_id`; `PURCHASE` also `order_id` = pixel `transaction_id` | 48h |
| Reddit | `metadata.conversion_id` = pixel `conversionId` (else session match on `uuid` / `external_id`) | events within 2 days |
| OpenAI | Pixel ID + event name + id (CAPI `id` = pixel `event_id`; custom events also match `custom_event_name`) | first event received wins |

Use a server-issued UUID per order/lead. Pass to both client (pixel) and server (CAPI).

Auditing it: find the CAPI payload builder and the matching client `track` call, and quote the
dedup field from each. A CAPI POST with no dedup field, or a client fire whose id is generated
independently of the server's, double-counts every conversion the platform receives twice —
report it with both `file:line`s, not as "dedup may be missing". Cross-check against the order
DB, not against a second platform's number.

Hashing is part of the same audit: each platform normalizes before SHA-256 differently (E.164
with `+` for TikTok, Reddit and Google; digits-only with country code for Meta, Pinterest and
Snap; Reddit and Google also canonicalize email local parts). A stub that hashes a raw
`(650) 555-1212`, or hashes an empty string for a missing field, sends identifiers that never
match — quote the hashing line.

## Attribution windows

| Platform | Default window | Configurable? |
|---|---|---|
| Google Ads | 30d click + 1d view | yes (data-driven, last-click) |
| Meta | 7d click + 1d view | click 1d / 7d; view 1d; engage-through 1d; standard or incremental model. `7d_view` / `28d_view` were removed from reporting on 2026-01-12 |
| TikTok | 7d click + 1d view | yes |
| LinkedIn | 30d click + 7d view | yes (1, 7, 30, 90; also 180 and 365 for LEAD / PURCHASE-type rules) |
| Microsoft | 30d | yes (1, 7, 30) |
| Pinterest | 30d click + 1d engagement + 1d view (confirm in Ads Manager — Pinterest's current default isn't published on a current page) | yes |
| Reddit | 7d click + 1d view | yes |
| Snap | 28d swipe + 1d view (commonly reported; confirm per objective in Ads Manager) | yes |
| X | per conversion event | yes |
| OpenAI | configured click window (click-through); view-through fixed at 1 day, reported as a separate campaign metric and not included in Conversions; bidding and billing stay click-based | click window yes; view-through no |
| Apple Ads | n/a — AdAttributionKit / SKAdNetwork postbacks (aggregate, delayed); AdServices token for per-user attribution | AdAttributionKit windows configurable in-app |

Common mistake: comparing two platforms' "purchase" counts and concluding one is wrong. They use different windows + dedup + multi-touch logic. Compare each platform vs your single source of truth (your order DB) — not vs each other.

## See also

- `02-pixel-foundations.md` — init order, dedup overview.
- `04-consent-and-cmp.md` — Consent Mode v2 effects.
- `references/platforms/<name>.md` — exact event names + payload fields.
- OpenAI events + dedup: <https://developers.openai.com/ads/conversions-api>, <https://developers.openai.com/ads/measurement-pixel>
