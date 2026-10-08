#!/usr/bin/env python3
"""ste-lint.py: deterministic anti-slop scorer for snitch-docwriter.

Every check below is keyed to a rule ID in references/rules.md (W2, W4, W5, V1, V2, V4,
V5, S2, S3, P1, P2, T1), listed in RULE_LABELS. rules.md's own "linted" column names
exactly which of its 21 rule IDs this script can check. The rest (W1, W3, W6, S1, S4, S5,
V3, T2, T3, listed in NOT_LINTED) need human judgment, not a regex.

Score = total violations per 100 words. The rate is length-normalized and noisy under 50
words, so a sample under 50 words reports `short_sample: true`, raw hits, and no rate.
Target bands (see SKILL.md): strict <= 1.5/100w, flavored <= 2.5/100w. W4 and W5 hits are
rejected in both modes after adjudication (rules.md), so `banned_word_hits` is the count a
reviewer must clear or justify, regardless of the score band. Every hit is a candidate:
exact labels, terms of art, quoted output, and necessary uncertainty can justify keeping
it. The per-rule adjudication notes in RULE_NOTES travel with the output.

Mode differences implemented here (rules.md, "Mode differences"):
  S2 cap   strict applies the 20-word instruction cap to every sentence; flavored uses the
           25-word descriptive cap.
  W2       `whilst` and `amongst` count in flavored mode only. Strict follows the requested
           dialect (W6), and en-GB prose uses both words.

Usage:
  python3 ste-lint.py file.md [more files, globs, or directories]   # per-file table, flavored
  python3 ste-lint.py --evidence file.md        # file:line + rule ID + sentence per hit
  python3 ste-lint.py --mode strict file.md     # strict: 20-word cap, whilst/amongst not counted
  python3 ste-lint.py --json file.md            # full JSON per file, with evidence
  python3 ste-lint.py < draft.txt               # JSON detail on stdin, flavored
  python3 ste-lint.py --mode strict < draft.txt # JSON detail on stdin, strict
  python3 ste-lint.py --help

Exit status: 0 on success, 2 when an input cannot be read or an option is invalid.

Every hit carries the 1-based line of the source file it came from, so an audit finding
can cite file:line with the exact sentence and the rule ID (SKILL.md's finding format).
A sentence that breaks one rule twice is counted twice and reported once.

What is masked before scoring (line numbers survive): a leading YAML frontmatter block,
fenced code blocks, inline code spans (shown as `…` in evidence), URLs, markdown link
targets, GitHub callout markers such as `[!WARNING]`, and the `>` blockquote prefix. The
quoted or callout prose behind that prefix is scored. Markdown table rows (any line
containing "|") are dropped, not blanked: a substitution table like rules.md's own W2
table would otherwise score as a pile of rule violations. Curly apostrophes and quotes are
normalized to ASCII so pasted text and typed text count the same words.
"""
import argparse
import glob
import json
import os
import re
import sys

RULE_LABELS = {
    "W2": "short word wins (W2)", "W4": "marketing adjective (W4)", "W5": "filler frame (W5)",
    "V1": "passive voice (V1)", "V2": "nominalization (V2)", "V4": "-ing main verb (V4)",
    "V5": "phrasal verb (V5)", "S2": "sentence length cap (S2)", "S3": "contraction (S3)",
    "P1": "semicolon (P1)", "P2": "em dash (P2)", "T1": "paragraph length/topic (T1)",
}
# Rule IDs from references/rules.md that need human judgment. No check below covers them.
NOT_LINTED = ["W1", "W3", "W6", "S1", "S4", "S5", "V3", "T2", "T3"]

# The adjudication clauses rules.md attaches to the rules that misfire most often. They
# are printed under the evidence and carried in the JSON so a reader of the output sees
# them without opening rules.md.
RULE_NOTES = {
    "W2": "candidate only: W2 covers the verb or adverb sense. Exact labels, terms of art "
          "(acquire the lock), and the requested dialect stay. `ensure` becomes `make sure` "
          "only where meaning survives.",
    "W4": "candidate only: a literal or technical sense (unlock the device, robust regression) "
          "is not promotional use.",
    "V1": "candidate only: passive stays when the actor is unknown or irrelevant.",
    "S2": "the cap counts words after code spans, URLs, and links are masked.",
}

