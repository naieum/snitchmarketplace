# OpenAI / ChatGPT ads

| Field | Value |
|---|---|
| Web tag | **OpenAI Measurement Pixel** — `oaiq` global, `https://bzrcdn.openai.com/sdk/oaiq.min.js`, `oaiq("init", { pixelId })`; no-JS image tag `https://bzr.openai.com/v1/sdk/events?pid=…` |
| Identifiers | Pixel ID (one per data source), ad account; click id `oppref` (landing URL → `__oppref` cookie, 30 days); browser ref `__obref` (365 days) |
| Server-side | **Conversions API** — `POST https://bzr.openai.com/v1/events?pid=<PIXEL-ID>`, `Authorization: Bearer <Conversions API key>` |
| Ad surface | Ads in ChatGPT conversations and ChatGPT search results; product ads from feeds |
| Audience | Users on the **Free and Go** plans only — Plus, Pro, Business, Enterprise and Edu see no ads; no ads to accounts identified as under 18 |
| Targeting | Conversation context, the ad's landing page and copy, advertiser context hints; ads personalization from memory / past chats where the user allows it (not in the EEA or Switzerland); Custom Audiences from customer lists |
| Buying | Self-serve Ads Manager (<https://ads.openai.com>); CPC, CPM, and conversion-optimized CPC (oCPC, still billed per click). Availability by advertiser country is on OpenAI's Ads Manager availability page — expansion to more countries was announced 2026-10-21. No official minimum spend is published |
| Marketing API | **Advertiser API** — `https://api.ads.openai.com/v1`, `Authorization: Bearer <Advertiser API key>` (Ads Manager → Settings), one key per ad account; conversion setup + reporting endpoints since 2026-06-03; 600 requests/min per endpoint, 1,200/min overall |
| Consent | The Pixel's own `oaiq("consent", false|true)` — **defaults to true** |
| Crawlers | `OAI-AdsBot` (**required** — validates ad landing pages), `OAI-SearchBot` (ChatGPT search and product discovery), `ChatGPT-User` (user-triggered), `GPTBot` (training only) |

Three different credentials, never interchangeable: the **Advertiser API key** (account
management, `api.ads.openai.com`), the **Conversions API key** (event ingestion, `bzr.openai.com`),
and the general OpenAI platform `OPENAI_API_KEY`, which reaches neither. The skill reads only
`OPENAI_ADS_API_KEY` for `state platform openai`.

Universal: pixel load order and consent in `02-pixel-foundations.md` / `04-consent-and-cmp.md`;
dedup in `03-conversion-tracking.md`; crawler rules in `17-ai-crawler-access.md`; ChatGPT
shopping feeds and agent-placed orders in `19-ai-surfaces.md`.

## Setup

1. Create the ad account at <https://ads.openai.com>; check advertiser availability for the business's country.
2. Ads Manager → Conversions → create a **data source** (web). Note the Pixel ID.
3. Install the Pixel (`fix pixel-install openai` → `templates/pixel-snippets/openai.html`) near the top of `<head>`, with `oaiq("consent", false)` before `init` wherever consent is required, flipped to `true` by the CMP.
4. Fire standard events where they happen — `order_created`, `lead_created`, `registration_completed`, `checkout_started`, `items_added`, `subscription_created`, `trial_started`, `appointment_scheduled`, `page_viewed`, `contents_viewed`; `custom` + `custom_event_name` only when none fits. `amount` is an integer in the currency's minor unit (`2599` = $25.99).
5. Create a **conversion event setting** for each action that counts, and attach it to campaigns (`conversion_event_setting_ids`). A campaign with no attached setting reports no conversions.
6. (Recommended) Add the Conversions API for confirmed orders (`fix capi-stub openai`), reusing the Pixel's `event_id` as the server event's `id`.
7. Let `OAI-AdsBot` through robots.txt **and** the firewall / CDN / bot protection (IP ranges: <https://openai.com/adsbot.json>); also allow `OAI-SearchBot`, including on product-image hosts if you run feeds.
8. Test: Ads Manager → Conversions → Data Source → ⋯ → Test, then watch Event Stream (`debug: true` in `init` logs to the console). Recent server receipts: `GET /v1/conversions/events` (~last 15 minutes).

## Conversion tracking

- **Pixel**: `oaiq("measure", "<event>", { type: "contents"|"customer_action"|"plan_enrollment"|"custom", amount, currency, contents[] }, { event_id })`. The SDK captures `oppref`, sets `source_url`, batches calls, and — when automatic advanced matching is on — hashes detected customer data in the browser. User data (`email_sha256`, `phone_number_sha256`, …) goes on `init`, not on `measure`.
- **Conversions API**: `{ validate_only, events: [{ id, type, timestamp_ms (≤ 7 days old, ≤ 10 min future), action_source ("web" needs source_url), oppref, user: { emails_sha256[], phone_numbers_sha256[], external_ids_sha256[], obref, ip_address, user_agent, … }, data }] }`, up to 1,000 events per batch; one invalid event fails the whole batch. The API does **not** capture `oppref` — read it from the landing URL / `__oppref` and pass it unmodified; pass `__obref` unhashed as `user.obref`. OpenAI recommends sending all conversions, not only those with an `oppref`, so view-through can count.
- **Hashing**: SHA-256 lowercase hex. Email trimmed + lowercased; phone = country code + national number as 8–15 digits with whitespace, `( ) . -`, a leading `+` and leading zeros removed (`+1 (415) 555-2671` → `14155552671`); names lowercased with whitespace and ASCII punctuation removed.
- **Dedup**: Pixel ID + event name + id (CAPI `id` = Pixel `event_id`; custom events also match on `custom_event_name`). The first event received wins; later duplicates are ignored.
- **Attribution**: click-through on the configured click window; view-through a fixed 1-day window, reported as a separate campaign metric and **not** included in Conversions. CPA, bidding, billing and optimization stay click-based.
- **Image tag** (`<img src="https://bzr.openai.com/v1/sdk/events?pid=…&event=…&data[type]=…">`): one event per page load, no JavaScript — for pages that can't run the Pixel. Render it only after consent.

## Audit checks

| Check | Finding when | Evidence |
|---|---|---|
| Ad crawler access | `OAI-AdsBot` is blocked by robots.txt (`state site <url> robots` → `.robots.crawler_access["OAI-AdsBot"]`) while the user runs or plans ChatGPT ads | the verdict + the robots.txt group that produced it. A clean robots.txt does not prove a WAF lets the bot through — say so |
| Pixel present | ChatGPT ads are in the plan and `.pixels.openai.detected = false` in served HTML **and** no `oaiq(` / `bzrcdn.openai.com` in source | the field and the source search. A tag manager may inject it at runtime — check before grading |
| Consent default | the Pixel is installed for a regulated region and no `oaiq("consent", false)` runs before `init` (`.pixels.openai.consent_false_call`, or the source `file:line`) | the init call and the absence of a prior consent call. The Pixel's default is **true**, so a CMP that only blocks other tags lets this one fire |
| Dedup | Pixel and CAPI both send an event but the server `id` is generated independently of the Pixel `event_id` | both `file:line`s |
| oppref carry | server events never include `oppref` and the site doesn't persist it | the CAPI payload builder `file:line` |
| Event wiring | the conversion page fires no standard event, or `amount` is a decimal string instead of minor-unit integer | the `measure` call |

A Skip with a reason: no ChatGPT ads in the user's plan; `state platform openai` →
`{locked:"openai-api"}` (set `OPENAI_ADS_API_KEY` to unblock).

## What the audit can and can't check

- CAN: robots verdicts for the OpenAI agents, Pixel install + consent ordering in served HTML or source, CAPI payload shape and dedup in source, landing-page lead capture, server-rendered offer content, and — with `OPENAI_ADS_API_KEY` — account, campaigns, data sources and event settings via `state platform openai`.
- CANNOT: whether a WAF or CDN lets `OAI-AdsBot` through (ask for the bot-management screen), ad review status beyond what the API returns, or attribution beyond OpenAI's own reporting.
- `utm_source=chatgpt.com` on outbound clicks: OpenAI's help page that documented it now shows different content (checked 2026-12-06). Don't promise the parameter; measure ChatGPT traffic by referrer (`chatgpt.com`) plus `oppref`.

## Cited URLs

- Measurement Pixel: <https://developers.openai.com/ads/measurement-pixel>
- Conversions API: <https://developers.openai.com/ads/conversions-api>
- Supported events: <https://developers.openai.com/ads/supported-events>
- Conversion tracking (data sources, event settings, keys): <https://developers.openai.com/ads/conversion-tracking>
- Image tag: <https://developers.openai.com/ads/image-tag>
- Advertiser API overview: <https://developers.openai.com/ads/api-overview>
- Product feeds: <https://developers.openai.com/ads/product-feeds>
- Ads docs index (Markdown twins of every page): <https://developers.openai.com/ads/llms.txt>
- Crawlers (incl. OAI-AdsBot): <https://developers.openai.com/api/docs/bots>
- Allowing OpenAI crawlers for ads: <https://help.openai.com/en/articles/20001243-advertiser-guidance-for-allowing-openai-web-crawlers>
- Ads in ChatGPT (plans, under-18 rule): <https://help.openai.com/en/articles/20001047-ads-in-chatgpt>
- Ads Manager availability by country: <https://help.openai.com/en/articles/20001245-ads-manager-availability>
- Conversion measurement help: <https://help.openai.com/en/articles/20001409-conversion-measurement>
