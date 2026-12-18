#!/usr/bin/env bash
# Shows each refusal in next.sh is load-bearing: switch it off, and tests/gate.sh must fail.
#
#   bash tests/controls.sh [--jobs N]
#
# Every `return 1` in next.sh is one way a phase refuses. For each, this copies the repo, turns
# that one `return 1` into `return 0`, and runs the copy's tests/gate.sh. A refusal whose removal
# no case notices is a guard nothing tests: a later edit could drop it and stay green. After
# Rattle's controls (antt/docs/soundness-ledger.md), which remove a premise and show what false
# statement it then admits.
#
# Prints "caught N of M" and each survivor, and exits 1 if any survivor isn't in ARGUED below.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
NEXT=skills/oss-pr/scripts/next.sh
jobs=4; [ "${1:-}" = --jobs ] && jobs="$2"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

# Refusals that can't change a verdict, each with why. Matched against the line's text, so a
# moved line keeps its entry and an edited one has to be argued again.
ARGUED='
[ -f "$ledger/pr-body.md" ] || return 1
  Off, p_final passes a missing body unchecked. p_copy, an earlier phase, refuses a missing body
  anyway, so the gate still blocks and next.sh prints the same thing (run on 2026-12-18).
'

# One tracked-files copy to clone from, so each mutant starts from the same tree.
(cd "$ROOT" && git ls-files -z | tar --null -T - -cf -) | (mkdir "$W/src" && cd "$W/src" && tar -xf -)

sites=$(grep -n 'return 1' "$ROOT/$NEXT" | cut -d: -f1)
mutant() {  # mutant <line>: prints "caught <line>" or "survived <line>"
  local n="$1" d="$W/m$1"
  cp -R "$W/src" "$d"
  sed -i.orig "${n}s/\(.*\)return 1/\1return 0/" "$d/$NEXT"
  if cmp -s "$d/$NEXT" "$d/$NEXT.orig"; then echo "unchanged $n"; return; fi
  if GATE_FAILFAST=1 bash "$d/tests/gate.sh" >/dev/null 2>&1; then echo "survived $n"; else echo "caught $n"; fi
  rm -rf "$d"
}
export -f mutant; export W NEXT
results=$(printf '%s\n' $sites | xargs -P "$jobs" -I{} bash -c 'mutant "$1"' _ {} | sort -k2 -n)

planted=$(printf '%s\n' "$results" | grep -c .)
caught=$(printf '%s\n' "$results" | grep -c '^caught')
echo "caught $caught of $planted refusals in $NEXT"
bad=0
while read -r what n; do
  [ "$what" = caught ] && continue
  text=$(sed -n "${n}p" "$ROOT/$NEXT" | sed -E 's/^[[:space:]]+//')
  if [ "$what" = survived ] && printf '%s' "$ARGUED" | grep -q -F -- "$text"; then
    echo "argued $NEXT:$n: $text"
  else
    bad=1; echo "FAIL $what $NEXT:$n: $text"
  fi
done <<< "$results"
exit "$bad"
