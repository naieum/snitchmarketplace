# Setup — ads.txt

Walkthrough for `setup ads-txt`. Only relevant if user is a publisher (monetizes by showing ads). Advertisers don't need ads.txt — surface as N/A.

## Pre-checks

1. **Confirm user is a publisher.** "Do you run ads to make money on this site, or buy ads to acquire users?" If buying, mark N/A and stop.
2. **Run `bash ads-ready.sh state site <url> ads-txt`.** Reports current `/ads.txt` presence + line count.
3. **Identify SSPs running inventory.** Common: Google AdSense / Ad Manager, Amazon Publisher Services, Meta Audience Network, reseller SSPs (Rubicon, PubMatic, OpenX, Index Exchange).

## Steps

### 1. Get publisher IDs from each SSP (manual / external-tool)

| SSP | Where to find publisher ID |
|---|---|
| Google AdSense | https://www.google.com/adsense/ → Account info → Publisher ID (`pub-XXX`) |
| Google Ad Manager | https://admanager.google.com/ → Admin → Network settings |
| Amazon Publisher Services | TAM / UAM dashboard |
| Meta Audience Network | https://business.facebook.com → Monetization Manager |
| Microsoft Audience Network | https://about.ads.microsoft.com/audience |
| Rubicon Project | Magnite Streaming dashboard |
| PubMatic | PubMatic dashboard |
| OpenX | OpenX dashboard |
| Index Exchange | IX dashboard |
| AppNexus / Xandr | Xandr Curate / Microsoft Curate |

### 2. Apply the merged ads.txt (auto)

```bash
bash ads-ready.sh fix ads-txt
```

The apply step:
- Reads `templates/ads-txt-entries.template.txt`.
- Substitutes `{{PUB_ID}}` placeholders with provided IDs (or leaves as templates).
- Detects existing `/ads.txt` and merges entries — never overwrites with fewer lines.
- Emits `=== FILE/DIFF/CONTENT ===` targeting `public/ads.txt` (or stack-specific path).

### 3. Deploy `/ads.txt` at the apex root (manual)

File MUST be at apex domain, HTTPS, content-type text/plain.

| Stack | Where |
|---|---|
| Next.js / Astro / Nuxt / Remix / Vite SPA | `public/ads.txt` |
| SvelteKit | `static/ads.txt` |
| WordPress | the web root (same folder as `wp-config.php`), or a plugin that serves `/ads.txt` |
| Shopify | no native ads.txt setting: upload via Content → Files, then add a URL redirect from `/ads.txt` to the file (the spec allows one redirect hop) |
| Cloudflare Pages | repo root or `public/ads.txt` |
| Webflow | no native ads.txt field: host the file elsewhere and add a 301 redirect from `/ads.txt` (one hop only) |

Critical: `https://example.com/ads.txt`, NOT a subdirectory. The root file governs subdomains unless it lists `subdomain=sub.example.com`, and a subdomain's own file is only crawled once the root declares it.

### 4. Validate (external-tool)

| Tool | URL |
|---|---|
| IAB Tech Lab spec + open-source crawler | https://iabtechlab.com/ads-txt/ |
| each exchange's `sellers.json` | seller ID and `sellers.domain` match `ownerdomain` |
| AdSense → Sites → Ads.txt status | inside AdSense (24h delay) |

### 5. If user has a mobile app, ALSO add `/app-ads.txt` (manual)

Same format, different file. Required for monetizing in-app inventory through AdMob, Audience Network, Pangle, AppLovin. Place at `https://example.com/app-ads.txt`. iOS + Android app metadata references the developer's website for canonical path.

### 6. Re-run state site (auto)

```bash
bash ads-ready.sh state site <url> ads-txt
```

Digest should now report `present: true` + expected line count.

## Common mistakes

`08-ads-txt.md` carries the mistake list — one copy, read it there before you write the file.

## When NOT to run this setup

- User is an advertiser (buys ads).
- No programmatic monetization.
- Hosting platform that doesn't allow root-level static file (rare).

Mark `ads-txt` as ⚪ SKIP with the reason ("advertiser, not publisher").

## See also

- `08-ads-txt.md` — full reference.
- `templates/ads-txt-entries.template.txt` — annotated starter.
- IAB spec: https://iabtechlab.com/ads-txt/
