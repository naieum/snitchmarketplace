# Writing system

> Gate first: `ethics-gate.md`.

`copywriting.md` owns meaning and framing. This file owns sentence mechanics. Use both in Step 1, move 6.

The linter finds lexical candidates. It cannot establish truth, task failure or severity. Judge each hit against context before writing a Finding. Keep the raw result reproducible; list accepted hits and dismissed hits with reasons.

## Modes

**Strict:** functional UI strings, CTAs, errors, warnings, empty states and the report's own prose. Ship below 2.0 actionable violations per 100 words. Remove individually banned phrases after adjudication.

**Flavored:** heroes, taglines, brand narrative and onboarding story. Preserve a documented voice's rhythm, fragments and repetition. Ship below 4.0 actionable violations per 100 words. Voice does not justify false claims or vague mechanics.

Mode follows the block's job, not its length. A page often needs both modes. Name the mode beside each result. The `writing-system` setting controls scoring of the user's copy; your replacements and report still meet these bars when it is off.

## Machine checks: W1-W14

The script masks frontmatter, code blocks, inline code and URLs. It retains headings and table text. Curly apostrophes normalize without shifting source offsets.

| ID | Candidate | Strict | Flavored |
|---|---|---|---|
| W1 | Sentence length. | Above 24 words. | Above 32 words. |
| W2 | Clause pile-up. Two semicolons, or three commas with a comma-following coordinating conjunction. | On. | On. |
| W3 | Be-verb plus participle. See heuristic limits below. | Density above 1/100 words. | Density above 2/100 words. |
| W4 | Nominalization pairs. | Any match. | Any match. |
| W5 | Two hedges in one sentence. | Stacking plus density above 2/100 words. | Stacking only. |
| W6 | Fixed filler list. | Any match. | Any match. |
| W7 | Fixed stock-phrase list. | Any match. | Any match. |
| W8 | Vague adjectives. | Weight 1. | Weight 0.5. |
| W9 | Comparison/superlative phrases. | Review every match. | Review every match. |
| W10 | Em dash or spaced double hyphen between words. | Density above 1/200 words. | Same. |
| W11 | Transition openers. Above 15% of sentences or three occurrences. | On. | On. |
| W12 | Three consecutive sentences start with the same word. | On. | Off. |
| W13 | Exclamation marks. | Any. | Density above 1/100 words. |
| W14 | Vague social-proof phrases. | Any match. | Any match. |

Density budgets use the integer floor. This is a lexical heuristic, not a rule against any passive phrase in a button label. Below 50 words, rates and bands are suppressed; inspect the raw hits instead.

## Phrase lists and known false positives

The code owns exact regexes. These lists describe what they search.

- W4: `make a decision`, `perform/conduct an analysis`, `provide a recommendation`, `come to a conclusion`, `take into consideration`, `make an assumption`, `give an indication`, `carry out an evaluation`.
- W5: `may`, `might`, `could`, `perhaps`, `possibly`, `likely`, `somewhat`, `arguably`, `appears to`, `seems to`, `tends to`. Preserve necessary uncertainty.
- W6: `in order to`, `utilize`, `leverage`, `very`, `really`, `simply`, `basically`, `actually`, `needless to say`, `at the end of the day`, `it's worth noting`. The broad `leverage` regex catches nouns too; dismiss justified technical usage.
- W7: `delve`, `tapestry of`, `in today's fast-paced world`, `it's important to note`, `navigate the complexities`, `harness the power`, `unlock the potential`, `elevate your`, `supercharge`, `seamlessly`, `game-changing`, `in the ever-evolving`, `dive into`, `look no further`, `let's explore`.
- W8: `powerful`, `seamless`, `robust`, `world-class`, `best-in-class`, `cutting-edge`, `next-gen`, `revolutionary`, `innovative`, `intuitive`, `user-friendly`, `enterprise-grade`, `state-of-the-art`, `frictionless`, `effortless`, `amazing`, `premier`, `leading-edge`. `Game-changing` belongs to W7 only. `robust statistics` is a known technical false positive.
- W9: `the best`, `the fastest`, `the easiest`, `the cheapest`, `the only`, `#1`, `number one`, `leading` plus a following word. Names and digits no longer suppress review. `the leading edge` can be a technical usage; nearby evidence still requires judgment.
- W11: sentence openers `Furthermore`, `Additionally`, `Moreover`, `However`.
- W14: `thousands of`, `millions of`, `countless`. Neither a round number nor a precise number establishes fabrication.

W3 omits common adjectives `excited`, `tired`, `interested`, `worried`. Other adjectival participles can still match. W2 can catch serial lists. Sentence boundaries use a fixed abbreviation list and can misread Markdown tables or unusual abbreviations. State any dismissed hit; do not change the raw score.

## Agent checks: A1-A7

- A1: use one name per concept across a flow.
- A2: make claims concrete and checkable; do not invent numbers to achieve specificity.
- A3: let each sentence answer one question.
- A4: use parallel lists with one nesting level and no more than seven items.
- A5: put actor and verb early.
- A6: give fixes as direct actions with consistent tense and person.
- A7: restore verbs when actions hide in nouns beyond W4's fixed list.

## Results and shipping

At 50 words or more, use the rate to prioritize inspection. Below 2.0 means few lexical candidates. From 2.0 to 5.0, inspect the hits. Above 5.0 means dense candidates. None assigns severity.

Below 50 words, JSON reports `short_sample: true` and a null rate. Text prints raw hits, word count and `rate: n/a`. Zero-word punctuation still reports its hits; it never gets a passing-looking zero rate. Check short replacements for zero actionable hits of the named rules. `--max-score` fails a short sample with raw hits; adjudicate legitimate exceptions separately.

Run from the loaded skill directory:

```sh
python3 <skill-dir>/scripts/copy-lint.py --mode strict extracted-copy.txt
python3 <skill-dir>/scripts/copy-lint.py --mode flavored --json -
```

The script reads and prints; it writes no file. Missing/unreadable inputs return a concise error and exit 2. Invalid UTF-8 bytes in files become replacement characters. If python3 is unavailable, apply W1-W14 manually and disclose that no numeric score was computed.

Keep quoted banned phrases in backticks when discussing them. Mention is not use. Every scored rule gets named in the report, even when the display shows only the top hits.

When rewrites are requested, give replacement text, not only advice. Preserve supported promises, prices and integrations. Missing facts need labeled templates. Lint replacements in their own modes and the report prose in strict mode before output.
