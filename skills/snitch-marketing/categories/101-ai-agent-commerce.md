## CATEGORY 101: AI-agent commerce signals

A growing share of commerce is initiated by an AI agent acting on a user's behalf: assistant shopping modes, browser-operating agents, answer engines with buy intents, and tool-using research agents. The specific product names move fast — check what the assistants ship today rather than quoting this list. These agents read your product page, evaluate whether your product matches the user's stated need, and either recommend it or click through to it. The signals that matter to a human shopper (hero image, brand voice, mood video) matter less to an agent; the signals that matter to an agent are extractable structured data, machine-checkable trust signals, and unambiguous transactional metadata.

Brands optimized for human-only shoppers will be passed over by agent intermediation. This category audits the organic, on-site side; paid placements in AI assistants and the product feeds an advertiser submits for AI checkout belong to snitch-adsready. This now extends past extraction into protocol-level checkout. The Universal Commerce Protocol (UCP) is the open agent-transaction standard this category audits against: it gives agents a discoverable `/.well-known/ucp` endpoint covering discovery → cart → checkout. Hosted commerce platforms separately syndicate their native structured product fields into AI shopping surfaces — on Shopify, agentic storefronts are active by default for eligible stores and the platform serves the store's `/.well-known/ucp` profile itself. The standard, its endpoint path, its participating platforms and its backers are all still moving — read the specification's own site for the current shape before auditing against it, and quote the endpoint the site actually serves rather than the one named here. This category audits the agent-readiness of commerce surfaces.

### Pre-flight: relevance check

Skip with reason `not applicable` if the site is not selling anything (no e-commerce, no SaaS subscription, no paid digital good, no service booking). Required everywhere else, even for low-volume brands: agent intermediation is asymmetric (small brands gain disproportionately when their product matches a niche query).

### The framework: 7 signal classes

| Signal class | What the agent extracts | Failure looks like |
|---|---|---|
| **1. Product identity** | Name, brand, category, model number, GTIN/SKU | Name only; no GTIN; no canonical category |
| **2. Price + availability** | Current price, currency, in-stock status, fulfillment time | Price as image; "Contact for quote"; stale availability |
| **3. Trust + return policy** | Return window, refund process, satisfaction guarantee, vendor reputation signal | Buried in footer; vague terms; no machine-readable policy |
| **4. Specifications** | Dimensions, materials, compatibility, requirements, technical specs | Specs in PDF; specs in marketing copy; specs in screenshots only |
| **5. Order completion** | One-click checkout-able URL, deep link to add-to-cart, structured offer | Multi-step checkout requiring login; deep link unavailable |
| **6. Protocol participation** | UCP discovery profile, agentic sales channels, platform catalog syndication of structured attributes | Store ineligible for the platform's AI catalog; AI channels switched off; attributes locked in free-text description HTML |
| **7. Agent access + operability** | Whether a signed agent gets through the firewall, and whether a browser agent can operate the page | Bot protection challenging signed AI-agent traffic; controls hidden under overlays or built from non-semantic `div`s |

### Evidence required (do not skip)

**Source mode, required tool calls:**

1. Identify product / SKU / service pages. `Grep` for Product, SoftwareApplication and Offer schema. Quote.
2. **Field-level validation of those types is Cat 32's job, not this category's.** Whether `name`, `brand`, `gtin`/`mpn`/`sku`, `offers`, `hasMerchantReturnPolicy` and `shippingDetails` are present and well-formed is scored against the Product row of `references/standards-table.md` and reported under Cat 32; do not re-report the same missing property here. This category starts where that ends: given whatever schema exists, can an agent qualify and buy the product?
3. Check whether prices are text (extractable) vs image (not extractable).
4. Check for deep-link / one-click-buy URL patterns: `/buy/[sku]`, `/cart/add?sku=...`, `/checkout?sku=...`.
5. On a detected hosted commerce platform (Shopify and similar — see `references/framework-recipes.md`): check whether product attributes beyond title/price (materials, dimensions, compatibility, care, certifications) live in the platform's native structured fields (Shopify metafields / metaobjects) or only as prose inside the description HTML / hardcoded theme templates. Platform structured fields syndicate through the platform catalog to AI channels; prose and theme Liquid do not. Quote a spec-like fact that exists only as prose.

