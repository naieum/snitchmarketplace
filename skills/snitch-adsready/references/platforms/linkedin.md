# LinkedIn Marketing

| Field | Value |
|---|---|
| Web tag | LinkedIn Insight Tag — `_linkedin_partner_id` + `lintrk` |
| Identifiers | Partner ID (numeric), Sponsored Account URN (`urn:li:sponsoredAccount:<id>`) |
| Server-side | **LinkedIn Conversions API** — `api.linkedin.com/rest/conversionEvents` |
| Account model | Org → ad account → campaign group → campaign → creative |
| Marketing API | `api.linkedin.com/rest` (`LinkedIn-Version: ${ADSSEC_LI_VERSION}`, `X-Restli-Protocol-Version: 2.0.0`) |
| Auth | OAuth2 3-legged; scopes `r_ads`, `r_ads_reporting`, `rw_ads`, `r_organization_social`; the Conversions API needs `rw_conversions` + `r_ads`. Access tokens last 60 days; Marketing Developer Platform partners can use programmatic refresh tokens (365 days) |
| Consent | No documented consent call — gate the Insight Tag load via the CMP |

Universal: pixel + CAPI dedup in `02-pixel-foundations.md`; consent in `04-consent-and-cmp.md`.

## Setup

1. Create / claim a Company Page on LinkedIn.
2. Open Campaign Manager → create an Ad Account.
3. Apply for **Marketing Developer Platform** access: <https://learn.microsoft.com/en-us/linkedin/marketing/getting-access>. Approval can take days.
4. Create app at <https://www.linkedin.com/developers/apps>; verify for Company Page.
5. Generate OAuth2 access token (3-legged or long-lived member token).
6. Install Insight Tag (`templates/pixel-snippets/linkedin.html`) — gated behind CMP since Insight Tag does NOT honor consent flags.
7. Configure Conversions in Campaign Manager → Analyze → Conversion tracking.
8. (Optional) Set up CAPI for server-side / CRM-event conversions.

## Conversion taxonomy

Standard types: `ADD_TO_CART`, `DOWNLOAD`, `INSTALL`, `KEY_PAGE_VIEW`, `LEAD`, `PURCHASE`, `SIGN_UP`, `OTHER`, `BOOK_APPOINTMENT`, `REQUEST_QUOTE`, `SEARCH`, `SUBSCRIBE`, `START_CHECKOUT`, `VIEW_VIDEO`, and (version ≥ 202608) `QUALIFIED_LEAD`, `MARKETING_QUALIFIED_LEAD`, `SALES_QUALIFIED_LEAD` — the CRM-stage types that let offline lead quality train delivery.

Post-click + view-through windows: `1`, `7`, `30`, or `90` days; LEAD- and PURCHASE-type rules also allow `180` and `365`.

## CAPI

- Endpoint: `POST https://api.linkedin.com/rest/conversionEvents`
- Required headers: `Authorization: Bearer <token>`, `LinkedIn-Version: ${ADSSEC_LI_VERSION}`, `X-Restli-Protocol-Version: 2.0.0`, `Content-Type: application/json`.
- The version header is pinned in one place — `ADSSEC_LI_VERSION` in `lib/platforms/linkedin.sh` (`202611` as of 2026-12-06; sunsets 2027-11-16). The CAPI stubs read `LINKEDIN_VERSION` with the same default. LinkedIn supports each monthly version for at least 12 months and rejects a call with a missing or sunset header, so re-pin it yearly.
- Body: `{ "conversion": "urn:lla:llaPartnerConversion:<id>", "conversionHappenedAt": <epoch_ms>, "conversionValue": { "currencyCode": "USD", "amount": "99" }, "user": { "userIds": [{ "idType": "SHA256_EMAIL", "idValue": "<hash>" }, { "idType": "LINKEDIN_FIRST_PARTY_ADS_TRACKING_UUID", "idValue": "<li_fat_id>" }] } }`
- `idType`: `SHA256_EMAIL`, `LINKEDIN_FIRST_PARTY_ADS_TRACKING_UUID` (the `li_fat_id` click param / cookie), `ACXIOM_ID`, `PLAINTEXT_IP_ADDRESS`, `SHA256_IP_ADDRESS`, `GOOGLE_AID`, and — **only from version 202611** — `SHA256_PHONE`: E.164 with the `+` and all formatting removed, then SHA-256 hex (`(650) 555-1212` → `16505551212`). Earlier versions reject it; omit it there.
- `userInfo` needs **both** `firstName` and `lastName` (or, from 202609, `hashedFirstName` + `hashedLastName`); a lone name fails validation.
- **Dedup**: the same `eventId` on the Insight Tag event and the CAPI event.
- Batches of up to 5,000 events; events must be within 90 days.
- **Match rate**: combine email + phone + li_fat_id. Aim ≥40%.

## Consent integration

Insight Tag has no documented runtime consent API (LinkedIn's help puts permissions on the advertiser). Two options:

1. **Recommended**: gate `<script src="https://snap.licdn.com/li.lms-analytics/insight.min.js">` load behind CMP `marketing` category. Don't load until consent granted.
2. **Acceptable**: load tag and rely on regional opt-out (LinkedIn doesn't surface a per-user signal).

For CAPI, only send events when user has consented.

## Audiences + targeting

B2B-specific dimensions unique to LinkedIn (and Microsoft via integration): company name, size, industry, job function, seniority, title, member skills, groups, fields of study.

- **Matched Audiences**: hashed email upload (`urn:li:dmpSegment:...`).
- **Lookalike**: derived from matched audience or website audience.
- **ABM**: upload company lists for direct ABM targeting.
- **Lead Gen Forms**: built-in form-fill ads — the Lead Sync API returns leads.

## Notable extras

- **Lead Gen Form fields**: API returns prefilled values directly — highest-quality lead source LinkedIn offers.
- **CRM integration**: HubSpot, Salesforce, Marketo, Eloqua have native LinkedIn CAPI connectors — prefer those over custom CAPI if user already runs one.

## Cited URLs

- Marketing API: <https://learn.microsoft.com/en-us/linkedin/marketing/>
- Marketing Developer Platform access: <https://learn.microsoft.com/en-us/linkedin/marketing/getting-access>
- Conversions API (2026-11-16): <https://learn.microsoft.com/en-us/linkedin/marketing/integrations/ads-reporting/conversions-api>
- Versioning and migrations: <https://learn.microsoft.com/en-us/linkedin/marketing/versioning>
- Programmatic refresh tokens: <https://learn.microsoft.com/en-us/linkedin/shared/authentication/programmatic-refresh-tokens>
- Insight Tag: <https://www.linkedin.com/help/lms/answer/a427660>
- Conversion types: <https://learn.microsoft.com/en-us/linkedin/marketing/conversions/conversion-tracking>
- DMP Segments: <https://learn.microsoft.com/en-us/linkedin/marketing/integrations/ads/account-structure/create-and-manage-audiences/dmp-segments>
- ads.txt: not required (closed marketplace)