# W2: the "Not" column of rules.md's substitution table, with plain inflections of the
# same words (en-US and en-GB), never a word the table does not name. Noun-only forms
# such as `beginning` are left out: W2 covers the verb or adverb sense.
W2_WORDS = ["begin", "begins", "began", "begun", "commence", "commences", "commenced",
    "commencing", "initiate", "initiates", "initiated", "initiating", "utilize", "utilizes",
    "utilized", "utilizing", "utilise", "utilises", "utilised", "utilising", "leverage",
    "leverages", "leveraged", "leveraging", "facilitate", "facilitates", "facilitated",
    "facilitating", "ensure", "ensures", "ensured", "ensuring", "prior to", "subsequent to",
    "regarding", "concerning", "obtain", "obtains", "obtained", "obtaining", "acquire",
    "acquires", "acquired", "acquiring", "demonstrate", "demonstrates", "demonstrated",
    "demonstrating", "additionally", "furthermore", "moreover", "numerous", "myriad",
    "a plethora of", "in order to", "comprehensive", "comprehensively"]
# Counted in flavored mode only. en-GB prose uses both, and strict follows the dialect (W6).
W2_FLAVORED_ONLY = ["whilst", "amongst"]

# W2 look-alikes that are not the verb or adverb sense. Each pattern names a context in
# which the matched word is a noun, an adjective, or a term of art.
W2_SKIP = [
    # `leverage` as a noun: "the leverage ratio", "financial leverage", "use leverage"
    re.compile(r"\b(?:the|a|an|this|that|its|their|our|your|his|her|of|with|use|uses|used|"
               r"using|more|less|high|higher|low|lower|financial|operating|net|gross)\s+"
               r"leverage\b", re.I),
    re.compile(r"\bleverage\s+(?:ratio|ratios|point|points|effect|effects)\b", re.I),
    # `concerning` as an adjective: "a concerning trend", "is concerning"
    re.compile(r"\b(?:a|an|the|very|more|most|less|quite|is|are|was|were|be|been|being|"
               r"seems|seemed|looks|looked)\s+concerning\b", re.I),
    # `acquire` as a concurrency term of art
    re.compile(r"\bacquir(?:e|es|ed|ing)\s+(?:the|a|an|this|that|each|its|their|both|all|"
               r"two|another)?\s*(?:read\s+|write\s+|shared\s+|exclusive\s+|global\s+)?"
               r"(?:lock|locks|mutex|mutexes|semaphore|semaphores|lease|leases|latch|latches)\b",
               re.I),
]

# W4: marketing adjectives, verbatim from rules.md plus plain inflections. Rejected in
# both modes after adjudication.
W4_MARKETING = ["seamless", "seamlessly", "robust", "powerful", "cutting-edge", "effortless",
    "effortlessly", "world-class", "next-generation", "revolutionary", "blazing",
    "lightning-fast", "elegant", "delightful", "turnkey", "best-in-class", "state-of-the-art",
    "game-changing", "first-class", "battle-tested", "enterprise-grade", "supercharge",
    "unlock", "unlocks", "unleash", "unleashes", "empower", "empowers"]

# W4 literal or technical senses that are not promotional use.
W4_SKIP = [
    # unlocking a real thing
    re.compile(r"\bunlock(?:s|ed|ing)?\s+(?:the|a|an|this|that|your|its|each|every|my|our)\s+"
               r"(?:\w+\s+)?(?:device|devices|screen|phone|door|doors|account|accounts|file|"
               r"files|lock|keychain|disk|volume|bootloader|user|users|card|sim|row|rows|"
               r"table|tables|mutex|record|records|wallet|session|vault|key|keys)\b", re.I),
    # robust as a statistical or control-theory term
    re.compile(r"\brobust\s+(?:regression|statistics|statistic|estimator|estimators|"
               r"estimation|standard\s+errors|control|optimization|optimisation|covariance|"
               r"scaler|scaling|to\b)", re.I),
    # first-class as a programming-language term
    re.compile(r"\bfirst-class\s+(?:functions?|values?|citizens?|objects?|types?|modules?|"
               r"continuations?)\b", re.I),
]

# W5: filler frames, verbatim from rules.md. Rejected in both modes after adjudication.
W5_FILLER = ["it is important to note", "it should be noted", "it is worth noting",
    "please note that", "due to the fact that", "in the event that", "a variety of",
    "aforementioned", "henceforth", "therein"]

