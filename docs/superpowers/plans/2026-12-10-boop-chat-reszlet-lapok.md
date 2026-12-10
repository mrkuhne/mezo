# Boop chat — the answer-icon detail sheets (mezo-r36n9.360)

Small visible change; spec and plan folded into one owner OK (CLAUDE.md §Owner gates). Owner OK 2026-12-10
(„Igen, mehet”) after three simulator rounds: collapsible groups → preview + own page → hero graphics and tinted cards.

## What changes

- `ChatMessage.factTopics` keeps the server's fact topic label; `ChatDetailGroups` builds topic / expert groups and the
  long-content preview.
- `ChatDetailSheet`: hero per sheet (topic donut, look-up path, expert faces, memory timeline), tinted cards with three
  lines, *Mind a N …* → in-card page; a week's days swipe (carousel with dots), a recipe's parts stack.
- No server change, no contract change.

## Amire most adsz engedélyt

Merge to main, install on the phone.

## Kész, ha…

1. BoopKit + Boop `xcodebuild test` green.
2. `ChatDetailGroupsTests` cover topic grouping, older caches, expert grouping, preview cut.
3. All four sheets open on a hero graphic with tinted cards (simulator screenshots).
4. A long source shows three lines + *Mind a N sor* → own page; a week's days swipe with dots.
5. Largest Dynamic Type and the smallest iPhone width readable; VoiceOver labels on heads and buttons; Reduce Motion
   fades.
6. No behaviour change: *Nem ide illik* works, pill counts unchanged.
7. `docs/features/boop-ios.md`, the handbook page, codemap, `lint-docs` 0 errors / 0 stale.
8. Merged to main and installed on the phone.
