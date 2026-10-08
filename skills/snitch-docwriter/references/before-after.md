# Before / after: what the rewrite actually does

Real model outputs from the 2026 experiment behind this skill: same prompt, baseline
system prompt versus this writing system. Scores are heuristic anti-slop violations per
100 words from `scripts/ste-lint.py` (lower is cleaner). The full texts behind every
score below are stored under `evals/snitch-docwriter/fixtures/`, and the scores were
measured on those files with linter 0.6.0. `scripts/test-ste-lint.sh` re-checks them.

## README intro (flavored mode)

Full texts: `evals/snitch-docwriter/fixtures/before-after-readme/before.md` and
`after.md`.

**Baseline** (154 words, 9.09/100w, 14 hits, 4 em dashes). The opening and closing
sentences:

> Traditional caches miss constantly in LLM workloads because users rarely phrase the
> same question identically — fluxcache solves this by embedding incoming prompts and
> matching them against previously cached queries within a configurable similarity
> threshold. [...] Whether you're building a chatbot, a RAG pipeline, or an agentic
> workflow, fluxcache is designed to slot into your existing stack with minimal
> friction and no vendor lock-in.

What lights up: four em dashes (P2), five sentences over the 25-word cap (S2), two
contractions (S3), two passives (V1), and `leverages` (W2). The marketing phrases
("sensible defaults", "minimal friction and no vendor lock-in") are not W4 words, so the
linter does not see them. Judgment does.

**Rewrite** (166 words, 0.00/100w, 0 em dashes). The first paragraph:

> A normal cache matches requests by exact text. A small change in wording then causes a
> cache miss. fluxcache compares the meaning of a new prompt with the prompts already in
> the cache. If two prompts are close enough in meaning, fluxcache returns the stored
> response instead of a new call to the model. This lowers the number of calls to the
> model and cuts the cost and response time of the application.

Short declaratives, condition before consequence, one name ("the cache") throughout, no
voice, and the same facts. The rewrite is longer than the baseline by 12 words because
it states the embedding step and the three settings as plain facts instead of a list of
"knobs".

## Error message (strict mode, the cleanest result)

Full texts: `evals/snitch-docwriter/fixtures/before-after-error/before.md` and `after.md`.

**Baseline** (123 words, 8.13/100w, 10 hits, 1 banned): a contraction (`You've`), a
rolling-window explanation in one 66-word sentence, a filler frame (`Please note that`),
and `ensures fair access for all users`.

**Rewrite** (84 words, 0.00/100w, 32% fewer words):

> The API allows a maximum of 100 requests per minute for each account. Your application
> sent more requests than this limit allows. The server rejected the extra requests to
> protect the system for all users. The limit counts the requests from the last 60
> seconds, not from the start of each minute.
>
> Check the `Retry-After` header in the response for the exact wait time. Wait for this
> time, then send your request again. To avoid this error, add a delay between retries in
> your client.

Fact → cause → action, in that order. The code span (`Retry-After`) stays untouched. The
rolling-window fact survives as one short sentence instead of a 66-word clause.

## PR description (flavored mode: density without run-ons)

The PR description pair from the experiment is not stored in this repo, so its scores are
not quoted here. The baseline stacked parentheticals into 30 to 40-word sentences
("surfaced immediately to callers with no retry, forcing every call site to implement its
own ad-hoc retry logic"). The rewrite was one action per line, short sentences, same
information. The lesson: the caps do not cost information. They cost only the packaging.

## The pattern

Across both stored pairs the rewrite scores 0.00/100w and loses no facts. When a rewrite
loses a fact, that is a rewrite failure. Restore the fact and split the sentence instead.
