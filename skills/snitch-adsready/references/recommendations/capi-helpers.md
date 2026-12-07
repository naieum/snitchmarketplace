# Recommendations — CAPI helper libraries

Per-platform CAPI helper libs by language. Catalog data in `templates/recommendations.json` `capi-helpers` key.

## Universal pattern

The skill's `templates/capi-stubs/<platform>/<lang>.template` files use **direct fetch** + **crypto** for most platforms. SDKs are optional — they add typed responses but more dependency weight.

For Meta and Google, official SDKs are usually worth using. For Microsoft, LinkedIn, TikTok, Pinterest, Reddit, Snapchat, X, Apple and OpenAI — direct REST is cleanest.

## Per-platform / per-language

### Google (Ads + GA4 + Tag Manager)

| Lang | Library | Install | Use |
|---|---|---|---|
| Node | `google-ads-api` (community, Opteo — not a Google package) | `npm i google-ads-api` | Google Ads API reporting and management |
| Node | `@google-analytics/data` | `npm i @google-analytics/data` | GA4 Data API reporting (NOT for sending events; use Measurement Protocol) |
| Python | `google-ads` (official) | `pip install google-ads` | Google Ads API reporting and management |
| Python | `google-analytics-data` | `pip install google-analytics-data` | GA4 Data API reporting |

Offline conversions and enhanced conversions for leads go through the **Data Manager API**
(`POST https://datamanager.googleapis.com/v1/events:ingest`) for any integration built after
2026-06-15 — `UploadClickConversions` is allowlist-only (`platforms/google.md`). Plain fetch with an
OAuth token works; Google lists its client libraries at https://developers.google.com/data-manager/api.
For GA4 Measurement Protocol (server-side events), stubs use plain fetch — no SDK needed.

### Meta

| Lang | Library | Install | Use |
|---|---|---|---|
| Node | `facebook-nodejs-business-sdk` | `npm i facebook-nodejs-business-sdk` | Marketing API + CAPI ServerEvent |
| Python | `facebook_business` | `pip install facebook_business` | Same |

For lightweight CAPI calls, direct fetch + appsecret_proof (HMAC-SHA256) is simpler. The skill's stubs use direct fetch.

- **Conversions API Parameter Builder** (Meta, open source — https://github.com/facebook/capi-param-builder): `meta-capi-param-builder-clientjs` in the browser plus `capi-param-builder-nodejs` (also PHP, Java, Python, Ruby) builds `fbc` / `fbp` / client IP and normalizes PII. Use `processRequestFromContext`; `processRequest` is deprecated. Bundled in the Business SDK from v26.
- **Conversions API with Meta**: a no-code setup in Events Manager for sites that already run the Pixel — the low-effort option when there is no backend team.

### Microsoft (Bing) Ads

| Lang | Library | Install | Use |
|---|---|---|---|
| Node | direct fetch | (built-in) | UET Conversions API (`capi.uet.microsoft.com`) and Campaign Management v13 REST (`OfflineConversions/Apply`); no maintained Node SDK |
| Python | `bingads` | `pip install bingads` | Microsoft official; SOAP-based — SOAP is supported through 2027-01-31, then deprecated in favor of v13 REST |

For most users, offline conversions are uploaded via CSV in the UI — no SDK needed.

### LinkedIn Ads

| Lang | Library | Install | Use |
|---|---|---|---|
| Node | direct fetch | (built-in) | LinkedIn CAPI is REST. LinkedIn's own `linkedin-api-client` (npm) has had no release since 2023 |
| Python | `linkedin-api-client` | `pip install linkedin-api-client` | LinkedIn's generic Rest.li client; last release 2023 |

Call `/rest/conversionEvents` directly. The skill's stub does this.

### TikTok Ads

| Lang | Library | Install | Use |
|---|---|---|---|
| Node | direct fetch | (built-in) | TikTok Events API S2S |
| Python | direct requests | `pip install requests` | Same |

No first-party SDK. Direct REST is canonical.

### X (Twitter) Ads

| Lang | Library | Install | Use |
|---|---|---|---|
| Node | `twitter-api-v2` | `npm i twitter-api-v2` | OAuth 1.0a + OAuth 2; Ads coverage partial |
| Python | `tweepy` | `pip install tweepy` | Mature; Ads coverage limited |

For Ads CAPI you'll likely call directly with OAuth 1.0a — neither library has full Ads coverage. The stub uses `requests-oauthlib` (Python) or hand-rolled OAuth 1.0a (Node).

### Pinterest / Reddit / Snapchat

| Lang | Library | Install |
|---|---|---|
| Node | direct fetch | (built-in) |
| Python | direct requests | `pip install requests` |

- Reddit Conversions API is v3; authenticate with a conversion access token from Events Manager — https://ads-api.reddit.com/docs/v3/guides/programs/capi/direct-integration
- Snap Conversions API token goes in `?access_token=` (Business Details → Conversions API Tokens; it does not expire, so rotate it yourself) — https://developers.snap.com/api/marketing-api/Conversions-API/UsingTheAPI

### Apple Ads

| Lang | Library | Install | Use |
|---|---|---|---|
| Node | `jose` (JWT) | `npm i jose` | Modern JWS/JWT lib; edge-runtime compatible |
| Python | `pyjwt` + `cryptography` | `pip install pyjwt cryptography` | Standard JWT lib + ES256 backend |

Apple's auth is JWT-then-token-exchange. JWT lib handles signing; you write the rest of the OAuth flow.
Apple's documented `openssl ecparam` command produces a SEC1 key (`BEGIN EC PRIVATE KEY`), which
`jose`'s `importPKCS8` rejects — load it with `crypto.createPrivateKey(pem)` in Node, or convert it
with `openssl pkcs8 -topk8 -nocrypt` first.

### OpenAI (ChatGPT ads)

| Lang | Library | Install | Use |
|---|---|---|---|
| Node / Python | direct fetch / requests | (built-in) / `pip install requests` | Conversions API: `POST https://bzr.openai.com/v1/events?pid=<PIXEL-ID>` with a Conversions API key (Bearer); no SDK published |

## Decision matrix

| Need | Pick |
|---|---|
| Comprehensive Marketing API + CAPI | SDK (Meta, Google) |
| Just CAPI (no campaign management) | Direct fetch — fewer deps |
| Edge-runtime deployment | Direct fetch + Web Crypto (no `node:crypto`) |
| Production at scale | Whichever you can vet for retry / circuit-breaker behavior |

## Not supported well

- **PHP SDKs**: historically lagging; skill skips PHP stubs.
- **Ruby SDKs**: community-only for most platforms.
- **Go SDKs**: partial; community-maintained.

PHP / Ruby / Go: port patterns from Node or Python templates. They're all just HTTP + HMAC-SHA256.

## See also

- `templates/capi-stubs/<platform>/<lang>.template` — drop-in starters.
- `references/setup/capi-stub.md` — install walkthrough.
- `references/platforms/<name>.md` — per-platform CAPI deep-dive.