**Crawl mode, required tool calls:**

1. `Fetch` 3-5 product pages. Find JSON-LD blocks. Parse.
2. Quote each product's structured data + visible price.
3. Test a representative agent query in ChatGPT / Claude / Perplexity ("buy [thing fitting your category] under $X with free returns"). Note whether your product is mentioned and how.
4. Check whether the page renders price + availability server-side. Google documents JavaScript rendering; the other vendors' crawler pages say nothing, and third-party analyses report raw-HTML fetching — treat JS-populated prices as invisible to them.
5. `Fetch` `{origin}/.well-known/ucp`. Quote the HTTP status and, if 200, the profile's `version` and advertised capabilities. A 403 or a "verifying your connection" page is a bot challenge — **inconclusive**, never a 404. On Shopify the platform publishes the profile itself, so the protocol question there is eligibility and channel settings (owner-confirmed: Sales channels > Agentic, and the Shopify Catalog eligibility status with any Ineligible reason quoted), not the endpoint. On a custom-built store, absence is an opportunity note, not a failure.
6. **Agent access.** Ask for, or read in source, the bot-management / WAF rules. Signed agent traffic to look for: ChatGPT's agent signs requests with Web Bot Auth (`Signature-Agent: "https://chatgpt.com"`, keys at `https://chatgpt.com/.well-known/http-message-signatures-directory`); Google-Agent is experimenting with Web Bot Auth; Cloudflare groups these under its Agent / Personal Agents policy.
7. **Operability.** On the product page and cart, check that actions are real `<button>` / `<a>` elements (or carry `role` + `tabindex`), form fields have `<label for>`, and no transparent overlay covers a control. Cross-reference snitch-ada for the accessibility tree itself.

### Forbidden claims

- "Agents probably can't extract this." Show the missing structured field or the JS-rendering dependency.
- "Price may be in an image." Quote the visible page; identify whether price is text or image asset.
- "Return policy may be unclear." Quote the visible policy.

### Detection

Product / checkout surface read scored against the signal classes above, from the schema and page text an agent would actually see.

### What to Search For

