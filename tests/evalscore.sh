#!/usr/bin/env bash
# Test the reviewer eval's scorer: research/evals/run.sh score.
#
#   bash tests/evalscore.sh
#
# Writes 4 cases' answer keys and judge verdicts by hand, so no model runs, then
# compares the score lines to literals: recall, noise, and both split by the
# Basis the reviewer gave each finding. A judge.json from before the reviewer
# tagged a basis counts as "none". Prints the cases that differ and exits 1 if
# any do.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0 cases=0

keyed() {  # keyed <case> <set> <judge.json>
  mkdir -p "$W/out/keys/$1"
  printf '{"set":"%s","url":"https://github.com/o/r/pull/%s","agent":null,"kind":null}\n' "$2" "$1" \
    > "$W/out/keys/$1/case.json"
  printf '%s\n' "$3" > "$W/out/keys/$1/judge.json"
}

keyed 1 recall '{"verdict":"changes","hit":true,"hit_rank":2,"findings":[
  {"summary":"name","class":"nit","basis":"argued"},{"summary":"the reason","class":"blocking","basis":"read"}]}'
keyed 2 recall '{"verdict":"merge","hit":false,"hit_rank":null,"findings":[
  {"summary":"a guess","class":"blocking","basis":"argued"}]}'
keyed 3 noise '{"verdict":"changes","hit":null,"hit_rank":null,"findings":[
  {"summary":"a guess","class":"blocking","basis":"argued"},{"summary":"ran it","class":"blocking","basis":"run"},
  {"summary":"style","class":"nit","basis":"read"}]}'
keyed 4 noise '{"verdict":"changes","hit":null,"hit_rank":null,"findings":[
  {"summary":"old judge","class":"blocking"}]}'

got=$(bash "$ROOT/research/evals/run.sh" score "$W/out" | sed -n '1,5p')
want="Recall: 1/2 maintainer reasons named (0 as the first finding).
Noise: 2/2 clean PRs got a blocking finding; 1.5 blocking findings per clean PR; 0/2 called mergeable.
Hits by the basis of the finding that hit: run 0, read 1, argued 0, none 0.
Blocking findings on clean PRs by basis: run 1, read 0, argued 1, none 1.
Nits on every PR by basis: run 0, read 1, argued 1, none 0."
cases=$((cases + 1))
if [ "$got" != "$want" ]; then
  fails=$((fails + 1))
  printf 'FAIL score lines\n  want: %s\n  got:  %s\n' "$want" "$got"
fi

got=$(jq -c '.noise.by_basis' "$W/out/scores.json")
cases=$((cases + 1))
if [ "$got" != '{"run":1,"read":0,"argued":1,"none":1}' ]; then
  fails=$((fails + 1))
  printf 'FAIL scores.json noise.by_basis\n  got: %s\n' "$got"
fi

echo "$cases cases, $fails failed"
[ "$fails" -eq 0 ]
