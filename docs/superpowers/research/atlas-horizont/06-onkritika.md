# ATLAS · Horizont — handoff, honest self-critique and score

## A) Branch and how to run it

- Branch `spike/atlas-horizont` (worktree `.claude/worktrees/youthful-swirles-66de3d`), baseline `ebdd02570`
  (origin/main, 2026-12-13). Not merged, not released, nothing deleted.
- Run: open `ios/Boop.xcodeproj`, scheme Boop, any iPhone simulator; the new look is on by default on this branch.
  Launch arguments (DEBUG): `-preview shell` (sample data), `-hztab ma|etel|naplo|edzes|test`, `-appearance light|dark`,
  `-hzFold YES` (dock folded), `-hzScroll 900` (open scrolled), `-hzTour YES` (scripted walk for recordings),
  `-hzIntel YES` (intelligence preview card), `-atlasLook eredeti` (the old look, unchanged).

## B) Pictures and recordings (`media/`)

- `overview-light.jpg`, `overview-dark.jpg` — the five pages side by side.
- `<page>-light.jpg`, `<page>-dark.jpg` and lower scroll positions (`-2`, `-3`).
- `dock-folded-light.jpg`, `dock-folded-dark-naplo.jpg` — the folded navigation with the Atlas field.
- `atlas-horizont-tour-light.mp4`, `atlas-horizont-tour-dark.mp4` — one 40 s walk: fold, unfold, the five tabs,
  Étel scroll, a score page zooming out of its ring and back, the „+” sheet. `tour-frames-light.png` = stills.
- `drawn-skies.png` — the five drawn world skylines (the no-image fallback).
- `ma-intel-preview-light.jpg` — the intelligence preview card with its ELŐNÉZET · MINTAADAT mark.

## C) Design docs

`01-kreativ-irany.md` (concept, canon), `02-ia-terkep.md` (before → after), `04-design-rendszer.md` (tokens,
components, motion), `05-asset-manifest.md` (images and cost).

## D) Functional audit

`03-funkcio-audit.md`. Automated tests: see the final report of the session (BoopKit and Boop suites run on this
branch).

## E) Self-critique

What works:
- One frame for five pages: the same header, week strip, hero, instrument panels and dock — the pages read as one
  product, and each still has its own world and colour.
- Nothing was lost: every page face is a different view over the same stores and actions; the old look is one
  switch away and unchanged.
- The navigation fold feels native: it follows the scroll, can be interrupted, restores with one tap.
- Light and dark were designed together; the night instrument panels stay dark in light mode, as in the reference.

What is weak:
1. **No paintings yet.** The drawn skylines are tidy but much flatter than the reference; the look's biggest
   promise depends on the image round, which waits for permission.
2. **Old components inside new pages.** The Napló four-moment scene, the Heti tanulás card, the Étel day grid and
   factor list, and the Test sleep/weight scenes still speak the previous design language (3D objects, cream
   cards). They are the most visible seams.
3. **Napló says the same thing twice:** the hero counts the four moments, then the old scene counts them again.
4. **Detail pages are not redesigned** (by the brief's own stop point) — tapping into any of them drops into the
   previous look with new colours. The jump is noticeable.
5. **Motion is half done:** the fold, header, parallax, ring zoom and fills exist; shared-element transitions into
   every detail page, gesture-driven back and number ticking do not.
6. **Heroes are tall.** At 340–380 pt they push the first instrument below the fold on smaller phones.
7. **Not checked by eye:** the largest Dynamic Type sizes, a full VoiceOver pass, the smallest iPhone width, the
   error/empty states of every page.

## Score (weighted, 0–10 per line)

| Criterion | Weight | Score | Why |
|---|---|---|---|
| Uniqueness | 15 | 7.5 | Clearly its own sci-fi world and voice; without paintings it is less distinctive than it will be |
| Coherence | 15 | 7.0 | The frame is consistent; the old inner components and detail pages break it |
| Usability | 20 | 7.5 | All functions kept, shared day, Étel one tap away; tall heroes cost first-screen information |
| Hierarchy | 15 | 7.5 | Glance → explore → deep dive reads on every page; Napló's duplicate count |
| Motion | 10 | 6.0 | Core motions in place, half of the planned experiences missing |
| Value | 15 | 7.0 | No invented metrics; real value is the Étel tab and the shared day; intelligence only as a marked preview |
| Technical | 10 | 8.0 | No business logic copied, a one-switch fallback, one real bug found and fixed |
| **Total** | 100 | **7.25 → 72.5 / 100** | |

## Next round (if approved)

1. Image round (0.27 USD of the 1.00 budget): the sample first, then the rest.
2. Restyle the inner scenes that still speak the old language, and drop Napló's duplicate count.
3. Detail pages in the new language, with shared-element transitions from their source tile.
4. Lower heroes on small phones; full Dynamic Type, VoiceOver and smallest-width pass.
