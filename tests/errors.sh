#!/usr/bin/env bash
# Every refusal next.sh or the gate can print has a row in references/errors.md.
#
#   bash tests/errors.sh
#
# Takes each message's fixed text, up to its first variable, colon, parenthesis or backslash, and
# looks for it in the table. A new refusal with no row fails here, so an agent that greps the
# table for what it sees always finds it. Prints each message with no row and exits 1 if any.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TABLE="$ROOT/skills/oss-pr/references/errors.md"
[ -f "$TABLE" ] || { echo "FAIL no $TABLE"; exit 1; }

keys=$({
  grep -o -h -E '(why|add)[=( ]+"[^"]*' "$ROOT/skills/oss-pr/scripts/next.sh" "$ROOT/hooks/gate.sh" | sed -E 's/^(why|add)[=( ]+"//'
  grep -h -o -E '^houseguest (blocked|stopped) this[^$.]*' "$ROOT/hooks/gate.sh"
} | sed -E "s/[\$:(\\\\].*//; s/[[:space:]']+$//" | awk 'length >= 8' | sort -u)

cases=0 failed=0
while IFS= read -r k; do
  cases=$((cases + 1))
  grep -q -F -- "$k" "$TABLE" || { failed=$((failed + 1)); echo "FAIL no row for: $k"; }
done <<< "$keys"
echo "$cases messages, $failed without a row"
[ "$failed" -eq 0 ]
