# 10 — Capability matrix

Per platform: which features are free vs paid vs require API access. Use to set expectations before recommending a fix.

The matrix covers the **eleven tool-backed platforms** — the ones with a `state platform <name>`
read, a pixel snippet, a CAPI stub, and a `references/platforms/<name>.md` file. Paid and
feed-driven AI surfaces that ride on these accounts (ads in AI Overviews / AI Mode, Copilot,
ChatGPT shopping feeds, agentic checkout) are in `19-ai-surfaces.md`.

## Matrix

| Feature | Google | Meta | Microsoft | LinkedIn | TikTok | X | Pinterest | Reddit | Snapchat | Apple | OpenAI |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Pixel install (client) | free | free | free | free | free | free | free | free | free | n/a (iOS only) | free (`oaiq`) |
| CAPI / server-side | free (Data Manager API for offline) | free | free (UET Conversions API + offline import) | free | free | free | free | free (v3) | free | n/a (AdAttributionKit / SKAdNetwork postbacks) | free |
| Consent call | `gtag consent` (Consent Mode v2) | `fbq consent revoke/grant` | `uetq consent` (`ad_storage`; required EEA/UK/CH) | none — gate the load | `holdConsent` / `grantConsent` / `revokeConsent` | none — gate the load | `pintrk('setconsent')` | none — gate the load (LDU flags) | none — gate the load | OS handles (ATT) | `oaiq consent` (defaults **true**) |
| Tag Manager | free (GTM) | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a |
| Server-side tag manager | free + hosting; Google tag gateway | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a |
| Marketing API access | free; access level set on the Cloud project (no developer token since 2026-09-09) | requires app review | free w/ developer token | requires partner approval | free | per-app Ads API access (Conversion Only / Standard) | free | free | free | API user invited in Apple Ads (Platform API) | Advertiser API key (self-serve) |
| Audience uploads | free | free | free | free | free | free | free | free | free | n/a | Custom Audiences |
| Customer match (PII) | yes (Customer Match) | yes (Custom Audience) | yes | yes (Matched) | yes | yes (Tailored) | n/a | yes | n/a | n/a | yes (customer lists) |
| Lookalike / similar | yes | yes | yes | yes | yes | yes | yes (Actalike) | yes | yes (Lookalike) | n/a | not documented |
| Video ads | yes (YouTube) | yes (FB+IG) | n/a | yes | yes | yes | yes | yes | yes | n/a | not documented |
| Lead form ads | yes | yes (FB Lead Ads) | yes | yes (Lead Gen) | yes | yes | yes (some) | yes | yes | n/a | n/a |
| Catalog / product feed | Merchant Center (Merchant API; Content API sunset 2026-08-18) | Catalog | Microsoft Merchant Center | n/a | Catalog | n/a | Catalog | n/a | Catalog | App Store | Product feeds |
| iOS ATT integration | yes | yes (ATT-aware) | yes | yes | yes | yes | yes | yes | yes | OS-native | n/a |
| SKAdNetwork postbacks | n/a (web) | yes | yes | yes | yes | yes | yes | yes | yes | OS-native | n/a |
| AdAttributionKit (17.4+) | yes | yes | yes | yes | yes | yes | yes | yes | yes | OS-native | n/a |

Legend: free = no cost; yes = supported; n/a = not applicable; "none — gate the load" = no
documented runtime consent call, so the CMP must keep the script from loading until consent;
"not documented" = no official page found (checked 2026-12-06).

## What's NOT supported anywhere

- **An MCP dependency.** X ships a first-party Ads MCP (`https://ads-api.x.com/mcp`); the skill doesn't use it — every platform call is plain curl, so it runs anywhere bash, curl and jq do.
- **Live editing of a campaign via this skill.** This skill audits + reports + sets up tracking. Use platform UI or native CLI for campaign mutations.
- **Cross-platform attribution that beats each platform's own.** Each platform uses its own click-to-conversion model. Closest: GA4 + BigQuery export joined to your order DB.

## When to surface ⚪ SKIP

- Platform legitimately doesn't support the feature.
- User's vertical doesn't need it (a SaaS with no catalog needs no Product feed markup; an iOS-only app needs no ads.txt).
- API access requires partner approval the user can't easily get (LinkedIn, Apple, X).
- The user doesn't advertise on the platform at all — an unused platform is a Skip, never a missing feature.

A Skip is a real outcome and carries its reason plus what would unblock it. Don't manufacture
work, and don't hide a check you didn't run.

## See also

- `references/platforms/<name>.md` — feature deep-dives.
- `01-auth-and-tokens.md` — auth shapes and the per-platform API-versioning table.
