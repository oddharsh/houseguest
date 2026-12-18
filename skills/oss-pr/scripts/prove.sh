#!/usr/bin/env bash
# Red-green proof that a change fixes what its test checks.
#
#   prove.sh [--base REF | --red-ref REF] [--tests REGEX] [--expect REGEX]
#            [--runs N] [--flake N] [--max-hunks N] [--max-mutants N]
#            [--suite "CMD"] [--suite-fail REGEX]
#            -- <test command...>
#
# Green: the test command passes on HEAD.
# Red:   the same command fails on a tree that has the test but not the fix.
#   default     HEAD with every changed non-test file restored to merge-base(--base, HEAD)
#   --red-ref   a commit that has the test but not the fix (for inline tests, as in
#               Zig or Rust, where test and fix share a file: commit the test first)
#
# --expect   red output must match this regex, so a compile error can't pass as red
# --runs     repeat red and green N times each (default 3)
# --flake    run green N more times; any failure among them marks the test flaky (default 10, 0 skips)
# --max-hunks  check at most N hunks of the fix for coverage (default 20, 0 skips)
# --max-mutants  plant at most N small faults in the fix's added lines (default 20, 0 skips)
# --suite    a broader command (the repo's CI test target) to run on HEAD
# --suite-fail  regex for the suite's per-test failure lines (default covers go, pytest,
#               cargo, TAP, bun, jest, vitest)
#
# Suite: a red suite on HEAD is run again on the base (merge-base, or the parent of
# --red-ref), the way WebKit asks contributors to compare failing tests before and after.
# Only failure lines the base lacks count, and each one must fail again on a second HEAD
# run; one that doesn't is reported as flaky and not counted. When neither run prints a
# line --suite-fail matches, the proof fails, since nothing tells old failures from new.
#
# Coverage: each hunk of the fix is reverted on its own, and the test command runs once.
# A hunk the test doesn't notice is untested or unneeded. Comment-only hunks are skipped.
# With --suite, a hunk the test misses is tried against the whole suite too: caught there,
# it counts as covered; missed there as well, it's flagged as possibly changing nothing.
# Uncovered hunks fail the proof unless coverage-ack.md in the ledger names them
# (`- path:line <reason>`), the same way house-ack.md answers housecheck flags.
# Planted faults: on each line the fix adds, one operator at a time is swapped for a near
# neighbor (< for <=, == for !=, && for ||, + for -, true for false), and the test runs once.
# The proof reports how many it caught and lists the rest, but doesn't fail on them: a fault
# can survive because the swap changes nothing (an equivalent mutant), and only a person can
# tell that from a missing test case. A fault that stops the code building counts as caught.
# After Rattle, whose kernel tests are scored the same way (4,710 of 7,081 planted faults).
# The added test lines are also scanned for flake risks (sleeps, clocks, unseeded
# randomness, network), which are reported but don't fail the proof.
#
# Needs a clean working tree, because it swaps files in place (so builds and
# installed dependencies are reused). A trap restores HEAD on exit or Ctrl-C.
# Writes proof.md and full logs to $(git rev-parse --git-dir)/houseguest/<branch>/, and appends
# the tree and verdict to proof-attempts.log, which next.sh counts toward the 3-attempt budget.

set -uo pipefail

base="" red_ref="" tests_re="" expect="" runs=3 flake=10 max_hunks=20 max_mutants=20 suite="" suite_fail=""
while [ $# -gt 0 ]; do
  case "$1" in
    --base) base="$2"; shift 2 ;;
    --red-ref) red_ref="$2"; shift 2 ;;
    --tests) tests_re="$2"; shift 2 ;;
    --expect) expect="$2"; shift 2 ;;
    --runs) runs="$2"; shift 2 ;;
    --flake) flake="$2"; shift 2 ;;
    --max-hunks) max_hunks="$2"; shift 2 ;;
    --max-mutants) max_mutants="$2"; shift 2 ;;
    --suite) suite="$2"; shift 2 ;;
    --suite-fail) suite_fail="$2"; shift 2 ;;
    --) shift; break ;;
    -h|--help) sed -n '2,40p' "$0"; exit 0 ;;
    *) echo "prove.sh: unknown argument $1 (put the test command after --)" >&2; exit 2 ;;
  esac
