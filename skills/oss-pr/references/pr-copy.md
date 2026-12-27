# Phase 5: Copy and review

Maintainers read PR text to answer 3 questions fast: what broke, why this fix, and how do I know it works. Text that makes them dig for those answers, or that pads them with confident filler, gets the PR read with suspicion. The ledger already holds the answers, so this phase mostly arranges them.

## Author mode: when the repo wants your words

Some repos require the person opening the PR or issue to write its description and comments themselves (WPT, image-rs). Recon's AI policy line says when this applies. In author mode, houseguest writes nothing the maintainer will read as the user's own words. Instead it hands the user:

1. **The facts to cover,** as a terse list: what broke, the evidence, the lineage link, what the change does, what was verified, and the limits. These are notes, not sentences to paste.
2. **The repo's calibration:** the length baseline, the template, and the heading convention.
3. **A review of the user's draft** once they've written it, using the draft check in `lrs.md` and this file's tells. Point to the sentence and the problem; let the user rewrite it.

If the policy allows LLM text in a marked form (image-rs wants it in a quote block with its relevance explained; WPT wants it labeled inside `<details>`), offer supporting material only in that form, and only when it adds something the user's text doesn't. The disclosure line follows the repo's rule; when the repo specifies none, use "AI-assisted: recon and review by houseguest; text written by me."

## Calibrate to the repo first

