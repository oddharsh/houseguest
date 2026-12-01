#!/usr/bin/env bash
# Test that house.sh adds eslint and tsc only when the command it emits would load a config for
# the changed files, and reports NOTRUN naming the config when only a nested one covers them.
#
#   bash tests/house.sh
#
# Builds throwaway git repos; nothing touches the network or runs eslint or tsc. Each case that
# drops a tool sits beside the case that keeps it. Prints the cases that differ and exits 1 if any do.

set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
S="$ROOT/skills/oss-pr/scripts"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

cases=0 failed=0
miss() { failed=$((failed + 1)); printf 'FAIL %s\n' "$1"; }
same() {  # same <what> <got> <want>
  cases=$((cases + 1))
  [ "$2" = "$3" ] || miss "$1
  got:  $2
  want: $3"
}
# repo <name> <package.json> <path>...: a committed repo with that package.json and an empty file
# at each path.
repo() {
  local r="$W/$1" p; printf '%s\n' "$2" > "$W/pkg"; shift 2
  git init -q -b main "$r"; cp "$W/pkg" "$r/package.json"
  for p in "$@"; do mkdir -p "$r/$(dirname "$p")"; : > "$r/$p"; done
  git -C "$r" add -A && git -C "$r" -c user.name=t -c user.email=t@t commit -q -m init
  echo "$r"
}
machine() { (cd "$1" && bash "$S/house.sh" --machine --files "$2") | grep -E '^(eslint|tsc|NOTRUN)	'; }
T=$(printf '\t')
DEPS='{"devDependencies": {"eslint": "9.0.0", "typescript": "5.4.0"}}'

# workerd at 6e8333e01: eslint and typescript as dependencies, a base eslint config under tools/,
# every tsconfig nested, no eslint config above the changed .js, and tsconfigs above it that
# include only TypeScript.
r=$(repo workerd "$DEPS" src/workerd/api/tests/a.js tools/base.eslint.config.mjs src/cloudflare/eslint.config.mjs src/workerd/api/tests/tsconfig.json types/tsconfig.json)
same "no eslint config above a .js file, a tsconfig above it: neither tool, and no NOTRUN" "$(machine "$r" src/workerd/api/tests/a.js)" ""
same "the same tsconfig above a .ts file: NOTRUN tsc" "$(machine "$r" src/workerd/api/tests/b.ts)" \
"NOTRUN${T}tsc${T}no tsconfig.json at the repo root, and your files sit under src/workerd/api/tests/tsconfig.json; run tsc -p on the one that owns them"

r=$(repo nested "$DEPS" src/a.ts src/eslint.config.mjs src/tsconfig.json types/tsconfig.json)
same "nested configs above the changed file: a NOTRUN for each naming the config" "$(machine "$r" src/a.ts)" \
"NOTRUN${T}eslint${T}your files sit under src/eslint.config.mjs, which eslint doesn't load from the repo root; run eslint the way the repo does for that folder
NOTRUN${T}tsc${T}no tsconfig.json at the repo root, and your files sit under src/tsconfig.json; run tsc -p on the one that owns them"

r=$(repo root "$DEPS" src/a.ts eslint.config.mjs tsconfig.json src/eslint.config.mjs src/tsconfig.json)
same "root flat config and root tsconfig.json: both tools added" "$(machine "$r" src/a.ts)" \
"eslint${T}npx --no-install eslint {FILES}
tsc${T}npx --no-install tsc --noEmit -p ."

r=$(repo legacy "$DEPS" src/a.ts src/.eslintrc.json)
same "a legacy .eslintrc above the changed file: eslint added" "$(machine "$r" src/a.ts)" \
"eslint${T}npx --no-install eslint {FILES}"

r=$(repo legacy-elsewhere "$DEPS" src/a.ts other/.eslintrc.json)
same "a legacy .eslintrc beside, not above, the changed file: nothing" "$(machine "$r" src/a.ts)" ""

r=$(repo pkgconfig '{"devDependencies": {"eslint": "8.0.0"}, "eslintConfig": {"root": true}}' src/a.ts)
same "eslintConfig in package.json: eslint added" "$(machine "$r" src/a.ts)" \
"eslint${T}npx --no-install eslint {FILES}"

r=$(repo script-config '{"devDependencies": {"eslint": "9.0.0"}, "scripts": {"lint": "eslint -c tools/base.eslint.config.mjs src"}}' src/a.ts tools/base.eslint.config.mjs)
same "the repo's lint script passes -c: eslint added with it" "$(machine "$r" src/a.ts)" \
"eslint${T}npx --no-install eslint -c tools/base.eslint.config.mjs {FILES}"

