#!/usr/bin/env bash
# test-ste-lint.sh: asserts the self-lint band and the fixture scores recorded in
# references/before-after.md and evals/snitch-docwriter/. Exits 1 on drift, 0 when clean.
# The fixture checks are skipped when the evals tree is absent (the skill ships without it).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; L="$HERE/ste-lint.py"; F="$HERE/../../evals/snitch-docwriter/fixtures"; fail=0
score() { python3 "$L" --mode "$1" --json "$2" | python3 -c 'import json,sys;r=json.load(sys.stdin);print(r["words"],r["total"],r["total_per100w"])'; }
check() { got=$(score "$1" "$2"); [ "$got" = "$3" ] && echo "ok    $2: $got" || { echo "DRIFT $2: got [$got] want [$3]"; fail=1; }; }
band=$(score strict "$HERE/../SKILL.md"); python3 -c "import sys;w,t,r=sys.argv[1].split();sys.exit(0 if float(r)<=1.5 else 1)" "$band" && echo "ok    SKILL.md strict $band (band 1.5)" || { echo "DRIFT SKILL.md strict $band exceeds 1.5/100w"; fail=1; }
short=$(printf 'Robust' | python3 "$L" | python3 -c 'import json,sys;r=json.load(sys.stdin);print(r["words"],r["total"],r["short_sample"],r["total_per100w"])'); [ "$short" = "1 1 True None" ] && echo "ok    short sample: $short" || { echo "DRIFT short sample: $short"; fail=1; }
if [ -d "$F" ]; then
  check flavored "$F/before-after-readme/before.md" "154 14 9.09";  check flavored "$F/before-after-readme/after.md" "166 0 0.0"
  check strict   "$F/before-after-error/before.md"  "123 10 8.13";  check strict   "$F/before-after-error/after.md"  "84 0 0.0"
  check flavored "$F/callout-readme-audit/input/README.md" "297 38 12.79"; check strict "$F/strict-error-rewrite/input/error.txt" "125 19 15.2"
  check flavored "$F/human-terms-of-art/input/design-note.md" "425 26 6.12"
else echo "skip  fixtures: $F not present"; fi
exit $fail
