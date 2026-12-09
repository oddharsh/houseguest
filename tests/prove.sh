#!/usr/bin/env bash
# Test for skills/oss-pr/scripts/prove.sh's --suite handling.
#
#   bash tests/prove.sh
#
# Builds a repo whose suite already fails one test on main, proves branches against it, and
# compares each proof's STATUS line to a literal. Prints the cases that differ and exits 1 if any
# do. Needs git; touches no network and nothing outside a temp directory.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
R="$ROOT/skills/oss-pr/scripts/prove.sh"

cases=0 failed=0
miss() { failed=$((failed + 1)); printf 'FAIL %s\n' "$1"; }
same() {  # same <what> <got> <want>
  cases=$((cases + 1))
  [ "$2" = "$3" ] || miss "$1
  got:  $2
  want: $3"
}

repo="$W/repo"
git init -q -b main "$repo"
cd "$repo" || exit 1
commit() { git add -A && git -c user.name=t -c user.email=t@t commit -q -m "$1"; }

# Go-style output with a duration that changes every run, and known_broken failing everywhere.
cat > suite.sh <<'EOF'
st=0
for t in tests/*_test.sh; do
  n=$(basename "$t" .sh)
  if bash "$t" >/dev/null 2>&1; then echo "--- PASS: $n (0.01s)"; else echo "--- FAIL: $n (0.0$((RANDOM % 10))s)"; st=1; fi
done
echo "--- FAIL: known_broken (0.0$((RANDOM % 10))s)"
exit 1
EOF
printf 'add() { echo $(( $1 - $2 )); }\n# math\n\nmul() { echo $(( $1 * $2 )); }\n' > lib.sh
mkdir tests
echo '. ./lib.sh; [ "$(mul 2 3)" = 6 ]' > tests/mul_test.sh
# Fails only on the first run that sees $FLAKY, when it's set.
echo '[ -z "${FLAKY:-}" ] && exit 0; c=$(cat "$FLAKY" 2>/dev/null || echo 0); echo $((c + 1)) > "$FLAKY"; [ "$c" -ne 0 ]' > tests/flaky_test.sh
commit "base"

branch() {  # branch <name> <mul line>
  git checkout -q -b "$1" main
  printf 'add() { echo $(( $1 + $2 )); }\n# math\n\nmul() { %s }\n' "$2" > lib.sh
  echo '. ./lib.sh; [ "$(add 2 3)" = 5 ] || { echo "add is wrong"; exit 1; }' > tests/add_test.sh
  commit "$1"
}
status_of() {  # status_of <branch> <prove.sh args...>; prints the proof's STATUS line
  local b="$1"; shift
  git checkout -q "$b"
  bash "$R" --base main --runs 1 --flake 1 "$@" -- bash tests/add_test.sh >/dev/null 2>&1
  sed -n 's/^STATUS: //p' "$repo/.git/houseguest/$b/proof.md"
}

branch fix 'echo $(( $1 * $2 ));'
same "failure shared with base isn't counted" "$(status_of fix --suite 'bash suite.sh')" "PASS"
cases=$((cases + 1))
grep -q -F "Also failing on base, not counted: 1 line(s)" .git/houseguest/fix/proof.md || miss "fix proof names the shared failure"

branch regress 'echo $(( $1 + $2 ));'
same "new failure counts, and the hunk that breaks mul covers nothing" "$(status_of regress --suite 'bash suite.sh')" \
  "FAIL (1 suite failure(s) the base doesn't have, see Suite; 1 of 2 fix hunks untested, see Coverage)"
cases=$((cases + 1))
grep -q -F -- "- --- FAIL: mul_test" .git/houseguest/regress/proof.md || miss "regress proof lists mul_test"

same "failure on HEAD that passes the rerun is flaky" "$(status_of fix --suite "FLAKY=$W/count bash suite.sh")" "PASS"
cases=$((cases + 1))
grep -q -F -- "- --- FAIL: flaky_test" .git/houseguest/fix/proof.md || miss "fix proof lists flaky_test as flaky"

same "unparseable red suite fails closed" "$(status_of fix --suite 'bash suite.sh' --suite-fail NOMATCH)" \
  "FAIL (suite red on HEAD and base, and no output line matched --suite-fail, so old failures can't be told from new)"

branch noop 'echo $(( $2 * $1 ));'
same "a pre-existing failure doesn't cover a hunk" "$(status_of noop --suite 'bash suite.sh')" \
  "FAIL (1 of 2 fix hunks untested, see Coverage)"

same "no suite" "$(status_of fix)" "PASS"

printf '%d cases, %d failed\n' "$cases" "$failed"
[ "$failed" -eq 0 ]
