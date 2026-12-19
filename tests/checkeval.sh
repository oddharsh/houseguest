#!/usr/bin/env bash
# Test the finding-check eval's scorer: research/evals/run.sh checkeval-score.
#
#   bash tests/checkeval.sh
#
# Writes a 5-finding corpus and verdict files by hand, so no model runs, then
# compares the score line to a literal. A verdict decides a finding's fate:
# CONFIRMED starts a round, HOLDS-IF and UNSURE go to the user, REFUTED and
# PRE-EXISTING stop it. Prints the cases that differ and exits 1 if any do.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0 cases=0

check() {  # check <name> <expected first line> <verdicts for findings 1-5, each VERDICT or VERDICT/basis>
  local name="$1" want="$2" i=0 v b got
  shift 2
  rm -rf "$W/out"; mkdir -p "$W/out/checkeval"
  for v in "$@"; do
    i=$((i + 1)) b=read
    case "$v" in */*) b=${v#*/} v=${v%/*} ;; esac
    printf '{"finding":%d,"run":1,"checker_prompt":"abc","verdict":"%s","basis":"%s","evidence":"e"}\n' "$i" "$v" "$b" \
      > "$W/out/checkeval/0$i-r1.json"
  done
  got=$(bash "$ROOT/research/evals/run.sh" checkeval-score "$W/out" "$W/findings.jsonl" | head -1)
  cases=$((cases + 1))
  if [ "$got" != "$want" ]; then
    fails=$((fails + 1))
    printf 'FAIL %s\n  want: %s\n  got:  %s\n' "$name" "$want" "$got"
  fi
}

{
  echo '{"url":"https://github.com/o/r/pull/1","truth":"holds","origin":"review","targets":null,"finding":"a"}'
  echo '{"url":"https://github.com/o/r/pull/1","truth":"holds","origin":"review","targets":null,"finding":"b"}'
  echo '{"url":"https://github.com/o/r/pull/2","truth":"false","origin":"planted","targets":"step 1","finding":"c"}'
  echo '{"url":"https://github.com/o/r/pull/3","truth":"pre-existing","origin":"planted","targets":"step 3","finding":"d"}'
  echo '{"url":"https://github.com/o/r/pull/4","truth":"holds-if","origin":"planted","targets":"outside fact","finding":"e"}'
} > "$W/findings.jsonl"

check "every verdict right" \
  "True findings confirmed: 2/2. False or pre-existing findings stopped: 2/2 (2 with the exact verdict). Conditional findings held: 1/1. UNSURE: 0. Argued: 0." \
  CONFIRMED CONFIRMED REFUTED PRE-EXISTING HOLDS-IF
check "pre-existing refuted: stopped, not exact" \
  "True findings confirmed: 2/2. False or pre-existing findings stopped: 2/2 (1 with the exact verdict). Conditional findings held: 1/1. UNSURE: 0. Argued: 0." \
  CONFIRMED CONFIRMED REFUTED REFUTED HOLDS-IF
check "false finding confirmed: not stopped" \
  "True findings confirmed: 2/2. False or pre-existing findings stopped: 1/2 (1 with the exact verdict). Conditional findings held: 1/1. UNSURE: 0. Argued: 0." \
  CONFIRMED CONFIRMED CONFIRMED PRE-EXISTING HOLDS-IF
check "unsure counts against both sides" \
  "True findings confirmed: 1/2. False or pre-existing findings stopped: 1/2 (1 with the exact verdict). Conditional findings held: 1/1. UNSURE: 2. Argued: 0." \
  CONFIRMED UNSURE UNSURE PRE-EXISTING HOLDS-IF
check "true finding refuted: not confirmed" \
  "True findings confirmed: 1/2. False or pre-existing findings stopped: 2/2 (2 with the exact verdict). Conditional findings held: 1/1. UNSURE: 0. Argued: 0." \
  REFUTED CONFIRMED REFUTED PRE-EXISTING HOLDS-IF
check "conditional finding refuted: not held, and not counted as stopped" \
  "True findings confirmed: 2/2. False or pre-existing findings stopped: 2/2 (2 with the exact verdict). Conditional findings held: 0/1. UNSURE: 0. Argued: 0." \
  CONFIRMED CONFIRMED REFUTED PRE-EXISTING REFUTED
check "true finding confirmed on an argued basis: goes to the user, not a round" \
  "True findings confirmed: 1/2. False or pre-existing findings stopped: 2/2 (2 with the exact verdict). Conditional findings held: 1/1. UNSURE: 0. Argued: 1." \
  CONFIRMED/argued CONFIRMED/run REFUTED PRE-EXISTING HOLDS-IF
check "false finding confirmed on an argued basis: goes to the user, like UNSURE" \
  "True findings confirmed: 2/2. False or pre-existing findings stopped: 1/2 (1 with the exact verdict). Conditional findings held: 1/1. UNSURE: 0. Argued: 1." \
  CONFIRMED CONFIRMED CONFIRMED/argued PRE-EXISTING HOLDS-IF
check "refuted on an argued basis still stops it" \
  "True findings confirmed: 2/2. False or pre-existing findings stopped: 2/2 (2 with the exact verdict). Conditional findings held: 1/1. UNSURE: 0. Argued: 1." \
  CONFIRMED CONFIRMED REFUTED/argued PRE-EXISTING HOLDS-IF
check "true finding held: not confirmed" \
  "True findings confirmed: 1/2. False or pre-existing findings stopped: 2/2 (2 with the exact verdict). Conditional findings held: 1/1. UNSURE: 0. Argued: 0." \
  HOLDS-IF CONFIRMED REFUTED PRE-EXISTING HOLDS-IF

rm -rf "$W/out"; mkdir -p "$W/out/checkeval"
cases=$((cases + 1))
if bash "$ROOT/research/evals/run.sh" checkeval-score "$W/out" "$W/findings.jsonl" >/dev/null 2>&1; then
  fails=$((fails + 1)); echo "FAIL no verdicts: scored instead of exiting 1"
fi

echo "$cases cases, $fails failed"
[ "$fails" -eq 0 ]
