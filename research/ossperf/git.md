# Daniel Lockyer's Git patches (git/git via GitGitGadget)

Checked 2026-12-19. Sources: GitGitGadget PR JSON for gitgitgadget/git 2367, 2369, 2377 (refetched fresh with `gh pr view`), his own-fork PRs daniellockyer/git 1 to 8, full lore threads (`t.mbox.gz`) for all three upstream topics, Junio's "What's cooking in git.git (Dec 2026, #04)" from the `todo` branch of git/git (committed 2026-12-18), and the `dl/*` topic branches on gitster/git.

Lore note: lore.kernel.org sits behind an Anubis bot check that challenges browser-like user agents. Plain `curl` with its default UA got the mbox files without a challenge; a later `/raw` fetch got a 403, so the cooking report came from the `todo` branch instead.

## Timeline at a glance

| When (UTC) | What |
|---|---|
| 12-15 08:15 | dscho `/allow`s him on GitGitGadget (GGG) |
| 12-15 09:03 | 2369 v1 sent (pack-bitmap dead call) |
| 12-15 09:29 | 2367 v1 sent, 2-patch series (diff-delta) |
| 12-15 09:39 | Patrick Steinhardt reviews 2369 v1, asks to narrow `base_pos` scope |
| 12-15 13:02 | 2369 v2 sent, with no reply to the review |
| 12-15 13:48 | Patrick: "LGTM", plus a reminder to reply to review mail, not only resend |
| 12-16 07:52 | Patrick reviews 2367 v1: can't reproduce patch 1, proposes simpler `memcmp()` for patch 2 |
| 12-16 | Fork PRs 1 to 3 opened (userdiff regex cache, revision Bloom deferral, blame Bloom check) |
| 12-17 05:10 | Junio: "Thanks, both of you, for writing and reviewing. Queued." (2369) |
| 12-17 10:56, 19:26 | Daniel replies inline to both 2367 v1 reviews |
| 12-17 13:36 | 2369 lands in `seen` as `dl/pack-bitmap-partial-reuse` |
| 12-17 19:29 | 2367 v2 sent (single patch, 16-byte `memcmp()`) |
| 12-18 07:10 | Patrick on v2: three nits (commit-message context, trailer, blank line) |
| 12-18 07:23 | What's cooking #04: 2369 "Will merge to 'next'?"; 2367 "Needs review" |
| 12-18 16:00, 16:04 | Daniel replies to the nits, then sends v3 |
| 12-19 00:25 | Junio on v3: nits addressed, queue it, "mark the topic as ready for 'next'" |
| 12-19 04:30 to 09:04 | Fork PRs 4 to 8 opened (diffcore-delta, grep x3, pack-bitmap preferred pack) |
| 12-19 10:11 | 2377 sent (grep -W hang); no replies yet |

Context that shapes everything below: the cooking report says Git 2.98-rc2 has been tagged. The tree is in release freeze, so new topics sit in `seen` and `next` until after the release no matter how good they are.

---

## Upstream patch 1: pack-bitmap: drop redundant offset_to_pack_pos() in try_partial_reuse() (gitgitgadget/git#2369)

**Mechanics and correctness.** Since 519e17ff75 (2023-12-14), `try_partial_reuse()` called `offset_to_pack_pos()` on the delta base unconditionally and ignored the result, then branched. The MIDX branch never reads `base_pos`; the single-pack branch repeats the identical call and checks it. He deletes the dead call (2 lines) and, in v2, moves `uint32_t base_pos` into the `else` branch that uses it. It's correct because the call's only side effects are lazily loading the reverse index (already done by `load_reverse_index()` on the only call chain, which Patrick confirmed) and an error message the slow path reports anyway.

**How it was likely found.** Reading the partial-reuse hot path in `pack-bitmap.c`, probably while working on fork PR 8 (same function, same pack-reuse loop). The PR has no benchmark at all, so it wasn't found from a profile number; it reads like a code-reading find made while studying bitmap reuse. The commit message's phrase "This appears to be a leftover from splitting the original checked call into the two branches" shows he traced it to the commit that introduced it.

**Proof.** No numbers. The message cites the introducing commit in Git's house format (`519e17ff75 (pack-bitmap: prepare to mark objects from multiple packs for reuse, 2023-12-14)`), enumerates both branches as a two-item list, and argues side effects away one by one. The only perf claim is qualitative: "avoids an extra binary search over the pack's reverse index for each delta considered for partial reuse." For a dead-code removal, that's the right weight: an argued correctness case, no benchmark padding.

**Review.**
- Patrick Steinhardt (12-15, 90 minutes after sending): "Indeed." Confirmed the single call chain. Asked for one change: "can't we make the diff even more obviously correct by also moving the declaration of `uint32_t base_pos` into the block that uses it?"
- v2 came 3 hours later with the change and a "Changes since v1" note crediting Patrick, but no reply to Patrick's mail. Patrick: "Please make sure to respond to review feedback not only by sending a new version, but by also replying to the review comment you got, as documented in MyFirstContribution. This encourages human interaction, which we value quite a bit in this community." Then: "The change itself looks good to me."
- Daniel apologized ("I was using GitGitGadget and didn't properly figure out how it works").
- Junio (12-17): "Thanks, both of you, for writing and reviewing. Queued." Topic branch `dl/pack-bitmap-partial-reuse`, based on Git 2.56.1 (a maint-track base, so it could go to maint).
- What's cooking #04 (12-18), New Topics: Junio's one-paragraph release-note summary, then "Will merge to 'next'?" with `cf. <ayE9Jx0rjFfC3Nln@pks.im>` (Patrick's ack).

**Status.** In `seen` (gitster commit e671252f35), not yet in `next`. One review round, v2.

**Verdict.** Accepted in all but name. The model first patch for Git: tiny, provably correct, lineage cited, a reviewer can verify it in 5 minutes. The one stumble was etiquette, not code.

---

## Upstream patch 2: diff-delta: extend candidate matches 16 bytes at a time (gitgitgadget/git#2367)

**Mechanics and correctness.** `create_delta()` finds candidate offsets via a rolling Rabin hash and then extends each candidate one byte at a time to find the longest match. v3 pulls that comparison into a static `match_length()` that compares 16-byte blocks with `memcmp()`, then finishes the tail byte by byte. It returns exactly the length the old loop computed, so deltas are unchanged; he verified bit-identical packs via SHA-256 of `pack-objects --no-reuse-delta --threads=1` output. 20 insertions, 4 deletions in `diff-delta.c`.

**How it was likely found.** Profiling `pack-objects --no-reuse-delta` (forcing delta recomputation is the standard way to stress `create_delta()`), which points straight at the byte-at-a-time inner loop. His own v3 framing: the loop "runs on every matching hash bucket entry during packfile delta compression and compares only one byte per iteration." The GGG branch name is `perf/diff-delta-swar-match`, so the original idea was SWAR (SIMD within a register: 8-byte loads XORed, then count trailing zeros to find the first differing byte).

**Proof.** hyperfine, 5 runs, git.git, 33,440 objects in `v2.50.0..HEAD`, `pack-objects --no-reuse-delta --delta-base-offset --threads=1`.
- v1 (GCC 13.3, EPYC 9575F Zen 5 only): patch 1 cut 6.137 s to 5.294 s (-13.7%); patches 1+2 reached 4.708 s (-23.3%, "1.30x"). Patch 1 also had a `--window=250 --depth=250 --threads=8` run: -8.3%.
- v2/v3 (GCC 15.2 -O2, two machines): EPYC 9575F (Zen 5) 5.546 s to 4.591 s (-17.2%; 8-byte block: 4.823 s). EPYC Rome (Zen 2) 9.236 s to 8.164 s (-11.6%; 8-byte: 8.245 s). Reporting the 8-byte number beside the 16-byte one is the ablation that justifies the block size.

**What v1 looked like, and what didn't survive.**
- v1 patch 1/2, "skip candidates that cannot improve best match": add `if (ref[msize] != src[msize]) continue;` before scanning, since a candidate that differs at position `msize` can't beat the current best. Logically sound, with a careful bounds argument.
- v1 patch 2/2: `memcpy()` into `uint64_t`, XOR, then `__builtin_ctzll() >> 3` on little-endian or `__builtin_clzll() >> 3` on big-endian, gated by `GIT_BYTE_ORDER` and `__GNUC__`/`__has_builtin`, with a byte-loop fallback. The message admitted "The big-endian path was verified by inspection (not tested on big-endian hardware)."

**Review.**
- Patrick on 1/2 (12-16): "Hmm, I can't reproduce this result. The proposed change _is_ faster, but only marginably so" (he measured -0.7%). He walked the code to restate the tradeoff: an extra check when the candidate is better, skipped work when it isn't, so it needs the numbers to justify it.
- Patrick on 2/2 (12-16): "This result I can actually verify on my machine. Nice!" Then: "I feel like this helper is unnecessarily complex for what it does," and proposed a builtin-free `memcmp()` loop with `BLOCKSIZE = 8`. His benchmark: builtins -12.3%, memcmp -12.5%, "The difference may be in the noise though, but that means I would strongly favor the less complex version because it's more maintainable." He also suggested trying 16 bytes for SSE2 on x86_64 (-1.4% more with `-march=x86-64-v2`), noting "diminishing returns."
- Daniel (12-17), now replying inline as Patrick had asked on 2369: he could still reproduce patch 1's gain, traced it to GCC 13.3 (Ubuntu 24.04's default), saw no gain on GCC 15.2, and dropped the patch. "I'll also improve my local testing setup to test on an array of OS and compiler versions." Patrick: "Benchmarking is hard :)" and agreed to drop it.
- Daniel then measured 16 vs 8 at plain `-O2` on both machines and picked 16.
- v2 (12-17): single patch, Patrick's helper with `BLOCKSIZE = 16`, `Suggested-by: Patrick`. Changes-since-v1 notes state the GCC 13.3 finding with numbers (patch 1 only -1.2% on GCC 15.2, +1.1% on Zen 2).
- Patrick on v2 (12-18), three nits: (1) "We typically start a commit message by explaining the context of the change first," two or three sentences on what the function and loop do, then why it's hot; (2) "'Suggested-by' is a bit strong as you're the one who has suggested the optimization... 'Helped-by' would probably be more fitting"; (3) a blank line after declarations. "Other than those nits I think this is in a very good state already."
- Daniel replied point by point ("Updated!", "Done!", "I'll send v3 shortly"), then sent v3.
- Junio on v3 (12-19): "Well described." on the changes-since notes; "It looks like all nits from the previous iteration have been addressed. Let me queue this version and unless I hear otherwise let's mark the topic as ready for 'next'."

**What reviewers did not push on.** Nobody raised alignment, strict aliasing, or endianness, because the v2 design removed every reason to: `memcmp()` on byte pointers has no alignment or aliasing hazard, and equality of 16 bytes is endian-neutral. Patrick's simplification wasn't a portability objection by name; it was a maintainability objection that also dissolved the portability surface (no `#if` ladder, no untested big-endian path). Test coverage didn't come up: the change is output-identical and existing pack tests cover it, and he showed bit-identical packs.

**Status.** Topic `dl/diff-delta-match-length`, in `seen` (the queued commit eca090514d is v2; Junio said 12-19 he'd requeue v3). Cooking #04 (12-18) said "Needs review"; Junio's 12-19 mail moves it to "ready for 'next'". Three versions.

**Verdict.** Will very likely merge after the 2.98 freeze. The headline shrank from "-23.3% / 1.30x" (v1, one compiler, one machine) to "-17.2% Zen 5 / -11.6% Zen 2" (v3), and the patch got smaller and more credible in the process. That 6-point haircut is the lesson.

---

## Upstream patch 3: grep: avoid hanging on trailing whitespace with -W (gitgitgadget/git#2377)

**Mechanics and correctness.** With `-W` (show the whole function as context), `grep_source_1()` peeks past empty lines to see whether they belong to the current function. If the last line is whitespace-only with no trailing newline, `end_of_line()` has already hit the buffer end with `peek_left == 0`, but the loop still does `peek_bol = peek_eol + 1`, so `is_empty_line()` keeps seeing an empty line and the pointer walks past the buffer forever. A second bug: the loop never decremented `peek_left` per skipped newline, so with an intervening blank line it could scan the terminating NUL and print trailing whitespace as context. Fix: break when `peek_left` is 0, otherwise consume the newline and decrement `peek_left`, "just as the main loop does." 6 lines in `grep.c` plus an 11-line test in `t/t7810-grep.sh` covering both cases.

**How it was likely found.** While working on grep performance. Fork PRs 5 (`end_of_line()` via `memchr()`) and 6 (`look_ahead()` line counting) were opened at 08:53; fork PR 7 (this fix) at 09:04, saying "This fix applies directly to `master` and is independent of #5 and #6." Both perf patches change how `end_of_line()` and the remaining-byte count interact, and the fork PR says he "Checked 24 combinations of trailing spaces, tabs, carriage returns and empty lines on each build." That reads like differential edge-case testing of the `end_of_line()` rewrite that turned up a hang already present on base. Not confirmed by him in writing, but the timing and the shared function point that way.

**Proof.** Commit message opens with the context ("When showing function context, grep peeks past empty lines"), gives a two-line repro in a code block, explains the mechanism at the level of which variable goes wrong, then the second failure mode, then the fix in one sentence. The fork PR adds: on `2b8f67cf0`, `timeout 2 git grep --no-index -h -W match -- sample` exits 124; all 506 grep tests pass in regular and ASan/UBSan builds. The GGG PR body is empty, which GGG's welcome message asks for on a single-commit PR (the commit message is the submission).

**Review.** None yet (sent 12-19 10:11 UTC, same day as these notes).

**Verdict.** Strong candidate. A hang with a 2-line repro, a regression test in the existing grep test file, and no perf claim to dispute. Bug fixes can still flow during the rc period, so this may move faster than the perf topics.

---

## Fork-only patches (not yet sent upstream)

Common to all: base `2b8f67cf0` (master, matching the cooking report's `X-master-at`), GCC 15.2 `-O2`, Signed-off-by present, commit messages already in Git's shape (subsystem prefix, wrapped prose, indented tables, no Markdown). The PR bodies are staging notes; on GGG they would be replaced by an empty body or a cover letter.

Machines: "Codewire" is an AMD EPYC 9554P (Zen 4), "Luxor" an EPYC 9575F (Zen 5). Fork PRs 1 to 4 (opened 12-16 and early 12-19) were measured on Codewire only; 5, 6 and 8 on both. Method in all of them: pinned to vCPU 7, two warm-up pairs, alternating build order, matching output hashes; 1 and 2 also report "faster pairs" and max MAD (median absolute deviation). That's a visible upgrade over 2367 v1's "hyperfine 5 runs, one machine."

### Fork 1: diff: cache compiled userdiff funcname regexes on userdiff_funcname (2 patches)

- **Mechanics.** Patch 1: in `builtin_diff()`, skip funcname flags and regex setup when `o->file == NULL` (the `diff_flush_patch_quietly()` path used for `-w`/`-I` under `--quiet`/`--name-only`, where all output is discarded). Patch 2: compile the `struct ff_regs` lazily once and cache it on `struct userdiff_funcname` (mirroring `textconv_cache` on `struct userdiff_driver`), invalidated in `parse_funcname()` when config overrides the pattern. Splits `xdiff_set_find_func()` into `xdiff_compile_find_func()` / `xdiff_use_find_func()` / `xdiff_free_find_func()`. Removes the per-filepair `xdiff_clear_find_func()`.
- **Found by.** Profiling `git log -p`: every filepair with a `diff=cpp`-style driver ran `regcomp()` then `regfree()`, "thousands of times."
- **Proof.** `git log -p -n 1000` on git.git 552.44 to 523.51 ms (-5.2%, 12/12 pairs); Linux `log -p -n 2000` 1246.87 to 1166.61 ms (-6.4%, 10/10). Codewire only. t4018, t4014, t4000, t4013, t4034 pass.
- **Likely review questions.** Patch 1 carries a declared behavior change: an invalid `diff.<driver>.xfuncname` no longer makes `git diff --quiet -w` die. Junio tends to probe exactly this kind of "error now silently ignored" change. Caching on a static driver also invites questions about thread safety (any threaded caller of `builtin_diff()`?) and about the cache living until exit ("stays reachable for LSAN" answers the leak checker, not the design question). New API surface in `xdiff-interface.h` for 3 functions.
- **Verdict.** Probably mergeable, likely needs 2 to 3 rounds. Numbers need the second machine to meet his own later standard.

### Fork 2: revision: defer repo_get_commit_tree() until after Bloom filter check

- **Mechanics.** In `rev_compare_tree()` and `rev_same_tree_as_empty()`, move `repo_get_commit_tree()` below the `simplify_by_decoration` and changed-path Bloom filter early returns, so pruned commits never create `struct tree` objects or `obj_hash` entries. In `try_to_simplify_commit()`, replace the eager tree lookup with `!commit->object.parsed`, relying on `parse_commit_buffer()` setting `parsed` only after `lookup_tree()` succeeds.
- **Found by.** Profiling path-limited `git log` with a commit-graph that has Bloom filters; the commit message explains that `fill_commit_in_graph()` deliberately leaves `maybe_tree` NULL and these callers undo that laziness.
- **Proof.** git.git, 83,281 commits, after `commit-graph write --reachable --changed-paths`: `log --simplify-by-decoration --oneline` -11.6% (19/20 pairs), `log --oneline -- README.md` -7.3%, `rev-list --count HEAD -- COPYING` -7.0%. t4216 plus 14 more scripts with `GIT_TEST_COMMIT_GRAPH=1 GIT_TEST_COMMIT_GRAPH_CHANGED_PATHS=1`.
- **Likely review questions.** The `!commit->object.parsed` substitution is a semantic swap that rests on an invariant in another file; reviewers (Derrick Stolee and Taylor Blau own this area) would want that invariant asserted or explained, and might ask whether a commit loaded from the graph counts as `parsed` before its tree is looked up. The commit message pre-empts the corrupt-repo behavior change in a "Note:" paragraph, which is good practice.
- **Verdict.** Best numbers of the fork set; highest review risk per line.

### Fork 3: blame: check Bloom filter before setting up diff_options in find_origin()

- **Mechanics.** Hoist the `maybe_changed_path()` Bloom check above `repo_diff_setup()`/`parse_pathspec()`/`diff_setup_done()`/`diffcore_std()`/`diff_flush()`; when the path is untouched, build `porigin` directly (same blob, same mode) and return.
- **Found by.** Same Bloom-filter sweep as fork 2, a day's work on the same theme.
- **Proof.** `blame --porcelain COPYING` -6.6%, `blame diff-delta.c` -4.5%, `blame diff.c` -1.1% ("within run-to-run variation," said plainly). 749 tests across t8001 to t8014, t4216, t4211, with `SANITIZE=leak`.
- **Likely review questions.** The early return duplicates the condition the old code used and constructs `porigin` by hand; reviewers will want to know it matches the existing "no diff queued" path exactly (blob, mode, refcounts). Modest win on real files.
- **Verdict.** Plausible, small; could go as a 2-patch series with fork 2 under one Bloom-filter cover letter.

### Fork 4: diffcore-delta: sort only populated spanhash entries

- **Mechanics.** `hash_chars()` sorted the whole spanhash table (at least 512 slots) with a comparator that pushed zero-count slots to the end. Now it compacts populated entries in place, writes one zero-count sentinel after them (the table grows before it fills, so there's room), and sorts only those. The comparator loses its empty-slot branches. `diffcore_count_changes()` stops at the first zero count, so behavior is unchanged.
- **Found by.** Profiling inexact rename detection (`diff -M`), where `QSORT` over mostly-empty tables shows up.
- **Proof.** `diff -M --raw v2.40.0 v2.50.0` -7.1%, `v2.50.0 2b8f67cf0` -13.4%, a synthetic 747-rename commit -4.7%, with a reproducible recipe for the synthetic repo. Raw output byte-identical on all 747 renames plus binary, CRLF, repeated-line and table-growth cases; 110 tests across 13 scripts. Codewire only; run count not stated.
- **Likely review questions.** The sentinel depends on a capacity invariant in `INITIAL_FREE()`/growth logic; a reviewer may want an assertion. The PR body has only a validation section (numbers live in the commit message).
- **Verdict.** Clean and well verified; ready after a second-machine run.

### Fork 5: grep: use memchr() to find the end of a line

- **Mechanics.** `end_of_line()` swaps a byte loop for `memchr()`, keeping the newline in the remaining count for the caller; an unterminated last line returns the buffer end with count 0.
- **Found by.** Profiling inverted grep (`-v`), which disables lookahead and runs this scan on every line.
- **Proof.** `grep --threads=1 -c -v zznomatchzz` -7.8% (Codewire), -4.6% (Luxor), 16 interleaved runs; `-c xmalloc` -0.5% on both. "Ordinary searches of the Linux tree with default threading showed no consistent gain."
- **Verdict.** Honest but narrow: a win for `-v` only. Touches the same function as the hang fix, so it should wait until 2377 lands to avoid two in-flight topics editing `end_of_line()` semantics.

### Fork 6: grep: skip counting lines in look_ahead() when possible

- **Mechanics.** After `look_ahead()` finds a possible match, it rescans the skipped region to count newlines. Skip that pass unless `linenum`, context, or `funcname`/`funcbody` need `lno`.
- **Found by.** Profiling a rare match at the end of a large file, where the count is a second full pass.
- **Proof.** 30 MiB synthetic file (repeat `diff.c`, append a marker): `zzrarezz` -7.6%/-8.6%, `-c xmalloc` -9.9%/-7.7%, `-n` within noise. Linux default-threaded `-c kmalloc` -2.1%/-1.5%, "both within the observed variation."
- **Likely review questions.** This makes `lno` deliberately wrong in some modes. Junio is likely to ask whether any other consumer reads `lno` (now or later), and whether a stale variable is worth ~8% on a synthetic file. Real-tree gain is in the noise.
- **Verdict.** Weakest of the set to send; the synthetic workload carries the whole case.

### Fork 7: grep: avoid hanging on trailing whitespace with -W

Sent upstream as 2377, same day, 67 minutes after the fork PR. See above.

### Fork 8: pack-bitmap: use pack positions directly for the preferred pack

- **Mechanics.** In MIDX bitmap partial reuse, every candidate's bitmap position was translated through the MIDX and the pack's reverse index, and delta bases looked up through the MIDX. The preferred pack sorts first in pseudo-pack order and wins duplicate ties, so its bit positions already equal pack positions (the code already relies on this for whole-word reuse and `write_reused_pack()`). The patch replaces `bitmap_is_midx(bitmap_git)` with `pack->bitmap_pos` (non-zero) in two places, so the pack at bit 0 takes the single-pack path. Other packs, including later incremental MIDX layers, still use the MIDX.
- **Found by.** Same code-reading pass as 2369 on `try_partial_reuse()` and `reuse_partial_packfile_from_bitmap_1()`, then measured.
- **Proof.** The most thorough benchmark in the cluster. `pack-objects --revs --thin --delta-base-offset --threads=1` with `pack.allowPackReuse=multi` on a 2-pack git.git (preferred pack up to v2.55.0): v1.0.0 to HEAD -7.3%/-7.9%, v2.40.0 -3.0%/-4.6%, v2.56.0 +0.3%/-0.4%. `upload-pack --stateless-rpc` -4.3 to -4.5%, blobless -8.5 to -9.9%, full history -7.1 to -7.5%. Controls: `pack.allowPackReuse=false` +0.6%/+0.5% and `rev-list --use-bitmap-index` +0.3%/-0.5%, showing the instrument doesn't invent gains. End-to-end `fetch`/`clone` show no consistent change, stated up front. Also measured the "newer pack preferred" layout. Validation: output hashes, Trace2 reuse counts, `fsck --connectivity-only`, `index-pack --strict` on a thin pack, 1,223 SHA-1 and 948 SHA-256 tests.
- **Likely review questions.** Taylor Blau wrote this code; he'd check the incremental-MIDX claim and whether `bitmap_pos == 0` uniquely identifies the preferred pack in every layout. The commit message is far shorter than the PR body (4 rows), which is right for Git.
- **Verdict.** Strong, but textually on top of the same lines 2369 edits ("Neither build includes #2369"), so it has to be rebased after 2369 settles.

---

## Synthesis

### How he fits Git's culture

- **The commit message is the submission.** By v3 his messages follow Git's pattern: context paragraph (what the code does), the observation (why it's slow or wrong), the change in imperative mood ("Extract...", "Drop...", "Stop at..."), then the evidence in plain text. Patrick had to teach the first step ("We typically start a commit message by explaining the context of the change first"), and every fork patch written after 12-18 opens that way ("When estimating similarity for rename detection...", "When considering an object for partial reuse..."). The fork patches written on 12-16 still open on mechanics ("In builtin_diff()...", "In find_origin()...").
- **One logical change per patch.** 2367 v1 was a 2-patch series of independent ideas; review killed one and the survivor went out alone. Fork 1 is a deliberate 2-patch series where patch 1 isolates the behavior change.
- **Lineage in house format.** 2369 cites `519e17ff75 (subject, date)`, the exact form Git uses.
- **Trailers matter and are social.** `Signed-off-by` everywhere. He over-credited with `Suggested-by:`; Patrick declined it and asked for `Helped-by:`. In Git, trailers encode who had the idea.
- **Reply to the human, then resend.** The 2369 rebuke ("This encourages human interaction, which we value quite a bit in this community") is the single most important cultural lesson here. GGG makes it easy to `/submit` a v2 from GitHub without ever writing an email, and that reads as ignoring the reviewer. From 12-17 on he replied inline, point by point, before each resend.
- **Changes-since notes go below the `---`.** He used GGG's PR description for "Changes since vN" with credit to the reviewer and numbers for why something was dropped. Junio called v3's notes "Well described."

### What reviewers pushed on

1. **Reproducibility of the number.** Patrick reran every benchmark himself. Patch 1/2 died because a -13.7% claim was a GCC 13.3 codegen artifact that measured -0.7% on his machine.
2. **Complexity versus gain.** A builtin/endianness `#if` ladder lost to a 6-line `memcmp()` loop that measured the same. "I would strongly favor the less complex version because it's more maintainable."
3. **Making the diff obviously correct.** Narrow a variable's scope so a reader sees the dead store can't matter.
4. **Commit-message order and credit.** Context first; right trailer.

Nobody asked about alignment or endianness on the final 2367 because the simpler code removed those questions. Nobody asked for new tests on perf patches that produce byte-identical output; the hang fix brought its own.

### Mailing-list project versus GitHub

- Write the commit message as the final artifact. GitHub bodies with tables, bold and "Verification" bullets don't travel; on GGG a single-commit PR should have an empty body.
- Every review mail gets a reply, even "Done!", before the next version. Silence plus a new version reads as rude.
- Expect reviewers to rerun your benchmark on their hardware and compiler. Report compiler version and CPU model, and test at least 2 compilers and 2 microarchitectures before claiming a number. He now does (GCC 15.2, Zen 2/4/5).
- Accept a reviewer's simpler code and credit them with `Helped-by:`; Git prizes the smaller diff over the faster-by-noise one.
- Status lives in "What's cooking," not a merge button. `seen` means "not accepted at all"; "Will merge to 'next'?" and "ready for 'next'" are the real milestones. During an rc freeze, expect topics to wait regardless.
- Range-diffs are automatic on GGG and reviewers read them; keep versions minimal so the range-diff is short.

### Why the fork patches are held back (inference, not his stated reasons)

- **Release freeze.** Git 2.98-rc2 is tagged. New perf topics would only sit in `seen` until the release; bug fixes like 2377 are the exception, and that's the one he sent immediately.
- **Textual sequencing.** Fork 8 edits the same lines of `try_partial_reuse()` that 2369 changes, and explicitly excludes it. Forks 5 and 6 touch `end_of_line()` and the grep loop that 2377 fixes. Sending them now would create overlapping in-flight topics, which Junio dislikes; waiting for 2369 and 2377 to reach `next` lets him rebase once.
- **Reviewer bandwidth and reputation.** In his first week he has two topics queued, both reviewed by one person (Patrick). Dropping 6 more perf topics on the list at once would bury that goodwill; one or two at a time, each landing cleanly, builds the trust that gets bigger changes (fork 2's invariant swap, fork 1's API split) a fair hearing.
- **His own bar moved.** After the GCC 13.3 episode he promised multi-compiler, multi-machine testing. Forks 1 to 4 have Codewire-only numbers; 5, 6 and 8 have both machines. The older ones probably need a rerun before he'll stand behind them on the list.
- **Some need sharper arguments.** Fork 1 and fork 2 each carry a declared behavior change, fork 6 leaves `lno` stale on purpose, and fork 5 wins only for `-v`. Each will draw a "why is this worth it" reply, so the evidence and framing need to be airtight first.

### Takeaways for a contributor

1. Start with a 2-line, provably correct patch that cites the commit that introduced the waste. It gets you `/allow`ed, reviewed in 90 minutes, and queued in 2 days.
2. Benchmark on two compilers and two CPU generations before you post a number, and show the ablation (8-byte vs 16-byte) that justifies each design choice.
3. When a reviewer hands you simpler code that's as fast, take it, credit it as `Helped-by:`, and say so in the changes-since notes.
4. Reply to every review mail before resending.
5. Send bug fixes immediately, stage perf patches behind them, and sequence anything that touches the same lines as a topic already in flight.
