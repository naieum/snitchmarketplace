# Google Ads + Google Marketing Platform

| Field | Value |
|---|---|
| Web tag | Google tag (`gtag.js`) or a GTM container — since 2026-11-17 every Google tag *is* a Tag Manager container |
| Identifiers | GA4 `G-XXXXXXXXXX`, Google tag `GT-XXXXXXX`, Google Ads `AW-XXXXXXXXXX`, GTM `GTM-XXXXXXX` |
| Server-side | Enhanced conversions (one account-level switch), **Data Manager API** for offline conversions and leads, server-side GTM, Google tag gateway |
| Account model | Manager (MCC) → customer; 10-digit dash-separated ids (`123-456-7890`) |
| Marketing API | `googleads.googleapis.com/v26` (REST + gRPC) — pinned in `ADSSEC_GOOGLE_API_BASE` |
| Auth | OAuth2 + login-customer-id. **No developer token** — sunset 2026-09-09; access level belongs to the Google Cloud project |
| Consent | Consent Mode v2 — canonical implementation; since 2026-06-15 also the single control for GA4 collecting Google Ads cookies and ids |

Universal: pixel/init order in `02-pixel-foundations.md`; Consent Mode v2 in `04-consent-and-cmp.md`; CAPI dedup in `03-conversion-tracking.md`. Ads in AI Overviews, AI Mode and Google's agentic checkout: `19-ai-surfaces.md`.

## API versions and access (checked 2026-12-06)

- **Version**: v26 (released 2026-10-14, sunsets ~Nov 2027). v25 sunsets ~Aug 2027; v27 is due ~Jan 2027. Google keeps at most five majors, each lasting about 12 months. Re-pin when the pinned version is within a quarter of its sunset.
- **Developer tokens are gone.** Sunset 2026-09-09. Access level (Test / Explorer / Basic / Standard) is set on the Google Cloud project behind the OAuth client — apply in Cloud Console → Google Ads API. The `developer-token` header is ignored today and Google says it will be rejected in a future major version: don't send it. Enabling the API gives Test access, which only reaches test accounts.
- **Offline conversion uploads moved.** Since 2026-06-15, *new* offline-conversion and enhanced-conversions-for-leads integrations must use the Data Manager API; `UploadClickConversions` returns `CUSTOMER_NOT_ALLOWLISTED_FOR_THIS_FEATURE` for projects that weren't already using it. Session attributes and IP in uploads were restricted 2026-02-02; Customer Match uploads moved 2026-04-01.

## Setup

1. Create / log in at <https://ads.google.com>.
2. (For API) Create a Google Cloud project, enable the Google Ads API and the Data Manager API, configure an OAuth2 client, and request the access level you need in Cloud Console.
3. Mint a refresh token for a user with access to the account (scope `https://www.googleapis.com/auth/adwords`; add `https://www.googleapis.com/auth/datamanager` for uploads).
4. Install the Google tag via gtag.js or GTM (`fix pixel-install google`). Since 2026-11-17 new snippets omit the `gtag('config', …)` call and the container initializes on its own; keep the gtag.js snippet on every page if any code relies on `config`. Google upgrades unsupported installs in January 2027.
5. Configure Consent Mode v2 defaults BEFORE first hit; `wait_for_update` ≥ 500 ms.
6. Verify in Tag Assistant + GA4 DebugView.
7. Turn on enhanced conversions (Google Ads → Goals → Settings): one account-level on/off switch, which needs the customer data terms accepted.
8. Consider Google tag gateway (`16-tag-manager-server-side.md`) before a full sGTM build when Google is the only platform.

Walkthrough: `references/setup/pixel-install.md` + `01-auth-and-tokens.md`.

## Conversion taxonomy

GA4 recommended: `purchase`, `add_to_cart`, `begin_checkout`, `add_payment_info`, `generate_lead`, `sign_up`, `login`, `view_item`, `view_item_list`, `view_promotion`, `select_promotion`, `search`. GA4 calls the ones that count "key events" (renamed from conversions in 2024).