done
[ $# -gt 0 ] || { echo "prove.sh: missing test command after --" >&2; exit 2; }
cmd=("$@")

die() { echo "prove.sh: $*" >&2; exit 2; }

git rev-parse --git-dir >/dev/null 2>&1 || die "not inside a git repo"
git diff --quiet && git diff --cached --quiet || die "working tree has uncommitted changes; commit first so the proof binds to a commit"

branch=$(git branch --show-current)
[ -n "$branch" ] || die "detached HEAD; check out your topic branch"
head_sha=$(git rev-parse HEAD)
ledger="$(git rev-parse --git-dir)/houseguest/$branch"
mkdir -p "$ledger/logs"

# Snapshots and golden files are the test's expected values, wherever they sit (insta keeps
# them in snapshots/ beside the code). Restoring one with the fix would make red compare the
# old output with the old snapshot and pass.
: "${tests_re:=(^|/)(tests?|spec|specs|__tests__|__snapshots__|snapshots|testdata|fixtures?)/|[._-](test|spec)s?\.[a-z]+$|(^|/)test_[^/]*$|_test\.[a-z]+$|\.(snap|ambr|golden)$}"

mode="" fix_files=""
if [ -n "$red_ref" ]; then
  mode="red-ref $(git rev-parse --short "$red_ref")"
  git rev-parse --verify -q "$red_ref^{commit}" >/dev/null || die "--red-ref $red_ref is not a commit"
  # Everything after the test-only commit is the fix, even in files that also hold tests.
  cov_from="$red_ref"
else
  if [ -z "$base" ]; then
    for cand in upstream/HEAD origin/HEAD upstream/main origin/main upstream/master origin/master; do
      if git rev-parse --verify -q "$cand" >/dev/null; then base="$cand"; break; fi
    done
  fi
  [ -n "$base" ] || die "couldn't find a base branch; pass --base <ref>"
  mb=$(git merge-base "$base" HEAD) || die "no merge-base between $base and HEAD"
  fix_files=$(git diff --name-only "$mb" HEAD | grep -v -E "$tests_re")
  test_files=$(git diff --name-only "$mb" HEAD | grep -E "$tests_re")
  [ -n "$fix_files" ] || die "no non-test files changed since $base; nothing to revert"
  [ -n "$test_files" ] || die "no changed files match --tests; is the test in the same file as the fix? Use --red-ref"
  mode="revert fix files to merge-base $(git rev-parse --short "$mb") ($base)"
  cov_from="$mb"
fi
cov_files=$(git diff --name-only "$cov_from" HEAD | { [ -n "$red_ref" ] && cat || grep -v -E "$tests_re"; })

# put_back <file>: make the file match HEAD again. A file HEAD lacks (the fix deleted or never
# had it) gets removed; any other git failure stops the proof, since every later run would
# measure a tree that isn't HEAD.
put_back() {
  if git cat-file -e HEAD:"$1" 2>/dev/null; then
    git checkout -q HEAD -- "$1" || die "couldn't restore $1 from HEAD; the tree no longer matches HEAD"
  else
    git rm -q --cached --ignore-unmatch -- "$1" || die "couldn't unstage $1, which HEAD doesn't have"
    rm -f -- "$1"
  fi
}

restore() {
  if [ -n "${cov_files:-}" ]; then
    while IFS= read -r f; do put_back "$f"; done <<< "$cov_files"
  fi
  if [ -n "$red_ref" ]; then
    git checkout -q "$branch" || die "couldn't check out $branch again; the tree is still at --red-ref $red_ref"
  elif [ -n "$fix_files" ]; then
    while IFS= read -r f; do put_back "$f"; done <<< "$fix_files"
  fi
}
trap restore EXIT INT TERM

make_red() {
  if [ -n "$red_ref" ]; then
    git checkout -q --detach "$red_ref"
  else
    echo "$fix_files" | while IFS= read -r f; do
      if git cat-file -e "$mb:$f" 2>/dev/null; then git checkout -q "$mb" -- "$f"; else rm -f "$f"; fi
    done
  fi
}

# run <label> <i> -> sets rc, writes log
run() {
  log="$ledger/logs/$1-$2.log"
  "${cmd[@]}" >"$log" 2>&1
  rc=$?
}

# Test runners color their output, and escape codes can split the text --expect looks for.
export NO_COLOR=1 FORCE_COLOR=0
green_pass=0 red_fail=0 red_expect_ok=0
for i in $(seq 1 "$runs"); do
  run green "$i"; [ "$rc" -eq 0 ] && green_pass=$((green_pass + 1))
done

make_red
for i in $(seq 1 "$runs"); do
  run red "$i"
  if [ "$rc" -ne 0 ]; then
    red_fail=$((red_fail + 1))
    if [ -z "$expect" ] || sed $'s/\x1b\\[[0-9;]*[A-Za-z]//g' "$log" | grep -q -E "$expect"; then red_expect_ok=$((red_expect_ok + 1)); fi
  fi
done
trap - EXIT INT TERM
restore

# Flake check: the green test, many more times on HEAD.
flake_pass=0
for i in $(seq 1 "$flake"); do
  run flake "$i"; [ "$rc" -eq 0 ] && flake_pass=$((flake_pass + 1))
done

# Suite failures, one normalized line each, sorted for comm. Durations, counts, and TAP's test
# numbers change between runs, so groups in () or [] that hold a digit are dropped.
: "${suite_fail:=(^|[^[:alnum:]_])(FAIL|FAILED|ERROR)([^[:alnum:]_]|$)|^[[:space:]]*not ok |\(fail\)|✗|✕}"
fail_lines() {
  sed $'s/\x1b\\[[0-9;]*[A-Za-z]//g' "$1" | grep -E "$suite_fail" \
    | sed -E 's/\([^()]*[0-9][^()]*\)//g; s/\[[^][]*[0-9][^][]*\]//g; s/^([[:space:]]*not ok) [0-9]+/\1/; s/[[:space:]]+$//' \
    | LC_ALL=C sort -u
}
# only_in <lines> <lines>: the lines of the first list that the second lacks.
only_in() { LC_ALL=C comm -23 <(printf '%s\n' "$1" | grep -v '^$') <(printf '%s\n' "$2" | grep -v '^$'); }

suite_rc=0 suite_line="not run" head_fails="" suite_old="" suite_new="" suite_flaky="" suite_bad=""
if [ -n "$suite" ]; then
  bash -c "$suite" >"$ledger/logs/suite.log" 2>&1; suite_rc=$?
  suite_line="\`$suite\` exit $suite_rc on HEAD (log: logs/suite.log)"
  head_fails=$(fail_lines "$ledger/logs/suite.log")
fi
if [ "$suite_rc" -ne 0 ]; then
  if [ -n "$red_ref" ]; then suite_base=$(git rev-parse "$red_ref^"); else suite_base="$mb"; fi
  trap 'git checkout -q "$branch"' EXIT INT TERM
  git checkout -q --detach "$suite_base" || die "couldn't check out $suite_base for the base suite run"
  bash -c "$suite" >"$ledger/logs/suite-base.log" 2>&1; base_rc=$?
  git checkout -q "$branch" || die "couldn't check out $branch again after the base suite run"
  trap - EXIT INT TERM
  suite_line="$suite_line, exit $base_rc on base $(git rev-parse --short "$suite_base") (log: logs/suite-base.log)"
  base_fails=""
  [ "$base_rc" -eq 0 ] || base_fails=$(fail_lines "$ledger/logs/suite-base.log")
  if [ -z "$head_fails" ] && [ "$base_rc" -ne 0 ]; then
    suite_bad="suite red on HEAD and base, and no output line matched --suite-fail, so old failures can't be told from new"
  elif [ -z "$head_fails" ]; then
    suite_bad="suite exit $suite_rc on HEAD and 0 on base, and no output line matched --suite-fail"
  else
    suite_old=$(LC_ALL=C comm -12 <(printf '%s\n' "$head_fails") <(printf '%s\n' "$base_fails"))
    candidates=$(only_in "$head_fails" "$base_fails")
    if [ -n "$candidates" ]; then
      # A failure the base lacks must repeat before it counts: one flaky test would otherwise
      # fail every proof it happens to trip on.
      bash -c "$suite" >"$ledger/logs/suite-confirm.log" 2>&1
      confirm_fails=$(fail_lines "$ledger/logs/suite-confirm.log")
      suite_new=$(LC_ALL=C comm -12 <(printf '%s\n' "$candidates") <(printf '%s\n' "$confirm_fails"))
      suite_flaky=$(only_in "$candidates" "$confirm_fails")
    fi
    [ -z "$suite_new" ] || suite_bad="$(printf '%s\n' "$suite_new" | grep -c .) suite failure(s) the base doesn't have, see Suite"
  fi
fi

# Coverage: revert one hunk of the fix at a time and see whether the test notices.
cov_dir="$ledger/logs/hunks"; rm -rf "$cov_dir"; mkdir -p "$cov_dir"
# shellcheck disable=SC2046  # one argument per changed path; a path with a space splits here
git diff -U0 --no-color "$cov_from" HEAD -- $(echo "$cov_files" | tr '\n' ' ') | awk -v d="$cov_dir" '
  /^diff --git /{ hdr=$0 "\n"; inh=0; next }
  /^@@ /{ n++; f=sprintf("%s/%03d.patch", d, n); printf "%s", hdr > f; print > f; inh=1; next }
  inh { print > f; next }
  { hdr=hdr $0 "\n" }'
cov_total=0 cov_ok=0 cov_acked=0 cov_suite=0 cov_skipped=0 cov_lines=""
ack="$ledger/coverage-ack.md"
[ "$max_hunks" -gt 0 ] || rm -f "$cov_dir"/*.patch
for p in "$cov_dir"/*.patch; do
  [ -f "$p" ] || continue
  file=$(sed -n 's|^+++ b/||p' "$p" | head -1); [ -n "$file" ] || file=$(sed -n 's|^--- a/||p' "$p" | head -1)
  line=$(grep -m1 '^@@ ' "$p" | sed -E 's/^@@ -[0-9,]+ \+([0-9]+).*/\1/')
  changed=$(sed -n '/^@@ /,$p' "$p" | grep -E '^[-+]' | sed -E 's/^[-+]//')
  if ! echo "$changed" | grep -q -v -E '^[[:space:]]*($|//|#|/\*|\*|--|;|<!--)'; then cov_skipped=$((cov_skipped + 1)); continue; fi
  cov_total=$((cov_total + 1))
  if [ "$cov_total" -gt "$max_hunks" ]; then cov_total=$((cov_total - 1)); cov_lines="$cov_lines
- more hunks than --max-hunks $max_hunks; the rest weren't checked"; break; fi
  if ! git apply -R --unidiff-zero "$p" 2>/dev/null; then
    cov_lines="$cov_lines
- $file:$line couldn't be reverted alone (it depends on another hunk); not checked"; continue
  fi
  run "hunk-$(basename "$p" .patch)" 1
  # Missed by the narrow test: does anything in the wider suite notice? (Meta's ACH asks the
  # same of a planted fault: a change no test anywhere can tell apart may change nothing.)
  # On a suite already red at HEAD, only a failure HEAD's run lacks says the hunk matters.
  src_h="" suite_caught=""
  if [ "$rc" -eq 0 ] && [ -n "$suite" ]; then
    hunk_log="$ledger/logs/hunk-$(basename "$p" .patch)-suite.log"
    bash -c "$suite" >"$hunk_log" 2>&1; src_h=$?
    if [ "$src_h" -ne 0 ]; then
      if [ "$suite_rc" -eq 0 ]; then suite_caught=1
      elif [ -n "$(only_in "$(fail_lines "$hunk_log")" "$head_fails")" ]; then suite_caught=1; fi
    fi
  fi
  put_back "$file"
  if [ "$rc" -ne 0 ]; then
    cov_ok=$((cov_ok + 1))
  elif [ -n "$suite_caught" ]; then
    cov_ok=$((cov_ok + 1)); cov_suite=$((cov_suite + 1)); cov_lines="$cov_lines
- $file:$line not caught by your test, but the wider suite fails without it (logs/hunk-$(basename "$p" .patch)-suite.log)"
  elif [ -f "$ack" ] && grep -q -F "$file:$line" "$ack"; then
    cov_acked=$((cov_acked + 1)); cov_lines="$cov_lines
- $file:$line not caught by the test; acknowledged: $(grep -m1 -F "$file:$line" "$ack" | sed "s|.*$file:${line}[[:space:]]*||" | cut -c1-160)"
  else
    cov_lines="$cov_lines
- UNCOVERED $file:$line: reverting this hunk alone leaves $( [ -n "$src_h" ] && echo "the test green and adds no failure to the wider suite, so it may change nothing: delete it unless a new test shows otherwise" || echo "the test green") ($( { sed -n '/^@@ /,$p' "$p" | grep -E '^\+' ; sed -n '/^@@ /,$p' "$p" | grep -E '^-'; } | sed -E 's/^[-+][[:space:]]*//' | grep -v '^$' | head -1 | cut -c1-80))"
  fi
done
cov_missing=$((cov_total - cov_ok - cov_acked))

# Planted faults: every swap below that fits an added, non-comment line of the fix, one at a
# time, first match on the line only. Symbols need a space on each side, so `<<`, `->` and
# `=>` never match; words need a non-word character on each side.
SWAPS=' == | != 
 != | == 
 <= | < 
 >= | > 
 < | <= 
 > | >= 
 && | || 
 || | && 
 + | - 
 - | + 
true|false
false|true'
# plant <file> <line> <from> <to>: rewrite that line with its first <from> made <to>, in place.
plant() {
  awk -v n="$2" -v a="$3" -v b="$4" '
    NR == n {
      if (a ~ /^[a-z]+$/) {
        if (match($0, "(^|[^A-Za-z0-9_])" a "([^A-Za-z0-9_]|$)")) {
          s = RSTART; if (substr($0, s, length(a)) != a) s++
          $0 = substr($0, 1, s - 1) b substr($0, s + length(a))
        }
      } else if ((i = index($0, a)) > 0) $0 = substr($0, 1, i - 1) b substr($0, i + length(a))
    }
    { print }' "$1" > "$1.houseguest-plant" && cat "$1.houseguest-plant" > "$1"
  rm -f "$1.houseguest-plant"
}
mut_total=0 mut_caught=0 mut_more="" mut_lines=""
if [ "$max_mutants" -gt 0 ]; then
  # shellcheck disable=SC2046  # one argument per changed path; a path with a space splits here
  sites=$(git diff -U0 --no-color "$cov_from" HEAD -- $(echo "$cov_files" | tr '\n' ' ') | awk '
    /^\+\+\+ b\//{ f = substr($0, 7); next }
    /^@@ /{ split($3, p, ","); n = substr(p[1], 2) + 0; next }
    /^\+/{ print f "\t" n "\t" substr($0, 2); n++ }')
  trap restore EXIT INT TERM
  while IFS=$'\t' read -r file line text; do
    [ -n "$file" ] || continue
    printf '%s' "$text" | grep -q -E '^[[:space:]]*($|//|#|/\*|\*|--|;|<!--)' && continue
    while IFS='|' read -r from to; do
      case "$from" in
        [a-z]*) printf '%s' "$text" | grep -q -E "(^|[^A-Za-z0-9_])$from([^A-Za-z0-9_]|\$)" || continue ;;
        *) case "$text" in *"$from"*) ;; *) continue ;; esac ;;
      esac
      if [ "$mut_total" -ge "$max_mutants" ]; then mut_more=1; break 2; fi
      mut_total=$((mut_total + 1))
      plant "$file" "$line" "$from" "$to"
      run "mutant-$mut_total" 1
      put_back "$file"
      if [ "$rc" -ne 0 ]; then mut_caught=$((mut_caught + 1))
      else
        mut_lines="$mut_lines
