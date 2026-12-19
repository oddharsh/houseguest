#!/usr/bin/env bash
# Test the reviewer eval's verify stage: research/evals/run.sh verify.
#
#   bash tests/verify.sh
#
# A stub `claude` on PATH lists 3 Important findings and confirms whatever it's
# asked to check, so no model runs. The finding whose last Basis line is
# argued must get no finding check and an ARGUED row in checks.json, the way
# the skill sends it to the user; the other two are checked. Prints the cases
# that differ and exits 1 if any do.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0 cases=0
same() {  # same <what> <got> <want>
  cases=$((cases + 1))
  [ "$2" = "$3" ] || { fails=$((fails + 1)); printf 'FAIL %s\n  want: %s\n  got:  %s\n' "$1" "$3" "$2"; }
}

mkdir -p "$W/bin"
cat > "$W/bin/claude" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  *"auth status"*) echo '{"loggedIn":true}' ;;
  *"Copy out every finding"*)
    jq -n '{total_cost_usd: 0.01, structured_output: {important: [
      "A. Off by one at a.rs:12.\nBasis: read",
      "B. The caller passes null.\n**Basis:** argued",
      "C. An argued step elsewhere, settled since.\nBasis: run"]}}' ;;
  *) echo "$*" | grep -o '^[A-C]\. ' >> "$CHECKED"
     echo '{"total_cost_usd":0.02,"structured_output":{"verdict":"CONFIRMED","basis":"read","evidence":"e"}}' ;;
esac
EOF
chmod +x "$W/bin/claude"

c="$W/out/o_r_1"
mkdir -p "$c/repo" "$W/out/keys/o_r_1"
echo "review the PR" > "$c/prompt.md"
echo "Important: 3" > "$c/review.md"
echo '{"set":"noise","repo":"o/r","url":"https://github.com/o/r/pull/1"}' > "$W/out/keys/o_r_1/case.json"

export CHECKED="$W/checked"; : > "$CHECKED"
PATH="$W/bin:$PATH" bash "$ROOT/research/evals/run.sh" verify "$W/out" >/dev/null 2>&1

same "verdicts in the review's order" "$(jq -r '[.checks[].verdict] | join(" ")' "$c/checks.json" 2>&1)" \
  "CONFIRMED ARGUED CONFIRMED"
same "the argued finding's row" "$(jq -c '.checks[1] | {basis, evidence}' "$c/checks.json" 2>&1)" \
  '{"basis":"argued","evidence":"The reviewer tagged it Basis: argued, so it goes to the user unchecked."}'
same "only the other two were checked" "$(grep -c . "$CHECKED")" 2
same "the judge sees the argued row" "$(cd "$ROOT" && PATH="$W/bin:$PATH" bash research/evals/run.sh judge "$W/out" >/dev/null 2>&1; grep -c '^- ARGUED' "$W/out/keys/o_r_1/judge-prompt.md")" 1

echo "$cases cases, $fails failed"
[ "$fails" -eq 0 ]