Google Ads conversion categories (v26 `ConversionActionCategoryEnum`): `PURCHASE`, `ADD_TO_CART`, `BEGIN_CHECKOUT`, `SUBSCRIBE_PAID`, `SIGNUP`, `PAGE_VIEW`, `DOWNLOAD`, `BOOK_APPOINTMENT`, `REQUEST_QUOTE`, `GET_DIRECTIONS`, `OUTBOUND_CLICK`, `CONTACT`, `ENGAGEMENT`, `STORE_VISIT`, `STORE_SALE`, and the lead values `SUBMIT_LEAD_FORM`, `PHONE_CALL_LEAD`, `MESSAGE_LEAD`, `IMPORTED_LEAD`, `QUALIFIED_LEAD`, `CONVERTED_LEAD`. Smart Bidding optimizes toward actions marked primary (`primary_for_goal: true`).

## Server-side

- **Enhanced conversions** — one account-level switch since 2026 (can be overridden per conversion action). It accepts tag, Data Manager and API data at the same time. API read (v26): `customer.conversion_tracking_setting.effective_enablement_setting` and `.accepted_customer_data_terms`; the old `enhanced_conversions_for_leads_enabled` field was removed in v26. `state platform google` reports it under `enhanced_conversions`.
- **Data Manager API** — the ingestion path for offline conversions and enhanced conversions for leads: `POST https://datamanager.googleapis.com/v1/events:ingest`, scope `https://www.googleapis.com/auth/datamanager`. `destinations[]` = `{operatingAccount:{accountType:"GOOGLE_ADS", accountId}, loginAccount?, productDestinationId:<conversion action id>}`; each event carries `transactionId`, `eventTimestamp`, `eventSource` (`WEB`, `PHONE`, `IN_STORE`, …), `adIdentifiers.gclid|gbraid|wbraid`, `userData.userIdentifiers[]` (SHA-256 hex of normalized email / E.164 phone, at most 10), `conversionValue`, `currency`. Request-level `consent.adUserData` / `adPersonalization` (`CONSENT_GRANTED` / `CONSENT_DENIED`), `encoding:"HEX"`, `validateOnly:true` for tests, at most 2,000 events per request. Google calls setting `consent.adUserData` "highly recommended"; without it conversions may not be attributable. Re-sending a `transactionId` adjusts that conversion; there are no retractions.
- **Data Manager multi-source conversions (beta)** — backfills tag conversions from the server, matched on transaction ID.
- **ConversionUploadService** — only for projects already allowlisted before 2026-06-15. Don't build new integrations on it.
- **GA4 Measurement Protocol** — server events into GA4, not a Google Ads upload. See `11-google-apis-cheatsheet.md`.
- **Server-side GTM / Google tag gateway** — `16-tag-manager-server-side.md`.

`apply_capi.sh` for `google` produces a Node / Python endpoint with two senders: GA4 Measurement Protocol (needs the real `_ga` client id) and a Data Manager `events:ingest` upload for offline outcomes keyed on gclid / gbraid / wbraid plus hashed user data.

## Call-first / local lead-gen readiness

Local-service advertisers convert by phone and quote form, not checkout — the tracking gaps differ from e-commerce. `state site <url> lead-capture` audits the on-page half; the rest is account-side.