# V2: the verb phrases rules.md names, plus "___tion of" when a light verb precedes it.
# "The configuration of the proxy" is a noun phrase and is not a hit. "Make a configuration
# of the proxy" hides the verb and is.
V2_VERB_PHRASES = re.compile(
    r"\b(?:perform(?:s|ed|ing)?|conduct(?:s|ed|ing)?|carry out|carries out|carried out|"
    r"carrying out|make use of|makes use of|made use of|making use of)\b", re.I)
V2_LIGHT_VERB = (r"(?:perform(?:s|ed|ing)?|conduct(?:s|ed|ing)?|carr(?:y|ies|ied|ying)\s+out|"
                 r"make|makes|made|making|do|does|did|doing|undertake|undertakes|undertook|"
                 r"undertaken|undertaking|provide|provides|provided|providing|give|gives|gave|"
                 r"given|giving)")
V2_TION_OF = re.compile(
    rf"\b{V2_LIGHT_VERB}\s+(?:an?\s+|the\s+|its\s+|their\s+|your\s+)?(?:\w+\s+)?\w{{4,}}tion\s+of\b",
    re.I)

# V5: the phrasal verbs rules.md names (plus plain inflections).
V5_PHRASAL = ["spin up", "spins up", "spun up", "spinning up", "reach out", "reaches out",
    "reached out", "reaching out", "dive into", "dives into", "dived into", "diving into",
    "kick off", "kicks off", "kicked off", "kicking off", "roll out", "rolls out",
    "rolled out", "rolling out", "tear down", "tears down", "tore down", "tearing down",
    "ramp up", "ramps up", "ramped up", "ramping up"]

BE = r"(?:am|is|are|was|were|be|been|being)"
PP_IRREG = r"(?:done|made|sent|read|built|kept|held|set|put|run|written|shown|given|taken|found|got|gotten|seen|known|thrown|drawn)"

# V1: a form of "be" plus a word that ends in "ed" is not enough to make a passive. Two
# classes of false positive are excluded here: words that only look like participles ("the
# light is red"), and participles that work as a plain adjective after "be" ("the flag is
# enabled" states a condition, it does not report an action). A named actor overrides the
# list, because "the value is fixed by the migration" is a real passive.
ED_NOT_PASSIVE = {
    # not participles at all: nouns and adjectives that happen to end in "ed"
    "red", "bed", "wed", "fed", "led", "shed", "sled", "bred", "sacred", "hundred",
    "naked", "wicked", "aged", "indeed", "need", "seed", "feed", "deed", "speed",
    "breed", "greed", "creed", "embed", "united",
    # participles that read as a plain adjective after a form of "be"
    "fixed", "closed", "limited", "required", "related", "detailed", "advanced",
    "complicated", "tired", "interested", "excited", "pleased", "concerned", "involved",
    "based", "dedicated", "experienced", "qualified", "skilled", "prepared", "supposed",
    "satisfied", "worried", "surprised", "confused", "connected", "enabled", "disabled",
    "deprecated", "expected", "supported", "unchanged", "unused",
}

# V4: same problem in the other direction. A form of "be" plus a word that ends in "ing"
# is a progressive verb only when the word is a verb. "There is nothing here", "the file
# is missing", and "the text is marketing" are a pronoun, an adjective, and a noun.
ING_NOT_VERB = {
    # nouns and pronouns that end in "ing"
    "nothing", "something", "anything", "everything", "thing", "morning", "evening",
    "spring", "string", "ceiling", "king", "ring", "wing", "sibling", "offspring",
    "during", "sterling", "marketing", "meeting", "warning", "setting", "heading",
    "wording", "spelling", "ending", "opening", "feeling",
    # participles that read as a plain adjective after a form of "be"
    "missing", "interesting", "exciting", "willing", "pending", "outstanding",
    "confusing", "misleading", "surprising", "promising", "existing", "remaining",
    "corresponding", "ongoing", "boring", "amazing", "encouraging", "disappointing",
    "conflicting", "binding",
}

V1_CANDIDATE = re.compile(rf"\b{BE}\s+(\w+ed|{PP_IRREG})\b(\s+by\b)?", re.I)
V4_CANDIDATE = re.compile(rf"\b{BE}\s+(\w+ing)\b", re.I)

