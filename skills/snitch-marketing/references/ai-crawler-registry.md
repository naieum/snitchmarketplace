# AI crawler registry

The current set of AI crawler user-agents a 2026 site should account for in `robots.txt` (Cat 1)
and in the discoverability layer of AI-search citation (Cat 82), which also audits llms.txt. Where
`robots.txt` checks historically meant Googlebot/Bingbot, the AI-citation surface depends on a
separate, faster-moving fleet — and the directives that govern them are not interchangeable.
AI-*ad* crawlers (`OAI-AdsBot`) belong to the paid surface and are judged by snitch-adsready.

## When surfaced

Loaded when Cat 1 (robots.txt) parses user-agent groups, when Cat 82 layer 1 (discoverability)
checks AI-crawler access, or when Cat 82's Layer 1 checks whether the advisory file is even
reachable by the crawlers it targets.

## The registry

Roles, as each vendor's own crawler page states them (checked 2026-12-06). **Index** bots build
the corpus an assistant retrieves from at answer time; **user-triggered** fetchers read a page
because a person asked; **training** tokens govern model corpora only.

| User-agent | Owner | Role | Purpose | Honors `robots.txt` |
|---|---|---|---|---|
| `OAI-SearchBot` | OpenAI | index | ChatGPT search results | yes |
| `ChatGPT-User` | OpenAI | user-triggered | live fetch inside a conversation; not used for search inclusion | may not — vendor says rules "may not apply" |
| `GPTBot` | OpenAI | training | model-training collection | yes |
| `OAI-AdsBot` | OpenAI | ads | landing-page checks for ChatGPT ads | yes — required for ads; paid surface, route to snitch-adsready |
| `Claude-SearchBot` | Anthropic | index | Claude search results | yes |
| `Claude-User` | Anthropic | user-triggered | live fetch when Claude answers a question | yes — disabling it stops retrieval |
| `ClaudeBot` | Anthropic | training | model-training collection | yes |
| `anthropic-ai` / `Claude-Web` | Anthropic | legacy | tokens still seen in older files; harmless | — |
| `PerplexityBot` | Perplexity | index | Perplexity search results; not used for model training | yes |
| `Perplexity-User` | Perplexity | user-triggered | live fetch for a user's question | generally ignores it (vendor's words) |
| `Googlebot` | Google | index | Search, AI Overviews, AI Mode, and the grounding Gemini apps draw from | yes |
| `Google-Extended` | Google | control token (not a crawler) | training **and grounding in Gemini apps** and other non-Search Google products; does not affect Search, AI Overviews or AI Mode | yes |
| Google user-triggered fetchers (incl. `Google-Agent`) | Google | user-triggered | fetches a user or a browser agent asked for | generally ignore it (vendor's words) |
| `Google-CloudVertexBot` | Google | owner-requested | crawls a site owner asked for when building Vertex agents; does not affect Search | yes |
| `GoogleOther` | Google | research | non-Search crawls; affects no specific product | yes |
| `Bingbot` | Microsoft | index | Bing, Copilot and Microsoft 365 grounding | yes |
| `Applebot` | Apple | index | Spotlight, Siri, Safari, and live context for Apple Intelligence answers; follows Googlebot rules when not named | yes |
| `Applebot-Extended` | Apple | training | Apple foundation-model training opt-out; does not crawl, does not affect search | yes |
| `Meta-WebIndexer` | Meta | index | citations and links in Meta's AI products | yes |
| `Meta-ExternalFetcher` | Meta | user-triggered | fetches links at a user's request, incl. agent tasks | may bypass it (vendor's words) |
| `Meta-ExternalAgent` | Meta | training | AI / model crawl | yes |
| `Amzn-SearchBot` | Amazon | index | Alexa / Amazon web-search answers; not training | yes |
| `Amzn-User` | Amazon | user-triggered | live fetch on a user's behalf | "may not follow all" directives (vendor's words) |
| `Amazonbot` | Amazon | training / general | model and service crawl | yes |
| `MistralAI-Index` / `MistralAI-User` / `MistralAI-Training` | Mistral | index / user-triggered / training | Mistral's assistant search, live fetch, and training | check the vendor page before stating |
| `DuckAssistBot` | DuckDuckGo | index | DuckAssist answers; "not used in any way to train AI models" | yes |
| `CCBot` | Common Crawl | training | open corpus feeding many models | yes |
| `Bytespider` | ByteDance | training | training-data crawl | — |
| `Diffbot` | Diffbot | extraction | knowledge-graph extraction | — |
| `cohere-ai` | Cohere | training | model crawl | — |

The set evolves; treat this as the late-2026 baseline and quote the live `robots.txt` and the
vendor's current crawler page rather than asserting from memory. `FacebookBot` no longer appears
on Meta's crawler page; a rule naming it is inert, not a finding.

### The shared AI-training line

`User-Agent: __usage_ai-training` with `Disallow: /` states one training preference to every
participating vendor. Anthropic honors it since 2026-10-30; Microsoft from 2027-02-01; Google says
it aims to support it in 2027 and will read it as a `Google-Extended` disallow **when
`Google-Extended` is not named explicitly**. That last clause is the trap: a site that adds the
shared line to opt out of training also loses Gemini-app grounding unless it adds its own
`User-agent: Google-Extended` / `Allow: /` group. The line comes from an IETF Internet-Draft, not
a finished standard; report it as a stated preference, not a guarantee.

## Block ≠ harmless

Blocking is not a single decision. The consequences differ by crawler role:

