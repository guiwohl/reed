---
name: reed-docs
description: Use after touching `docs/` or ANY CLAUDE.md (`.claude/CLAUDE.md`, `docs/CLAUDE.md`), before finishing or opening a PR — to certify the documentation still follows the pattern (lean master file, complete one-line-per-doc index, 0 broken links). Triggered by "certify docs", "check docs", "do docs follow the pattern", "/reed-docs", or any change that adds/edits/removes anything under docs/ or a CLAUDE.md.
---

# Reed Docs — capture + pattern keeper

Two jobs, in order: **(1) capture** what this session learned into the committed docs so the next session inherits it, then **(2) certify** that the documentation still follows the pattern below — so `docs/` stays trustworthy and `.claude/CLAUDE.md` never re-bloats into deep documentation.

The certify half has two layers: a **deterministic linter** (`docs_check.sh`, beside this file) for the objective part, and a **judgment checklist** (you, the agent) for the half a script can't decide. Run both. The capture half is yours alone — no script can tell what you learned.

---

## The pattern (the doctrine we enforce)

Reed's docs pattern is deliberately simple — three pieces, three rules:

1. **`.claude/CLAUDE.md` is the lean master file.** Critical rules + pointers, nothing else. It may hold doctrine (P0/P1/P2 beliefs, the architecture sketch, the dev commands) but NEVER deep documentation — no multi-page explanations, no gotcha catalogs, no spec content. When depth tries to land there, relocate it into `docs/` and leave a one-line pointer.

2. **`docs/CLAUDE.md` is the index — one line per doc.** Every file under `docs/` gets exactly one line: a relative link + a one-phrase description of what's inside. It does not restate doc content. It is the source of truth for what exists in `docs/`; a doc missing from the index is invisible.

3. **Depth lives in `docs/` files.** The product spec (`docs/product/spec.md`), hard-won engineering knowledge (Gradle-in-Docker quirks, EPUB parsing edge cases, RSVP timing decisions), anything a future session would re-derive the hard way. Docs describe the system **as it is now** — no "previously X / now Y" migration narration; that belongs in commits and PRs.

Knowledge is *relocated* into `docs/`, never *duplicated* between the master file and a doc.

---

## How to capture + certify (run this every time docs or a CLAUDE.md changed)

### 0. Capture — write down what you learned (before certifying)

Ask: *did this session surface something non-obvious a future session would re-derive the hard way?* A Flutter/Gradle gotcha, an EPUB parsing quirk, a containerized-build constraint, a why behind an engine decision. If yes, it gets **committed** before you finish — never left in personal auto-memory, which no other session can see.

Route it:

1. **Engine behavior** (timing rules, ORP rules, pause model) → `docs/product/spec.md`. The spec is the contract between the two frontends — update it and note any divergence between `mobile/` and `tui/`.
2. **Engineering knowledge** (tooling gotchas, parsing edge cases, build constraints) → a file under `docs/` (create one if none fits; pick a clear path like `docs/engineering/<topic>.md`), plus its one-line entry in `docs/CLAUDE.md`.
3. **A truly critical rule every session must see before doing anything** → a single line in `.claude/CLAUDE.md` pointing at the doc that holds the depth. The rule is the pointer; the doc is the depth.
4. **Nothing learned?** Skip — capture is for hard-won knowledge, not a diary. Don't manufacture notes.

Then certify what you just wrote.

### 1. Mechanical — run the linter, get to 0 FAIL

```bash
bash /home/wohl/W/projects/reed/.claude/skills/reed-docs/docs_check.sh
```

It HARD-fails (exit 1) on:

1. **`.claude/CLAUDE.md` over the hard line ceiling** (120 lines) — deep documentation has crept back into the master file
2. **A file under `docs/` not listed in `docs/CLAUDE.md`** — the index must carry one line per doc, always current
3. **A broken relative link** in `.claude/CLAUDE.md` or any markdown file under `docs/`

It WARNs (never fails) on the master file passing the soft ceiling (90 lines) or growing heavy on code blocks. Fix every FAIL. Treat WARNs as a to-do, not a blocker.

### 2. Judgment — the half the script can't see

Walk this checklist explicitly:

1. **Did depth land in the master file?** Re-read the diff of `.claude/CLAUDE.md` (if touched). Anything longer than a rule + pointer gets relocated to `docs/`, with a pointer left behind. The line ceiling catches gross bloat; you catch the rest.
2. **Relocated, not duplicated?** If you moved knowledge from `.claude/CLAUDE.md` into a doc, the master file must now *point*, not *repeat*. No copy living in two places.
3. **Is each index line honest and one line?** Open `docs/CLAUDE.md` — every entry you added or touched is a relative link + a one-phrase description. No paragraphs, no restated content.
4. **Did a code change make a doc stale?** If you changed engine *behavior* (timing, ORP, chunking, pauses), `docs/product/spec.md` must reflect it — it is the contract both frontends implement. Update it or honestly note why not.
5. **Current state only?** New/edited docs describe the system as it is now. Strip "previously / legacy / recently changed" narration unless it's load-bearing why (a constraint that still governs a current decision).
6. **Removed a doc?** Its line in `docs/CLAUDE.md` goes too, and nothing else links to it (the linter catches the links).

### 3. Re-run the linter — it must end on `RESULT: PASS` before you finish.

---

## When to use

- After ANY edit/add/remove under `docs/` or to `.claude/CLAUDE.md` or `docs/CLAUDE.md`.
- After implementing a feature/fix — ask "did this change something a doc describes?" (especially `docs/product/spec.md`) and certify if so.
- Before opening a PR that touches docs.

## This repo (the live anchor)

- **Master file:** `.claude/CLAUDE.md` — critical rules + pointers, lean by decree.
- **Index:** `docs/CLAUDE.md` — one line per doc, source of truth for what `docs/` contains.
- **Depth:** `docs/` — currently `docs/product/spec.md` (the RSVP product spec, the contract between `mobile/` and `tui/`); engineering knowledge accumulates here as it's learned.
- **Linter:** `.claude/skills/reed-docs/docs_check.sh` (bash, no deps).