- SURVIVED $file:$line \`$(printf '%s' "$from" | sed 's/^ //; s/ $//')\` to \`$(printf '%s' "$to" | sed 's/^ //; s/ $//')\`: $(printf '%s' "$text" | sed -E 's/^[[:space:]]+//' | cut -c1-80) (log: logs/mutant-$mut_total-1.log)"
      fi
    done <<< "$SWAPS"
  done <<< "$sites"
  trap - EXIT INT TERM
fi

# Flake risks in the lines the PR adds to tests (with --red-ref, the test-only commit).
if [ -n "$red_ref" ]; then added=$(git diff -U0 --no-color "$red_ref^" "$red_ref" | awk '/^\+\+\+ b\//{ f=substr($0,7) } /^\+[^+]/{ print f ": " substr($0,2) }')
else added=$(git diff -U0 --no-color "$mb" HEAD | RE="$tests_re" awk '/^\+\+\+ b\//{ f=substr($0,7); t=(f ~ ENVIRON["RE"]) } t && /^\+[^+]/{ print f ": " substr($0,2) }'); fi
risk_lines=$(echo "$added" \
  | grep -E '\b(sleep|usleep|Thread\.sleep|time\.Sleep|setTimeout|setInterval|waitForTimeout|Date\.now|new Date\(\)|time\.Now|datetime\.now|time\.time\(|Instant::now|SystemTime::now|Math\.random|rand\.|random\.|thread_rng|uuid|https?://|localhost:[0-9]|fetch\(|requests\.(get|post))' \
  | head -8 | sed 's/^/- /')

status="PASS"
reasons=""
[ "$green_pass" -eq "$runs" ] || { status="FAIL"; reasons="$reasons; green passed $green_pass/$runs"; }
[ "$red_fail" -eq "$runs" ] || { status="FAIL"; reasons="$reasons; red failed only $red_fail/$runs, so the test may not cover the fix"; }
[ "$red_expect_ok" -eq "$red_fail" ] || { status="FAIL"; reasons="$reasons; red failed for the wrong reason ($red_expect_ok/$red_fail matched --expect)"; }
[ -z "$suite_bad" ] || { status="FAIL"; reasons="$reasons; $suite_bad"; }
[ "$flake_pass" -eq "$flake" ] || { status="FAIL"; reasons="$reasons; flaky: green passed $flake_pass/$flake extra runs"; }
[ "$cov_missing" -eq 0 ] || { status="FAIL"; reasons="$reasons; $cov_missing of $cov_total fix hunks untested, see Coverage"; }

tail_of() { echo '```'; tail -n 25 "$1"; echo '```'; }

{
  echo "# Proof: $branch"
  echo "STATUS: $status${reasons:+ (${reasons#; })}"
  echo "SHA: $head_sha"
  echo
  echo "- Command: \`${cmd[*]}\`"
  echo "- Red tree: $mode"
  [ -n "$fix_files" ] && echo "- Fix files reverted for red: $(echo "$fix_files" | tr '\n' ' ')"
  echo "- Green (HEAD): passed $green_pass/$runs"
  echo "- Red (no fix): failed $red_fail/$runs${expect:+, $red_expect_ok matched \`$expect\`}"
  echo "- Flake check (HEAD, extra runs): $( [ "$flake" -gt 0 ] && echo "passed $flake_pass/$flake" || echo "skipped (--flake 0)")"
  echo "- Wider suite: $suite_line"
  if [ "$max_hunks" -eq 0 ]; then echo "COVERAGE: skipped (--max-hunks 0)"
  else echo "COVERAGE: $cov_ok/$cov_total fix hunks caught by the test$( [ "$cov_suite" -gt 0 ] && echo ", $cov_suite of them only by the wider suite")$( [ "$cov_acked" -gt 0 ] && echo ", $cov_acked acknowledged")$( [ "$cov_skipped" -gt 0 ] && echo ", $cov_skipped comment-only skipped")"; fi
  if [ "$max_mutants" -eq 0 ]; then echo "MUTANTS: skipped (--max-mutants 0)"
  elif [ "$mut_total" -gt 0 ]; then echo "MUTANTS: $mut_caught/$mut_total planted faults caught by the test$( [ -n "$mut_more" ] && echo " (more were possible; --max-mutants $max_mutants)")"
  else echo "MUTANTS: none planted (no added line holds an operator this swaps)"; fi
  echo
  echo "## Coverage"
  [ -n "$cov_lines" ] && echo "${cov_lines#?}" || echo "- every checked hunk turns the test red when reverted alone"
  if [ -n "$suite_old$suite_new$suite_flaky" ]; then
    echo
    echo "## Suite"
    [ -z "$suite_new" ] || { echo "New on HEAD, failed twice, absent on base:"; printf '%s\n' "$suite_new" | head -20 | sed 's/^/- /'; }
    [ -z "$suite_flaky" ] || { echo "New on HEAD once, passed on the rerun (flaky, not counted):"; printf '%s\n' "$suite_flaky" | head -20 | sed 's/^/- /'; }
    [ -z "$suite_old" ] || echo "Also failing on base, not counted: $(printf '%s\n' "$suite_old" | grep -c .) line(s), see logs/suite-base.log"
  fi
  if [ -n "$mut_lines" ]; then
    echo
    echo "## Planted faults the test missed"
    echo "Each swap below left the test green. Add a case that tells the two apart, or say why they can't differ."
    echo "${mut_lines#?}"
  fi
  if [ -n "$risk_lines" ]; then
    echo
    echo "## Flake risks in added test lines"
    echo "$risk_lines"
  fi
  echo
  echo "## Red output (tail of run 1)"
  tail_of "$ledger/logs/red-1.log"
  echo
  echo "## Green output (tail of run 1)"
  tail_of "$ledger/logs/green-1.log"
} >"$ledger/proof.md"
bash "$(dirname "$0")/receipt.sh" seal "$ledger/proof.md"
printf '%s\t%s\t%s\n' "$(git rev-parse "HEAD^{tree}")" "$status" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$ledger/proof-attempts.log"

echo "$status: wrote $ledger/proof.md"
[ "$status" = "PASS" ]
