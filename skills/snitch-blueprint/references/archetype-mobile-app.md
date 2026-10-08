# Archetype: Mobile App

## The buying shape

Installed through an app store, native or cross-platform. A platform reviews the build before
any buyer sees it, so store policy is architecture, not a submission-week checklist. This file
front-loads the decisions that are expensive to reverse; the policy depth lives in
snitch-storeready's references, cited per line below.

## Decisions to make

Emit each as a line per blueprint-doc.md, Line grammar. Citations name snitch-storeready's
reference by topic (Apple review guidelines, Apple technical, Apple metadata, Apple business,
Play data safety, Play account and release) plus section; re-check the live policy text
before relying on a line.

- Decision: stores and developer accounts. Enrollment gates signing, test distribution and
  the listing; Play personal accounts carry a closed-test requirement before production
  access (Play account and release, New-account gates). Slot 1 in the build order.
- Decision: the permission budget. Every sensitive permission the core flow needs, each with
  a specific purpose string and a just-in-time rationale; nothing else
  (Apple review guidelines, 5.1.1(ii) and (iv); Play data safety, Restricted permissions). "Might need it later" is not in the budget.
- Default (default, override any time): value before login. The first session does its core
  thing with no account; an account is justified in the blueprint when added. Reason: every
  forced step before value is a drop-off point, and a login wall is also a screenshot the
  stores reject (Apple review guidelines, 2.3.3).
- Decision: sign-in services and deletion. Third-party login requires an equivalent
  privacy-limiting option (Apple review guidelines, 4.8). Account creation requires in-app
  deletion built the same week, plus Play's web deletion link and Apple token revocation
  where applicable (Apple review guidelines, 5.1.1(v); Play data safety, Account deletion).
- Decision: monetization route and billing rail. Digital goods through store billing;
  physical goods and services not (Apple business, 3.1.1; Play account and release, Billing).
  Subscriptions add restore, disclosure before purchase and in-app cancellation (Apple
  business, 3.1.2; Play account and release, Subscriptions). US external billing: per storeready, Apple allows external purchase links
  on the US storefront since May 2025, and Google published US link-out and non-Play billing
  policies on 2025-12-09, revised by a March 2026 settlement; commission terms are still
  moving, so verify the URLs cited there (Apple business, External purchase links; Play
  account and release, Billing).
- Open: EU alternative distribution and external payment. Alternative marketplaces, web
  distribution and alternative payments exist under the DMA with changing fee terms (Apple
  business, External purchase links, EU). Blocks: EU billing implementation. Resolved by: a
  dated re-read of that section at the first EU release.
- Decision: age-rating questionnaire. The expanded questionnaire (in-app controls,
  capabilities, medical, violence; tiers 4+ to 18+) and the IARC rating are answered from the
  real feature list and redone when content changes (Apple metadata, Age rating; Play data
  safety, Content rating). Understating is a metadata rejection.
- Decision: data inventory before code. Every data category, its purpose, whether it leaves
  the device. It is the privacy label and the Data safety form; both stores cross-check
  declarations against observed behavior including SDK traffic (Apple technical, Privacy
  nutrition labels; Play data safety, Data safety form). Every SDK added later re-clears it.
- Decision: third-party SDK manifests. An SDK on Apple's required-manifest list must ship its
  own privacy manifest and signature or the upload is blocked; the app's
  `PrivacyInfo.xcprivacy` declares required-reason APIs (Apple technical, Privacy manifests;
  Third-party SDK manifests). The dependency check is a release gate.
- Default (default, override any time): conversion action is install to first-session
  activation; the blueprint names the activation event and who watches store-listing
  conversion. Reason: the install is the store's number; activation is yours.
- Hybrids (the marketing/support site, usually content or SaaS): merge per blueprint-doc.md, Hybrids.

## Surface inventory and build order

1. Developer accounts and signing. Reason: gates everything; parallel with code. Depends on:
   the store decision.
2. Core flow to first value. Reason: the 60-second proof. Depends on: permission budget,
   value before login.
