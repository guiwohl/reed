# Flutter EPUB Ecosystem — Research & Recommended Architecture

Researched 2026-06-12. Every claim sourced; facts and recommendation kept separate.

## TL;DR recommendation

**Parse once into our own model.** Use `epub_pro` to parse EPUB (spine, chapters, cover), immediately convert each chapter's XHTML into a Reed-owned block/token model, and build **both** the RSVP engine and the traditional reader on top of that single model. Render the traditional reader with **native Flutter widgets** (`Text.rich` per block inside a `scrollable_positioned_list`), not a webview and not flutter_html. Persist with **drift**. Tap-to-token mapping falls out of the architecture for free (details below).

---

## 1. Package survey (facts)

### Parsers (pure Dart, no UI)

| Package | Version | Last published | Signals | Notes |
|---|---|---|---|---|
| [epubx](https://pub.dev/packages/epubx) | 4.0.0 | ~2 years ago (≈2024) | 74 likes, 130 pts, 4.6k weekly DL | Fork of dart-epub. Parses metadata, **cover image**, chapters, HTML/CSS/images/fonts. Effectively dormant. |
| [epub_pro](https://pub.dev/packages/epub_pro) | 5.6.0 | ~9 months ago (≈Sep 2025) | smaller but active | The maintained continuation of the dart-epub → epubx → epub_plus lineage ("the other forks are unmaintained"). Adds lazy ZIP loading / on-demand decompression (claimed 1.89x faster), **NCX↔spine reconciliation** (orphaned spine items become subchapters), CFI support, long-chapter splitting. Same general API shape as epubx. |

### Renderers / reader widgets

| Package | Version | Last published | Verdict (fact-based) |
|---|---|---|---|
| [epub_view](https://pub.dev/packages/epub_view) | 3.2.0 | ~2 years ago | Native-widget viewer built on epubx + flutter_html + scrollable_positioned_list. 161 likes but **stale**; pinned to old epubx/flutter_html. |
| [flutter_html](https://pub.dev/packages/flutter_html) | 3.0.0 | ~15 months ago (3.0.0 stable Mar 2025 after years of beta) | 2.15k likes. Renders HTML→widgets. No word-level tap API (only `onLinkTap`-style callbacks). Slow release cadence. |
| [flutter_widget_from_html](https://pub.dev/packages/flutter_widget_from_html) | 0.17.2 | ~2 months ago | 1.1k likes, actively maintained, 70+ tags, good CSS support. Still no word-level tap API. |
| [flutter_epub_viewer](https://pub.dev/packages/flutter_epub_viewer) | 1.2.8 | ~4 months ago | epub.js inside flutter_inappwebview. CFI progress, themes via CSS, font size, tap callbacks **with coordinates** (not word identity). Android/iOS. Active. |
| [vocsy_epub_viewer](https://pub.dev/packages/vocsy_epub_viewer) | 3.0.0 | ~21 months ago | Wraps native FolioReader; launches a **full-screen native activity**, barely customizable, can't be embedded in our UI. Disqualifying for Reed's UI bar. |
| [cosmos_epub](https://pub.dev/packages/cosmos_epub) | 1.0.0+1 | ~49 days ago | Opinionated full reader UI (page curl, highlights, own isar_community persistence). Built on epubx. Brings its own UX and its own DB — fights our design system. |

### How serious open-source readers do it (facts)

- [anx-reader](https://github.com/Anxcye/anx-reader) (popular Flutter reader): Flutter shell + **[foliate-js](https://github.com/johnfactotum/foliate-js) running in a WebView** for all rendering/pagination/CFI ([architecture writeup](https://deepwiki.com/Anxcye/anx-reader/3.3-javascript-rendering-engine-(foliate-js))). Maximum format fidelity, at the cost of a JS bridge for every interaction.
- epub_view-style readers (pure Flutter) parse with epubx and render chapters with flutter_html in a positioned scroll list.

The split is real: WebView readers buy CSS fidelity and pagination from epub.js/foliate-js; native readers buy control and pay for it by ignoring most publisher CSS.

## 2. Parsing + covers — can one package feed both consumers? (answer to 3a)

**Fact:** epubx/epub_pro give you the spine, per-chapter XHTML strings, and the cover image bytes (`CoverImage` / cover-image manifest item). That's everything both consumers need, but the XHTML is raw — the RSVP tokenizer can't eat it and a native renderer needs it structured.

**Recommendation:** parse once with **epub_pro ^5.6.0** at import time into a Reed-owned model; neither the RSVP engine nor the reader ever touches epub_pro types again:

```
Book      { id, title, author, coverPath, chapters[] }
Chapter   { title, blocks[], tokenStart }            // tokenStart = global token offset
Block     { kind: h1|h2|h3|para|quote|image, tokens[], tokenStart, text }
Token     { word, charStart, charEnd }               // char range within block.text
```

- XHTML → blocks via `package:html` (lenient HTML5 parser — **not** strict XML; real EPUB content is malformed often enough that strict parsing dies).
- The flat token stream (`chapters.flatMap(blocks).flatMap(tokens)`) is the RSVP input; the block list is the reader's render input. **Same tokens, by construction.** This is the whole trick.
- Cover: epub_pro exposes the cover image; decode/resize once at import (e.g. 600px-wide WebP via `package:image`, which epubx-lineage already depends on) and store the file path. Never re-open the ZIP for the library grid.
- Persist the parsed model (see §5) so import cost is paid once; keep the original .epub in app storage as the source of truth for re-parsing after model migrations.

Why epub_pro over epubx: it's the same API lineage but maintained (2025 vs 2023), and its NCX/spine reconciliation directly addresses the most common real-world EPUB defect (§6). Fallback risk is low — if epub_pro dies, epubx 4.0.0 is API-compatible enough to swap.

## 3. Traditional reader: webview vs native widgets (answer to 3b)

| Concern | WebView (epub.js / foliate-js, e.g. flutter_epub_viewer) | Native widgets (our own Text.rich; or flutter_html) |
|---|---|---|
| Custom fonts / size / measure width | CSS injection; fights publisher CSS; font files must be served into the webview | Direct `TextStyle` + padding. Trivial, instant, animatable |
| Dark theming | CSS filter/override hacks; images/edge cases leak white flashes on chapter load (well-known epub.js issue class) | Our theme system natively; dark-first by default |
| **Tap word → RSVP position** | Tap gives coordinates or a CFI; mapping CFI→our token index means re-implementing tokenization inside JS or fuzzy-matching text across the bridge. Fragile, async | Exact, synchronous, index-based (§4). This is the decisive row |
| Pagination | Free and excellent (epub.js/foliate paginate per CSS columns) | Scroll is trivial; true pagination is real work (text measuring + page breaking) |
| Publisher CSS fidelity | High | We deliberately discard most CSS and impose Reed typography |
| Perf / app weight | Whole browser engine, JS bridge latency | Light; pure widgets |

**Recommendation:** native, hand-rolled rendering — not flutter_html either:

- We already own a structured block model; rendering it is a `ListView`-of-`Text.rich` mapping (headings/paragraphs/quotes/images with Reed typography). flutter_html/flutter_widget_from_html would re-parse HTML at render time, give us no word-tap API, and weaken the token↔layout link.
- **Scroll, not pagination** for v1. The reader's job in Reed is *locating a position to start RSVP from*, not long-form page-flipping. Use [scrollable_positioned_list](https://pub.dev/packages/scrollable_positioned_list) (Google-maintained, same widget epub_view uses) for jump-to-block, restore-position, and chapter navigation; chapter list is just the parsed spine titles → `scrollTo(blockIndex)`.
- Text width = horizontal padding setting; font size = `TextStyle` scale; both are plain state, no CSS warfare.
- Cost we accept: complex fixed layouts, tables, and exotic publisher CSS render plainly. For prose books (Reed's actual use) that's a feature.

If true page-curl pagination ever becomes a requirement, the fallback is the anx-reader route (foliate-js in a webview) — but then tap-to-token becomes the hard problem again. Don't drift there casually.

## 4. Tap-on-word → token index (answer to 3c)

Mechanism (all native Flutter API, no packages):

1. Each `Block` renders as one `Text.rich` whose plain text equals `block.text`, wrapped in a `GestureDetector(onTapUp:)`.
2. On tap: get the block's `RenderParagraph` (via a `GlobalKey` or by hit-testing), call `getPositionForOffset(localPosition)` → `TextPosition.offset` = character offset into `block.text`. ([TextPainter.getPositionForOffset](https://api.flutter.dev/flutter/painting/TextPainter/getPositionForOffset.html); same API on RenderParagraph.)
3. Binary-search the block's `tokens[]` by `(charStart, charEnd)` → local token index.
4. Global RSVP index = `block.tokenStart + localIndex`. Start RSVP there.

Why this is reliable here:
- The rendered string and the tokenized string are the **same string** (the block's `text`), so there is no fuzzy alignment step anywhere. This is the payoff of parse-once-into-own-model.
- The known `getPositionForOffset` bugs are web-specific ([#44121](https://github.com/flutter/flutter/issues/44121), [#71176](https://github.com/flutter/flutter/issues/71176)); Reed is Android-only, where it's solid.
- Alternative (also fine): one `TextSpan` per token with a `TapGestureRecognizer` carrying the token index. Simpler code, exact by definition, but allocates a recognizer per word — acceptable with a lazy list, still I'd start with the single-span + `getPositionForOffset` version and only fall back if span styling needs diverge.
- Niceety: `getWordBoundary` can highlight the tapped word briefly before the RSVP transition.

With a webview renderer none of this exists: you'd get a CFI or pixel coords and have to rebuild this mapping across a JS bridge. This requirement alone justifies the native renderer.

## 5. Persistence (answer to 3d)

Facts, mid-2026:
- [drift](https://pub.dev/packages/drift) 2.34.0, published **2 days ago**, 2.4k likes — by far the most actively maintained option (typed SQL on sqlite3, reactive streams, migrations).
- [isar](https://github.com/isar/isar/discussions/1604): original abandoned (and its old NDK config breaks Android's 16KB-page-size requirement); only the [isar_community](https://pub.dev/packages/isar_community) fork limps along with v3 bugfixes.
- [hive](https://pub.dev/packages/hive_flutter/versions): original unmaintained since ~2021; community continuation is [hive_ce](https://pub.dev/packages/hive_ce) (active, Jan 2026).
- sqflite: maintained, but raw SQL strings + hand-rolled mapping.

**Recommendation: drift.** Reed's data is small and relational by nature: `books` (id, title, author, coverPath, epubPath, importedAt), `chapters`/parsed-model cache (or a JSON blob per book — fine at this scale), `progress` (bookId, chapterIndex, tokenIndex/word offset, updatedAt), plus reactive streams that make the library grid update for free. Compile-time-checked queries and first-class migrations matter more than isar-class speed for a few hundred rows. hive_ce would also work (it's a key-value store and the model fits), but drift's maintenance posture and typed migrations make it the boring, durable choice for a solo project. Avoid isar in any form.

## 6. EPUB quirks an implementer must know (answer to 3e)

- **Malformed XHTML is normal.** Parse content documents with `package:html` (lenient), never strict XML. Strict parsers die on unescaped `&`, unclosed tags, bogus entities.
- **Encoding lies.** Spec says UTF-8/UTF-16, but files ship with wrong/missing declarations and stray Latin-1 bytes. Decode with `allowMalformed: true` and normalize; also strip BOMs.
- **Spine ≠ TOC.** The NCX/nav TOC routinely omits spine items (splits, prefaces) and points mid-file via `file.xhtml#anchor` fragments — one spine file can hold several "chapters", and one chapter can span files. epub_pro's spine/NCX reconciliation handles the common cases; still treat the **spine as the reading order of record** and the TOC as labels onto it.
- **EPUB2 vs EPUB3 covers.** EPUB2: `<meta name="cover" content="id"/>` pointing at a manifest item (sometimes an XHTML page, not an image). EPUB3: manifest item with `properties="cover-image"`. Some books have neither → fall back to first image in the first spine doc, then to a generated placeholder tile.
- **Tokenizer hygiene:** strip soft hyphens (U+00AD), collapse `&nbsp;`/whitespace runs, normalize curly quotes/dashes only if the ORP algorithm needs it, and drop zero-width characters — all of these otherwise become visible "words" or corrupt ORP positioning.
- **Footnotes/noterefs:** EPUB3 marks them `epub:type="noteref"`; EPUB2 ones are plain `<a href="#fnX">`. In the token stream they're pure noise — strip footnote anchors and the footnote bodies (commonly at file end or in `epub:type="footnote"` asides), or RSVP will read "1" mid-sentence.
- **Inline images:** `src` is relative to the *content document's* path inside the ZIP (which is itself relative to the OPF base). Resolve carefully; extract referenced images at import if the reader will show them. SVG covers exist.
- **CSS junk:** publisher CSS includes absolute positioning, white backgrounds, custom fonts. Native rendering means we ignore it wholesale — keep only semantic tags (h1–h6, p, blockquote, em/strong, img) and discard the rest deliberately.
- **DRM:** Adobe-DRM'd EPUBs are encrypted ZIP entries; detect `META-INF/encryption.xml` and reject with a clear message instead of a parse crash.
- **Calibre/scanner artifacts:** empty paragraphs as spacing, `<br/><br/>` instead of paragraphs, chapters that are one giant `<p>`. Block-builder should split on `<br/><br/>` and drop empty blocks.

## 7. Decision summary

| Decision | Choice |
|---|---|
| Parser | `epub_pro ^5.6.0` (epubx 4.0.0 as API-compatible fallback) |
| Model | Parse once at import → Reed-owned Book/Chapter/Block/Token; single source for RSVP + reader |
| Reader rendering | Native `Text.rich` blocks + `scrollable_positioned_list`; scroll not pagination; no webview, no flutter_html |
| Tap→token | `getPositionForOffset` → char offset → binary search token char ranges → `block.tokenStart + i` |
| Persistence | `drift` (latest 2.x) for books/progress; cover images as files |
| Covers | Extract + downscale at import, store path |

Risks / unknowns:
- epub_pro is a small one-maintainer fork (last release ≈Sep 2025) — mitigated by the parse-at-import boundary: it's quarantined behind our model and swappable.
- Hand-rolled block rendering must be validated against ugly real-world EPUBs early (build a small fixture corpus: Gutenberg, Calibre conversions, EPUB2 + EPUB3).
- True pagination, if ever demanded, is the one feature where this architecture is weakest.