# S3: a fixed list of actual contracted forms, not a generic "'s" suffix (which would
# also match a plain possessive like "the rule's scope" and false-positive).
CONTRACTIONS = r"\b(?:don't|doesn't|didn't|isn't|aren't|wasn't|weren't|can't|won't|wouldn't|" \
    r"couldn't|shouldn't|it's|that's|there's|here's|what's|who's|let's|" \
    r"[Ii]'m|you're|we're|they're|[Ii]'ve|you've|we've|they've|" \
    r"[Ii]'ll|you'll|we'll|they'll|he'll|she'll|it'll|" \
    r"[Ii]'d|you'd|we'd|they'd|he'd|she'd|it'd|he's|she's)\b"
CONTRACTIONS_RE = re.compile(CONTRACTIONS, re.I)

# Abbreviations that end in a period but do not end a sentence.
ABBREVS = {"e.g", "i.e", "vs", "etc", "no", "mr", "mrs", "ms", "dr", "st", "approx", "cf",
           "fig", "figs", "eq", "sec", "ch", "vol", "u.s", "a.m", "p.m", "min", "max"}

CODE_MARK = "`…`"


def _blank_but_keep_lines(m):
    """Replacement that erases a match and keeps its newlines, so line numbers survive."""
    return "\n" * m.group(0).count("\n")


def mask(text):
    """Erase everything that is not prose, one line number for one line.

    Fenced blocks, frontmatter, URLs, link targets, and callout markers are erased. An
    inline code span becomes CODE_MARK so a sentence that starts with a code span still
    starts a sentence. The `>` blockquote prefix is erased and the quoted prose kept."""
    t = text.replace("’", "'").replace("‘", "'")
    t = t.replace("“", '"').replace("”", '"')
    t = re.sub(r"\A---\r?\n.*?\r?\n---[ \t]*(?:\r?\n|\Z)", _blank_but_keep_lines, t, flags=re.S)
    t = re.sub(r"```.*?```", _blank_but_keep_lines, t, flags=re.S)
    t = re.sub(r"`[^`]*`", lambda m: CODE_MARK + "\n" * m.group(0).count("\n"), t)
    t = re.sub(r"\]\([^)\n]*\)", "]", t)
    t = re.sub(r"https?://[^\s)>\]]+", "", t)
    t = re.sub(r"^([ \t]*)>[ \t]?", r"\1", t, flags=re.M)
    t = re.sub(r"^[ \t]*\[![A-Za-z]+\][ \t]*", "", t, flags=re.M)
    return t


def prose_lines(text):
    """(line number, text) pairs for the prose lines only, 1-based.

    Markdown table rows are dropped, not blanked: a dropped row must not split the
    paragraph around it."""
    out = []
    for i, line in enumerate(mask(text).split("\n"), start=1):
        if "|" in line:
            continue
        out.append((i, line))
    return out


def blocks(lines):
    """Group (line number, text) pairs into blocks. A blank line ends a block, and each
    list item (any nesting level) starts one. T2 already makes a list a vertical run of
    one-action items, not a T1 paragraph, so a 5-item list (nested sub-bullets included)
    must not fail T1's six-sentence cap as if it were one flowing paragraph."""
    out, cur = [], []
    for lineno, line in lines:
        if not line.strip():
            if cur:
                out.append(cur)
                cur = []
            continue
        if cur and re.match(r"^\s*(?:[-*+]|\d+[.)])\s", line):
            out.append(cur)
            cur = []
        cur.append((lineno, line))
    if cur:
        out.append(cur)
    return out


def _unwrap(block):
    """Join a block's soft-wrapped markdown lines into one flat string, after stripping
    the block's own leading heading/list marker. Markdown wraps prose at a fixed column,
    not at sentence boundaries, so scoring line-by-line would count each wrapped line as
    its own "sentence" and hide real long sentences and paragraphs. Returns the flat
    string and the (offset, line number) mark of every line inside it."""
    parts, marks, pos = [], [], 0
    for lineno, line in block:
        s = line.strip()
        if not s:
            continue
        if not parts:
            s = re.sub(r"^#{1,6}\s*", "", s)
            s = re.sub(r"^(?:[-*+]|\d+[.)])\s+", "", s)
            if not s:
                continue
        else:
            pos += 1  # the space that joins this line to the previous one
        marks.append((pos, lineno))
        parts.append(s)
        pos += len(s)
    return " ".join(parts), marks


SENTENCE_BREAK = re.compile(r"(?<=[.!?:])\*{0,2}\s+(?=[A-Z0-9\"'\-*`(\[])")