- Product / SoftwareApplication / Offer schema present at all (its field completeness is Cat 32's row, reported there)
- `availability` claiming a stock state the visible page contradicts
- Server-side rendered price + availability
- Deep-link checkout URLs
- `/.well-known/ucp` discovery endpoint (agentic checkout participation)
- Platform-native structured attributes (Shopify metafields / metaobjects) vs prose-only specs
- AI sales-channel enablement and platform catalog eligibility (Shopify Catalog → ChatGPT, Google AI Mode and Gemini, Microsoft Copilot, Meta). ChatGPT product results are organic, not ads; Shopify catalogs reach ChatGPT automatically, and other merchants can apply for a direct product feed — feed setup belongs to snitch-adsready.
- Bot protection rules that challenge signed AI-agent traffic
- Browser-agent operability: semantic controls, labelled fields, no overlays; WebMCP tools as an emerging, still-changing option

### Actually Hurts the Marketing Surface

- **Price as image / canvas / SVG** (agent can't read it; OCR is unreliable).
  Evidence required: visible price element + image source.
- **Price + availability rendered post-hydration only** (the agent sees an empty placeholder).
  Evidence required: `curl` of page returns shell HTML; price absent until JS executes.
- **`availability` stale** (page says "in stock" but the product hasn't been in stock for weeks).
  Evidence required: schema availability + visible stockout indicator.
- **No deep-link / one-click-buy URL** (the agent can hand the user a product page but not a direct add-to-cart link).
  Evidence required: missing deep-link pattern.
- **Specifications in PDFs / images instead of structured text on the page** (agents can't extract specs from PDFs reliably).
  Evidence required: page links to spec PDF; no inline structured spec table.
- **Agent test query returns competitor products, not yours** (cross-reference Cat 82, same problem, commerce-flavored).
  Evidence required: agent query response quoted with competitor names.
- **Hosted store left out of the platform's AI channels** (agents can discover and buy competitors' products through the platform catalog while this store is invisible there): the store is ineligible for Shopify Catalog (Ineligible reason, or missing Terms of service, Privacy policy, or Return and refund policy), or the merchant switched agentic storefronts / AI channels off.
  Evidence required: platform detected (generator tag / theme assets / admin confirmation) + the owner's Sales channels > Agentic screen or the quoted Ineligible reason. A `/.well-known/ucp` 403 challenge is not evidence either way.
- **Bot protection blocks or challenges signed AI-agent traffic** (a person asks an assistant to buy, and the firewall stops the agent at checkout).
  Evidence required: the WAF / bot rule or policy screen, or a response showing the challenge to a request carrying a documented agent signature.
- **Browser agent can't operate the purchase path** (an "Add to cart" built from a clickable `div` with no role, an unlabelled quantity field, a transparent overlay over the buy button).
  Evidence required: the element markup quoted + what an agent reading the accessibility tree would see.
- **Product attributes trapped in free-text description HTML or theme code instead of platform structured fields** (metafield-shaped data syndicates through the platform catalog to AI channels and expands which agent queries the product matches; the same facts as prose reach only page-crawling agents).
  Evidence required: spec-like facts quoted from description prose / theme template + absent or empty platform structured fields for those attributes.

### NOT a Problem

- Custom / made-to-order products without availability (configurator product lines), `availability: "MadeToOrder"` is correct.
- B2B service business with no SKU-shaped product, Cat 101 partially applies; focus on lead-form schema instead.
- Brand explicitly opting out of agent intermediation (rare, intentional), flag the choice but don't treat as failure.
- Custom-built store with no `/.well-known/ucp` endpoint, UCP outside the hosted platforms is still an emerging build, not a toggle; note it as an opportunity, never tag it Critical.
- `/.well-known/ucp` answering a crawl with a 403 / bot challenge — inconclusive, not a missing profile.
- A Shopify store on the Agentic plan with agentic checkout off — that is the plan's default; confirm with the owner whether they want it on before reporting anything.
- No WebMCP tools — the standard is still in development; an opportunity note at most.

### Context Check

1. Are products SKU-shaped (physical goods, software licenses, ticketed events)? If yes, full Cat 101 applies.
2. Is structured data complete enough for an agent to make a recommendation without visiting the page? (The property-by-property answer comes from Cat 32; what this category asks is whether the gaps it found leave an agent unable to qualify the product.)
3. Is the price + availability extractable from the SSR HTML, not just post-hydration?
4. Is there a one-click deep-link the agent can hand to the user?
5. Has the team tested agent queries in ChatGPT / Claude / Perplexity for their category?
6. Is the store on a platform where AI channels are on by default for eligible stores (Shopify) versus a build (custom stack)? On the platform, the question is eligibility and settings; on a custom stack, protocol absence is an opportunity note.
7. Does the firewall let signed AI agents through, and can a browser agent operate the cart?

### Reference

Schema.org Offer: https://schema.org/Offer

Google's Merchant Listings + Product structured data: https://developers.google.com/search/docs/appearance/structured-data/product

Universal Commerce Protocol specification (`/.well-known/ucp` discovery, date-based versions): https://ucp.dev/latest/specification/overview/

Universal Commerce Protocol (Shopify engineering): https://shopify.engineering/ucp

Shopify agentic storefronts (defaults, eligibility): https://help.shopify.com/en/manual/online-sales-channels/agentic-storefronts

OpenAI commerce docs, incl. agent access through firewalls: https://developers.openai.com/commerce

Shopping with ChatGPT search (product results are not ads; direct feeds): https://help.openai.com/en/articles/11128490-shopping-with-chatgpt-search

Agent-friendly site UX (semantic controls, no overlays, WebMCP): https://web.dev/articles/ai-agent-site-ux

Shopify agentic-commerce developer platform (Spring '26): https://www.shopify.com/news/spring-26-edition-dev

**Severity tagging:**
- Price as image → Critical.
- Price/availability post-hydration only → Critical.
- Stale `availability` → High.
- No deep-link checkout URL → Medium.
- Specs in PDF only → Medium.
- Agent test surfaces competitors only → Critical.
- Hosted store ineligible for the platform's AI catalog, or AI channels switched off without a documented choice → High.
- Bot protection blocking signed AI-agent traffic on a store → High.
- Purchase path a browser agent can't operate → Medium.
- Structured attributes only in prose or theme code (no platform fields) → Medium.
- Custom stack without UCP → Low (opportunity note).

**Fix voice:** `solutions-architect` (primary) | `indie-commerce-founder` (backup).

Read `souls/solutions-architect.json` before writing the Fix.

Worked fix example:

> Treat the product page as two surfaces: a human surface and an agent surface. They share the same DOM but consume different parts of it. The human reads the hero, the photos, the mood. The agent reads the structured data, the price as text, the availability flag, the return policy markup. If the agent surface is incomplete, the agent passes over the product regardless of how well-designed the human surface is.
>
> Make every commerce-relevant fact extractable.
>
> ```tsx
> const offerSchema = {
>   '@type': 'Offer',
>   url: `https://shop.example.com/buy/${product.sku}`,    // deep-linkable
>   priceCurrency: 'USD',
>   price: product.price.toFixed(2),
>   priceValidUntil: product.priceValidUntil,
>   availability:
>     product.stock > 0 ? 'https://schema.org/InStock' : 'https://schema.org/OutOfStock',
>   itemCondition: 'https://schema.org/NewCondition',
>   seller: { '@type': 'Organization', name: 'Example Co.', url: 'https://example.com' },
>   shippingDetails: {
>     '@type': 'OfferShippingDetails',
>     shippingRate: { '@type': 'MonetaryAmount', value: product.shipping, currency: 'USD' },
>     shippingDestination: { '@type': 'DefinedRegion', addressCountry: 'US' },
>     deliveryTime: {
>       '@type': 'ShippingDeliveryTime',
>       handlingTime: { '@type': 'QuantitativeValue', minValue: 0, maxValue: 1, unitCode: 'd' },
>       transitTime: { '@type': 'QuantitativeValue', minValue: 1, maxValue: 5, unitCode: 'd' },
>     },
>   },
>   hasMerchantReturnPolicy: {
>     '@type': 'MerchantReturnPolicy',
>     applicableCountry: 'US',
>     returnPolicyCategory: 'https://schema.org/MerchantReturnFiniteReturnWindow',
>     merchantReturnDays: 30,
>     returnMethod: 'https://schema.org/ReturnByMail',
>     returnFees: 'https://schema.org/FreeReturn',
>   },
> };
> ```
>
> Render price + availability server-side. Render the return policy as both visible HTML and structured data. Provide a deep-link URL the agent can hand to the user. The agent's job is to qualify the product against a user's criteria; your job is to make every criterion answerable from the page itself.
>
> On a hosted platform, don't stop at JSON-LD. Put every spec-shaped fact (material, dimensions, compatibility, certifications) into the platform's native structured fields — on Shopify that's product metafields, mapped on the Channel mapping page so the platform catalog carries them into AI shopping surfaces the page crawlers never touch. Keep the store eligible (terms, privacy and refund policies complete) and its AI channels on, so the agent can complete the purchase instead of just recommending it. Then make sure the firewall lets a signed agent reach the cart. The same fact as a sentence in the description reaches one class of agent; as a mapped metafield it reaches them all.
