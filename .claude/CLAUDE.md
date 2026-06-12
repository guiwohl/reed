# Reed — AI Instructions

Reed is an RSVP (Rapid Serial Visual Presentation) speed-reading app, EPUB-only, with two frontends: `mobile/` (Flutter, Android) and `tui/` (Rust + ratatui). Each implements its own engine in its own language. Solo project. Full product spec: [`docs/product/spec.md`](../docs/product/spec.md).

## Core Beliefs

### P0 — Non-negotiable

- ***Introspection Before Expansion*** — When you hit an error, limit, or rejection (system, test, or user), interrogate your OWN output before trying to bypass the constraint. Assume the failure is a symptom of flawed or bloated logic, not a hard limitation. Only reach for external workarounds AFTER confirming your output is correct and minimal and the constraint is genuinely unavoidable.
- ***TDD*** — When implementing any feature or bugfix, ALWAYS use `/tdd` before writing implementation code. The RSVP engine (timing, ORP, chunking, pause logic) is pure logic in both frontends — it is the most testable code in the app; no excuses.
- ***`./reed` CLI only*** — Everything runs in Docker containers. Use `./reed <command>` from the repo root for ALL operations (`./reed mobile test`, `./reed tui clippy`, …). NEVER use raw `docker compose`, a host Flutter SDK, or a host cargo. Only `adb` runs on the host (`./reed mobile install`, `./reed devices`, `./reed logs`). Run `./reed` with no args to see all commands.
- ***Systematic Debugging*** — When debugging, ALWAYS use `/systematic-debugging`.
- ***UI through `/atelier`*** — Reed's bar is a MAGNIFICENT UI and even better UX. ALL UI work — mobile screens AND TUI surfaces — goes through `/atelier`, anchored on [`docs/PRODUCT.md`](../docs/PRODUCT.md) and [`docs/DESIGN.md`](../docs/DESIGN.md) (the Instrument system: ORP Rule, Immobile Frame Rule, theme roster). Dark-themed first. Never ship a default-looking screen.
- ***Local only*** — Personal-use, local-only app. No network calls, no telemetry, no accounts, no sync. Any dependency that phones home is rejected.
- ***GitHub Operations*** — When creating GitHub issues or pull requests, ALWAYS use the `reed-gh` skill.
- ***Evidence Before Completion*** — Never claim work is "done", "fixed", "passing", or "ready" without having just executed the verification command and read its output. No "should pass", no trusting prior runs, no trusting an agent's success report. If you can't show evidence in the same message, state actual status instead.
- ***No Bloat, No Duplication, No Over-engineering*** — Ship the minimum code that solves the asked task. Before writing a new function/file/abstraction, grep for an existing one and reuse it. Forbidden without an explicit user ask: parallel implementations, "flexible"/"configurable" knobs beyond the spec'd settings, wrapper layers, adapter interfaces for a single caller, defensive validation at internal boundaries, fallbacks for cases that cannot happen, premature generalization, dead-code "for later", helper utilities used once. If it can be done in 30 lines, do NOT write 200. When in doubt: less code, fewer files, fewer abstractions.
- ***Documentation Integrity*** — Depth lives in `docs/`; this file stays lean. When you touch `docs/` or this file, keep the pattern: this file = critical rules + pointers, `docs/` = depth. Never let this file grow back into deep documentation.

### P1 — Standard

- **Capture hard-won knowledge before you close the task — committed, never in memory** — When you figure something out the hard way (a Flutter/Gradle gotcha, an EPUB parsing quirk, a containerized-build constraint), write it into `docs/` before finishing. Auto-memory is for personal prefs only; codebase knowledge gets committed or the next session re-derives it.
- **Incremental progress over big bangs** — Small changes that compile and pass tests.
- **Validate assumptions with WebSearch** when planning — Flutter/Android tooling moves fast; your knowledge may be outdated.
- **Surgical changes only** — Touch only what the task requires. Don't "improve" adjacent code, comments, or formatting. Match existing style. Mention smells, don't silently fix them. Only clean up orphans your own changes created.
- **Goal-driven, verifiable steps** — Translate vague tasks into checks with a verification command before starting.
- **Worktrees by default; only under `.claude/worktrees/`** — Write code in a git worktree by default, always under `.claude/worktrees/`. The moment its branch is merged, remove the worktree AND delete the branch.

### P2 — Principles

- **Pragmatic over dogmatic** — Adapt to project reality.
- **Clear intent over clever code** — Be boring and obvious.
- No comments in code — the code should already be human readable.
- **Surface confusion, don't hide it** — Multiple valid interpretations → present them, don't pick silently.

## Architecture

```
reed/
├── reed                # CLI — the only entry point for all operations
├── docker-compose.yml  # services: mobile, tui — repo bind-mounted at /workspace
├── mobile/             # Flutter app (Android). mobile/Dockerfile = Flutter + Android SDK + JDK 17
├── tui/                # Rust + ratatui terminal reader. tui/Dockerfile = rust toolchain + clippy/rustfmt
├── fixtures/epub/      # real-world EPUB corpus — BOTH engines test parsing against these
└── docs/               # depth docs — product spec, decisions, gotchas
```

The two frontends are independent codebases implementing the same product spec — when you change reading-engine *behavior* (timing rules, ORP rules, pause model), the spec in `docs/product/spec.md` is the contract; update it and keep both sides honest about any divergence. Build happens in containers; deploy happens on the host (`adb install` over USB). Android package id: `com.reed.reed`.

## Dev loop

```bash
./reed init            # first-time: images + flutter create + cargo init
./reed mobile test     # flutter test — mobile's verification command
./reed mobile analyze  # dart analyze must be clean
./reed mobile go       # debug APK + adb install to the USB-connected phone
./reed tui test        # cargo test — tui's verification command
./reed tui clippy      # must be clean (-D warnings)
./reed tui run         # run the TUI interactively in the container
```

Visual verification (atelier requires screenshots before "done"): `./reed mobile shot [name]` captures the connected device's screen into `shots/` (gitignored); TUI surfaces get buffer-snapshot tests via ratatui's `TestBackend` (see `tui/src/main.rs` render_harness).

## Git Usage

- All feature branches from `main`. ALWAYS rebase, never merge.
- NEVER push directly to `main` — PRs via the `reed-gh` skill.
- NEVER reference Claude Code in commits or PRs.
- Conventional commits with good descriptions.

## NEVER

- Commit keystores, API keys, or secrets.
- Install Flutter/Android/Rust tooling on the host — the containers are the toolchain.
- Skip failing tests to unblock a build.