- **Blocking an index bot** (`OAI-SearchBot`, `Claude-SearchBot`, `PerplexityBot`, `Googlebot`,
  `Bingbot`, `Applebot`, `Meta-WebIndexer`, `Amzn-SearchBot`, `DuckAssistBot`) removes the site
  from that assistant's answers — the corpus it retrieves from at answer time no longer has it.
- **`Google-Extended` is not training-only.** Disallowing it keeps content out of Gemini training
  *and* out of grounding in Gemini apps (Google: "Websites that specifically allow
  Google-Extended are eligible to appear in responses and receive clicks via grounding in Gemini
  Apps"). It does not touch Search, AI Overviews or AI Mode.
- **Blocking a training-only token** (`GPTBot`, `ClaudeBot`, `CCBot`, `Applebot-Extended`,
  `Meta-ExternalAgent`) keeps content out of future model corpora but does NOT stop citation
  today. Each vendor's tokens are independent: blocking a training bot does not block that
  vendor's index or user-triggered fetcher, and vice versa.
- **User-triggered fetchers split in two.** `Claude-User` is documented to honor `robots.txt`;
  blocking it stops Claude retrieving the page for a user. `ChatGPT-User`, `Perplexity-User`,
  `Meta-ExternalFetcher`, `Amzn-User` and Google's user-triggered fetchers are documented as
  possibly ignoring `robots.txt`, so a `Disallow` aimed at them states intent and may not take
  effect — and `ChatGPT-User` is not what decides ChatGPT search inclusion (`OAI-SearchBot` is).
  A WAF or edge rule, not `robots.txt`, is what actually stops these fetchers.

When auditing, name which role is blocked and the specific citation consequence — not just "AI
crawlers are blocked."

## Block ≠ chosen: the provenance check

Most AI-crawler blocking is inherited, not decided. An industry study of 140M websites found
~5.9% block GPTBot (the scale figure is the study's; each site's block is a hard fact from its
own `robots.txt`) — largely via template `robots.txt` files, stale configurations, and managed
platforms.

**Cloudflare-fronted sites need more than a `robots.txt` read.** Cloudflare's AI Crawler and
Agent access policies set Search, Agent and Training traffic separately (Block, Block on pages
with ads, Allow, and — Training only — a `robots.txt` Disallow). Blocks are enforced at the edge
and need not appear in `robots.txt` at all. Cloudflare applies Training actions to mixed-purpose
crawlers, and has named Googlebot, Applebot and Bingbot among them — so a "block AI training"
choice can take a site out of Google, Copilot and Siri. The Agent policy covers chat fetchers and
browser agents. Cloudflare has changed its defaults for new domains more than once; never assert
a default. A clean `robots.txt` proves nothing on a Cloudflare zone: ask for the policy screen or
the zone's AI crawl data.

Before treating a block as "intentional opt-out" (Cat 82's NOT-a-Problem carve-out), verify
provenance: is the site on Cloudflare or another platform known to inject these rules? Was the
directive present before the platform migration? Ask the user whether the block was deliberate. A
default-on platform block is a finding; a documented human choice is strategy.

## Behavioral diagnostic: observed bot activity

Beyond the permission check, *observed* bot behavior in server logs (or any bot-analytics layer)
is a diagnostic — AI bots visit pages far more often than humans, and the traffic patterns
answer questions robots.txt can't:

1. Segment bot hits by the role column above (index, user-triggered, training).
2. Rank pages by **index-bot and user-triggered-fetcher** hit frequency (`OAI-SearchBot`,
   `ChatGPT-User`, `PerplexityBot`, `Perplexity-User`, `Claude-User`, etc.) — pages repeatedly
   fetched by them are likely being used as answer sources right now; that ranked list is a
   citation-candidate list.
3. Diff against the sitemap's priority pages — priority pages the index bots **never** visit
   have a discoverability problem (internal linking / site structure), a Cat 82 Layer 1 finding.

This is log evidence, so it needs logs: skip the diagnostic (with reason) when neither server
logs nor a bot-analytics source is available; never infer bot behavior.

## Forbidden claims

- "AI crawlers are probably blocked." Fetch/quote the `robots.txt` and name the exact user-agent
  group and directive.
- "Blocking GPTBot removes the site from ChatGPT answers." Distinguish the training bot from
  `OAI-SearchBot`; quote which one the rule targets.
- "Blocking `ChatGPT-User` / `Perplexity-User` in `robots.txt` removes the site." Their vendors say
  these fetchers may ignore `robots.txt`; quote the vendor page and judge the index bot instead.
- "`Google-Extended` is a training-only opt-out." It also governs Gemini-app grounding.
- "The site chose to opt out of AI crawling." Run the provenance check first; platform-injected
  defaults are not a choice.

---

*Crawler set compiled from a handful of open-source AI-search rule sets plus the operators'
current published crawler docs, which are the authority:
https://developers.openai.com/api/docs/bots, https://docs.perplexity.ai/guides/bots,
https://developers.google.com/crawling/docs/google-extended,
https://developers.google.com/crawling/docs/crawlers-fetchers/google-user-triggered-fetchers,
https://developers.facebook.com/docs/sharing/webmasters/web-crawlers,
https://developer.amazon.com/amazonbot, https://support.apple.com/en-us/119829,
https://docs.mistral.ai/robots/,
https://developers.cloudflare.com/bots/additional-configurations/block-ai-bots/. Internal
reference only; not surfaced in reports.*
