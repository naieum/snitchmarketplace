# 11 — Google APIs cheatsheet

Concrete `curl` examples for the Google APIs the skill reads or writes. Lazy-load when wiring `state crux`, `state gsc`, `analytics ga4`, or Google Ads Marketing API.

## PageSpeed Insights API (CrUX + Lighthouse)

Send a key. The API takes no OAuth, but a keyless call returned 429 with `quota_limit_value: "0"` when checked on 2026-12-06 — treat `PSI_API_KEY` as required in practice (Google publishes no keyless quota).

```bash
curl -sS "https://www.googleapis.com/pagespeedonline/v5/runPagespeed?url=https%3A%2F%2Fexample.com&strategy=MOBILE&category=PERFORMANCE&category=ACCESSIBILITY&category=BEST_PRACTICES&category=SEO&key=${PSI_API_KEY}" | jq '.'
```

Response fields:
- `loadingExperience.metrics.LARGEST_CONTENTFUL_PAINT_MS.percentile` — LCP (field, ms)
- `loadingExperience.metrics.INTERACTION_TO_NEXT_PAINT.percentile` — INP (field, ms)
- `loadingExperience.metrics.CUMULATIVE_LAYOUT_SHIFT_SCORE.percentile` — CLS × 100
- `lighthouseResult.categories.performance.score` — Lighthouse perf (0-1)

Empty `loadingExperience` = the URL is new or has too few samples; Google publishes no visitor threshold. PSI falls back to `originLoadingExperience`, then to nothing — label whatever remains as lab, not field. For before/after on a fix, the CrUX History API (`chromeuxreport.googleapis.com/v1/records:queryHistoryRecord`, weekly periods, 25 by default and up to 40, API key required) is cleaner than the 28-day PSI window.

## Search Console API

OAuth scope: `https://www.googleapis.com/auth/webmasters.readonly`.

```bash
# List verified properties
curl -sS -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  "https://www.googleapis.com/webmasters/v3/sites" | jq '.'

# Search analytics (top queries last 28 days)
curl -sS -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{"startDate":"2026-04-01","endDate":"2026-04-28","dimensions":["query"],"rowLimit":50}' \
  "https://www.googleapis.com/webmasters/v3/sites/https%3A%2F%2Fexample.com%2F/searchAnalytics/query" | jq '.'
```

Encode the site URL once (`https%3A%2F%2Fwww.example.com%2F`); Domain properties use `sc-domain:example.com`. `searchconsole.googleapis.com` and `www.googleapis.com` both serve these paths. `error.message: "Site not found"` usually means the wrong property form.

## GA4 Data API

OAuth scope: `https://www.googleapis.com/auth/analytics.readonly`.

```bash
curl -sS -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "dateRanges": [{"startDate":"30daysAgo","endDate":"today"}],
    "metrics": [{"name":"sessions"},{"name":"keyEvents"}],
    "dimensions": [{"name":"sessionSource"},{"name":"sessionMedium"}]
  }' \
  "https://analyticsdata.googleapis.com/v1beta/properties/${PROPERTY_ID}:runReport" | jq '.'
```

`${PROPERTY_ID}` is the GA4 property ID (numeric, NOT the G-XXX measurement ID). GA4 renamed conversions to key events in 2024: use `keyEvents`, `sessionKeyEventRate`, `userKeyEventRate`; the old `conversions` metric is deprecated. Data API is still `v1beta`.

## GA4 Measurement Protocol (server-side events)

No OAuth — uses an API secret minted in GA4 Admin → Data Streams → Measurement Protocol API secrets.

```bash
curl -sS -X POST \
  -H "Content-Type: application/json" \
  --data-binary '{
    "client_id": "1234.5678",
    "events": [{ "name": "purchase", "params": { "transaction_id": "TX-1", "value": 49.99, "currency": "USD" } }]
  }' \
  "https://www.google-analytics.com/mp/collect?measurement_id=${MEASUREMENT_ID}&api_secret=${API_SECRET}"
```

