# Archetype: Local Service Business

## The buying shape

The buyer makes a "near me" decision in three places, in order: the Google Business Profile
(map results), the site's service and city pages, and community recommendation surfaces
(Nextdoor, neighborhood groups). Only the second is the website, so GBP and the review engine
are numbered build items. Design default: treat any position below the map 3-pack as low
visibility. The trade comes from the interview; every value below is a parameter.

## Decisions to make

Emit each as a line per blueprint-doc.md, Line grammar. Radius, tier sizes and review-ask
timing are owned by snitch-marketing's local-services playbook (sections Service-radius
targeting, Neighborhood tiers, Review acquisition timing); cite, do not restate.

- Decision: service area, then tiers. Tier 1 prove-out (most jobs and reviews; everything
  builds here first), Tier 2 expansion (after Tier 1 produces signal), Tier 3 aspirational
  (recorded, deferred). GBP service area, site copy, schema `areaServed` and later ads
  targeting all match the declared footprint. No default: a business fact. Evidence: supplied
  by user, YYYY-MM-DD.
- Decision: top 2-3 services by margin, not by menu; those get pages first. Rejected: one thin
  page per menu item, because thin pages rank for nothing.
- Decision: urgent or after-hours work, where the category has it. Yes means the header CTA
  is the always-on phone number, `openingHours` says so, and an emergency page enters the top
  of the build order.
- Default (default, override any time): conversion action is tap-to-call (`href="tel:"`, the
  click is the event). Reason: a phone someone answers beats a form nobody monitors. Rank-2: a
  short form (name, phone, one-line problem) or a scheduler only if someone answers it.
  Rejected: an unmonitored booking widget as primary.
- Default (default, override any time): phone in the header on every page, sticky call button
  on mobile, repeated after each persuasion block. Reason: this archetype produces the most
  tap-to-call findings in snitch-ux audits.
- Decision: call tracking vs NAP consistency. Tracking swaps the displayed number; NAP stays
  single-source (playbook, NAP consistency at scale). If tracking is used: dynamic number
  insertion on visible text only, the NAP number stays in `telephone` markup, GBP and every
  directory, and no tracking number is pasted into a template. Evidence: supplied by user,
  YYYY-MM-DD.
- Decision: the review engine. Ask every customer; never pre-screen by sentiment (FTC Consumer
  Reviews and Testimonials Rule, 16 CFR Part 465, effective October 2024; Google review
  policy; snitch-marketing's customer-feedback category, review gating section). Timing,
  cadence and message per the playbook, Review acquisition timing. Record channel and owner;
  a process decision, not a plugin.
- Open: Local Services Ads eligibility. In some licensed categories (HVAC, plumbing,
  electrical, locksmith, legal) LSA sits above organic results and ranks on reviews,
  responsiveness and verification. Blocks: paid-channel plan. Resolved by:
  snitch-adsready's Google platform reference, Local Services Ads section, at hand-off.
- Hybrids (a shop that also ships, a practice with a client portal): merge per
  blueprint-doc.md, Hybrids.

## Surface inventory and build order

1. GBP claim and verification. Reason: outranks the website in buyer-decision weight. Depends
   on: NAP config, service area, primary category.
2. Homepage. Reason: the Tier-1 landing surface. Depends on: claim inventory, conversion action.
3. Top 2-3 service pages. Reason: "{service} {city}" intent carries the margin. Depends on:
   services-by-margin.
4. Contact page. Reason: NAP, hours, map and form from one config. Depends on: NAP config.
5. Tier-1 city pages, only with local proof. Reason: a city page without substance is a
   doorway page. Depends on: tiers, claim inventory.
6. About page. Reason: local buyers hire people. Depends on: claim inventory.
7. Review engine live. Reason: compounds from the first job. Depends on: the decision, an owner.

## Per-surface specs

Format: Job; sections; Wiring (build-defaults.md items that apply); Failure path where there
is an action; Done-when seeds `T-<surface>-NN`, one a refusal. Never emit placeholder cities,
ratings or phone numbers.

- **GBP** (`gbp`). Job: the map listing says what, where and when, with proof. Content:
  primary category exact, service area per blueprint, hours, photos of real work and people.
  Wiring: NAP from the site's config. Failure path: a stalled verification is an Open line
  with an owner. Done-when: T-gbp-01 category, area and hours match the blueprint; T-gbp-02
  NAP matches footer, contact page and schema character for character; T-gbp-03 a stock or
  generated photo is refused.
- **Homepage** (`home`). Job: a Tier-1 visitor knows what service, what area, why trust, how
  to convert. Section order (compressed CLOSER arc, snitch-focusedcopy): hero `{service}
  serving {Tier-1 area}` plus one claim-inventory fact and the conversion action; top
  services; why-us from the claim inventory; service-area statement; real named reviews;
  final conversion block. Wiring: Metadata, Measurement (tel click), schema.org,
  Accessibility and CWV. Done-when: T-home-01 the tel link fires the conversion event;
  T-home-02 every hero value renders from a parameter; T-home-03 a review count or rating
  absent from the claim inventory is refused.
- **Service page** (`service`). Job: match "{service} {city}" intent and convert. Sections:
  what it covers, price anchoring if allowed (ranges beat silence; silence beats invented
  numbers), what happens when you call, FAQ from real jobs, phone throughout. Wiring:
  Metadata, Measurement, schema.org (`Service`). Done-when: T-service-01 phone in header,
  mid-page and footer; T-service-02 each FAQ traces to the claim inventory or a real job;
  T-service-03 a price not in the claim inventory is refused.
- **Contact** (`contact`). Job: reach the business now. Sections: NAP, hours, map, short form.
  Wiring: Metadata, schema.org (NAP), Action-state defaults. Failure path: a failed submit
  keeps the input, shows the error at the field and shows the phone number. Done-when:
  T-contact-01 NAP renders from the same config as footer and schema; T-contact-02 submit
  shows pending then confirmation; T-contact-03 a field beyond name, phone and problem is
  refused.
- **City page** (`city`). Job: prove the business works here. Sections: local proof, services
  offered there, conversion. Wiring: Metadata, schema.org `areaServed`. Done-when: T-city-01
  a claim-inventory item names the city; T-city-02 the city is in Tier 1; T-city-03 a city
  page with no local proof is refused.
- **About** (`about`). Job: who shows up. Sections: people, credentials, insurance, years,
  from the claim inventory. Wiring: Metadata, `Person`. Done-when: T-about-01 every credential
  traces to the claim inventory; T-about-02 photos show the real team; T-about-03 a stock team
  photo is refused.

## Day-one wiring

Per build-defaults.md. Archetype-specific additions:

- Schema: the most specific `LocalBusiness` subtype; `areaServed` matching the tiers;
  `telephone` holding the NAP number even with call tracking on.
- Seasonal rotation: if demand is seasonal, the calendar and owner are recorded.
- Review engine: channel, timing and owner recorded per the playbook.

## Deferred

Each with reason and trigger: Tier 2/3 city pages (Tier 1 ranks in the 3-pack); blog
(someone commits to a cadence); financing page; careers; per-neighborhood pages; call
tracking (paid spend begins, with the NAP decision recorded); LSA enrollment (the Open above).

## Hand-offs

snitch-adsready before any paid spend (LSA, Google Ads, call tracking, consent);
snitch-marketing after launch to grade against this blueprint (its local categories and GBP
depth checks verify the above); snitch-focusedcopy if a service page underconverts.
