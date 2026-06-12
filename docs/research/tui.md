# TUI Research — Making Reed Feel Great in a Terminal

Research for `tui/` (Rust + ratatui). Answers: which crates, how to draw the RSVP focal frame, how to render chapters, cover images, keybindings. Claims are split into **proven by existing tools** (sourced) and **our proposal** (Reed-specific decisions derived from them).

## TL;DR — recommended stack

| Concern | Crate | Why |
|---|---|---|
| TUI framework | `ratatui` + `crossterm` | Already chosen; double-buffer cell diffing makes high-frequency word flips cheap ([ratatui rendering](https://ratatui.rs/concepts/rendering/under-the-hood/)) |
| EPUB parsing | `rbook` | EPUB 2+3, spine reader, TOC, `manifest().cover_image()`, lazy resource loading, actively maintained ([docs.rs/rbook](https://docs.rs/rbook/latest/rbook/)) |
| HTML → text | custom light XHTML walker (or `html2text` rich mode as fallback) | one extraction pass feeds both the RSVP token stream and the styled traditional view (see below) |
| Cover images | `ratatui-image` | kitty / iTerm2 / sixel / halfblock auto-detection with fallback chain ([github](https://github.com/ratatui/ratatui-image)) |

---

## 1. Terminal EPUB readers — what already works

**Proven by existing tools:**

- **bk** (Rust, [github.com/aeosynth/bk](https://github.com/aeosynth/bk)) — single binary, instant startup, vim bindings, incremental search, bookmarks, `-w/--width` chars-per-line control, `--bg/--fg` hex colors, opens most-recent book with no args (implicit resume), renders bold/italic/headings, F-key shows keybind help in-app. The closest existing thing to Reed's traditional mode; its UX is the bar to clear.
- **epy** (Python, [github.com/wustho/epy](https://github.com/wustho/epy)) — `t` for TOC, `Shift+L/H` chapter next/prev, `/` search, `b/B` bookmarks, `+/-` text width, `c` cycles color profile, reading-progress percentage, "SeamlessBetweenChapters" option. Its author explicitly recommends page-jumps over line-scrolls to avoid disorientation ([repo](https://github.com/wustho/epy)).
- **epr** (epy's predecessor, [github.com/wustho/epr](https://github.com/wustho/epr)) — established the adjustable-text-width + TOC-jump pattern.
- **Bookokrat** (Rust, [github.com/bugzmanov/bookokrat](https://github.com/bugzmanov/bookokrat)) — newer Rust reader, "full HTML rendering", vim-style workflows; proof there's appetite for richer terminal book rendering.

**Pattern across all of them:** narrow centered text column, TOC as a jump menu, single-key chapter hops, progress persisted automatically, vim keys. None of this is novel — it's table stakes.

**Our proposal for Reed's traditional mode:**

- Reading column capped at **~66 chars** (classic typographic measure), centered horizontally, user-adjustable with `+/-` like epy. Never render prose full-width on a 200-col terminal.
- Page-based navigation (space / `d`/`u` half-page) as primary, line-scroll secondary — per epy's own design note.
- Progress = `(chapter index, word offset)` per the spec, written on every pause/quit/chapter-change. Resume is silent and automatic like bk's "open most recent".

## 2. Terminal RSVP readers — the word, the ORP, the controls

**Proven by existing tools:**

- **speedread** (Perl, [source](https://github.com/pasky/speedread/blob/master/speedread)) — the reference implementation. Concrete takeaways:
  - ORP via length lookup table: `(0,0,1,1,1,1,2,2,2,2,3,3,3,3)[len]`, clamp to 4 for words >13 chars — i.e. ORP sits roughly in the first third.
  - Renders with `\r\033[K` + left-padding so the ORP char lands on a **fixed visual column** (col 20); ORP char red, rest bold; a guide tick above marks the column.
  - Controls: `[` / `]` = ±10% speed, `space` = pause **and show surrounding context**.
  - Timing: sentence-end ≈ 3× hold, comma/colon ≈ 2×, plus `sqrt(word_len) * k` extra — long words get more time, sub-linearly.
- **tspreed** (POSIX sh, [github.com/n-ivkovic/tspreed](https://github.com/n-ivkovic/tspreed)) — pivot bold + 8-bit color; **focus pointers** with three styles `none | line | point` pointing at the focal column; word-length speed variation; hides the hardware cursor; `p` pause, `i` toggle progress, `q` quit.
- **rsvp-term** (Rust, [crates.io](https://crates.io/crates/rsvp-term)) — existing Rust TUI doing RSVP over EPUB/Markdown; validates the exact ratatui+EPUB combination Reed is building.

**Our proposal — drawing the RSVP focal frame in cells:**

Centered frame, ~40 cells wide (theme-colored box-drawing chars), focal column fixed at ~1/3 from the frame's left edge (ORP index is small, words extend rightward — speedread's col-20 anchor confirms left-of-center is right):

```
────────────╮  ╭────────────────────────
            │  │            <- focus lines + notch gap at focal column
     the qúick                 <- ORP char in theme accent, rest in word color
            │  │
────────────╯  ╰────────────────────────
```

Simplest strong version (and closest to spec's "notch/tick"):

```
────────────┬───────────────────
       extraordinary
────────────┴───────────────────
```

- One `Line` of `Span`s: padding spaces + pre-ORP spans + ORP span (accent color + bold) + post-ORP spans. Padding = `focal_col - orp_index` — same math as speedread, just in cells instead of `\r` hacks.
- Focus lines = plain `─` runs with `┬`/`┴` at the focal column. Toggleable per spec. All four colors (bg, word, ORP accent, line) come from the active theme.
- Hide the cursor (`crossterm::cursor::Hide`) — tspreed does this; a blinking cursor next to a flickering word is poison.
- Pause overlay: dim the frame, show ±1 sentence of context around the current word (speedread's pause-context, which users love), resume rewinds a few words per spec.

**Can ratatui sustain 600+ wpm?** Yes, with margin. 600 wpm = one word per 100 ms = 10 redraws/sec; ratatui apps benchmark at 60 FPS with ~2% CPU ([techbytes benchmark](https://techbytes.app/posts/rust-tui-high-performance-cli-monitoring/)), and the double-buffer diff means a word flip rewrites only the handful of cells that changed ([rendering under the hood](https://ratatui.rs/concepts/rendering/under-the-hood/), [discussion #579](https://github.com/ratatui/ratatui/discussions/579)).

**Our proposal — the event loop:** do **not** run a fixed tick. Loop on `crossterm::event::poll(time_until_next_word)`: input arrives → handle it; timeout fires → advance word, draw once. Per-word hold times *are* the schedule. This gives zero idle CPU, no frame jitter, and per-class punctuation pauses fall out naturally (each word carries its own precomputed duration). The async tick-rate patterns in the ratatui docs ([event handling](https://ratatui.rs/concepts/event-handling/)) exist for apps with animations; Reed's RSVP screen is a timer, not an animation.

## 3. Cover images — protocol strategy

**Proven by existing tools:** `ratatui-image` ([github.com/ratatui/ratatui-image](https://github.com/ratatui/ratatui-image), [docs.rs](https://docs.rs/ratatui-image/latest/ratatui_image/)) handles the whole problem:

- `Picker` detects the protocol: env-var guess → terminal control-sequence query (font size in pixels, protocol caps) → fallback.
- Quality ladder: **Kitty protocol** (kitty, Ghostty, WezTerm, Konsole) → **iTerm2 protocol** (iTerm2, WezTerm, Rio) → **Sixel** (foot, xterm, mlterm) → **halfblocks** (unicode `▀` with fg/bg colors, 4:8 pixel ratio, works in *every* terminal incl. Alacritty).
- Known sharp edges: image resize/encode can block — offload via `ThreadProtocol`; sixel on the last terminal row causes scroll ([issue #57](https://github.com/ratatui/ratatui-image)); tmux and some terminals (Warp, Contour) are flaky.

**Our proposal:**

1. Use `Picker::from_query_stdio()` once at startup; never hand-roll protocol detection.
2. Fallback chain: **kitty/iterm2/sixel via ratatui-image → halfblocks via ratatui-image → no-image "theme cover"** — a styled cell card (theme bg, title + author in theme colors, box border). The last tier is ours: a library grid must look intentional even where halfblocks look muddy, and it costs ~20 lines.
3. Covers only in the **library screen**. The reading surface stays text-only — graphics protocols + per-frame redraw during RSVP is asking for tearing for zero reading value.
4. Decode covers (`rbook` `manifest().cover_image().read_bytes()` → `image` crate) on a background thread at import time; cache resized thumbnails.

## 4. EPUB parsing + chapter rendering with styles

**Proven by existing tools:**

- **rbook** ([docs.rs/rbook](https://docs.rs/rbook/latest/rbook/), v0.7.x, Apache-2.0): `Epub::open(path)`, spine iteration via `epub.reader()` / `read_next()` yielding chapter XHTML, `epub.metadata().title()`, TOC with EPUB2 guides + EPUB3 landmarks, `manifest().cover_image()`. Lazy loading, EPUB 2+3. Prefer it over the older `epub` crate ([lib.rs/crates/epub](https://lib.rs/crates/epub)) — richer TOC/cover API.
- **html2text** ([github.com/jugglerchris/rust-html2text](https://github.com/jugglerchris/rust-html2text)): `from_read_rich()` yields text spans tagged with `RichAnnotation` — `Emphasis`, `Strong`, `Code`, `Link`, `Preformat` — built for mapping to terminal styles. Caveat: the `RichAnnotation` enum has **no heading variant** ([enum docs](https://www.michaelfbryan.com/mdbook-epub/html2text/render/text_renderer/enum.RichAnnotation.html)); headings come through as markdown-ish text, so "render `<h2>` in accent color, bold, with blank lines around it" is not directly expressible.

**Our proposal — one extraction pass, two consumers:** parse each chapter's XHTML ourselves (small walker over `quick-xml` or `scraper`) into a block model:

```rust
enum Block { Heading { level: u8, text: String }, Paragraph(Vec<InlineSpan>) }
struct InlineSpan { text: String, bold: bool, italic: bool }
```

- **Traditional mode** maps this to ratatui directly: `Heading` → theme accent + bold + `Modifier::ITALIC`-free, blank line above/below, optional `▌` gutter mark for h1; `InlineSpan` → `Modifier::BOLD` / `Modifier::ITALIC` (bk proves terminals handle italics fine; it even ships an italics test ([bk README](https://github.com/aeosynth/bk))).
- **RSVP engine** flattens the same blocks into the word stream with paragraph-break and chapter-break markers — exactly the pause classes the spec defines. One parser, no drift between what you see in traditional mode and what RSVP plays.
- We only need EPUB body text: p, h1–h6, em/i, strong/b, br, blockquote. A walker over that subset is small; html2text + a heading post-pass is the fallback if the walker turns into a swamp.

## 5. Keybindings — the premium-feel scheme

**Proven by existing tools:** vim keys are the lingua franca of good TUIs (bk, epy, Bookokrat all use them); focus must never be ambiguous and users should be able to guess what `j/k/h/l` do ([Linear TUI writeup](https://medium.com/@roeyazroel/i-built-a-linear-tui-in-go-so-i-could-stay-in-the-terminal-f0ffa468abb8)); `[`/`]` for ±10% speed is established by speedread; in-app keybind help (bk's F1) beats documentation.

**Our proposal:**

| Context | Key | Action |
|---|---|---|
| everywhere | `?` | help overlay (every binding, grouped) |
| everywhere | `q` / `Esc` | back / quit (Esc never quits the app from reading — it pauses) |
| library | `j/k` / arrows | move selection |
| library | `Enter` | resume book at saved position |
| library | `t` | jump into TOC of selected book |
| RSVP | `Space` | pause / resume (resume rewinds a few words) |
| RSVP | `[` / `]` | wpm −/+ 10% (live, shown briefly as a toast) |
| RSVP | `h` / `l` | back / forward one sentence (while paused) |
| RSVP | `H` / `L` | previous / next chapter |
| RSVP | `f` | toggle focus lines |
| both modes | `Tab` | switch RSVP ⟷ traditional at the same word offset |
| traditional | `Space`/`d`/`u` | page / half-page down/up |
| traditional | `g` / `G` | chapter start / end (epy convention) |
| settings | `c` | cycle theme live on the reading surface |

Principles: every reading-surface action is **single-key, no chords**; speed/theme changes apply live with no menu round-trip; `Tab` mode-switch preserving position is the signature move no existing tool has.

## 6. The five decisions that decide whether it feels great

1. **Event-driven timing, not tick-driven** — words flip exactly on their hold deadline, input is handled instantly mid-hold. Jitterless 600+ wpm is an architecture choice, not a perf fight.
2. **Fixed focal column + stable frame** — the frame, focus lines, and notch never move; only the word's cells change between flips (ratatui's diff guarantees the terminal only receives those cells). Any frame wobble at speed reads as "broken".
3. **One block model feeding both modes** + `Tab` to switch between them at the same word — the contract between RSVP and traditional mode lives in code, not vibes.
4. **Narrow centered measure (~66 chars) in traditional mode** — full-width prose is the #1 tell of a lazy TUI.
5. **Graceful cover degradation** — kitty/sixel where available, halfblocks elsewhere, designed text-card always. The library screen must look deliberate on a bare Linux console.

## Open risks

- `ratatui-image` inside **tmux** / odd terminals (Warp, Contour) is unreliable — the text-card tier must be genuinely good, not an apology.
- Terminal **italics** support varies by terminal+font; detect-or-degrade (underline or color as fallback) like bk's italics check.
- `rbook` is pre-1.0 (0.7.x) — API churn possible; isolate it behind Reed's own chapter/block types (which decision 3 forces anyway).
- Custom XHTML walker scope creep — if real-world EPUBs (nested divs, CSS-only styling) blow it up, fall back to html2text rich mode and accept weaker headings.

## Source index

- bk — https://github.com/aeosynth/bk
- epy — https://github.com/wustho/epy · epr — https://github.com/wustho/epr
- Bookokrat — https://github.com/bugzmanov/bookokrat
- speedread (ORP table, timing, pause-context) — https://github.com/pasky/speedread/blob/master/speedread
- tspreed (focus pointers, pivot styling) — https://github.com/n-ivkovic/tspreed
- rsvp-term — https://crates.io/crates/rsvp-term
- ratatui-image — https://github.com/ratatui/ratatui-image · https://docs.rs/ratatui-image/latest/ratatui_image/
- ratatui rendering/diffing — https://ratatui.rs/concepts/rendering/under-the-hood/ · https://github.com/ratatui/ratatui/discussions/579
- ratatui event handling — https://ratatui.rs/concepts/event-handling/
- ratatui perf datapoint (60 FPS ≈ 2% CPU) — https://techbytes.app/posts/rust-tui-high-performance-cli-monitoring/
- rbook — https://docs.rs/rbook/latest/rbook/
- html2text — https://github.com/jugglerchris/rust-html2text · RichAnnotation — https://www.michaelfbryan.com/mdbook-epub/html2text/render/text_renderer/enum.RichAnnotation.html
- TUI keyboard UX — https://medium.com/@roeyazroel/i-built-a-linear-tui-in-go-so-i-could-stay-in-the-terminal-f0ffa468abb8
