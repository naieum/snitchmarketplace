# 07 — Product / Offer markup as a feed prerequisite

Read when a Shopping / catalog campaign needs product data off the page. This skill covers only
the structured data an ad platform itself consumes: `Product` + `Offer` markup that a shopping
feed is built from or validated against. Everything else schema-shaped — Organization, WebSite,
BreadcrumbList, Article, FAQ, rich-result eligibility, schema as an AI-search play — is
evidenced against search, not against an ad platform: **call the Skill tool with
"snitch-marketing"**.

## Which platforms read it

| Platform | What consumes the markup |
|---|---|
| Google Shopping / Performance Max | Merchant Center. Automatic item updates (price, sale price, availability, condition — on by default) and website-crawl product sourcing read `Product`/`Offer` off the page |
| Microsoft Shopping | Microsoft Merchant Center ingests feeds; no Microsoft doc says it reads on-page markup — treat markup as unverified for Microsoft |
| Meta catalogs | a pixel-based catalog adds and updates items from microdata / JSON-LD, but only after the pixel fires on that page |

TikTok's pixel reads JSON-LD / Open Graph for its event data, but its catalog is still built from a
feed. No official Pinterest doc describes reading on-page markup.

If the merchant uploads a complete, current feed by file or API and never relies on a crawl,
on-page markup is not an ads blocker. Say so as a Skip with that reason instead of raising it.

## The fields the feed cares about

`templates/structured-data/product.starter.json` carries the full shape. The fields a
disapproval usually traces back to:

| Field | Why the feed needs it |
|---|---|
| `offers.price` + `offers.priceCurrency` | a price mismatch between page and feed is the most common item disapproval |
| `offers.availability` | out-of-stock items served as in-stock get the account flagged |
| `offers.priceValidUntil` | optional; a past date can stop the listing showing |
| `sku` / `mpn` / `gtin13` | the identifiers that match an item to the catalog; a wrong GTIN blocks the item |
| `offers.shippingDetails` | a fallback source for shipping — see precedence below |
| `offers.hasMerchantReturnPolicy` | a fallback source for returns — see precedence below |
| `brand` | matching and brand-restriction checks |
| `image` | catalog thumbnails; at least one absolute, crawlable URL. Merchant Center enforces a 500×500 px minimum for `image_link` from 2027-01-31 |

### Shipping and returns: where Google reads them first

Strongest to weakest: product-level feed attributes → Merchant Center / Search Console settings →
product-level `Offer` markup → `Organization`-level markup. Google recommends one global return
policy under `Organization` markup, with offers pointing at a shared shipping policy via
`shippingDetails.hasShippingService` `{"@id": …}` only. So missing per-offer `shippingDetails` is a
Finding only when the account settings and the feed carry no shipping or return data either.

### Variants

One page that sells several variants uses `ProductGroup` with `hasVariant`, `variesBy` and
`productGroupID`; each variant `Product` needs its own `sku` / `gtin` and a URL that preselects it.
Member prices go in `offers.priceSpecification` with `validForMemberTier`.

## Common failures that cost impressions

1. Price rendered client-side, so the crawler reads a placeholder while the feed reads the real
   price. Item disapproved for mismatch.
2. `priceValidUntil` in the past.
3. `availability` hardcoded to `InStock` in the template.
4. Variants marked up as loose sibling `Product` blocks instead of a `ProductGroup` with `hasVariant`.
5. Currency mismatch between the markup and the Merchant Center target country.
6. Wrong `@type` case — Schema.org is case-sensitive.

## Verification

| Tool | URL |
|---|---|
| Merchant Center → Products → Needs attention (item-level issues) | https://merchants.google.com/ |
| Google Rich Results Test (parses the block) | https://search.google.com/test/rich-results |
| Schema.org Validator (type / property correctness) | https://validator.schema.org/ |

`state site <url> structured-data` reports the `@type` values found; check that `Product` and
`Offer` appear on product pages before blaming the feed.

## See also

- `templates/structured-data/product.starter.json` — the drop-in starter `fix structured-data` renders.
- `references/setup/structured-data.md` — the stepped walkthrough.
- `references/25-verticals/ecommerce.md` — catalog and feed expectations for the vertical.
- Google product structured data: https://developers.google.com/search/docs/appearance/structured-data/product
- Merchant listing markup and shipping/return precedence: https://developers.google.com/search/docs/appearance/structured-data/merchant-listing
- Product variants: https://developers.google.com/search/docs/appearance/structured-data/product-variants
- Merchant Center image requirements (500×500 from 2027-01-31): https://support.google.com/merchants/answer/16989427
- Meta pixel-based catalogs: https://developers.facebook.com/docs/marketing-api/catalog/guides/microdata-tags
