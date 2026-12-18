#!/usr/bin/env bash
# Test the flow for sending a fork rule back upstream as a test (forks.md, "Sending something
# back"; proof.md, "Pinning tests") on a local repo whose tz() returns UTC:
#   1. prove.sh's default red has nothing to revert on a test-only branch.
#   2. A planted commit that breaks the rule, passed as --red-ref, proves the test.
#   3. A plant that misses the rule, or carries a second change, fails the proof.
#   4. The plant never reaches the branch.
#   5. next.sh routes the intent check's verdict the way forks.md says.
#
#   bash tests/pinning.sh
#
# Prints the cases that differ and exits 1 if any do. Needs git; touches no network.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
S="$ROOT/skills/oss-pr/scripts"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

cases=0 failed=0
miss() { failed=$((failed + 1)); printf 'FAIL %s\n' "$1"; }
same() {  # same <what> <got> <want>
  cases=$((cases + 1))
  [ "$2" = "$3" ] || miss "$1
  got:  $2
  want: $3"
}

R="$W/repo"; git init -q -b main "$R"; cd "$R" || exit 1
printf 'tz() { echo UTC; }\n\nenc() { echo utf-8; }\n' > lib.sh
git add -A; git commit -q -m "Add tz and enc"
# The fork's rule, as upstream's test: tz() defaults to UTC.
git checkout -q -b pin; mkdir tests
echo '. ./lib.sh; [ "$(tz)" = UTC ] || { echo "default timezone changed"; exit 1; }' > tests/tz_test.sh
git add -A; git commit -q -m "Pin the default timezone"
pin=$(git rev-parse HEAD)
plant() {  # plant <name> <sed script>: a local commit off pin that changes lib.sh
  git checkout -q -b "$1" pin; sed -i.bak "$2" lib.sh; rm -f lib.sh.bak
  git commit -q -a -m "$1"; git checkout -q pin
}
plant plant-rule 's/echo UTC/echo local/'
plant plant-miss 's/echo utf-8/echo latin1/'
plant plant-extra 's/echo UTC/echo local/; s/echo utf-8/echo latin1/'

P="$R/.git/houseguest/pin/proof.md"
prove() { bash "$S/prove.sh" "$@" --runs 1 --flake 1 -- bash tests/tz_test.sh > "$W/out" 2>&1; echo "rc=$?"; }
line() { sed -n "s/^$1//p" "$P"; }

# --- 1. The default red has nothing to revert ------------------------------------------
same "default red: a test-only branch has no fix to revert" "$(prove --base main) $(cat "$W/out")" \
  "rc=2 prove.sh: no non-test files changed since main; nothing to revert"

# --- 2. A plant that breaks the rule proves the test -------------------------------------
same "rule plant: prove.sh exits clean" "$(prove --red-ref plant-rule --expect 'default timezone changed')" "rc=0"
same "rule plant: PASS" "$(line 'STATUS: ')" "PASS"
same "rule plant: red fails with the test's own message" "$(line '- Red (no fix): ')" "failed 1/1, 1 matched \`default timezone changed\`"
same "rule plant: the test catches every planted hunk" "$(line 'COVERAGE: ')" "1/1 fix hunks caught by the test"

# --- 4. The plant stays local ---------------------------------------------------------------
same "rule plant: the branch is back on the pin commit" "$(git branch --show-current) $(git rev-parse HEAD)" "pin $pin"
same "rule plant: the tree is clean" "$(git status --porcelain)" ""
git merge-base --is-ancestor plant-rule HEAD; same "rule plant: the plant isn't in the branch" "$?" "1"

# --- 3. Plants that don't prove anything ------------------------------------------------------
prove --red-ref plant-miss --expect 'default timezone changed' >/dev/null
same "missed plant: red passes, so the proof fails" "$(line 'STATUS: ')" \
  "FAIL (red failed only 0/1, so the test may not cover the fix; 1 of 1 fix hunks untested, see Coverage)"
prove --red-ref plant-extra --expect 'default timezone changed' >/dev/null
same "extra plant: the second change shows as untested" "$(line 'STATUS: ')" "FAIL (1 of 2 fix hunks untested, see Coverage)"
same "extra plant: the untested hunk is named" "$(grep '^- UNCOVERED' "$P")" \
  "- UNCOVERED lib.sh:3: reverting this hunk alone leaves the test green (enc() { echo utf-8; })"

# --- 5. next.sh routes the intent verdict ----------------------------------------------------
L="$R/.git/houseguest/pin"
route() {  # route <intent verdict> <recon decision>: next.sh's first two lines
  printf 'VERDICT: %s\nBasis: docs/time.md\n' "$1" > "$L/intent.md"
  printf 'DECISION: %s\nReason: fork rule\n- Room: guest\n- Source: fork vendor/lib/FORK.md, rule "tz() defaults to UTC"\n- AI policy: none found\n- Arrival: ARRIVAL: pr=CLEAR issue=CLEAR ai-notes=NONE\n- Reproduces on: n/a: not a bug fix\n' "$2" > "$L/recon.md"
  bash "$S/next.sh" "$L" | head -2
}
same "INTENDED and DOCS: recon holds" "$(route INTENDED DOCS)" \
  "NEXT: phase 2 style fingerprint (references/style.md)
  why: style.md missing: run oss-pr phase 2 (style fingerprint)"
same "NO RECORD and GO: recon holds" "$(route 'NO RECORD' GO)" \
  "NEXT: phase 2 style fingerprint (references/style.md)
  why: style.md missing: run oss-pr phase 2 (style fingerprint)"
same "NO RECORD and DOCS: a docs job needs the intent check's citation" "$(route 'NO RECORD' DOCS)" \
  "NEXT: phase 1 recon (references/recon.md)
  why: recon decided DOCS, but intent.md doesn't say the behavior is INTENDED: a docs change needs the intent check's citation behind it"
same "INTENDED and GO: ask the maintainers first" "$(route INTENDED GO)" \
  "NEXT: phase 1 recon (references/recon.md)
  why: the intent check found this behavior intended (docs/time.md), and names no factual error behind it: recon should ASK the maintainers first"

echo "$cases cases, $failed failed"
[ "$failed" = 0 ]