3. Store listing, specced like a page. Reason: launch-blocking artifacts with an owner.
   Depends on: wedge, real screenshots.
4. Onboarding. Reason: each screen earns its place. Depends on: core flow.
5. Settings and account surface. Reason: policy link, data controls, deletion, subscription
   management. Depends on: data inventory, deletion decision.
6. Marketing/support site. Reason: stores require resolving support and privacy URLs that
   match the inventory. Depends on: data inventory.

## Per-surface specs

Format: Job; sections; Wiring (build-defaults.md items that apply); Failure path where there
is an action; Done-when seeds `T-<surface>-NN`, one a refusal.

- **Developer accounts** (`account`). Job: a signed build reaches the beta track. Wiring:
  identity documents and D-U-N-S per Play account and release, New-account gates. Failure path: a stalled
  verification is an Open line with owner and date. Done-when: T-account-01 both stores
  accept a signed build to the beta track; T-account-02 the closed-test clock, where
  required, has started with the tester count recorded; T-account-03 a release plan that
  assumes production access before the closed test completes is refused.
- **Core flow** (`core`). Job: first value in the first session. Sections: value before
  setup; permissions just in time with the reason on screen; login only where justified.
  Wiring: Measurement (activation event), crash reporting, Action-state defaults. Failure
  path: a denied permission leaves the app usable and says what is unavailable. Done-when:
  T-core-01 activation is reachable with no account; T-core-02 each permission prompt
  appears at the moment of use with its purpose string; T-core-03 a permission prompt before
  the feature that needs it is refused.
- **Store listing** (`listing`). Job: the buyer decides from name, subtitle and screenshots.
  Sections: name and subtitle carrying the wedge within field limits; screenshots of the real
  product in use; description for the decision (Apple metadata, Field limits; Screenshots). Done-when:
  T-listing-01 every screenshot is captured from the shipped build; T-listing-02 support and
  privacy URLs return real content; T-listing-03 a fabricated or splash-screen screenshot is
  refused.
- **Onboarding** (`onboarding`). Job: get to the core flow. Wiring: Measurement (step
  completion). Failure path: a skipped step never blocks the core flow. Done-when:
  T-onboarding-01 every screen is skippable or justified in the spec; T-onboarding-02 step
  drop-off is measured; T-onboarding-03 a rating prompt or push-permission request during
  onboarding is refused.
- **Settings and account** (`settings`). Job: the user controls their data. Sections:
  privacy policy link, data controls, delete account, manage-subscription deep link. Wiring:
  Action-state defaults. Failure path: a failed deletion says so and offers the web deletion
  path. Done-when: T-settings-01 in-app deletion removes account and data and revokes Apple
  tokens where used; T-settings-02 the privacy policy link resolves to the same text as the
  listing; T-settings-03 a deletion flow that requires a call or support ticket is refused.
- **Support site** (`site`). Job: support and privacy URLs resolve and match. Wiring:
  Metadata, Hygiene. Done-when: T-site-01 the privacy policy matches the data inventory;
  T-site-02 the support contact works; T-site-03 a privacy policy that omits a declared data
  type is refused.

## Day-one wiring

Per build-defaults.md where a web surface exists. Archetype-specific additions:

- Crash reporting and the activation event from build one; the analytics SDK clears the data
  inventory.
- Phased or staged rollout as the default release guard (Apple business, Review timing and
  release mechanics; Play account and release, Testing tracks and rollout).
- Beta track set up early so review surprises surface in beta review.
- Deep links decided early if the site will ever route into the app.

## Deferred

Each with reason and trigger: push notifications (a message worth sending; permission asked
only then); ratings prompts (a moment of demonstrated success, never first launch); referral
mechanics; widgets and extensions; EU alternative distribution (the Open above).

## Hand-offs

snitch-storeready before every submission; it owns the full policy depth (review guidelines,
privacy manifests, data-safety forms, SDK floors, metadata rules) and this file only
front-loads the decisions that are expensive to reverse. snitch-ux for onboarding depth;
snitch-adsready if paid installs are planned.
