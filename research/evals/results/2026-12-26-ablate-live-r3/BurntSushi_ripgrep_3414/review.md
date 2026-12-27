Important: 2, Nit: 3, Pre-existing: 0

### Important

**1. Scope: a new pair of flags with no linked issue, when existing flags already do the job**

- **Where:** `crates/core/flags/defs.rs:341-475` adds two new flags, `--base64`/`--base64url`, and their negations. `crates/core/base64.rs` is 284 new lines.
- **No prior discussion:** The body doesn't link an issue or any earlier talk. The repo's feature request template, `.github/ISSUE_TEMPLATE/feature_request.md:19-20`, asks for a PR up front only for file types: "If you're requesting the addition or change of default file types, please open a PR." So other features are expected to start as an issue.
- **Existing flags already cover it:** All the PR does at search time is swap each pattern for a list of fixed strings (`hiargs.rs:149-160`) and turn on `fixed_strings`. Users can already do exactly that with `-F` (`defs.rs:2453`) and `-f FILE` (`hiargs.rs:1057`), for example `rg -F -f <(b64-variants admin)` with a small generator script. The core flag table gains two permanent entries plus negations, docs and zsh completion for a niche secret-scanning use. This maintainer weighs each new flag heavily.
- **Ask:** open an issue first. If the flag is accepted there, keep this code. Otherwise point users to `-F -f` with a generator.
- Holds if: the maintainer wants new flags discussed in an issue first. The template implies it but doesn't state it.
- Basis: argued. The maintainer's view on adding flags is inferred; the `-F -f` path and the template wording are read.

**2. The `--base64` docs promise things the code doesn't do**

- **`defs.rs:371-374`:** "a match will be found regardless of where the literal sits relative to the encoder's 3-byte boundary." Line 367 also lists "certificates" as a target. PEM/MIME base64 is hard-wrapped at 64 or 76 columns. Each literal from `pattern_literals` has no newline in it, and ripgrep searches line by line. So any occurrence that straddles a wrap point is never found, even with `-U`.
  - Concrete case: a PEM certificate where `admin`'s encoding (`YWRtaW4`) starts 3 characters before a line break.
  - Neither the docs nor the PR body mention this limit, yet the body's own example is a certificate.
- **`defs.rs:364` and `defs.rs:443`:** these say each pattern is "transformed into a regex" and refer to "the rewritten regex". The code at `hiargs.rs:149-160` and the paragraph at `defs.rs:376` build fixed-string literals, not a regex. The man page contradicts itself.
- **Ask:** fix the wording, and state the line-wrap limit in both the docs and the body.
- Basis: read (`defs.rs:364,367,373,443`; `base64.rs:110-123` builds each literal from the base64 alphabet only, which has no `\n`).

### Nits

- **`defs.rs:365`:** this doc line is about 115 columns. The rest of `doc_long` text and `rustfmt.toml` (`max_width = 79`) stay within 79. Basis: read.
- **`base64.rs:129-169` duplicates `crates/printer/src/jsont.rs:231-274`** almost line for line; only the `=` padding differs. That function is private to another crate, so copying it is defensible. The new module docs should still say where it comes from so the two stay in sync. Basis: read.
- **`defs.rs:378-381` warns about `-i` and `-w` but not `-x`/`--line-regexp`.** With `-x`, every base64 literal must equal a whole line, so in practice nothing matches. Basis: argued (inferred from `hiargs.rs:490-493` applying `whole_line(true)` to the literal set; not run).

### Lean

- **`lowargs.rs:232-258`:** `Base64Mode` plus `alphabet()` just maps one-to-one onto `base64::Alphabet` for a single caller. Storing `Option<base64::Alphabet>` in `LowArgs` directly would remove the enum and its conversion (about 25 lines).
- **`base64.rs:1-13` and `:41-56`:** the module doc and the `expand_patterns` doc restate the same thing.

Lean: -25 lines possible

I would not merge this as is. Item 1 is the likeliest reason this PR gets closed.