Returns 204 on success. Validate with `/debug/mp/collect` first — same payload, returns parse warnings.

- `client_id` must be the real `_ga` client id (MP accepts the raw cookie value since 2026-02-17). Never substitute a constant like `"anonymous"`: every event pools under one fake user.
- Never send an empty `transaction_id` — GA4 dedupes all empty ids together.
- Hashed `user_data` (SHA-256 hex; email lowercased and trimmed, dots before `@` dropped for gmail.com / googlemail.com; phone in E.164) needs "user-provided data collection" on in the GA4 property. Omit a field rather than hashing an empty string.
- `user_location` / `ip_override` (2025-05) and `device` (2025-06) are accepted. EU data residency: `https://region1.google-analytics.com/mp/collect`.

## Google Ads API

OAuth + login customer ID. **No developer token** — sunset 2026-09-09; the access level lives on the Google Cloud project and the header is ignored (and will be rejected in a future major version). Full API is gRPC; REST is supported but verbose.

```bash
# List accessible customers
curl -sS \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  "https://googleads.googleapis.com/v26/customers:listAccessibleCustomers" | jq '.'

# Search query
curl -sS -X POST \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "login-customer-id: ${LOGIN_CUSTOMER_ID}" \
  -H "Content-Type: application/json" \
  -d '{"query": "SELECT campaign.id, campaign.name, campaign.status FROM campaign WHERE campaign.status != REMOVED LIMIT 50"}' \
  "https://googleads.googleapis.com/v26/customers/${CUSTOMER_ID}/googleAds:search" | jq '.'
```

## Data Manager API (offline conversions, enhanced conversions for leads)

Since 2026-06-15 new offline-conversion integrations must use this instead of `UploadClickConversions`. OAuth scope `https://www.googleapis.com/auth/datamanager`.

```bash
curl -sS -X POST \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "destinations": [{
      "operatingAccount": {"accountType": "GOOGLE_ADS", "accountId": "1234567890"},
      "productDestinationId": "<conversion-action-id>"
    }],
    "encoding": "HEX",
    "consent": {"adUserData": "CONSENT_GRANTED", "adPersonalization": "CONSENT_GRANTED"},
    "validateOnly": true,
    "events": [{
      "transactionId": "ORDER-123",
      "eventTimestamp": "2026-12-01T15:04:05Z",
      "eventSource": "WEB",
      "adIdentifiers": {"gclid": "<gclid>"},
      "userData": {"userIdentifiers": [{"emailAddress": "<sha256-hex>"}, {"phoneNumber": "<sha256-hex of E.164>"}]},
      "conversionValue": 49.99,
      "currency": "USD"
    }]
  }' \
  "https://datamanager.googleapis.com/v1/events:ingest" | jq '.'
```

At most 2,000 events per request; drop `validateOnly` once the response has no `fieldWarnings`. Add `loginAccount` when calling through a manager account. Re-sending a `transactionId` adjusts it; there are no retractions.

## Google OAuth refresh

```bash
curl -sS -X POST https://oauth2.googleapis.com/token \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "client_id=${GOOGLE_OAUTH_CLIENT_ID}" \
  -d "client_secret=${GOOGLE_OAUTH_CLIENT_SECRET}" \
  -d "refresh_token=${GOOGLE_OAUTH_REFRESH_TOKEN}" \
  -d "grant_type=refresh_token" | jq -r '.access_token'
```

Cache the access token until ~5 minutes before its `expires_in` (default 3600s).

## Tag Manager API

```bash
curl -sS -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  "https://www.googleapis.com/tagmanager/v2/accounts/${ACCOUNT_ID}/containers/${CONTAINER_ID}/workspaces/${WORKSPACE_ID}/tags" | jq '.'
```

Diff workspace tag against published live one when "tag in container but not firing."

## See also

- `01-auth-and-tokens.md` — env-var conventions.
- `references/platforms/google.md` — deeper Google walk-through.
- API Explorer: https://developers.google.com/apis-explorer
