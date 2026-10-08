# Build Defaults: cross-cutting day-one wiring

Platform facts below were checked 2026-10-06 against official docs; re-check before relying
on them.

Starting points for applicable web surfaces, not mandatory features. Existing Decisions,
privacy constraints, task scope, and platform capabilities take precedence. Record omissions
with reasons; absence of a default is not by itself a Finding. **[free]** means low-cost at
write time, not a promise of zero implementation or maintenance cost.

## Metadata goes where the framework wants it [free]

The single most common retrofit in SEO audits is metadata bolted on where the framework does
not read it. Put it in the blessed location from the first page:

- **Next.js App Router:** `export const metadata` / `generateMetadata` in `layout.tsx` /
  `page.tsx`; canonical via `metadata.alternates.canonical`; OG and Twitter images via
  `opengraph-image` file conventions; `app/sitemap.ts` and `app/robots.ts` from day one.
  (Next.js Metadata API docs, version 16.4, checked 2026-10-06.)
- **Next.js Pages Router:** `<Head>` from `next/head` per page; `public/sitemap.xml`,
  `public/robots.txt`.
- **Astro / SvelteKit / Nuxt / React Router 7:** the layout-level head component or route
  `meta` export, one shared helper so titles and descriptions are per-page parameters, not
  copy-paste.
- **Plain HTML / static:** one shared head partial or template block.
- **Hosted platforms (Wix, Shopify, Squarespace):** the platform's per-page SEO fields, never
  hand-edited theme `<head>` hacks that the next theme update deletes.

Every page ships with: unique title (format decided once: `{Page} | {Brand}` or archetype
variant), meta description, canonical, OG title, description and image. One OG image template
at launch beats twelve bespoke ones never made.

## Decide whether and how to measure the conversion action

- An explicit no-analytics Decision is valid. Do not install analytics, pixels, or consent
  tooling solely to complete this checklist. If measurement is wanted, agree the minimum
  events, destination, consent needs, and data retention before implementation.
- The event name is recorded in BLUEPRINT.md, Conversion action. Phone-number conversion on
  local-service sites: the number is an `href="tel:"` link and the click is the event.
- **Consent before tags in consent jurisdictions.** If the audience includes EU/UK (or the
  user is unsure), tags load behind a consent state from the start. Google's Consent Mode v2
  sets the four consent types (`ad_storage`, `analytics_storage`, `ad_user_data`,
  `ad_personalization`) to denied by default and updates them on grant (Google tag platform
  consent docs, checked 2026-10-06). Bolting consent onto a live tag stack is the most
  error-prone retrofit snitch-adsready sees; wiring it first is a template choice.
- What NOT to install yet: heatmaps, session replay, A/B frameworks, tag managers, a second
  analytics tool. Each is a later decision with a trigger, recorded in DEFERRED. Day-one tag
  stacks accrete; blueprint builds start minimal.

## schema.org: one type, chosen once [free]

Pick the entity type at blueprint time and emit JSON-LD from a single shared component:

- Local service: the most specific `LocalBusiness` subtype schema.org defines for the
  interviewed category (bare `LocalBusiness` only when no subtype fits), with NAP,
  `areaServed`, `openingHours`, `telephone`. NAP (name, address, phone) is written ONCE in
  config and rendered everywhere; NAP drift across footer, contact page and schema is a
  classic audit finding that never needs to exist.
- SaaS / tool: `SoftwareApplication` or `Organization` plus product pages.
- E-commerce: `Product` with `offers` (price, availability) per product page.
- Content: `Article` / `BlogPosting` with a real `author` entity.
- Only claim in schema what the claim inventory holds. Google's structured-data policies
  require markup to be a true representation of the page and name reviews or ratings not by
  actual users as grounds for a structured-data manual action, which removes rich-result
  eligibility (Google Search Central, structured data general guidelines, checked
  2026-10-06). No `aggregateRating` without real ratings.

## Accessibility and Core Web Vitals defaults [free at write time]

The Core Web Vitals are LCP (loading), INP (interactivity) and CLS (visual stability); INP
replaced FID in 2024 (web.dev/vitals, checked 2026-10-06). Field measurement belongs to
snitch-marketing; these are the write-time habits that keep all three in range.

- Semantic landmarks (`header/nav/main/footer`), one `h1` per page, heading order.
- Every image: `alt`, explicit `width`/`height` (prevents layout shift, CLS), lazy-load
  below the fold, modern format via the framework's image component when one exists.
- Fonts: system stack or at most 2 hosted faces with `font-display: swap`; preconnect once.
- Real `<a>`/`<button>` elements; visible focus; color contrast at least 4.5:1 in the
  palette *before* it is applied everywhere.
- Interactive targets at least 44px on mobile; the layout works at 360px width from the
  first component, not as a "mobile pass" later.
- Interaction cost (INP): handlers on taps and keypresses do the visible work first and defer
  the rest; no synchronous layout thrash, no heavy work on the main thread at input time;
  third-party scripts are the usual INP regression and enter only through DEFERRED.
- JS discipline: no client-side rendering for content pages when the framework offers
  static or server rendering; third-party scripts enter through the DEFERRED list, not by
  paste.

## Action-state defaults for data-changing flows

- Keep one visible pending state on the initiating control until the result the user needs
  is visible. If a save requires a refetch, do not close the dialog only to show a second
  unexplained list spinner. Never present unconfirmed work as settled success.
- Let the changed item or list confirm success when it is visible. Use a separate success
  message when the effect is off-screen, delayed, or needs a receipt. Show errors near the
  failed action or field with a retry path; preserve the user's input.
- For form dialogs, use native submission so Enter works where appropriate; focus the first
  useful field on open and restore focus on close. Keep the action control stable as inline
  errors appear. Apply platform conventions and the full snitch-ux pass during UI work.

These are reversible build defaults, not product Decisions. Record exceptions in the surface
spec with their reason; do not apply this section to read-only content.

## Hygiene that is only cheap now [free]

- `robots.txt` and sitemap generated; staging and preview environments `noindex` from
  creation (the "staging site indexed for eight months" finding is a template default).
- 404 page with navigation back; trailing-slash and www/apex redirects decided once.
- HTTPS-only, security headers via the host's config (the fuller pass belongs to
  snitch-security; do not duplicate it here).
- No secrets or tracking IDs hardcoded into committed templates; IDs live in env or config.
- Favicon, app icons and web manifest generated at launch, not as a launch-week scramble.

## What this file is not

Not a substitute for the audits. It front-loads their most common, cheapest findings; the
full category depth (field Core Web Vitals, AI-search scoring, pixel matrices, store policy)
still belongs to the siblings, run against the built thing. The handoff list in SKILL.md names
them.