- **Website call conversions**: a `tel:` link is only a conversion if tracked. Native route: `gtag('config', 'AW-XXXXXXXXXX/<label>', { phone_conversion_number: '<displayed number>' })` — Google swaps the number and attributes calls. The default JS tag tracks one number per page. Alternative: a DNI (dynamic number insertion) provider whose swap script loads on every page that renders the number; a DNI script can block Google's own number verification, so pick one. A `tel:` link with neither is an untracked conversion path.
- **GCLID capture on lead forms**: a hidden `gclid` input populated from the landing-page URL (or read from the `_gcl_aw` cookie) and stored on the lead record. Without it the offline upload has nothing to join outcomes to (GBRAID / WBRAID stand in on iOS traffic). Safari's link-tracking protection strips click ids on some surfaces (`04-consent-and-cmp.md`), so hashed user data on the lead is the fallback join.
- **Enhanced conversions for leads**: hash email/phone at form submit (`user_data`) so Google can match the lead even when no GCLID survives.
- **The offline import loop**: CRM marks the lead closed-won with value → Data Manager `events:ingest` keyed on gclid plus hashed user data. This is what trains Smart Bidding on revenue instead of raw lead volume.
- **Local Services Ads (LSA)**: a separate product from Search — ranked by review count/rating, responsiveness, and verification (license/insurance checks), not keywords or pixels. For licensed local-service verticals (HVAC, plumbing, electrical, legal, etc.), absence of LSA is a `recommend`-level finding: it typically undercuts Search cost-per-lead for the same queries.

## Notable extras

- **Smart Bidding readiness** (Google's own guidance): Target CPA can start with no conversion history; Google recommends judging it over periods with ≥30 conversions. Target ROAS on Search / Shopping wants ≥15 conversions in the past 30 days; Demand Gen ≥50 in 35 days.
- **Performance Max goals**: goals are account-default or campaign-specific, not asset-group-level. Flag a PMax campaign whose goals contain no primary (biddable) action.
- **GCLID retention**: ensure the `_gcl_aw` cookie survives (Google tag gateway and same-origin sGTM help); without it, enhanced conversions carry the match alone.
- **Consent reaches Ads through GA4 only as far as the signals allow**: since 2026-06-15 Consent Mode (`ad_storage`, `ad_personalization`) is the single control for GA4 collecting Google Ads cookies and ids; the Google Signals setting only covers signed-in reporting.
- **Test access**: a project on Test access only reaches test accounts.

## Cited URLs

- Google Ads API: <https://developers.google.com/google-ads/api/docs/start>
- Sunset dates: <https://developers.google.com/google-ads/api/docs/sunset-dates>
- Developer token sunset (2026-09-09): <https://developers.google.com/google-ads/api/docs/api-policy/developer-token>
- Access levels: <https://developers.google.com/google-ads/api/docs/api-policy/access-levels>
- Offline conversions → Data Manager (2026-06-15): <https://developers.google.com/google-ads/api/docs/conversions/upload-offline>
- Data Manager `events:ingest`: <https://developers.google.com/data-manager/api/reference/rest/v1/events/ingest>
- Data Manager destinations: <https://developers.google.com/data-manager/api/devguides/concepts/destinations>
- gtag.js: <https://developers.google.com/tag-platform/gtagjs/install>
- Google tag becomes a Tag Manager container (2026-11-17): <https://support.google.com/tagmanager/answer/4620708>
- Consent Mode v2: <https://developers.google.com/tag-platform/security/guides/consent>
- Consent Mode controls GA ads data (2026-06-15): <https://support.google.com/analytics/answer/17016975>
- Enhanced conversions (single switch): <https://support.google.com/google-ads/answer/16884284>
- Multi-source conversions (beta): <https://support.google.com/google-ads/answer/17111689>
- Target CPA: <https://support.google.com/google-ads/answer/6268632>
- Target ROAS: <https://support.google.com/google-ads/answer/6268637>
- GA4 Recommended events: <https://developers.google.com/analytics/devguides/collection/ga4/recommended-events>
- Server-side tagging: <https://developers.google.com/tag-platform/tag-manager/server-side>
- Website call conversions: <https://support.google.com/google-ads/answer/6095883>
- Local Services Ads: <https://support.google.com/localservices/answer/6224841>
- ads.txt: AdSense/AdManager publishers add `google.com, pub-XXXXXXXXXXXXXXXX, DIRECT, f08c47fec0942fa0`
