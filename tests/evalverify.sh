#!/usr/bin/env bash
# Test that the reviewer eval's verify stage checks every Important finding:
# research/evals/run.sh verify.
#
#   bash tests/evalverify.sh
#
# A stub `claude` on PATH lists 3 Important findings for one case, then answers
# each check CONFIRMED. Like the real CLI with -p, the stub reads stdin when
# stdin isn't a terminal. Until 2026-12-26 check_one's call inherited the
# finding loop's stdin, ate findings 2 and 3, and the loop ended after one
# check: no case in the 12 runs archived 2026-12-10 got a second check.
# Prints what differs and exits 1 if checks.json holds other than 3 checks.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

mkdir -p "$W/bin" "$W/out/o_r_1/repo" "$W/out/keys/o_r_1"
cat > "$W/bin/claude" <<'EOF'
#!/usr/bin/env bash
[ "${1-}" = auth ] && { echo '{"loggedIn":true}'; exit 0; }
[ -t 0 ] || cat > /dev/null
case "$*" in
  *"Copy out every finding"*)
    echo '{"total_cost_usd":0.01,"structured_output":{"important":["first","second","third"]}}' ;;
  *) echo '{"total_cost_usd":0.01,"structured_output":{"verdict":"CONFIRMED","basis":"read","evidence":"e"}}' ;;
esac
EOF
chmod +x "$W/bin/claude"
echo task > "$W/out/o_r_1/prompt.md"
echo review > "$W/out/o_r_1/review.md"
echo '{"repo":"o/r"}' > "$W/out/keys/o_r_1/case.json"

PATH="$W/bin:$PATH" bash "$ROOT/research/evals/run.sh" verify "$W/out" >/dev/null 2>&1
want='["first","second","third"]'
got=$(jq -c '[.checks[].finding]' "$W/out/o_r_1/checks.json" 2>/dev/null)
if [ "$got" != "$want" ]; then
  printf 'FAIL verify checks every Important finding\n  want: %s\n  got:  %s\n' "$want" "${got:-no checks.json}"
  exit 1
fi
echo "evalverify: 1/1 passed"
