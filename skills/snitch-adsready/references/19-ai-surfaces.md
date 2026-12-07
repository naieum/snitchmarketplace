# 19 — AI surfaces (paid + feed-driven)

Read when a user wants to be shown, sold, or advertised on an AI assistant — ChatGPT, Google AI
Overviews / AI Mode, Microsoft Copilot, Perplexity — or when orders start arriving from an AI
agent. Status checked 2026-12-06; these surfaces change monthly, so re-check the cited page before
promising a client anything.

**Boundary.** This file covers what is *paid*, *feed-driven*, or *measured*: ad placements, the
feed attributes that switch on AI shopping and checkout, the crawlers those surfaces need, and how
their clicks and orders get recorded. Being cited or recommended for free — answer inclusion,
llms.txt, grounding opt-outs, agent-commerce *signals* on the page, whether a UCP profile exists at
all as an opportunity — belongs to the marketing audit: **call the Skill tool with
"snitch-marketing"**. When both apply, run both; don't grade the other skill's half.

## Surface map (December 2026)

| Surface | Status | What the site / feed must have | Crawlers | How conversions are measured |
|---|---|---|---|---|
| **ChatGPT ads** | Live, self-serve; Free and Go plans only | landing page reachable to `OAI-AdsBot` (robots **and** WAF); Pixel + Conversions API; product feed for product ads | `OAI-AdsBot` (required), `OAI-SearchBot` | OpenAI Pixel + Conversions API, `oppref` click id → `platforms/openai.md` |
| **ChatGPT shopping (organic product results)** | Live | product feed in OpenAI's product file schema (`is_eligible_search` on by default), or Shopify Catalog (automatic); public product pages and images | `OAI-SearchBot` (incl. image hosts) | referrer `chatgpt.com`; feed eligibility is organic → marketing for ranking |
| **ChatGPT agent buying (cloud browser, Wallet)** | Live — the agent buys on the merchant's **own** checkout; standalone Instant Checkout wound down 2026-03-24 | bot protection that lets verified ChatGPT browser traffic through (`Signature-Agent: "https://chatgpt.com"`, RFC 9421) | signed browser, not a crawler | the order lands on your checkout; label it server-side from `Signature-Agent`. Whether pixels and the CMP behave normally inside the agent's browser is not documented |
| **Google ads in AI Overviews / AI Mode** | Live; English in the US and select English-speaking markets, expanding | nothing new: existing Search, Shopping and Performance Max campaigns are eligible automatically; Shopping needs a Merchant Center feed | `AdsBot-Google(-Mobile)`, `Storebot-Google`, `Googlebot` | the normal Google tag / Data Manager uploads. No separate campaign, opt-out, or AI-surface reporting segment |
| **Google checkout via UCP (AI Mode, Direct Offers)** | Early access; US merchants first | Merchant Center in good standing; return policy and support contact; feed `native_commerce` (checkout eligibility), `consumer_notice` where regulated, variant grouping; public `/.well-known/ucp` profile; checkout API; Google Pay handler; order lifecycle webhooks | listings still need `Storebot-Google` / `Googlebot` | no documented Google Ads conversion path for UCP-native orders: record them server-side and tag the agent (`UCP-Agent` request header) |
| **Copilot ads** | Live; automatic, no opt-out, no Copilot-specific metrics | Microsoft Advertising campaigns; Search ads need a **logo extension** to serve in Copilot | `bingbot`, `AdIdxBot` | UET + `msclkid`, UET Conversions API → `platforms/microsoft.md` |
| **Copilot Checkout** | Live; US buyers, USD, English | Microsoft Merchant Center + a checkout-eligible feed (UCP), Shopify (auto-enrolled, opt-out), or a payment-provider route | `bingbot` | through the commerce / payment provider's order events, not UET |
| **Perplexity ads** | Discontinued (2026) — Skip with the reason | — | — | — |
| **Perplexity shopping / Instant Buy** | Live, US; payment-partner listings | merchant listings through Perplexity's payment partner | `PerplexityBot` (honors robots); `Perplexity-User` (user-triggered, may ignore robots) | payment-partner order records; referrer `perplexity.ai` |
| **Meta AI** | No ads inside Meta AI; since 2025-12-16 Meta AI chats inform Facebook / Instagram ad personalization | nothing new site-side: Meta Pixel + Conversions API | — | Meta Pixel + CAPI → `platforms/meta.md` |
| **Claude** | No ads (Anthropic, 2026-02-04) | — | — | Skip |

Gemini app: Google has not launched ads there — Skip. Apple has no AI-surface ads (Apple Maps ads
are not an AI surface → `platforms/apple.md`).

## OpenAI product feed (one schema, three switches)

OpenAI's product file schema serves discovery, ads and checkout; flags decide which:

| Flag | Default | Turns on |
|---|---|---|
| `is_eligible_search` | `true` | organic ChatGPT shopping results (`false` also disables checkout) |
| `is_ads_eligible` | off unless a feed-level default applies | product ads from the Ads feed (`api.ads.openai.com/v1/feeds`, uploaded by SFTP) |
| `is_eligible_checkout` | off | checkout, only for a separately enabled integration, with `seller_privacy_policy` and `seller_tos` |

Required fields include stable `item_id`, `title`, `url`, `image_url`, `price`, `availability`,
`target_countries` and `store_country`; the shared format currently represents US, CA and MX.
Allow `OAI-SearchBot` on the image host — a 403 there blocks feed processing. Shopify stores reach
ChatGPT through Shopify Catalog without a separate feed.