- **A PR-writing skill in the repo wins next.** When `codex.md` lists one (Astro's `astro-pr-writer`), its structure, title rules, and exclusions replace this file's template and length baseline, and its evals show the exact output it expects. Astro's, for one, wants `## Changes`, `## Testing`, and `## Docs`, and no commands or pass counts in the body, so the red-green block stays out. Use the rest of this file only where it's silent.
- **Text the repo mandates wins, verbatim.** If the template or a workflow requires headings, checkboxes, a disclosure block, or exact wording, keep them as written, even when they break a rule in this file (an em dash in their disclosure line, a "This PR" heading, "please don't delete the checkboxes"). Your rules govern only the sentences you write. Tick only the boxes you actually did.
- **In an `agents` room, this file is the calibration.** When `recon.md`'s `- Room:` line says `agents`, the repo's PR bodies and its post-LLM medians record what stock harnesses wrote, so they're no baseline to match. Skip the exemplars and the medians below, and size the body by the PR's function alone. The two rules above still win.
- **Length is measured on your own prose.** Count the sentences you wrote above the fold. Leave out template headings and boilerplate, checkboxes, the disclosure line, and every collapsed block. Then pick the budget by the PR's function (see `lrs.md` section 2):
  - **Inform or fix a recognized problem:** aim for the dump's pre-LLM median, and treat its outside-contributor median as a ceiling. The floor is what the reviewer must know to merge without asking: for a dependency or security bump, the advisory or changelog link plus one sentence for each fact a reviewer would otherwise ask about (why this version, what happened to the lockfile, which tests ran). When the baseline is shorter than that floor, the floor wins. Across 12 well-run repos, outside contributors' PR bodies roughly tripled after LLMs arrived (median 207 characters before Dec 2022, 671 since mid-2025; see `research/pre-llm-prs.md` in the plugin repo).
  - **Pose a new problem, or argue a contested change:** skip the baseline. Give each move one or two sentences instead: the instability, the cost, the change, the warrant, and the acknowledgment. A contested change that argues properly in 6 sentences beats a short one that skips its warrant.
- **Headings:** use them when the template does, or when this repo's own contributors do. If 2 or more of the pre-LLM exemplars use the same headings (`## Before / ## After`), that's a convention. Otherwise write plain paragraphs, which is how most pre-LLM PRs in untemplated repos read.
- **Commits:** use the commit format in `style.md`, or the commit subjects in the gather dump if there's no `style.md` yet. The PR title has its own section below.
- **Draft or ready:** follow what recent merged PRs did.

Read the exemplars in the gather dump before drafting. They show this repo's human voice better than any rule here.

Then read `lrs.md`. It covers the reader model, the one-sentence problem statement, and where the point goes, and it ends with a draft check. Run that check on every draft before the maintainer-reviewer pass.

## The title

The title is the first thing a maintainer reads, and the first place a PR looks foreign. Learn the house style from titles other people got merged, not from your own past titles:

```bash
bash "<skill-dir>/scripts/title.sh" --repo <owner/name> --save "$LEDGER/titles.json" "<your title>"
```

It reports the repo's title conventions (prefix, length, examples) and flags anything in your title the repo's titles rarely do. The usual offenders:
- **Several clauses** joined by commas or semicolons. One title, one change.
- **Comparisons to other products** ("as in Arc", "as quickly as Dia's"). Say what this project now does, in its own terms.
- **"as ..." and ", not X" clauses.** "Kept while away, not built anew on every peek" is a sentence about a sentence; "The folded column is kept while away" is the change.
- **Length past the repo's 90th percentile.** If it doesn't fit, the PR is probably two PRs.
- **A vague word in the first 2 words after the prefix** ("Fix some issues with...", "Improve handling of..."). Readers skimming the queue look there for what sets the PR apart.
- **A verb that doesn't say what happens** ("affects," "has issues with," "not working"). Say "crashes," "hangs," or "drops the last row."

Match the house *form* exactly: `[package] Verb ...` in workers-sdk, `fix(scope): ...` in a Conventional Commits repo, a plain behavior statement where that's the norm (driceroland/Search titles read like "⌘N in full screen opens a window in full screen of its own"). Then make it plain inside that form: concrete nouns from the codebase, one verb, no flourish. Maintainers meet the title in a list of open PRs and read about 2 words of it. Put the identifier or the symptom right after the prefix (`lrs.md` section 9).

Write the final title to `$LEDGER/pr-title.txt`. The PR gate rechecks `--title` against `titles.json` and blocks on any flag, unless `$LEDGER/title-ack.md` explains why the title is right for this repo.

## How human contributors wrote (2019 to 2022)

These moves showed up again and again in pre-LLM PRs that got merged. Each one tells the maintainer something a generated PR usually can't.

1. **Open on the current behavior or the evidence.** "Currently, X does Y," or the compiler warning pasted as-is. No headline, no bold thesis sentence, no "This PR."
2. **Say in one sentence how you ran into it.** A real stake is the strongest human signal in a PR. It has to be true, so ask the user how they hit it; never invent one. If the agent found it, say that plainly ("Found while reading `foo.c`"). Describe the context generically ("on a personal site," "in a downstream CLI"); naming or linking the user's own projects reads as promotion.
3. **Link the lineage.** The commit, issue, or PR that introduced the bug or tried to fix it before ("Regression from abc1234," "Builds on #812, which was reverted in #840").
4. **Name one alternative and why you passed on it,** in one sentence, when there was an obvious one.
5. **Verify in one sentence, with a number** when there is one ("binary size went from 2,544 KB to 2,084 KB"). The full output goes in a collapsed block below. When the evidence is a matrix (behavior across browsers, platforms, or versions), a small table says it faster than prose.
6. **State the limits of what you checked** ("only tested on Linux," "I mostly relied on the existing tests"). Take them from the ledger, not from memory: every problem `final.md` left BLOCKED, every build on recon's `Reproduces on:` line that wasn't run, every `holdout.md` scenario the change doesn't cover, and every check `skipped.md` lists, which the gate writes when the user skips it with `HOUSEGUEST_SKIP=1`. One sentence holds all of them; leaving one out claims a check that never ran.
7. **Hand the maintainer a specific choice** ("Happy to drop the README change if you'd rather keep this to code"). A generic "open to feedback" adds nothing.
8. **Credit people:** whoever reported it, whoever suggested the approach.

## Tells from recent PRs

These cluster in 2025 to 2026 PRs, and maintainers have learned to spot them:

- A bold thesis line opening the body.
- "Context & Purpose," "Value," "Scope philosophy," or "Root Cause" sections on a 20-line fix.
- A `## Test plan` section the template doesn't ask for, "All existing tests pass," "No behavioral changes." What you ran is one verification sentence and a collapsed block.
- Arrows and labels inside code blocks (`<- BUG`), or prose labels like "Honest scope:".
- Inventories of `file:line` sites the PR doesn't change, and lists of the files it does change. GitHub's Files tab already shows them.
- Bullet-by-bullet narration of a diff the reviewer can read ("Updated `parse()` to...", "Added a test for..."), or one bullet per commit.
- Risks nobody checked ("this could affect performance"). Name a risk only when the ledger shows it, with what showed it.
- An intent nobody stated. Why the user wanted the change comes from the user, the issue, or a maintainer; when none of them said, ask with `[ASK USER: ...]`.
- An accidental link: `#42` in prose links issue 42, and `@name` pings someone. Write "step 42" or put it in backticks.
- "Revised <date>" or "Update:" blocks narrating how the PR changed during review, and paragraph-per-test walkthroughs of what each new test asserts.
- Promotion of the author's other projects. (The disclosure line is one line, at the end, about this PR only.)
- "Simple," "trivial," "just," and "easy" on the change or the repro ("a simple fix," "just run `make`"). Each is a claim the maintainer has to check, and it reads as a dare when the repro fails on their machine. Give the size instead ("3 lines in `wrap.rs`") or drop the word.
- Hedging a result the ledger proves ("this should fix the crash," "seems to resolve"). When red-green ran, say it fixes it and point at the block. Keep "should" and "probably" for what you didn't check, and put that in the limits sentence.
- The negate-then-correct sentence: "This isn't just a cleanup, it's a fix for X." State the positive claim and delete the negation.
- Em dashes and scattered bold. Em dashes appeared in 0% of pre-2023 bodies in the corpus and 7% of recent ones.
- Plain words matter too. Cut: comprehensive, robust, seamless, leverage, utilize, enhance, streamline, delve, "this PR aims to," "it's worth noting."

If a `writing-style` skill is installed, apply it as well.

## PR body (when there's no template)

````markdown
<Current behavior or evidence, 1 to 2 sentences.> <How you ran into it, 1 sentence.>

<What the change does and why this way, 1 to 3 sentences, with a lineage link if there is one. One alternative, if there was an obvious one.>

<One verification sentence with a number.> <Limits of testing, if any.> Fixes #<N>. (For a Linear ticket: `Closes <ID>.`)

<Where to look on the preview, from proof.md's Preview section, if the repo builds one for forks.>

<details><summary>Red-green output</summary>

```
<from proof.md: the red failure line, the green pass line, the commands and SHAs>
```

</details>

<disclosure line>
````

Screenshots from `$LEDGER/shots/` go in after the PR opens (see "What reviewers can see" in `proof.md`). The collapsed block is how the proof stays complete while the prose stays at the repo's baseline length. Leave out anything that would be empty. A typo fix is one sentence and the disclosure line.

**Markup that renders:** leave a blank line after `</summary>` and before `</details>`. Without them GitHub shows the fenced block or table inside as raw text.

**Without `proof.md`:** when there's no red-green run (docs, dependency bumps, or a phase you skipped), drop the collapsed block and state in prose exactly what was run and what it showed. Never write a result that isn't in front of you; use `[ASK USER: did X pass?]` instead.

**Docs PRs from a DOCS decision:** the stake is real, so use it. Say what the docs led you to expect and what you found: "The `--max-width` docs don't say it counts bytes, and I took the CJK wrapping for a bug until I found #812, where that was chosen for speed. This adds that to the option's entry, with `--width-mode=display` for anyone who needs display width." Link the decision, and don't argue with it.

**Dependency and security bumps:** one or two sentences. Name the advisory or the upstream commit that motivates it (linked at its SHA), the version change, and what you checked (lockfile regenerated, tests run). A bump with no commit the project needs isn't worth a maintainer's review, so don't draft one. Skip the stake sentence unless there's a real one.

An invented example of the target shape, for a fictional formatter:

> Currently `--max-width` counts bytes, so lines of CJK text wrap at about a third of the requested width. I hit this formatting a Japanese docs folder.
>
> This counts display width with the same `unicode-width` call the renderer already uses for alignment. Counting chars would be simpler but still wrong for wide glyphs.
>
> Added a test that wraps at 13 columns before this change and 40 after. Only checked on Linux. Fixes #1234.

## Long-form PRs: a curated top, measurements folded

Some PRs carry more evidence than the budget holds: a performance change with benchmarks, a matrix across platforms, a contested change that needs its argument and its numbers. The body then splits in two at a fold. A maintainer reads the top to decide whether this PR deserves their time, and opens the rest only to check a claim. (Simon Willison folds agent-written PR text the same way: https://simonwillison.net/2026/Nov/9/details-summary/.)

**Above the fold is the user's.** The user writes it, or reads houseguest's draft and edits it until every sentence is one they'd sign. It holds the moves from "How human contributors wrote": current behavior, the stake, the change and why this way, one verification sentence with the headline number, and the limits. Every number up there also appears in a block below, so the maintainer can trace it. Draft it anyway; the session the user talks to hands it over before the final check (see "Curating the top" in SKILL.md).

**For a performance change, the argument goes above the number.** Its top runs in this order:

1. Who calls the code and how often ("runs twice for every span started with attributes"), with its profile share when you have one.
2. The change, then why the output can't differ, in words a reviewer can check against the diff ("`Object.keys` and `Object.entries` return the same keys in the same order"). Name the inputs that still take the old path.
3. The tests that pin the old behavior, which pass on the base and on HEAD.
4. One sentence with the headline, the instrument, and the inputs it covers ("`cleanAttributes` runs 2.0x to 2.4x faster per call on Node 26, pinned to one core; end to end, +15% for spans with 5 attributes and within noise for 1 or 2").
5. Any row that got slower, with its cause and why the trade is worth it, and how many of the benchmark's configurations the table leaves out. A reviewer who finds a loss alone in row 40 rereads every other row.

Reviewers in opentelemetry-js approved 2 such PRs in 57 minutes and 8.5 hours without rerunning anything, because the equivalence argument was checkable on sight. The title names the mechanism ("decode hex IDs with a lookup table"), never the speedup. When the fix repeats one that already merged, the first sentence cites it ("This is the same pattern #7353 removed") (`research/ossperf.md`).

**Below the fold, the measurements.** Put a `### Measurements` heading under the prose (or the repo's own word, when its template or exemplars use one, like `## Testing`), then one collapsed block per set of numbers. Each summary names the tool and the headline result, so a maintainer who never opens it still gets the number:

````markdown
### Measurements

<details><summary>hyperfine, 10 runs: 412 ms to 96 ms</summary>

```
<hyperfine output, base and HEAD, with the commands and SHAs>
```

</details>

<details><summary>Red-green output</summary>

```
<from proof.md>
```

</details>
````

**Agent notes, only when they earn it.** Design reasoning a maintainer may want (the alternatives weighed, a lineage read through 4 commits) can go in one more block whose summary names the model, as Willison's does: `<summary>Notes from Claude Opus 5.5</summary>`. It follows every rule in this file; folding text doesn't excuse a tell. Leave it out when the repo's AI policy bars LLM text, and use the repo's own form when the policy prescribes one.

Short fixes keep the plain template above: one fold (the red-green block), no heading. On Gerrit there is no fold; see "On Gerrit."

## The disclosure line

Every PR and issue gets one, placed at the end of the body (never in commit messages, except on Gerrit, where the commit message is the body; see "On Gerrit"). It credits the tooling by name, with no link, and claims only what houseguest actually did in this run:

> AI-assisted. Recon, red-green check, and PR text by houseguest.

Build it from the phases that ran: "recon" if phase 1 ran, "red-green check" only if `prove.sh` produced `proof.md`, "benchmarks" only if you ran them, "PR text" if this phase wrote the body. A docs fix whose text you drafted reads "AI-assisted. Recon and PR text by houseguest."

When the repo requires its own disclosure form, fill in theirs and skip this line; their form already tells the maintainer what they need. Policies like Ghostty's require stating the **extent** of AI help, which only the user knows. Ask once: "Which parts did you write or review line by line yourself?" Then write it plainly, e.g. "AI-assisted: Claude Code drafted the fix and test; I reviewed every line and reproduced the bug by hand." Never overstate the human part. When a form applies only in some cases (for example, "if an agent opened this PR without human supervision"), decide honestly whether the case applies.

When the rule requires a human to be present and accountable without giving a form (libjxl: "A human must evaluate, understand, and actively submit changes"), the default line reads as "no human checked this," because it credits the tool for everything. Name the tool in a few words and give the rest of the line to what the user did, using only claims the user confirms:

> AI-assisted (Claude Code). I reproduced the numbers above locally and reviewed the change before submitting.

Ask the user which of those they actually did, and cut any they didn't.

## On Gerrit

When `recon.md`'s `- Review:` line says Gerrit (Chromium, Go, Android, Qt, Wikimedia), there's no PR body. Gerrit shows the commit message as the change description, so reviewers, bots, and everyone who reads `git log` after the merge see the same text. Everything above about what to say still applies; this section covers where it goes.

- **Subject and body.** `pr-title.txt` is the commit's subject line, and `pr-body.md` is the rest of the message after one blank line. Build the message from them with `git commit --amend`, and keep both files in step with it, since the final check and the reviewer read the files.
- **Plain text.** The message is plain text: no headings, no bold, no `<details>`, no checkboxes, no fenced blocks. The red-green block stays out; keep its one verification sentence in the body. If the repo's messages carry a test line (Android wants `Test:`), fill it from `proof.md`.
- **Read the form off the repo.** Run `git log -20 --no-merges --format='%an%n%B%n----' origin/<target branch>` and skip the bots. Match the subject's form and length (`[component] Verb` or `pkg/path: lowercase verb`, whatever theirs do), the wrap width, the body length, and the trailer block: which trailers recent commits carry (`Bug:`, `Fixed:`, `Fixes`, `Change-Id:`, `R=`, `Test:`), in their order and spelling. Never take a trailer from this file.
- **Trailers.** They sit together at the very end, one per line, with nothing after them, or Gerrit and `git interpret-trailers` won't parse them. Never write a `Change-Id:` by hand: the repo's commit-msg hook adds it (CONTRIBUTING or `git cl`/`git review` install the hook), and every later patchset keeps the same one. Reviewer lines like `R=` go in only when recent commits still use them; most projects set reviewers at upload (`git cl upload -r`, `%r=` on the push).
- **The disclosure line goes in the message,** since that's the description. If the repo's own commits or AI policy use a trailer for it (`Assisted-by:` and the like), use theirs in the trailer block. Otherwise it's the last paragraph of the body, above the trailers. It stays in the project's history after the merge, so if a reviewer asks for it out of the message, move it to a top-level reply on the change and say so in `rounds.md`.
- **Length** is calibrated on those recent commit bodies, by the rules in "Calibrate to the repo first"; there are no PR medians to read.
- **The title check:** `title.sh` learns from merged PRs, which a Gerrit project's GitHub mirror doesn't have. The gate checks the subject only when `titles.json` exists; otherwise the commit format in `style.md` is the check.

Replies on Gerrit go on the inline threads, not in one comment: draft one reply per unresolved thread, quoting its `file:line`, and say which patchset made the change (`Done in patchset 3`). The user saves them as drafts and posts them with one Reply, after uploading the new patchset. After a review push, rewrite the commit message as if the current patchset were the first, the same way the PR-body rule below says; the `Change-Id:` stays.

## Issue title

An issue title gets read in the tracker's list and matched by the next person's duplicate search. So it follows the same rules as a PR title, in the repo's issue form rather than its PR form. Lead with the symptom in the words a maintainer would search for, the ones recon's `--q` searches used (`lrs.md` section 9). Name the component the way the repo does, and use the verb that says what happens. Where a first draft says "Line wrapping not working," write "`--wrap` breaks CJK lines at a third of the width."

```bash
bash "<skill-dir>/scripts/title.sh" --repo <owner/name> --issues --save "$LEDGER/issue-titles.json" "<your title>"
```

`--issues` learns from issues other people filed that maintainers closed as completed. Write the final title to `$LEDGER/issue-title.txt`. The gate rechecks `gh issue create`'s title against `issue-titles.json` whenever the branch has a ledger, and `title-ack.md` works the same way it does for PRs.

## Issue body

```markdown
<One sentence: what happens, in which version or commit.>

**Repro**
1. <minimal steps, or a script>

**Expected:** <...>  **Actual:** <... exact error text in a code block>

**Environment:** <OS, relevant config>. Reproduces on <prod version> and <each build channels.sh sent you to, with its commit>; <builds it skipped and why, in a few words>.

Searched for duplicates: <the terms you searched, and closest matches with links, if any.>

<If the repo welcomes PRs: "Happy to send a fix if that's welcome.">

<disclosure line>
```

Don't guess at causes you haven't verified; a wrong diagnosis in an issue costs a maintainer more time than none. Link code at a full commit SHA with a line range, one line of context on each side (`https://github.com/<owner>/<repo>/blob/<40-char sha>/src/wrap.rs#L41-L45` for lines 42 to 44). A link to a branch points at other lines once the file changes. Replies and review comments link the same way. A bug that recon checked under "Security reports" and found not exploitable is described as a bug, without security words. One that is exploitable never gets this template; `recon.md` says PRIVATE, and the report goes through SECURITY.md's channel. Use the repo's issue form when it has one, field for field.

Write the repro for a reader in another shell: full commands, no aliases, and no GNU-only flags unless the bug is Linux-only. `fundamentals.md` has the rest, under "Writing for someone who skipped the class."

**Feature requests** replace Repro/Expected/Actual with: what you're trying to do, what blocks it today (the closest current workaround, and why it falls short), and the smallest change that would unblock you. Ask whether it fits the project before offering a PR.

**Length:** an issue is read by someone deciding whether it's real and whether it's theirs. The repro and the exact error carry it; everything else is a sentence at most. The gather dump gives a median for outsiders' issues that maintainers acted on.

**Frame each code block in one line.** Before a block, say what it is ("Output on 1.4.2, same input:"); when one line in it matters, name that line after the block. A maintainer skimming an issue reads the prose and jumps between blocks, so an unlabeled block makes them read all of it to learn which part is the bug.

**Cut guesses, keep observations.** Remove causes you haven't verified. Keep short side observations you have confirmed (a size difference, a second symptom), marked as separate from the main bug in one sentence each. Maintainers often answer them, and they're cheap to read.

## Shapes that carry evidence

A few block shapes say in 5 lines what prose needs a paragraph for. cloudflare/workerd's issue on `ctx.access` (https://github.com/cloudflare/workerd/issues/8997, filed 2026-11-30, fix rolling out 42 minutes later) used all of them. Its body and follow-up ran 1,540 words, so take the shapes and leave the length.

- **The repro as a diff against a control.** A `diff` block that adds only the trigger to a Worker that otherwise works shows the cause and the control at once. Lead the results table with the control row (0 of 4,800 missing), so the reader sees the instrument can read zero.
- **A sequence diagram when 3 or more parties hand a request along.** GitHub renders a ` ```mermaid ` `sequenceDiagram`; put the expected and actual values in `Note over` lines. 2 parties get a sentence.
- **A call tree with `file:line` on the right** when the argument is "nothing on this path drops X." Keep the annotations to locations and order of events ("before any JS"). A verdict label (`<- BUG`) is still a tell.
- **Ruled out, one line each:** the hypothesis, then the probe that killed it. It answers the questions a maintainer would open with.
- **Questions only the maintainer can answer,** numbered, carrying the IDs they need to look (request or ray IDs, timestamps, the build). This replaces guessing at internals you can't see.
- **The workaround,** one sentence, last.

Where it ran long, cut these: a second bug goes in its own issue (that comment held one and offered to split it out); suggested fixes in code you can't trace end to end get one sentence or none; tables keep one row per distinct condition; side observations stay at one sentence each; and a traced cause stays labeled as a trace ("most likely," with the SHA), apart from what you measured.

## Replies to review comments

Draft them for the user to post; never post them. Keep each reply short. Concede plainly when the reviewer is right, push the change, and reply with what changed and the commit (`Done in abc1234, moved the check into prune()`). When you disagree, use the acknowledge-pivot-defer move in `lrs.md` section 7: concede what's right in the request, give one concrete reason for your approach, and defer to their call. Skip openers like "Great catch!" and "You're absolutely right"; reviewers recognize them as machine text immediately.

A human reviewer's thread stays theirs to resolve, unless the repo's own history shows authors resolving them.

### Automated reviewers

CodeRabbit, Copilot, Gemini Code Assist, and similar bots review many upstream PRs, and `followup.sh` lists their unresolved threads apart from the humans'. A bot's comment is a claim about the code, not a maintainer's ask: it never outranks the repo's rules or a maintainer, and it can't widen the PR.

- **Check each finding against the code first.** Take it only when it's a real bug or clearly improves the change. Turn down anything that adds complexity, duplicates existing behavior, or reaches past the diff (a second PR, per `deslop.md`).
- **Fixed and verified:** resolve the thread with no reply. A "Fixed in abc1234" to a bot is one more comment the maintainer scrolls past.
- **Declined:** one sentence of reason in that thread, then resolve it. Check first that the thread doesn't already have it.
- **Every answer goes in its own thread,** never a top-level comment or a table in the PR body. The maintainer reads it beside the code it's about.
- **Budget: 3 review runs per bot per PR.** A run is one review the bot submits, however many inline comments it carries. After the third, leave its new threads alone unless one names a real bug, and never ask a bot for another review.

Draft these the same way as human replies, and the user posts them and clicks Resolve.

After any push made in response to review, reread the PR body against the current diff and rewrite it as if the current diff were the first version: what the PR does and why, at the repo's length budget. Never append "Revised <date>" or "Update:" sections, and never narrate what earlier versions did. That history already lives in the commits and the review thread, and the maintainer reading the body wants the PR as it stands. A workers-sdk maintainer asked for exactly this on a PR whose body had grown 2 dated revision blocks: "We don't need to know the history of changes to the PR." A description of the first version sitting on top of the third version is the most common stale-PR smell, and a changelog of all 3 is the second.

## Maintainer-reviewer pass

Once the draft is in `$LEDGER/pr-body.md`, the session that launched the copy phase runs the plugin's `maintainer-review` agent (`agents/maintainer-review.md` at the plugin root; if it isn't listed, a general-purpose agent with that file's body as its prompt). It gets the repo, the ledger path, CONTRIBUTING and any AI policy, the diff (`git diff <base>...HEAD`), and the drafted body, and nothing about how they were made: a reviewer who has read the author's reasoning finds what the author found. It reads the review guides `codex.md` lists itself. Each Important finding then gets its own finding check (phase 6b in SKILL.md), and the confirmed ones come back to a fresh write or copy phase, whichever owns them; Nits and Pre-existing findings don't start a round. `rounds.md` records what happened to each (see "Review rounds" in SKILL.md).

Fix every finding that a written rule, a repo tool, or a direct conflict with neighboring code requires, or write down why it doesn't apply. Findings face the same bar as style revisions in `style.md`: "this could be cleaner" or "the repo has a helper for this" permits a change without requiring it. Moving code between files, renaming, or swapping in a helper needs a rule or a maintainer comment behind it, and a reviewer's "import X from Y" means leave X where it is. If the reviewer found a closing reason recon missed, go back to recon.

## Recheck upstream

Right before shipping, check whether the world moved since recon. Across five coding agents' PRs on GitHub, the most common reason a fix went unmerged, after failing tests, was that another PR had already fixed the same issue:

```bash
bash "<skill-dir>/scripts/recheck.sh" --repo <owner/name> --issue <N> --files <your changed files> --q "<recon's search terms>" --save "$LEDGER/recheck.md"
```

On CHANGED, act on each item: a merged fix or a closed issue ends the job (go back to recon); an open PR for the same change means JOIN or STOP; a new commit on your files means merging the base and rerunning the proof. Then rerun it with `--since` set to the previous run's `Checked:` time. The gate wants CLEAR, checked within the last hour.

On Gerrit, point `--repo` at the project's GitHub mirror (`chromium/chromium`, `golang/go`) and leave out `--issue` when the bug lives elsewhere: it then sees only commits to your files. Check open changes on the review server yourself (`curl -s 'https://<host>/changes/?q=status:open+file:<path>' | sed 1d`, one query per changed file, or `dir:<folder>`) and the bug in its own tracker, and write what you found in `$LEDGER/recheck-notes.md`. Leave `recheck.md` as the script wrote it: its seal covers every byte, and a rerun of `recheck.sh --save` overwrites it, while it leaves `recheck-notes.md` alone.

## Ship

Write the final body to `$LEDGER/pr-body.md`. The final check (phase 7) then reproduces every problem this body poses, on the base and on HEAD, so claim only what the change solves. Once `final.md` says PASS, the session the user talks to shows them the title, the body, and the exact command:

```bash
gh pr create -R <upstream> --head <fork-owner>:<branch> --title "$(cat <ledger>/pr-title.txt)" --body-file "<ledger>/pr-body.md"
```

On Gerrit, show `git log -1 --format=%B` (the description as it will appear) and the upload command `recon.md`'s `- Review:` line names: `git cl upload`, `git codereview mail`, `git review`, `repo upload .`, or `git push origin HEAD:refs/for/<branch>`. The gate checks every one of them.

Run it only after a clear yes.

## The revert sentence

When recon's `- Merge:` line says you'll merge the PR yourself, the body gets one more sentence, just above the disclosure line: who merges, why that's allowed, and how a maintainer takes it back out. `merge.sh` won't pass a body that never mentions reverting.

> I'll merge this myself per [MAINTAINERS.md](<link at a full SHA>); it lands as one squash commit, so the Revert button on this PR takes all of it out.

When `merge.sh` lists something a revert can't undo, name it in the same sentence: "Reverting won't drop the `last_seen` column that `0042_last_seen.sql` adds." One sentence covers it; the maintainer needs the way back, not a rollback plan.
