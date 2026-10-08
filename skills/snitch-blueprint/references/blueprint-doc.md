# BLUEPRINT.md schema

The checked-in decisions document. One file at the repo root (or where the user names),
short enough to stay maintained: a working doc agents load before building, not a strategy
deck. Every line is one of the four record types from the decisions gate: **Fact**,
**Decision**, **Default**, or **Open**. Prose that is none of these does not belong in the
file.

For a new blueprint, use the sections below. For a scoped update, change only affected
records; do not force a full rewrite or reopen settled Decisions.

## Line grammar

One record per line, in this form:

```
- <Type>[ (Settled YYYY-MM-DD)]: <text>. Evidence: <file:line | URL, checked YYYY-MM-DD | supplied by user, YYYY-MM-DD>.
```

Optional trailing clauses go on the same line or indented beneath it:

```
  Rejected: <alternative>, <why>.
  Resolved by: <measurement | person | phase>.
  Blocks: <what>.
```

- Types: `Fact`, `Decision`, `Default`, `Open`. Nothing else starts a record line.
- `Settled` attaches only to a Decision. It means the user closed the question after
  discussing it. Reviewers and audits judge the build *against* a Settled Decision and do not
  propose alternatives to it; new evidence is raised as a tension for the user, never as a fix.
- `Rejected` belongs on a Decision or Default: the alternatives considered and why each lost.
  A later agent cannot quietly reintroduce a rejected option; doing so is a Decision tension.
- `Resolved by` and `Blocks` belong on an Open line. An Open question with no route to an
  answer is a stall.
- Every Default carries the label and a reason, in this exact form:
  `- Default (default, override any time): <text>. Reason: <one line>.`
- Evidence on a Fact is one of three things: a `file:line`, a URL with the date it was
  checked, or "supplied by user" with the date. A supplied fact is recorded as supplied, not
  as independently verified.

Examples:

```
- Fact: Stack is Next.js App Router. Evidence: package.json:12.
- Decision (Settled 2026-09-20): Bookings go through the shop's existing hosted scheduler.
  Rejected: a custom booking form and database, the owner will not maintain a server.
- Default (default, override any time): Tap-to-call is the conversion action. Reason: the
  category is bought by phone and the shop answers during opening hours.
- Open: Pro price. Blocks: pricing page. Resolved by: 30 days of usage data from P1.
```

## Required sections

Four sections are **read by sibling audits; keep every line typed**: Audience & wedge,
Conversion action, Claim inventory, Constraints. snitch-marketing and snitch-ux parse those
four by record type to report tensions. A prose line in them is invisible to the audits.

```markdown
# Blueprint: <project name>

<!-- snitch-blueprint v<current metadata.version from SKILL.md>, decisions doc. Records:
     Fact / Decision / Default / Open, one per line, in the line grammar from
     references/blueprint-doc.md. Re-run the interview after a pivot; let git diffs show
     strategy changes. -->

## Identity
Archetype (primary + secondary), business/product name, domain, locale(s), stack.
Facts carry evidence: `- Fact: Stack is Next.js App Router. Evidence: package.json:12.`

## Audience & wedge
(read by sibling audits; keep every line typed)
Who buys (the person and the moment), what they use today instead, the one-sentence
wedge. Verbatim user language where possible; later copy passes mine this section.

## Conversion action
(read by sibling audits; keep every line typed)
The ONE action, its rank-2 fallback if any, and the measurement Decision: agreed event and
destination, explicit no analytics, or an Open line if genuinely undecided.

## Claim inventory
(read by sibling audits; keep every line typed)
Everything surfaces may claim, each with its evidence or owner. Anything absent from
this list is unwritable anywhere in the build. An empty inventory is valid and means:
no social-proof sections yet.

## Surfaces & build order
Numbered list of surfaces (pages / screens / docs) in build order. Each entry:
status (built / next / deferred), one-line purpose, link to its spec below.
When more than one release is planned, group the list into phases with ids `P1`, `P2`,
and so on. Each phase names the result a real person can use when it ships ("visitors
can book a slot", not "backend done") and the phases it depends on.
The DEFERRED sublist is mandatory and carries the reason and the trigger that promotes
it ("city pages for Tier-2 cities, deferred until Tier-1 ranks; trigger: 3-pack presence
in the prove-out city").

## Surface specs
One short block per built-or-next surface:
- **Job:** what a visitor should know or do after this surface, in one sentence.
- **Section order:** the ordered sections (persuasive surfaces default to the CLOSER
  arc, see the archetype file; utility surfaces default to task order).
- **Conversion presence:** where the conversion action appears on this surface.
- **Claims used:** which claim-inventory lines this surface draws on.
- **Wiring:** metadata, schema.org type, and any surface-specific instrumentation.
- **Action states (when this surface changes data):** what the person sees while the action
  runs, when the changed result is visible, and where a failed action can be read and
  retried. Record a labeled Default for routine interaction behavior; leave server
  guarantees or product commitments Open if unknown. Omit this line on read-only surfaces.
- **Done when:** at least 3 checks (usually 3 to 6), each with a stable id `T-<surface>-NN`,
  that a test or a person can run to prove the surface works. At least one is a refusal:
  what must be refused, rejected or shown as an error (`T-booking-02: a slot already taken
  is refused with a message`). These ids are what an acceptance-test author writes first,
  so keep each check observable through the surface, not tied to one implementation.

## Day-one wiring
The cross-cutting checklist from references/build-defaults.md, with each item marked
done (evidence) / next / n-a (reason). This is what the later audits will find already
in place.

## Constraints
(read by sibling audits; keep every line typed)
Budget posture, maintainer, timeline, refused channels or tactics.

## Open questions
Everything unresolved, each with what it blocks and what resolves it. The blueprint is
usable with open questions; it is not usable with silent guesses.
```

