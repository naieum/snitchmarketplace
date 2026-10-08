# Archetype: SaaS / Web App

## The buying shape

Bought through a signup; the user must reach value to stay. Every post-launch decision tree
in snitch-marketing bottoms out in two questions, is the wedge clear and does activation
work, so the build puts the wedge and the first-run flow first. Distribution amplifies
whatever the product already is.

## Decisions to make

Emit each as a line per blueprint-doc.md, Line grammar.

- Decision: the wedge, in customer language. If fuzzy, record it as the top Open question and
  ship the hero as an honest placeholder. Resolved by: customer conversations the user
  commits to (record the number), not copy polish.
- Decision: the 60-second proof. What a new user sees working within 60 seconds of signup,
  before real setup: sample dataset, demo project, templated first run, hosted playground.
  Specced like a page. Build against four drop-off causes: value before setup; fewest setup
  steps (OAuth over forms, defaults over config); the first high-value action surfaced
  in-product; honest ICP targeting.
- Decision: self-serve or demo-gated. Decides the conversion action and whether a pricing
  page exists at launch.
- Decision: pricing posture. Undecided pricing defers the pricing page and never blocks the
  build; placeholder tiers are invented claims. Open if undecided. Blocks: pricing page.
  Resolved by: references/pricing-sensitivity-survey.md or the first paying conversations.
- Default (default, override any time): conversion action is signup started; activation
  (first value) is the real conversion and both are instrumented. Reason: activation is the
  number every later decision tree runs on. Demo-gated variant: booked call.
- Decision: authentication. Passkeys with a fallback, password-first, or OAuth-only; changing
  the primary credential later migrates every user. Default (default, override any time):
  OAuth where the audience has it, plus passkeys with an email magic-link fallback. Reason:
  fewest signup fields. Rejected: password-only, because reset flows are the first support
  load.
- Decision: SSO/SAML tier placement. Which tier carries SSO, SCIM and audit logs; per-seat
  uplift or tier gate. Record the Rejected option. Open if no enterprise buyer exists.
  Blocks: the pricing page's enterprise column.
- Decision: metering. Seat-based, usage-based, or AI-feature metering (per call, per token,
  credits). Decides what the product counts from day one; a retrofitted meter has no history.
  Open if unit cost is unknown. Resolved by: unit-cost data from the first paying accounts.
- Hybrids (a SaaS with a content site, a dev tool with a hosted tier): merge per
  blueprint-doc.md, Hybrids.

## Surface inventory and build order

1. First-run flow (the proof). Reason: highest-leverage surface. Depends on: proof decision.
2. Homepage. Reason: the qualified visitor's entry. Depends on: wedge, claim inventory.
3. Signup and onboarding. Reason: every removed step compounds. Depends on: authentication.
4. Pricing page, if posture is decided. Reason: the evaluator's second stop. Depends on:
   pricing posture, metering, SSO placement.
5. Docs entry. Reason: depth for the evaluator; for dev tools it may outrank the homepage.
   Depends on: the proof.
6. Changelog. Reason: cheap, compounding trust. Depends on: nothing.

## Per-surface specs

Format: Job; sections; Wiring (build-defaults.md items that apply); Failure path where there
is an action; Done-when seeds `T-<surface>-NN`, one a refusal.

- **First-run flow** (`firstrun`). Job: see the product work before configuring anything.
  Sections: land in a working example; one guided high-value action; setup deferred until the
  user asks for their own data. Wiring: Measurement (activation event), Action-state defaults.
  Failure path: a failed first action shows the error inline with retry; sample state is
  preserved. Done-when: T-firstrun-01 the activation event fires on first value;
  T-firstrun-02 no setup step precedes the visible example; T-firstrun-03 a required
  configuration screen before the example is refused.
- **Homepage** (`home`). Job: a qualified visitor knows what this does, for whom, and what
  changes. Section order: CLOSER (snitch-focusedcopy); the hero states the wedge in customer
  language, and any product shown is a real screenshot or recording. Wiring: Metadata,
  schema.org (`SoftwareApplication` or `Organization`), Measurement (signup-start click),
  Accessibility and CWV. Done-when: T-home-01 the hero wedge matches Audience & wedge;
  T-home-02 the primary CTA fires signup started; T-home-03 a mockup of a feature that does
  not exist is refused.
- **Signup and onboarding** (`signup`). Job: from intent to the proof with the fewest fields.
  Sections: one credential step; one optional profile step; into the proof. Wiring:
  Measurement (started, completed), Action-state defaults, Hygiene. Failure path: a failed
  credential step names the field and keeps the input; a provider outage offers the fallback.
  Done-when: T-signup-01 signup completes with the chosen credential and with the fallback;
  T-signup-02 each field has a recorded justification; T-signup-03 an unjustified field is
  refused.
- **Pricing** (`pricing`). Job: pick a tier and know the cost at your scale. Sections
  (snitch-ux paywall defaults): real tiers, one recommended, honest comparison, the meter with
  a worked example. Wiring: Metadata, Measurement (plan select). Failure path: a checkout
  error returns to the page with the chosen tier preserved. Done-when: T-pricing-01 every tier
  maps to a Decision line; T-pricing-02 the metered unit has a worked example; T-pricing-03 a
  countdown, fake anchor or placeholder tier is refused.
- **Docs entry** (`docs`). Job: how it works, in one page. Wiring: Metadata, static render.
  Done-when: T-docs-01 the page reproduces the proof; T-docs-02 linked from the homepage nav;
  T-docs-03 a page describing an unshipped feature is refused.
- **Changelog** (`changelog`). Job: show momentum. Wiring: Metadata, full-content RSS.
  Done-when: T-changelog-01 one dated entry at launch; T-changelog-02 the feed validates;
  T-changelog-03 an undated entry is refused.

## Day-one wiring

Per build-defaults.md. Archetype-specific additions:

- Product analytics with the activation event; funnel steps named at build time.
- OG images that show the product.
- Waitlist mode (pre-product): conversion action is email capture; the blueprint records what
  the waitlist will be told and when.
- Seat or meter counts recorded from the first account, before billing exists.

## Deferred

Each with reason and trigger: blog and SEO content (wedge validated, someone owns cadence);
comparison pages (losing named deals to a named competitor); affiliate and partner pages;
second CTA paths; status and security pages (first paying customer asks); SSO/SAML if Open
(first enterprise prospect); paid acquisition (activation working, wedge clear, one organic
channel producing signups).

## Hand-offs

snitch-cmo inherits Audience & wedge as recorded Decisions, never re-interviewed;
snitch-focusedcopy for the homepage once traffic shows where it leaks; snitch-ux for
onboarding and paywall depth; snitch-marketing to grade the launched site; snitch-adsready
when the deferred paid trigger fires.
