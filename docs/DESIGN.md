<!-- SEED: re-run atelier foundation once there's rendered code, to capture real tokens. -->
---
name: Reed
description: Cold precision instrument for RSVP reading. Near-black, hairline rules, one accent that belongs to the ORP.
---

# Design System: Reed

## 1. Overview

**Creative North Star: "Instrument"**

Reed is a precision instrument flown in the dark. Near-black neutral surfaces, hairline rules, tabular numbers in mono, and exactly one saturated color per theme: the accent, and the accent belongs to the ORP. The user interface has the temperament of a cockpit at night: everything readable, nothing decorative, all glow earned.

The Arc-browser lesson applies in one specific way: the instrument is allowed personality, but only in named, contained places — the theme roster, the chapter title cards, and the single rehearsed reader↔RSVP transition. Chrome itself never performs.

Key characteristics:
- Dark-first; light themes are deliberate exceptions in the roster, not a parallel mode.
- DENSITY 3 on reading surfaces (gallery-calm), one notch denser in library/settings.
- MOTION: responsive register, 150-250ms, ease-out, state-motivated only. The word stream is the only thing that ever "animates" for its own sake — it IS the product.
- The TUI is a first-class citizen: every visual decision must have a terminal-cell answer (hairlines → box-drawing, accent → ORP cell color, tonal layers → background tint or nothing).

**The ORP Rule.** The theme accent exists for the ORP and live state (active selection, current position). Any other element wearing the accent must justify itself or lose it.

**The Immobile Frame Rule.** On the RSVP stage, between word flips, the only pixels that change are the word's. Focus lines, notch, metadata: frozen. Motion of the frame is a defect.

## 2. Colors

Strategy: **Restrained, per theme.** Each theme defines exactly: background, surface tint, primary text, quiet text, accent (ORP), focus-line color. Neutrals are tinted toward the theme's own hue (0.005-0.015 chroma in OKLCH), never generic gray. No pure `#000000` or `#ffffff` anywhere.

Flagship theme direction: neutral near-black with a signal-amber/orange-family accent (terminal-instrument lineage; explicitly NOT purple/blue glow). `[exact OKLCH values to be set at implementation against real screens]`

**Theme roster** (product feature: in-house themes, cold one-word names — the rejected app-name candidates live on here). Names and moods are committed; values come at implementation:

| Theme | Mood |
|---|---|
| Carbide | the flagship: graphite near-black, signal-amber ORP |
| Voss | glacial: blue-black, ice-white text, cyan ORP |
| Fovea | clinical: pure neutral dark, red ORP, the eye-chart one |
| Saccade | high-velocity: deepest black, acid-green ORP |
| Glimt | low-light warm: ember tints, sodium-orange ORP |
| Onyx | monolith: stone-dark, silver text, white-hot ORP |
| Locke | the one light theme: cold paper-white, ink text, oxblood ORP |
| Halide | photographic: smoke-gray dark, magenta-silver ORP |

Same roster, both frontends; TUI maps each to terminal colors (truecolor first, 256-color fallback).

**The Roster Rule.** A theme ships complete (all six roles, AA contrast verified, both frontends) or it doesn't ship. No half themes.

## 3. Typography

Direction: **sans + mono.** One neutral-cold grotesque carries all UI text; one real mono carries every number (WPM, %, chapter counts, offsets) and all TUI-flavored surfaces. `[families to be chosen at implementation via the typography procedure — reflex picks (Inter, Space Grotesk, Space Mono) require justification past a real catalog browse]`

- Reader body font: user-customizable by spec (mobile). The system fonts the USER picks are content, not chrome; Reed's own voice stays in the two chosen families.
- All stats and counters: `tabular-nums`, mono.
- PRODUCT register scale: tight ratios (1.125-1.2), few sizes, weight does the hierarchy.
- Chapter title cards are the one display moment: large, confident, still the same family at heavier weight or larger optical size. No third family.

## 4. Elevation

Flat with hairlines. No drop shadows as default vocabulary; separation by 1px rules in the surface-tint color and by spacing rhythm. At most one tonal layer above background (sheets, dialogs) — a slightly lifted surface tint, not a shadow. The TUI gets the same answer for free (box-drawing + background tint), which is the point: elevation philosophy must survive translation to terminal cells.

## 5. Components

`[Seed: no component spec yet. To be extracted at implementation — expected canonical set: book card (cover grid), progress indicator (hairline, not ring), settings row (label + live value + control), RSVP stage frame, chapter card, theme picker swatch row.]`

## 6. Do's and Don'ts

**Do**
- Keep the accent on the ORP and live state; let everything else stay neutral.
- Make every theme pass AA contrast in both frontends before it ships.
- Give every number a mono, tabular face.
- Let the reading surfaces be nearly empty; chrome appears on interaction.
- Apply `prefers-reduced-motion`: every transition falls back to crossfade or instant.

**Don't**
- No sepia/paper/serif "book cosplay" (Kindle, Apple Books).
- No purple/blue glow gradients, no glassmorphism, no neon outer glow.
- No streaks, badges, motivational copy, gamified anything (Spritz-app territory).
- No floating round action buttons, no progress rings, no card-shadow soup.
- No em-dashes in any user-visible string.
- No pure black/white; no gray text on colored surfaces.

**Anti-Patterns (Banned)**
1. "Cozy book" sepia-paper-serif treatment, anywhere.
2. AI-default dark: purple/blue glow on near-black, glass cards.
3. Gamification surfaces: streaks, badges, daily goals, motivational toasts.
4. Stock reader chrome: FABs, progress rings, shadow-heavy cards.
5. Accent leakage: theme accent on buttons, links, or icons that are not live state.
6. Frame motion on the RSVP stage between word flips.
7. Identical-card-grid library with no hierarchy; the grid must breathe (cover sizes, progress, recency can differentiate).
