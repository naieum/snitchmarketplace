# Archetype: Content Site

## The buying shape

Consumed by reading; attention and return visits are the product, whatever form the writing
takes (posts, docs, editions, case studies). The trap is infrastructure built for a corpus of
zero posts: taxonomies, tag clouds, five content types. The blueprint builds the smallest
structure that serves the first ten pieces and a cadence the author will keep.

## Decisions to make

Emit each as a line per blueprint-doc.md, Line grammar.

- Decision: the entity. Who speaks: a named person, a team, a brand. Bylines, the about page,
  `author` schema and AI-search attribution hang on it. An anonymous site is a recorded
  Decision with a recorded cost.
- Decision: pillars, then one. 3-5 topic pillars and the one the first ten pieces concentrate
  on. The others are Deferred with the trigger "pillar 1 has 8-10 substantial pieces".
- Decision: the honest cadence. The sustainable number, recorded; the build is sized to it.
  If cadence confidence is low, the Default is date-light presentation on index surfaces.
  Rule: never remove `datePublished` or `dateModified` from markup; `dateModified` tracks the
  last substantive edit.
- Decision: syndication and canonical. Where pieces are republished (Medium, LinkedIn,
  Substack, partners) and which URL is canonical. Default (default, override any time): the
  site is canonical; copies carry `rel=canonical` or a link back and publish after the
  original. Reason: entity and citations accrue to the owned domain.
- Decision: newsletter platform and list portability. Can the list be exported in full with
  consent state? Default (default, override any time): a platform with full export, and the
  export path recorded. Reason: the list is the only reader relationship the site owns.
- Decision: AI crawler posture. Allow or block, per crawler. Either is valid; silence is not.
- Default (default, override any time): conversion action is newsletter signup, captured
  inline after the content proves worth reading, with a clear what-and-how-often promise and
  no entry-blocking modal. Reason: the owned relationship. Portfolio variant: the inquiry
  form. Referral variant: the outbound click, instrumented.
- Hybrids (a content site with a product, a docs site for a tool): merge per
  blueprint-doc.md, Hybrids.

## Surface inventory and build order

1. Post/article template. Reason: the real product; every piece inherits it. Depends on:
   entity, conversion action.
2. Home/index. Reason: whose site, what topic, why subscribe. Depends on: pillar, template.
3. About page. Reason: the entity page the reader checks before trusting the voice. Depends
   on: entity, claim inventory.
4. The first three pieces. Reason: a site with zero content is a template. Depends on:
   pillar, template.
5. Newsletter plumbing. Reason: the promise is kept from the first signup. Depends on: the
   platform decision.

## Per-surface specs

Format: Job; sections; Wiring (build-defaults.md items that apply); Failure path where there
is an action; Done-when seeds `T-<surface>-NN`, one a refusal.

- **Article template** (`article`). Job: read to the end and know who wrote it. Sections:
  readable measure (65-75ch), typographic hierarchy, byline linking to the entity, honest
  dates, code blocks, figures and pull quotes as the pillar demands, the conversion action
  once inline and once at the end. Wiring: Metadata (per-post title, description, OG from
  the template), schema.org (`Article`/`BlogPosting` with the real `author`,
  `datePublished`, `dateModified`), static render, full-content RSS item. Done-when:
  T-article-01 the byline links to the entity page and `author` schema matches;
  T-article-02 `dateModified` in markup equals the last substantive edit; T-article-03 a
  template that omits `dateModified` from markup is refused.
- **Home/index** (`home`). Job: a new reader knows whose site, what topic, why subscribe.
  Sections: latest, a curated "start here" for the pillar, the conversion action. Wiring:
  Metadata, schema.org (`WebSite` plus the entity), Measurement (signup). Done-when:
  T-home-01 "start here" lists only published pieces; T-home-02 the latest item is the actual
  latest; T-home-03 a placeholder post or invented date is refused.
- **About** (`about`). Job: why trust this voice on this pillar. Sections: who, credentials
  from the claim inventory, contact. Wiring: Metadata, schema.org (`Person` or
  `Organization` with `sameAs`). Done-when: T-about-01 the entity name matches bylines and
  schema; T-about-02 credentials trace to the claim inventory; T-about-03 a credential absent
  from the claim inventory is refused.
- **Newsletter signup** (`newsletter`). Job: subscribe with a clear promise. Wiring:
  Measurement (signup), Action-state defaults, export path recorded. Failure path: a failed
  subscribe keeps the address, names the error at the field and offers RSS. Done-when:
  T-newsletter-01 the welcome email sends on first signup; T-newsletter-02 the promise text
  matches the cadence Decision; T-newsletter-03 an entry-blocking modal or pre-checked
  consent is refused.

## Day-one wiring

Per build-defaults.md. Archetype-specific additions:

- Full-content RSS/Atom from launch; readers, aggregators and AI crawlers consume it.
- GEO defaults: entity-clear bylines, `dateModified` honest, an `llms.txt` if the corpus
  warrants it, crawler posture recorded.
- OG image template so every piece shares from day one; per-piece descriptions written at
  publish time, not backfilled.
- Static rendering for articles.

## Deferred

Each with reason and trigger: tags and categories (around 15 pieces make browsing real);
search (same); comments (someone will moderate); additional content types; additional pillars
(trigger above); new syndication channels (the canonical Decision covers them).

## Hand-offs

snitch-cmo for distribution (channel playbooks for X, LinkedIn, Reddit, HN; writing is this
archetype's build, distribution is cmo's job); snitch-marketing to grade the live site (GEO
score, schema, CWV); snitch-docwriter if the pillar is technical documentation.
