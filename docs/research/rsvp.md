# RSVP Research — algorithms, timing, comprehension

Source-backed reference for Reed's engine. Every claim carries a URL. Tags: **[research]** = peer-reviewed literature; **[convention]** = what shipping open-source implementations actually do (verified by reading their source).

Implementations whose source was read directly:

- `speedread` (Perl CLI) — https://github.com/pasky/speedread (code: https://raw.githubusercontent.com/pasky/speedread/master/speedread)
- `squirt` (JS bookmarklet) — https://github.com/cameron/squirt (code: https://raw.githubusercontent.com/cameron/squirt/master/squirt.js)
- `OpenSpritz` (JS bookmarklet) — https://github.com/elicwhite/OpenSpritz (code: `spritz.js`, `style.css`)
- `GlanceReader` (Android/Java) — https://github.com/OnlyInAmerica/GlanceReader (code: `lib/.../Spritzer.java`)
- `spray.el` (Emacs) — https://github.com/emacsmirror/spray (code: `spray.el`)
- `Reedy` (Chrome ext, the most sophisticated open engine) — https://github.com/olegcherr/Reedy-for-Chrome (code: `js/content/Parser.js`, `js/content/Sequencer.js`)

## a. ORP position vs word length

**[research]** Readers' preferred fixation lands between the beginning and middle of a word (Optimal Viewing Position), drifting left of center as words get longer. Spritz's ORP is a productized OVP: "the longer the word, the farther to the left of center" (https://theconversation.com/spritz-and-other-speed-reading-apps-prose-and-cons-24467, https://www.sciencedirect.com/science/article/abs/pii/S0747563214007663).

**[convention]** The canonical Spritz-style table (0-based index of the ORP character):

| word length | ORP index (0-based) |
|---|---|
| 1 | 0 |
| 2–5 | 1 |
| 6–9 | 2 |
| 10–13 | 3 |
| 14+ | 4 |

Two independent implementations use exactly this:

- `speedread`: `return 4 if (length($word) > 13); return (0,0,1,1,1,1,2,2,2,2,3,3,3,3)[length($word)];` (https://github.com/pasky/speedread)
- `spray.el` (1-based, same table): `(cl-case len ((1) 1) ((2 3 4 5) 2) ((6 7 8 9) 3) ((10 11 12 13) 4) (t 5))` (https://github.com/emacsmirror/spray)
- Spritz's own patent family confirms the tail: words of 14–20 chars are displayed with their **fifth character** at the focal column (https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/9483109).

Variants seen in the wild (useful range for Reed's ORP bias slider):

- `squirt`: strips trailing punctuation first, then `len<=1 → 0; len 2–3 → 1; else floor(len/2)-1` — i.e. closer to true center, later than Spritz for long words (https://github.com/cameron/squirt).
- `GlanceReader`: fixed focal column at char index 3 (`CHARS_LEFT_OF_PIVOT = 3`); words ≤6 chars centered (`halfPoint = len/2`), words >6 pinned at index 3 (https://github.com/OnlyInAmerica/GlanceReader).
- `Reedy`'s "focus mode" shifts the point "closer to the beginning of a word" as a user option (https://github.com/olegcherr/Reedy-for-Chrome) — precedent for making ORP placement user-adjustable, as Reed's spec wants.

**Takeaway for Reed**: ship the Spritz table as default; the bias slider interpolates between squirt-style (center-weighted, `floor(len/2)-1`) and an early-weighted clamp (min(index, 2)).

## b. Per-word display duration

Base everywhere: `interval_ms = 60000 / wpm`. Modifiers per implementation, all **[convention]**:

**speedread** (https://github.com/pasky/speedread) — multiplicative, in units of base interval:

```
time = 0.9 + 0.04 * sqrt(len)        # base + word-length term
× 2.0  if word ends with , or ;
× 3.0  if word ends with sentence punctuation (.)
× 1.2  if token contains a space (multi-word chunk)
then time *= 60 / wpm
```

**squirt** (https://github.com/cameron/squirt) — multiplier table:

```
waitAfterShortWord = 1.2
waitAfterComma     = 2
waitAfterPeriod    = 3
waitAfterParagraph = 3.5
waitAfterLongWord  = 1.5   # words > 11 chars
"Mr." / "Mrs." / "Ms."  → 1   (abbreviations do NOT trigger sentence pause)
```

**spray.el** (https://github.com/emacsmirror/spray) — additive extra ticks of base interval:

```
+1 if len > 9
+3 at paragraph break (newline followed by whitespace/newline)
+3 after . ! ? ;
+1 after , : —
```

**GlanceReader** (https://github.com/OnlyInAmerica/GlanceReader) — coarse: `×3` if `len >= 6` or word contains any of `, : ; . ? ! "`; plus 3 extra base intervals slept after sentence-ending punctuation.

**Reedy** (https://github.com/olegcherr/Reedy-for-Chrome, `Parser.js`) — a "complexity" multiplier on the base interval ("smart slowing"):

```
plain word:  1.0
             +0.5 if len < 4 or len > 7
             +0.5 more if len > 10
compound token: +1.1 if sentence-end punctuation, OR multiple sub-words,
                OR all-digits, OR hyphenated
                +0.3 if length outside 4–7; +0.4 if 10–14 chars
```

Note Reedy also slows *very short* words (<4 chars) slightly — function words flashing too fast is a real complaint.

**Numbers**: only Reedy handles them explicitly (`isDigits → +1.1` complexity; phone numbers and URLs are kept as single slow tokens). No other OSS reader differentiates digits.

**Consensus to implement**: comma-class ≈ ×2, sentence-end ≈ ×3, paragraph ≈ ×3.5, long-word (>~10 chars) ≈ ×1.3–1.5, mild slow-down for digits. Matches Reed's spec of per-class multipliers; defaults above are the field's center of gravity.

## c. Start/resume behavior

- **Ramp-up acceleration** **[convention]** — `Reedy` starts at 40–50% of target WPM (`startWpm = targetWpm − targetWpm*0.5` first launch, `−0.6` after) and accelerates per word: `wpm += 50 / (1 + ACCEL_CURVE * sinFactor(wpm, startWpm, targetWpm))` with `ACCEL_CURVE = 3` — a sinusoid-damped ease-in to target (https://github.com/olegcherr/Reedy-for-Chrome, `Sequencer.js`). `spray.el` does a simpler linear ramp: first `spray-ramp` words get a decreasing extra delay (N, N−1, … 0 ticks) (https://github.com/emacsmirror/spray).
- **Rewind on resume** **[convention]** — two strategies in the wild:
  - Fixed word count: `GlanceReader` rewinds N words on un-pause (`mCurWordIdx -= numWords`, clamped to 0) (https://github.com/OnlyInAmerica/GlanceReader).
  - Sentence-boundary: `squirt` rewinds a time-based number of words, then keeps backtracking to the start of the current sentence (scans back for a word containing `.`) (https://github.com/cameron/squirt).
  - `speedread` instead prints the last two source lines as context while paused (https://github.com/pasky/speedread) — a TUI-friendly mitigation Reed's TUI could copy.
- **Countdown before start** — NO solid open-source precedent found; commercial apps do 3-2-1 countdowns but I found no source documenting it. The sourced alternative is the ramp-up above, which solves the same problem better (no dead time).
- **[research]** rationale for ramp/rewind: RSVP removes regressions (re-reading), which is a documented cause of comprehension loss (https://journals.sagepub.com/doi/10.1177/1529100615623267) — giving back a few words of context on every resume is the cheap repair.

## d. Edge cases

- **Very long words** **[convention]**:
  - `GlanceReader`: `mMaxWordLength = 13`; longer words split preferentially at an existing hyphen/period, else at `round(len/2)`, else hard cut at `maxWordLength − 1` (https://github.com/OnlyInAmerica/GlanceReader).
  - `Reedy`: split if `len > 13`, or `len > 9` and the word contains `-`, `_`, or `/` (split at the separator, priority dash > slash > underscore); separator-less words split into ~8-char segments: `parts = ceil(len/8); charCount = ceil(len/parts)` (https://github.com/olegcherr/Reedy-for-Chrome).
  - Spritz patent: hyphenate >13 chars; alternatively show 14–20-char words whole with 5th char at focal point (https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/9483109).
  - `OpenSpritz`'s lazy variant: don't split, just show long words (>8 chars) and comma-words multiple times (array duplication) (https://github.com/elicwhite/OpenSpritz).
- **Numbers / URLs / phones** **[convention]** — Reedy keeps them atomic (regex-recognized entities) and applies the +1.1 digit complexity (https://github.com/olegcherr/Reedy-for-Chrome). For an EPUB-only reader, URL handling is mostly irrelevant; digit slow-down is the part worth keeping.
- **Em-dash** **[convention]** — Reedy maps `—` to the same character class as `-` (CHAR_DASH); spray.el gives `—` a +1 delay tick like a comma. Treat em-dash as comma-class pause.
- **Quotes** **[convention]** — Reedy normalizes Unicode quote variants (« » ‹ › " „) to one CHAR_QUOTE class; squirt strips a trailing quote/punctuation **before** computing ORP so the anchor stays on a letter. Reed should compute ORP on the stripped letter core, never on punctuation.
- **Abbreviations** **[convention]** — squirt whitelists `Mr.` `Mrs.` `Ms.` so they don't trigger the sentence-end ×3 pause (https://github.com/cameron/squirt). Worth a small whitelist (Mr/Mrs/Ms/Dr/St/etc.) in Reed's tokenizer.
- **All-caps words** — no implementation found that special-cases them; no research found either. Gap: decide ourselves (they're typically short — Reedy's short/long length rule already covers most).
- **Chapter titles** — no OSS precedent (all the open readers are article/clipboard-based, not book-based). Reed's spec'd 4s chapter hold with upcoming title shown is our own design; no contradicting evidence found.

## e. Comprehension research

All **[research]**:

- **Hard rate ceilings** (Primativo et al., PLOS ONE 2016, https://pmc.ncbi.nlm.nih.gov/articles/PMC4835101/): bare word *decoding* tops out ~1,200 wpm; with forward/backward masks (which is what consecutive RSVP words are to each other) the limit drops to ~600 wpm; requiring eye movements costs ~250 wpm more, landing normal functional reading at ~300 wpm. Doubling memory load from 6 to 12 words per trial halves the sustainable rate — comprehension is memory-bound, not vision-bound.
- **Spritz specifically** (Benedetto et al. 2015, Computers in Human Behavior, https://www.sciencedirect.com/science/article/abs/pii/S0747563214007663): vs traditional reading, RSVP impaired *literal* comprehension (inferential survived), increased perceived task load, and roughly halved blink rate → more visual fatigue. Comprehension impairment appears above ~250 wpm. (Disputed in detail by "Not so fast: a reply", https://www.sciencedirect.com/science/article/abs/pii/S0747563216308755 — treat the exact 250 figure as soft, the direction as solid.)
- **The definitive review** (Rayner, Schotter, Masson, Potter & Treiman 2016, *Psychological Science in the Public Interest*, https://journals.sagepub.com/doi/10.1177/1529100615623267): at normal speeds RSVP comprehension equals normal reading; "overclocked" RSVP trades comprehension and memory for speed, mainly because RSVP removes regressions (~10–15% of normal saccades) and parafoveal preview. There is no free speed.
- **Practical WPM guidance**: 300–400 wpm holds ~80–90% comprehension; degradation steepens past ~500–600 wpm, especially for complex text (https://speedtextlab.com/blog/science-behind-speed-reading, secondary source summarizing the above). Reed defaults: start users ~300, treat 600+ as "skimming mode", never market it as lossless.
- **Chunks vs single words**: RSVP with units of 1–3 words yields comprehension roughly equivalent to skimming (Potter, "RSVP: A task, reading aid, and research tool", https://link.springer.com/content/pdf/10.3758/BF03202369.pdf). Multi-word chunks lower the effective presentation rate per fixation and relieve the memory bottleneck — `speedread` already supports chunking with a ×1.2 multiplier per extra word. A future Reed "chunk size" setting is research-defensible; single-word stays the default (ORP only works single-word).
- **UX mitigations with support**: re-entry context on pause (speedread's two context lines), rewind-on-resume (restores regressions), ramp-up (working-memory warm-up), and punctuation pauses (restores the sentence-wrap-up pause readers naturally make — Rayner 2016). All four are in Reed's spec already; keep them.

## f. Focus visuals

All **[convention]**:

- **Spritz commercial design** ("redicle"): word inside a horizontal frame of two guide lines, ORP letter red, word horizontally shifted so the ORP sits at a fixed column marked by a small vertical tick (https://theconversation.com/spritz-and-other-speed-reading-apps-prose-and-cons-24467; figure: https://www.researchgate.net/figure/Spritz-display-The-Optimal-Recognition-Point-ORP-is-highlighted-in-red-For_fig1_279084843).
- **OpenSpritz** replicates it in CSS: `#guide_top` / `#guide_bottom` lines in `#DDDDDD`, a `#notch` element marking the focal column, pivot letter `.spritz_pivot { color: #DE0000 }`, body text `#333333` (https://github.com/elicwhite/OpenSpritz, `style.css`). Layout: word split into start/pivot/end spans, positioned so pivot is at the fixed column.
- **Red ORP on neutral text** is the universal choice (Spritz, OpenSpritz, squirt, Reedy). Reed's themeable ORP accent generalizes this; keep high contrast between accent and word color.
- **TUI-relevant trick**: `GlanceReader` implements ORP alignment by *padding with spaces* so the pivot always lands at fixed character column `CHARS_LEFT_OF_PIVOT = 3` (https://github.com/OnlyInAmerica/GlanceReader) — in a monospace terminal that's the whole positioning algorithm: `pad_left = focal_col − orp_index`. With the Spritz table (max index 4), a focal column ≥ max_orp_index covers every word; Glance's fixed column of 3 fails for index-4 words, so Reed's TUI should use ≥ 4.
- `speedread` proves the minimal terminal version works: ORP-aligned column with the ORP character highlighted, context lines shown on pause (https://github.com/pasky/speedread).

## Not found / thin ice

- No source for a 3-2-1 countdown in any open implementation (commercial-app folklore only).
- No special handling of all-caps words anywhere.
- No book-grade conventions (chapter pauses, title cards) in OSS RSVP readers — Reed is on its own there.
- Benedetto's exact "250 wpm" comprehension threshold is contested; the 500–600 wpm degradation zone has stronger support.