## Hybrids

When the project has a primary and a secondary archetype, merge their build orders with
this rule. Archetype files point here instead of repeating it.

- The primary archetype owns the conversion action, the header CTA, and build-order slots
  1 to 3.
- Secondary surfaces interleave after the primary's first conversion-capable surface, in the
  order their own archetype file gives them.
- The secondary archetype's conversion action becomes the rank-2 action in the Conversion
  action section. It never shares the header.
- A conflict between the two files (two navs, two first surfaces, two schema types for the
  same page) is recorded as a Decision with a Rejected clause naming the losing option. A
  conflict the user has not seen stays Open with Blocks.

## Small project

A one-person business with a few pages does not need nine populated sections. Surfaces &
build order, Surface specs, Day-one wiring and Constraints may each collapse to one line
carrying an n/a reason, as long as every line present is typed and the four sibling-read
sections exist. The Done-when rule still holds for any surface that is built or next.

A minimal blueprint in the line grammar:

```markdown
# Blueprint: Maple Street Dog Walks

## Identity
- Fact: Primary archetype is local service, no secondary. Evidence: supplied by user, 2026-10-06.
- Decision: Site-builder plan already paid for; no new tooling.

## Audience & wedge
- Decision: Neighbors in one town who need a weekday walk and found her by word of mouth.
- Open: What they use instead (a neighbor, a kennel, nothing). Blocks: comparison line on the home page. Resolved by: owner, next conversation.

## Conversion action
- Decision: A walk request that reaches her phone as a text.
- Decision: No analytics.

## Claim inventory
- Open: Years walking, number of regular clients. Blocks: any trust line. Resolved by: owner.

## Surfaces & build order
- P1: 1. Home with prices and request form (next). Deferred: none; one page is the site.

## Surface specs
### Home
- Job: a neighbor sees prices and sends a request in under a minute.
- Done when: T-home-01 prices render from a field she edits. T-home-02 a request arrives as a text. T-home-03 a request with no phone number is refused with a message.

## Day-one wiring
- Default (default, override any time): metadata and robots via the builder's page fields; no schema beyond LocalBusiness. Reason: the builder owns the head.

## Constraints
- Decision: No spend beyond the domain and the existing plan. No payments, no accounts.

## Open questions
- Open: Prices. Blocks: the price list. Resolved by: owner.
```

## Done-when

- Every section present (or collapsed per Small project); every line typed as Fact /
  Decision / Default / Open in the line grammar.
- The conversion action and measurement Decision are explicit; no analytics is valid.
- The deferred list records real deferred work, or says none. Never invent work to fill it.
- The claim inventory contains zero unverified numbers.
- Every built-or-next surface spec has at least 3 Done-when checks with `T-<surface>-NN`
  ids, at least one of them a refusal.
- Every Open line says what blocks on it and what resolves it.
- The user has seen the diff and confirmed, or, when no user turn was possible, the full
  proposed file was emitted in the reply with Open questions on top and nothing was written.
  The blueprint is theirs; the skill drafts it.

## Maintenance

- New surface requested: add it to Surfaces & build order and write its spec *before*
  writing its code. The spec-then-code order is the whole point of the skill.
- Pivot, new service line, or re-platform: re-run only the interview delta and propose the
  update. Commit only when requested. The git history of BLUEPRINT.md is the strategy
  changelog.
- snitch-marketing and snitch-ux, when run later, read this file: findings that contradict a
  recorded Decision are surfaced as "decision vs. best practice" tensions for the user, not
  auto-fixes. snitch-security audits the code directly and does not need this file to do it.
- A reviewer or audit that proposes an alternative to a **Settled** Decision is out of scope
  for that Decision: record the evidence as a tension for the user and keep building to the
  Decision until the user reopens it.
- When a build plan exists (`references/build-plan.md`), it cites this file and never
  contradicts it. A plan finding that should change a Decision comes back here as a proposed
  diff for the user, not as a silent edit in the plan.
