# 08 — ads.txt + app-ads.txt

Read when auditing publisher-side monetization or troubleshooting reduced programmatic fill rate.

## Who needs ads.txt

**Publishers** (sites monetizing by showing ads): blogs, news, content portals running AdSense + display partners.

**Advertisers** (sites buying ads to acquire users) do NOT need ads.txt — common audit mistake. Mark N/A, not FAIL.

## Why it matters

Without ads.txt, many programmatic buyers treat the inventory as unauthorized and skip it. Nothing in the file is signed: the IAB Tech Lab spec's trust model is that only the domain owner can publish `/ads.txt`, so buyers check the seller is listed in a file only the owner could post, then cross-check the seller against the exchange's `sellers.json`.

## Format

Plain text at `/ads.txt` (apex domain root, HTTPS, content-type text/plain).

```
<domain of seller>, <publisher account ID>, <DIRECT|RESELLER>, <TAG-ID>
```

Example:

```
google.com, pub-1234567890123456, DIRECT, f08c47fec0942fa0
rubiconproject.com, 12345, RESELLER, 0bfd66d529a55807
```

- `DIRECT` — direct contractual relationship with seller.
- `RESELLER` — third-party network authorized to sell on your behalf.
- Field 4 is optional: a 16-character TAG certification ID for the advertising system (e.g. `f08c47fec0942fa0`). The spec says it may be deprecated and is superseded by the identifiers object in `sellers.json`.

Comments start with `#`. Empty lines OK.

## ads.txt v1.1 records

```
contact=ads@example.com
ownerdomain=example.com
managerdomain=saleshouse.example
subdomain=shop.example.com
```

- `ownerdomain` — the business domain that owns the site, as a registrable domain (public suffix + 1). Recommended in every file; it should equal the `sellers.domain` in this publisher's `sellers.json` entries.
- `managerdomain` — only when a primary or exclusive monetization partner (a sales house) manages the inventory, globally or per country. It is the partner's domain, never your own. Omit it otherwise.
- `subdomain=` — declares a subdomain that posts its own ads.txt. Crawlers only fetch subdomain files the root lists.
- `inventorypartnerdomain` — CTV / app inventory shared with a partner; not used on a plain website.

## Per-platform publisher entries

`templates/ads-txt-entries.template.txt` covers:

| Platform | Line shape | Notes |
|---|---|---|
| Google AdSense / AdX | `google.com, pub-XXX, DIRECT, f08c47fec0942fa0` | Most common entry |
| Meta Audience Network | `facebook.com, XXX, RESELLER, c3e20eee3f780d68` | **app-ads.txt** — Meta documents this line for app-ads.txt; Audience Network is an in-app network, so a website's ads.txt doesn't need it |
| Microsoft / Xandr sell-side | `appnexus.com, <member ID>, DIRECT\|RESELLER, f5ab79cb980f11d1` | issued by the Xandr / Microsoft Invest seat |
| Amazon Publisher Services | `aps.amazon.com, XXX, DIRECT` | TAM / UAM users |
| Common SSPs (Rubicon, PubMatic, OpenX, AppNexus, Index Exchange) | per SSP | Each issues a pub ID |

LinkedIn, TikTok, Pinterest, Reddit, Snapchat, X, Apple Ads and ChatGPT ads are buy-side for a website — no ads.txt entries needed. TikTok's app ad network (Pangle) uses `pangleglobal.com, <id>, DIRECT` in **app-ads.txt**.

## app-ads.txt (mobile in-app)

Same format, different file: `/app-ads.txt`. Required for monetizing in-app inventory through AdMob, Audience Network, Unity Ads, Vungle, AppLovin. iOS apps reference the developer's website for the canonical path.

## Validation

| Tool | What it checks |
|---|---|
| IAB Tech Lab ads.txt crawler / parser (open source) | spec compliance |
| the exchange's `/sellers.json` | seller ID and `sellers.domain` match |
| AdSense / Ad Manager → Ads.txt → Status | Google's view |

## Common mistakes

1. Wrong path. Must be apex (`example.com/ads.txt`).
2. Wrong TAG-ID. When present, the 16-char hex must match the advertising system's certification ID exactly; when unsure, omit the optional field rather than guess.
3. Missing newline at EOF. Some parsers truncate the last line.
4. Mixing `DIRECT` and `RESELLER` for same seller. Only one or the other.
5. Adding lines for SSPs you don't actually monetize through.
6. Subdomain handling. The root file governs a subdomain unless the root lists `subdomain=sub.example.com`; a subdomain's own ads.txt is ignored by crawlers until the root declares it.
7. `managerdomain` set to your own domain. It names a sales house, not the owner.
8. Seller IDs that don't appear in the exchange's `sellers.json`, or `ownerdomain` that differs from `sellers.domain` there.
9. A redirect chain. The spec allows a single redirect to a third-party host; a second hop is an error.

## When you DON'T need ads.txt

- Pure advertiser sites (e-commerce, SaaS marketing pages, lead-gen).
- No programmatic monetization.
- Subdomains that don't serve ads.

Mark `ads-txt` as ⚪ SKIP with the reason ("advertiser, not publisher") — not 🔴 FAIL.

## See also

- `references/setup/ads-txt.md` — walkthrough.
- `templates/ads-txt-entries.template.txt` — annotated starter.
- IAB spec: https://iabtechlab.com/ads-txt/
- ads.txt v1.1 text: https://github.com/InteractiveAdvertisingBureau/Supply-Chain-Validation/blob/main/ads.txt%20v1.1.md
- Google on subdomains: https://support.google.com/adsense/answer/9785052
