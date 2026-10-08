# Archetype: E-commerce

## The buying shape

Bought through a catalog, cart and checkout; every checkout-flow decision is a
conversion-rate decision. The platform question comes first: hosted (Shopify-class), platform
plus headless front end, or custom with a recorded reason, usually catalog logic the platform
cannot express. On a hosted platform the blueprint scopes to what the merchant controls:
theme, content, product data, schema, apps discipline.

## Decisions to make

Emit each as a line per blueprint-doc.md, Line grammar.

- Decision: platform. Hosted, headless on a platform, or custom. Record Rejected options with
  reasons; "custom because we are developers" is a recorded, expensive Decision.
- Decision: catalog structure before pages. Real variant axes (size, color) vs separate
  products; collection taxonomy from how buyers shop (use, recipient, price band), not
  internal inventory categories. Restructuring URLs later costs redirects and rank.
- Decision: fulfillment truths. Shipping regions, costs, times and returns window, written
  before checkout exists. Rule: every cost a buyer will pay is visible before checkout
  begins. A free-shipping threshold, if any, is a decided number shown early.
- Open: returns-page regional legal minimum. Withdrawal and refund rules differ by region (EU
  distance-selling rights, US state rules, platform minimums). Blocks: returns page, checkout
  copy. Resolved by: the user's counsel or the platform's regional template, with the regions
  sold to listed.
- Decision: photography reality. Pages needing photos the business lacks go Deferred behind
  a photography line item. Placeholder or generated product imagery is a fabricated claim.
- Decision: buy-now-pay-later. Offered or not; if offered, where the installment price
  appears and the disclosure beside it (provider, terms link, that it is credit). Default
  (default, override any time): BNPL off at launch. Reason: a payments and disclosure
  decision, not a theme toggle.
- Decision: product feed owner and destination. Who owns feed hygiene (titles, GTINs/SKUs,
  image specs, availability) and whether Merchant Center is a launch destination. Default
  (default, override any time): the feed is generated from the same product data as the page
  and submitted to Merchant Center free listings at launch. Reason: ad platforms read the
  feed, not the page.
- Default (default, override any time): conversion action is completed purchase, instrumented
  as the event stream view item, add to cart, begin checkout, purchase, with values. Reason:
  the prerequisite for every later ad and analytics decision. Rank-2: email capture offered
  honestly (a real discount or content, after engagement, never an entry-blocking modal).
- Hybrids (a store with a content pillar, a local shop that also ships): merge per
  blueprint-doc.md, Hybrids.

## Surface inventory and build order

1. Product page template. Reason: the money surface; the homepage is marketing, the product
   page is the store. Depends on: catalog structure, fulfillment truths, photography.
2. Collection page template. Reason: how buyers scan. Depends on: taxonomy.
3. Cart and checkout. Reason: platform default unless a reason is recorded. Depends on:
   platform, fulfillment truths, BNPL.
4. Homepage. Reason: route to the top 2-3 collections. Depends on: collections.
5. Policy pages (shipping, returns, privacy, terms). Reason: the fulfillment Decisions in
   prose; payment and ad platforms check they exist. Depends on: fulfillment, returns Open.
6. About/brand page. Reason: trust for a first buyer. Depends on: claim inventory.
7. Product feed. Reason: the product page's machine-readable twin. Depends on: product data,
   feed owner.

## Per-surface specs

Format: Job; sections; Wiring (build-defaults.md items that apply); Failure path where there
is an action; Done-when seeds `T-<surface>-NN`, one a refusal.

- **Product page** (`product`). Job: decide and add to cart without leaving. Sections: photos
  (angles, zoom, in context); price and variant picker with per-variant availability; buy
  box above the fold at the build-defaults mobile width; shipping and returns on the page,
  not behind a link; reviews only when real; description for the buyer's decision. Wiring:
  Metadata, schema.org (`Product` with `offers`: price, currency, availability; `Review`
  only when real), Measurement (view item, add to cart), Accessibility and CWV. Failure
  path: an add-to-cart failure or sold-out variant shows at the buy box with the selection
  preserved. Done-when: T-product-01 availability renders from stock state per variant;
  T-product-02 shipping cost and returns window visible without a click; T-product-03
  `aggregateRating` or a stars block with no real reviews is refused.
- **Collection** (`collection`). Job: scan and pick. Sections: grid, filters matching real
  variant axes, honest badges. Wiring: Metadata, Measurement (view item list). Done-when:
  T-collection-01 filters map to the catalog Decision's axes; T-collection-02 each card shows
  price and availability; T-collection-03 a "bestseller" badge without sales data is refused.
- **Cart and checkout** (`cart`). Job: pay with no surprises. Sections: full cost breakdown;
  guest checkout; address autocomplete; express wallets if offered; account creation after
  purchase. Wiring: Measurement (begin checkout, purchase with value), Action-state defaults,
  Hygiene (keys in config). Failure path: a declined payment or validation error keeps every
  field, names the problem at the field and never clears the cart. Done-when: T-cart-01 the
  cart total equals the total charged; T-cart-02 guest checkout completes without an account;
  T-cart-03 a pre-checked add-on, fake countdown or invented scarcity count is refused.
- **Homepage** (`home`). Job: what the store sells, for whom, route to top collections.
  Compressed CLOSER: category clarity over brand poetry. Wiring: Metadata, schema.org
  (`Organization`), Accessibility and CWV. Done-when: T-home-01 top collections linked above
  the fold; T-home-02 the hero claim traces to the claim inventory; T-home-03 an
  entry-blocking email modal is refused.
- **Policy pages** (`policy`). Job: find the rule you are looking for. Wiring: Metadata,
  linked from footer and checkout. Done-when: T-policy-01 shipping and returns text matches
  the fulfillment Decisions; T-policy-02 linked from product page and checkout; T-policy-03 a
  returns page published while the regional minimum is Open is refused unless marked
  provisional in the blueprint.
- **Product feed** (`feed`). Job: Merchant Center accepts every product. Wiring: generated
  from product data, never hand-edited. Failure path: feed errors are read in Merchant Center
  diagnostics by the recorded owner. Done-when: T-feed-01 every product has GTIN or SKU,
  title, image and availability; T-feed-02 feed price equals page price; T-feed-03 a feed
  product not purchasable on the page is refused.

## Day-one wiring

Per build-defaults.md. Archetype-specific additions:

- `Product` schema with `offers` per product; `Review` schema only when reviews are real.
- The event stream named in the blueprint; it is snitch-adsready's prerequisite.
- Transactional email via the platform default; marketing capture wired to a real list with a
  real welcome send.
- Inventory truth: anything showing availability renders from stock state.

## Deferred

Each with reason and trigger: blog and content marketing; loyalty program; gift cards;
subscriptions; international and multi-currency (consistent overseas inquiries); BNPL if off
(an order value where installments change the decision); Shopping ads (the snitch-adsready
readiness pass).

## Hand-offs

snitch-adsready before the first ad dollar (pixels, CAPI, consent, feed diagnostics);
snitch-marketing for the launched store (category and product SEO depth); snitch-ux if
checkout or product-page conversion underperforms; snitch-focusedcopy for campaign landing
pages.
