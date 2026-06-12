# Reed — Product Spec

RSVP (Rapid Serial Visual Presentation) speed-reading app. One word at a time, fixed focal point, user-tuned rhythm. EPUB only. **Personal use only. Local only — no accounts, no network, no sync, ever.**

Two frontends, one spec: `mobile/` (Flutter, Android) and `tui/` (Rust + ratatui). Everything below applies to both unless marked; this document is the behavioral contract between them — engine behavior (ORP rules, pause model, timing) must match across frontends. Research backing the numbers: [`../research/rsvp.md`](../research/rsvp.md).

## Product pillars

1. **UX above everything, UI right behind it.** Every surface gets real design work — all UI work goes through `/atelier`, on the app and (as far as a terminal allows) on the TUI. Dark-themed first.
2. **The two modes are one experience.** Traditional reading and RSVP are the same book at the same position, one gesture apart.
3. **Strictly one word at a time.** No chunking. The ORP logic stays exact.

## Core reading engine

- **WPM control** — user sets base words-per-minute; per-word display time derives from it. Default 300 WPM (comprehension holds ~80–90% at 300–400; ~600+ is skimming territory).
- **ORP (Optimal Recognition Point)** — computed on the word's stripped letter core (leading/trailing punctuation removed first). Default position table (0-based index by core length): `1→0, 2–5→1, 6–9→2, 10–13→3, 14+→4` — the settled convention (speedread, spray.el, Spritz patent). **Customizable**: a bias slider interpolates from this table toward center-weighted. The ORP letter renders in the theme accent; the word is positioned so the ORP letter sits at the fixed focal column.
- **Punctuation pauses, per-class** — extra hold after a word, each multiplier independently customizable. Defaults (convention across implementations): comma/semicolon/colon ×2, sentence end (`.` `!` `?`) ×3, paragraph break ×3.5, long word (>10 chars) ×1.4, all-digit token ×1.4.
- **Long words** — 14+ char cores split into segments (prefer hyphen points, else ~8-char pieces), each segment shown in sequence.
- **Chapter break** — 4s hold between chapters by default, customizable. Shows the upcoming chapter title during the hold (title card, themed).
- **Focus lines** — horizontal guides above and below the word slot with a notch marking the focal column. Toggleable.
- **Pause / Continue** — instant pause, tap (mobile) / Space (TUI). Pausing shows surrounding context. **Resume = rewind to sentence start** (research-backed: RSVP's comprehension loss comes from losing regressions) plus **ramp-up**: restart at ~50% of target WPM, ease back to full over a few words. Both behaviors customizable.

## The mode loop (fully bidirectional)

- In the traditional reader: tap/long-press any word (mobile) / select position (TUI) → RSVP starts from exactly that word.
- Pausing RSVP: one action drops you back into the traditional reader, scrolled to the current word, highlighted.
- `Tab` (TUI) / gesture (mobile) flips modes at the same word offset, both directions, always.

## Traditional reader (secondary mode)

Purpose: locate yourself in the book, read normally when you want to, launch RSVP from any word.

- Native rendering (no webview), scroll-based, with **adjustable text width** and **adjustable font size**. Font family customization is **mobile-only** (TUI inherits the terminal font).
- Headings, emphasis, and chapter titles render beautifully — typography is a feature.
- Quick navigation: chapter list always one action away; TUI uses vim-style keys.
- TUI reading column: centered, ~66-char default measure, width-adjustable.

## Library

- **Mobile**: app opens on the library — imported EPUBs as a cover grid (covers extracted once at import), reading progress visible per book.
- **TUI**: no covers, no terminal graphics. User configures a books directory path; Reed scans it and renders a clean styled list (title, author, progress). The list IS the library.
- **Resume everywhere**: per-book position (chapter + word offset) persisted locally; opening a book continues where you stopped.
- **Light stats**, per book: % complete, time read, average WPM, words read. Quiet — on the book card and a small stats view. No streaks, no goals, no gamification.

## Customization

- **Font** — family + size on mobile; size/width only on TUI.
- **Themes** — lots of in-house themes with cool names (each defines background, word color, ORP accent, focus-line color). Dark-first. Theme names are part of the product personality — cold, one-word, Reed-flavored. Same theme list in both frontends.
- All engine knobs above (WPM, ORP bias, pause multipliers, chapter hold, rewind/ramp behavior, focus lines) live in settings.

## Content

- **EPUB only** — parse spine + chapters once at import into Reed's own block/token model; that one model feeds both the RSVP token stream and the traditional reader (this is what makes tap-word→token exact). No PDF, no web articles, no TXT.

## Out of scope

- iOS, cloud anything, accounts, TTS, other formats, social anything, multi-word chunking.
