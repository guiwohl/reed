# Product

## Register
product

## Users
One user: the owner. A developer who lives in terminals and dark rooms, reads EPUBs at night, and wants to RSVP at 300-400+ WPM without the tool getting in the way. No onboarding problem, no discoverability problem, no other users, ever. The app can assume fluency and reward it.

## Product Purpose
Reed turns EPUBs into a controlled word stream (RSVP) with a traditional reader as the navigation layer. Local only, personal only. Success: the owner reaches for Reed instead of any other reader, on phone and in terminal, and the friction between "open book" and "words flowing at my pace" is near zero.

## Brand Personality
Cold, exact, quietly opinionated. The instrument is silent and precise; the personality lives in deliberate, contained places (theme names, chapter title cards, the one rehearsed mode-flip transition), never in the chrome. Arc-like in spirit: a tool with taste, not a toy with features.

## Anti-references
- Kindle / Apple Books sepia-paper-serif "cozy book" cosplay. Reed is not pretending to be paper.
- The AI-default dark app: purple/blue glow gradients on near-black, glassmorphism cards.
- Spritz-style speed-reading apps with gamified dashboards, streaks, badges, and motivational copy.
- Stock "reader app" chrome: floating round action buttons, card-shadow soup, progress rings everywhere.

## Design Principles
1. **The word is the interface.** On the RSVP stage everything except the current word approaches invisibility. Chrome earns pixels only while being used.
2. **Two frontends, one temperament.** The TUI is not a degraded app; the app is not a bloated TUI. Same coldness, same keybinding-grade efficiency, same theme roster.
3. **Personality in named places.** Themes, chapter cards, and the mode flip carry all the character. Everything else is silent precision.
4. **Settings are the product** (for an audience of one): every engine knob exposed, honestly labeled, instantly applied, never hidden behind "advanced".
5. **Fast is a feature of reading.** Every interaction at 150-250ms; the reader must never make the user wait to read.

## Accessibility & Inclusion
Single known user, but the physics still apply: WCAG AA contrast minimum everywhere (night reading punishes weak contrast), `prefers-reduced-motion` respected (crossfade fallbacks), ORP never marked by color alone (the focal notch in the focus lines marks the column geometrically), all touch targets ≥ 44px, TUI fully keyboard-driven by nature.