## Google UCP profile

`/.well-known/ucp` is a public JSON profile (no auth) carrying `ucp.version`, `ucp.services`,
`ucp.payment_handlers`, optional `capabilities` (e.g. `dev.ucp.shopping.checkout`), and signing
`keys[]`. The feed's `native_commerce` attribute group is overwritten on every upload — a feed
generator that omits it on a later run turns checkout off. Order created / shipped / delivered
events are mandatory once checkout is on. A bot challenge (403) on the profile is inconclusive,
not a missing profile.

## Checks this skill runs

Each is a Finding only with the quoted evidence; a surface the user isn't using is a Skip with
that reason.

| Check | Finding when | Pass when | Evidence to quote |
|---|---|---|---|
| AI ad crawler | a crawler a planned paid / feed surface needs is blocked by robots.txt (`OAI-AdsBot` for ChatGPT ads; `Storebot-Google` / `AdsBot-Google` for Google; `bingbot` / `AdIdxBot` for Microsoft) | every required agent is allowed (and the firewall question is recorded as unknown or confirmed) | `.robots.crawler_access["<agent>"]` + the robots.txt group |
| Training ≠ ads | never | — | report `GPTBot` / `Google-Extended` / `Applebot-Extended` status as policy only |
| UCP profile validity | checkout is enabled in the feed source (`native_commerce` / checkout flags) or claimed by the user, but `/.well-known/ucp` returns non-200 (other than a bot challenge), needs auth, or lacks `version`, `services` or `payment_handlers` | 200 JSON with the required members and a checkout capability | HTTP status + missing keys; feed generator `file:line` |
| Checkout prerequisites | a checkout flag is on but `seller_privacy_policy` / `seller_tos` (OpenAI), return policy / support contact (Google, Microsoft), or `consumer_notice` on regulated products is missing | all present | feed source `file:line` |
| Feed ↔ page parity | price or availability in the feed differs from the server-rendered page, or price exists only after client-side rendering (agents and crawlers read the served page) | they match in served HTML | both values + URL |
| Agent-order conversion | agent checkout is enabled (UCP order webhook, an agent-originated payment event, Copilot Checkout) but those orders are never recorded server-side as a conversion with a channel label | a server-side conversion with a source tag exists | handler `file:line` with no conversion emitted |
| Agent tagging | order code ignores `UCP-Agent`, `Signature-Agent`, or the payment provider's agent details | the order record carries the agent identity | header-handling `file:line` |
| Parameter survival | a redirect on the ad URL drops the query string (test with `?gclid=x&msclkid=x&oppref=x&utm_source=test`) | the final `Location` keeps them | the `curl -I` hop chain |
| Consent for agent-order uploads | hashed email/phone from an order placed inside an agent (no on-site banner shown) is uploaded to an ad platform with no recorded consent basis — an inference, Google's UCP FAQ says only that standard consent practices apply | a consent flag is stored per order and checked before upload | upload code `file:line` |
| Agent-browser blocking | middleware or WAF rules block by user-agent in a way that stops signed ChatGPT / Google agent traffic | a verified-agent allow rule exists | rule `file:line`; crawl mode → Skip (a signature can't be faked) |
| Copilot logo | Microsoft Search ads have no logo extension, so they can't serve in Copilot | logo extension present | API field, or Skip on `{locked:"microsoft-api"}` |

## Measuring AI-surface traffic

- **Click-outs**: referrer host (`chatgpt.com`, `perplexity.ai`, `copilot.microsoft.com`, `gemini.google.com`) plus the platform click id where one exists (`gclid`, `msclkid`, `oppref`). OpenAI's help no longer documents an automatic `utm_source=chatgpt.com`; don't depend on it.
- **Ads inside AI Overviews / AI Mode / Copilot**: reported inside each platform's normal totals — there is no AI-surface breakdown to audit.
- **Agent-placed orders**: there is no click and often no pixel fire you can rely on. The order record is the source of truth: tag it with the agent identity and send it to the ad platform server-side (Data Manager, UET Conversions API, OpenAI Conversions API) only with a consent basis.

## Cited URLs

- Ads in AI Overviews and AI Mode: <https://support.google.com/google-ads/answer/18826097>
- Google UCP merchant guide: <https://developers.google.com/merchant/ucp/guides/overview/merchant-center>
- Google checkout on Google (Merchant Center): <https://support.google.com/merchants/answer/16837055>
- UCP specification: <https://ucp.dev/latest/specification/overview/>
- OpenAI ads docs: <https://developers.openai.com/ads/llms.txt>
- OpenAI ads product feeds: <https://developers.openai.com/ads/product-feeds>
- OpenAI commerce docs (product file schema, agent access): <https://developers.openai.com/commerce/llms.txt>
- Shopping with ChatGPT: <https://help.openai.com/en/articles/11128490-shopping-with-chatgpt-search>
- OpenAI crawlers: <https://developers.openai.com/api/docs/bots>
- Microsoft agentic commerce / Copilot Checkout: <https://about.ads.microsoft.com/en/solutions/technology/agentic-commerce>
- Microsoft Clarity Brand Agents: <https://learn.microsoft.com/en-us/clarity/brand-agents>
- Perplexity crawlers: <https://docs.perplexity.ai/guides/bots>
- Claude stays ad-free: <https://www.anthropic.com/news/claude-is-a-space-to-think>
