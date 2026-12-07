# 17 — Ad and AI crawler access

Read when auditing readiness for ChatGPT ads, Google Shopping / AI Mode, or Copilot, or when a
robots rule (or a firewall) is about to decide whether an ad platform can fetch the landing page.

Ad platforms fetch landing pages to review ads, read offers, and build product listings. A blocked
ad crawler means disapproved ads or empty listings, whatever the pixel says. The `state site <url>
robots` slice reports per-agent verdicts under `crawler_access`; it reads robots.txt only — CDN,
WAF and bot-protection rules are invisible to it, so a clean robots.txt never proves access.

Everything organic and AI-search-shaped — whether an assistant cites the page, llms.txt, schema as
a citation play, grounding opt-outs (Google-Extended for Gemini, Bing's AI-grounding directive),
Search Console's AI-features control, brand answer coverage — is evidenced against search and
belongs to the marketing audit: **call the Skill tool with "snitch-marketing"**.

## Agents that matter for paid and feed surfaces

| User-agent | Surface | robots.txt behavior | Blocking it costs |
|---|---|---|---|
| `AdsBot-Google`, `AdsBot-Google-Mobile` | Google Ads landing-page review (incl. ads in AI Overviews / AI Mode) | **ignore the `*` group** — only a rule naming them blocks them | ad disapprovals, landing-page experience |
| `Storebot-Google` | Shopping / Merchant Center product crawl | may ignore the `*` group (Google special-case crawler) — name it to block it | listings drop or go stale |
| `Googlebot` | Search, AI Overviews, AI Mode, free listings | honored | organic + Shopping surfaces (marketing's call) |
| `AdIdxBot` | Microsoft Ads landing-page quality | honored | ad quality |
| `bingbot` | Bing, Copilot grounding, Bing Shopping | a group naming bingbot overrides `*` | Copilot + Bing presence |
| `facebookexternalhit` | Meta ad / link previews and review | honored | ad review, previews |
| `OAI-AdsBot` | ChatGPT ads — validates submitted landing pages and reads them for relevance | OpenAI: **"You must allow OAI-AdsBot"**; robots.txt alone may not be enough | ads fail review or need resubmitting |
| `OAI-SearchBot` | ChatGPT search and product discovery (incl. product-feed image URLs) | honored; ~24 h to take effect | ChatGPT answers and shopping results |
| `Applebot` | Siri, Spotlight, Apple Maps web enrichment | honored (follows Googlebot rules when unnamed) | Maps / Siri presence |
| `PerplexityBot` | Perplexity search and shopping | honored | Perplexity results |

User-triggered fetchers — `ChatGPT-User`, `Perplexity-User`, `Google-Agent` — fetch on a person's
request and their vendors say robots.txt **may not apply**. A Disallow aimed at them states intent
but may not stop them; report it as information, never as a readiness Finding.

Signed agent browsers (ChatGPT's cloud browser, verified with `Signature-Agent:
"https://chatgpt.com"` per RFC 9421) are not crawlers: they buy on the merchant's own checkout on
a user's behalf. Bot protection that challenges them breaks the purchase — `19-ai-surfaces.md`.

## Training controls are never an ads Finding

| Token | What it controls |
|---|---|
| `GPTBot` | OpenAI model training only — no effect on ChatGPT search, shopping or ads |
| `Google-Extended` | Gemini training **and** grounding in Gemini apps; no effect on Search, AI Overviews, AI Mode or Google Ads |
| `Applebot-Extended` | Apple model training only |
| `Meta-ExternalAgent`, `Bytespider`, `CCBot`, `__usage_ai-training` | training |

Teams routinely block OpenAI's agents in one gesture believing they are opting out of training.
Report each agent separately and let the user make separate decisions. Nothing here is a
recommendation to open the site to training crawlers — `fix robots` never proposes overriding a
training opt-out. Google-Extended's Gemini-grounding side is an organic question for the
marketing audit.

```
# robots.txt — ad review + ChatGPT discovery allowed, training opted out
User-agent: OAI-AdsBot
Allow: /

User-agent: OAI-SearchBot
Allow: /

User-agent: GPTBot
Disallow: /   # training opt-out only: a policy call, never a readiness finding
```

## Audit signals

- `crawler_access` verdict per agent from `state site <url> robots`, quoted with the robots.txt
  group that produced it. `blocked-by-default` means the `*` group blocks an agent that has no
  group of its own; AdsBot-Google is never `blocked-by-default`.
- Firewall / CDN / bot-protection posture for the ad crawlers: not visible in a crawl. Ask for the
  bot-management screen (Cloudflare's AI Crawler and Agent policies can block at the edge without
  touching robots.txt) or check the OpenAI IP lists (<https://openai.com/adsbot.json>,
  <https://openai.com/searchbot.json>). Mark it unknown, not Pass.
- The exact ad URL, not the homepage: follow every redirect hop (including tracking-link hosts and
  subdomains) and check each host's robots.txt. A working homepage proves nothing about the ad link.
- `<meta name="robots">` / `X-Robots-Tag` on landing pages — a `noindex` there removes the page from
  search and discovery even with robots.txt wide open.
- Whether the landing page renders its offer server-side. Crawlers read what they fetch; an offer
  that exists only after client-side hydration may not be in it.

## What this file deliberately does not claim

No provider publishes how its answers or sponsored slots are ranked. This skill does not tell a
user that a schema type, an llms.txt file, or a content format raises their odds of being cited or
shown. Access is checkable; ranking inside an assistant is not.

## See also

- `references/platforms/openai.md` — ChatGPT ads: Pixel, Conversions API, Advertiser API.
- `19-ai-surfaces.md` — every paid and feed-driven AI surface and how its conversions are measured.
- `references/setup/robots.md` — the ad-crawler rules and the `fix robots` behavior.
- OpenAI crawlers: <https://developers.openai.com/api/docs/bots>
- Google special-case crawlers (AdsBot ignores `*`): <https://developers.google.com/search/docs/crawling-indexing/google-special-case-crawlers>