def _line_at(marks, offset):
    """The source line a flat-string offset came from."""
    lineno = marks[0][1] if marks else 0
    for start, n in marks:
        if start > offset:
            break
        lineno = n
    return lineno


def _ends_with_abbrev(seg):
    tok = re.search(r"([\w.]+)\.$", seg.rstrip())
    return bool(tok) and tok.group(1).lower().rstrip(".") in ABBREVS


def _split_sentences(flat, marks):
    """(line number, sentence) pairs for one block."""
    out, start = [], 0
    for m in list(SENTENCE_BREAK.finditer(flat)) + [None]:
        end = m.start() if m else len(flat)
        if m and _ends_with_abbrev(flat[start:end]):
            continue
        seg = flat[start:end]
        lead = len(seg) - len(seg.lstrip())
        seg = seg.strip()
        if seg and wc(seg):
            out.append((_line_at(marks, start + lead), seg))
        start = m.end() if m else len(flat)
    return out


def sentences(text):
    """(line number, sentence) pairs for a whole document."""
    out = []
    for block in blocks(prose_lines(text)):
        flat, marks = _unwrap(block)
        if flat:
            out += _split_sentences(flat, marks)
    return out


def wc(s):
    return len(re.findall(r"[A-Za-z0-9][A-Za-z0-9'\-/]*", s))


def _spans(text, phrases):
    """(start, end, phrase) for every case-insensitive whole-word match of any phrase."""
    out = []
    low = text.lower()
    for ph in phrases:
        for m in re.finditer(r"(?<![a-z])" + re.escape(ph) + r"(?![a-z])", low):
            out.append((m.start(), m.end(), ph))
    return out


def _inside_any(span, skip_spans):
    return any(a <= span[0] and span[1] <= b for a, b in skip_spans)


def count_ci(text, phrases, skip=()):
    """Count phrase matches, minus those that sit inside a match of a skip pattern."""
    skip_spans = [(m.start(), m.end()) for pat in skip for m in pat.finditer(text)]
    hits = [ph for s, e, ph in _spans(text, phrases) if not _inside_any((s, e), skip_spans)]
    return len(hits), hits


def count_v1(text):
    """Passives, with the adjectival and look-alike forms in ED_NOT_PASSIVE excluded
    unless the sentence names the actor ("... is fixed by the migration")."""
    n = 0
    for m in V1_CANDIDATE.finditer(text):
        if m.group(2) or m.group(1).lower() not in ED_NOT_PASSIVE:
            n += 1
    return n


def count_v4(text):
    """Progressive main verbs, with the nouns and adjectives in ING_NOT_VERB excluded."""
    return sum(1 for m in V4_CANDIDATE.finditer(text) if m.group(1).lower() not in ING_NOT_VERB)


def count_v2(text):
    """Named verb phrases, plus light verb + "___tion of" where the light verb is not
    already one of the named phrases (so "perform a validation of" counts once)."""
    phrase_spans = [(m.start(), m.end()) for m in V2_VERB_PHRASES.finditer(text)]
    n = len(phrase_spans)
    for m in V2_TION_OF.finditer(text):
        if not any(a <= m.start() < b for a, b in phrase_spans):
            n += 1
    return n