# oven-sh/bun at format.yml:86: a YAML comment mentions `cargo fmt` above the step that runs it,
# and an echo names it too. house.sh takes the command CI runs, not the comment's or the echo's words.
rustrepo() {  # rustrepo <name> <workflow text>
  local r="$W/$1"; git init -q -b main "$r"; mkdir -p "$r/.github/workflows" "$r/src"
  printf '[package]\nname = "t"\n' > "$r/Cargo.toml"; : > "$r/src/a.rs"; printf '%s\n' "$2" > "$r/.github/workflows/format.yml"
  git -C "$r" add -A && git -C "$r" -c user.name=t -c user.email=t@t commit -q -m init
  echo "$r"
}
rustfmt_cmd() { (cd "$1" && RUSTUP_TOOLCHAIN=stable bash "$S/house.sh" --machine --files src/a.rs) | grep -E '^rustfmt	' | cut -f2; }
r=$(rustrepo commented-cargo 'jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - run: |
          # Run cargo fmt in background with prefixed output. RUSTUP_TOOLCHAIN
          echo "[rustfmt] Running cargo fmt --all..."
          cargo fmt --all -- --check 2>&1 | sed "s/^/[rustfmt] /"')
same "a commented and an echoed cargo fmt above the real one: the real one, without its pipe" "$(rustfmt_cmd "$r")" \
'cargo fmt --all -- --check'

r=$(rustrepo plain-cargo 'jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - run: cargo fmt --all -- --check')
same "a run: line holding cargo fmt: that command" "$(rustfmt_cmd "$r")" "cargo fmt --all -- --check"

# oven-sh/bun's job runs `cargo fmt --all` (it diffs the tree afterward) and pipes it into sed, so
# run as-is it would rewrite files and report sed's exit status. housecheck needs the check form.
r=$(rustrepo write-mode 'jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - run: cargo fmt --all 2>&1 | sed "s/^/[rustfmt] /"')
same "cargo fmt without --check, piped: --check added, pipe dropped" "$(rustfmt_cmd "$r")" "cargo fmt --all -- --check"

r=$(rustrepo write-mode-args 'jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - run: cargo fmt --all -- --config imports_granularity=Crate && git diff --exit-code')
same "cargo fmt with rustfmt args after --: --check joins them, the && tail dropped" "$(rustfmt_cmd "$r")" \
"cargo fmt --all -- --config imports_granularity=Crate --check"

r=$(rustrepo check-flag 'jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - run: cargo fmt --check')
same "cargo fmt --check: unchanged" "$(rustfmt_cmd "$r")" "cargo fmt --check"

clippy_cmd() { (cd "$1" && RUSTUP_TOOLCHAIN=stable bash "$S/house.sh" --machine --files src/a.rs) | grep -E '^clippy	' | cut -f2; }
r=$(rustrepo clippy-piped 'jobs:
  lint:
    runs-on: ubuntu-latest
    steps:
      - run: cargo clippy --all-targets -- -D warnings 2>&1 | tee clippy.log')
same "cargo clippy piped into tee: the pipe dropped" "$(clippy_cmd "$r")" "cargo clippy --all-targets -- -D warnings"

toolchain_note() { (cd "$1" && RUSTUP_TOOLCHAIN=stable bash "$S/house.sh" --machine --files src/a.rs) | grep -E '^TOOLCHAINNOTE	rustfmt:' | grep -o -E 'CI uses [A-Za-z0-9.-]+'; }
r=$(rustrepo commented-rustup 'jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - run: |
          # rustup default nightly
          cargo fmt --all -- --check')
same "a commented-out rustup default: CI stays on stable" "$(toolchain_note "$r")" "CI uses stable"

r=$(rustrepo rustup-nightly 'jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - run: |
          rustup default nightly
          cargo fmt --all -- --check')
same "a rustup default nightly line: CI uses nightly" "$(toolchain_note "$r")" "CI uses nightly"

# A Python repo that configures no linter gets ruff's pyflakes rules as an advisory check, so a
# new undefined name still shows up. Any linter config of the repo's own turns the advisory off.
py_lines() { (cd "$1" && bash "$S/house.sh" --machine --files a.py) | grep -E '^(ADVISORY|ruff|flake8)	'; }
ADV="ADVISORY${T}ruff${T}ruff check --isolated --no-cache --select F --output-format concise {FILES}"
r=$(repo py-bare '{}' a.py)
same "a .py file and no Python linter config: the advisory ruff line" "$(py_lines "$r")" "$ADV"
r=$(repo py-ruff '{}' a.py ruff.toml)
same "a ruff.toml: the repo's ruff, no advisory" "$(py_lines "$r")" \
"ruff${T}ruff format --check {FILES} && ruff check {FILES}"
r=$(repo py-flake8 '{}' a.py .flake8)
same "a .flake8: the repo's flake8, no advisory" "$(py_lines "$r")" "flake8${T}flake8 {FILES}"
r=$(repo py-pylint '{}' a.py .pylintrc)
same "a .pylintrc: no advisory" "$(py_lines "$r")" ""

# The same for JS and TS: oxlint's correctness rules, unless the repo configures eslint, oxlint,
# biome, or deno anywhere in the tree.
js_lines() { (cd "$1" && bash "$S/house.sh" --machine --files src/a.ts) | grep -E '^(ADVISORY|eslint|oxlint|biome|deno|NOTRUN)	'; }
ADV_JS="ADVISORY${T}oxlint${T}oxlint -A all -W correctness --format unix {FILES}"
r=$(repo js-bare '{}' src/a.ts)
same "a .ts file and no JS linter config: the advisory oxlint line" "$(js_lines "$r")" "$ADV_JS"
r=$(repo js-eslint '{}' src/a.ts eslint.config.mjs)
same "a root eslint config: the repo's eslint, no advisory" "$(js_lines "$r")" "eslint${T}npx --no-install eslint {FILES}"
r=$(repo js-eslint-elsewhere '{}' src/a.ts tools/base.eslint.config.mjs)
same "an eslint config that doesn't cover the file: no advisory either" "$(js_lines "$r")" ""
r=$(repo js-oxlint '{}' src/a.ts .oxlintrc.json)
same "an .oxlintrc.json: the repo's oxlint, no advisory" "$(js_lines "$r")" "oxlint${T}npx --no-install oxlint {FILES}"
r=$(repo js-biome '{}' src/a.ts biome.json)
same "a biome.json: the repo's biome, no advisory" "$(js_lines "$r")" "biome${T}npx --no-install biome check {FILES}"

echo "$cases cases, $failed failed"
[ "$failed" -eq 0 ]