def lint(text, mode="flavored"):
    sents = sentences(text)
    words = sum(wc(s) for _, s in sents)
    short = words < 50

    # S2: rules.md caps instructions at 20 words and descriptive sentences at 25. A
    # script cannot tell the two apart, so strict mode (procedures, error messages: mostly
    # instructions) uses the 20-word cap and flavored (mostly descriptive prose) uses 25.
    cap = 20 if mode == "strict" else 25
    w2_words = W2_WORDS + (W2_FLAVORED_ONLY if mode == "flavored" else [])

    v = {k: 0 for k in RULE_LABELS}
    evidence, w4h, w5h, longs = [], [], [], []

    def hit(rule, n, lineno, sentence):
        if n <= 0:
            return
        v[rule] += n
        evidence.append({"rule": rule, "line": lineno, "sentence": sentence})

    for lineno, s in sents:
        n = wc(s)
        if n > cap:
            longs.append(n)
            hit("S2", 1, lineno, s)
        hit("P1", s.count(";"), lineno, s)
        hit("P2", s.count("—"), lineno, s)  # em dash only. P2 does not ban the en dash.
        hit("S3", len(CONTRACTIONS_RE.findall(s)), lineno, s)
        hit("V1", count_v1(s), lineno, s)
        hit("V4", count_v4(s), lineno, s)
        hit("V2", count_v2(s), lineno, s)
        hit("V5", count_ci(s, V5_PHRASAL)[0], lineno, s)
        hit("W2", count_ci(s, w2_words, W2_SKIP)[0], lineno, s)
        c4, h4 = count_ci(s, W4_MARKETING, W4_SKIP); w4h += h4
        hit("W4", c4, lineno, s)
        c5, h5 = count_ci(s, W5_FILLER); w5h += h5
        hit("W5", c5, lineno, s)

    for block in blocks(prose_lines(text)):
        flat, marks = _unwrap(block)
        if flat and len(_split_sentences(flat, marks)) > 6:
            hit("T1", 1, block[0][0], flat[:120])

    total = sum(v.values())
    return {
        "mode": mode,
        "words": words, "sentences": len(sents),
        "short_sample": short,
        "violations": v, "rule_labels": RULE_LABELS, "not_linted": NOT_LINTED,
        "total": total,
        "total_per100w": None if short else round(total * 100.0 / words, 2),
        "banned_word_hits": v["W4"] + v["W5"],
        "longest_sentence_words": (max(longs) if longs else max((wc(s) for _, s in sents), default=0)),
        "sample_marketing": list(dict.fromkeys(w4h))[:6],
        "sample_filler": list(dict.fromkeys(w5h))[:6],
        "notes": {k: RULE_NOTES[k] for k in RULE_NOTES if v.get(k)},
        "evidence": sorted(evidence, key=lambda e: (e["line"], e["rule"])),
    }


def summary_line(name, r):
    rate = "   n/a" if r["total_per100w"] is None else f"{r['total_per100w']:6.2f}"
    flag = " short_sample" if r["short_sample"] else ""
    return (f"{name:32} words={r['words']:4d} total={r['total']:3d} "
            f"per100w={rate} banned={r['banned_word_hits']:2d} "
            f"mode={r['mode']}{flag}")


def expand_paths(paths):
    """Globs expand, directories yield their .md files recursively, plain paths pass."""
    out = []
    for p in paths:
        if any(c in p for c in "*?["):
            out += sorted(glob.glob(p, recursive=True))
        elif os.path.isdir(p):
            out += sorted(glob.glob(os.path.join(p, "**", "*.md"), recursive=True))
        else:
            out.append(p)
    return out


def main(argv=None):
    ap = argparse.ArgumentParser(
        prog="ste-lint.py",
        description="Deterministic anti-slop scorer for snitch-docwriter: violations per 100 "
                    "words, keyed by rules.md rule ID. With no path, reads stdin and prints JSON.",
        epilog="Exit status 2 means an input could not be read.")
    ap.add_argument("paths", nargs="*", metavar="PATH",
                    help="markdown or text files, globs, or directories (.md files inside)")
    ap.add_argument("--mode", choices=("strict", "flavored"), default="flavored",
                    help="strict: 20-word cap on every sentence, whilst/amongst not counted "
                         "(default: flavored)")
    ap.add_argument("--evidence", action="store_true",
                    help="print file:line, rule ID, and sentence for every hit")
    ap.add_argument("--json", action="store_true", dest="as_json",
                    help="print full JSON per file instead of the table")
    args = ap.parse_args(argv)

    if not args.paths:
        print(json.dumps(lint(sys.stdin.read(), args.mode), indent=2))
        return 0

    rc = 0
    for f in expand_paths(args.paths):
        try:
            with open(f, encoding="utf-8", errors="replace") as fh:
                text = fh.read()
        except OSError as exc:
            print(f"ste-lint: cannot read {f}: {exc.strerror or exc}", file=sys.stderr)
            rc = 2
            continue
        r = lint(text, args.mode)
        if args.as_json:
            print(json.dumps({"file": f, **r}, indent=2))
            continue
        print(summary_line(os.path.basename(f), r))
        if args.evidence:
            for e in r["evidence"]:
                print(f"  {f}:{e['line']}  {RULE_LABELS[e['rule']]}  {e['sentence']}")
            for rule, note in r["notes"].items():
                print(f"  note {rule}: {note}")
    return rc


if __name__ == "__main__":
    sys.exit(main())
