# ATLAS · Tengerszem — honest self-critique

> 2026-12-13, written by the session that built it, after one full simulator pass (5 pages × light/dark, scrolled
> states, 7 detail views, the recorded tour). Read with 05-funkcionalis-audit.md.

## What works

- **One idea carries everything.** The day as a landscape around a still tarn: each page has its weather (a real
  photo plate per domain, day and night), scores are water levels in tarns instead of ring dials, trends are ridges
  against your own usual band, Atlas speaks in serif and the facts in sans. It reads as one product on all five pages
  and in both appearances, and it is not the reference's meditation app with new labels.
- **Calmer pages with more on them.** The carousels on Ma, Edzés, Test and Napló became sections you see at once
  (Ma's day as three rows, Napló's four check-ins on one line, Test's sleep / weight / body stacked), and every page
  opens with one glance pane: the verdict, the main number, one sage action.
- **The navigation the brief asked for.** Five equal tabs with Étel as its own page; one shared day across pages;
  a header that is one short row (owner's request mid-way: wordmark, calendar, page buttons — no title, no date line);
  a bar that folds into „Kérdezd Atlastól" on scroll and steps aside on every pushed page.
- **Parity held by construction.** Each page host kept its state, loaders, sheets and routes; only the drawing
  switches. The function map finds all 72 functions in the new faces. Three small calculations the Ma face had copied
  were lifted into shared functions both looks call. The shipped look is one launch switch away and unchanged.
- **Cost discipline.** Ten generated plates for 0.15 USD of the 1.00 USD cap, with the drawn plate as fallback.

## What is weak or unfinished

1. **Deeper pages are recoloured, not redesigned.** About 100 sub-pages follow through the old kit answering in the
   new tokens. Most look right; some keep the old character — the A heted page's glossy 3D objects, painted icons in
   the Rutin card, the old glass toasts and close buttons. A user who goes two levels deep will notice the seam.
2. **„Boop" is still in ~230 deeper strings** (Rutin wizard, Edzés reports, Szokások, job cards) and in the AI's own
   replies, which come from the server and were out of bounds. The new surfaces say Atlas. A real rename needs the
   Hungarian case forms decided (Atlast/Atlaszt, Atlasszal) and a server-side persona change.
3. **Motion is designed but not felt.** Tokens, the fold morph, the zoom and the gauges exist and are recorded, but the
   recording ran on a saturated machine, and finger gestures (edge swipe back, week drag, ridge scrub) were not
   recorded because the simulator panel was not available. Nothing was profiled.
4. **Accessibility is wired, not walked.** Labels, values, adjustable ridges, week actions, the bar's large content
   viewer and 44 pt targets are in code; the largest text sizes and a VoiceOver pass were not checked on screen.
5. **The one-row header costs the weather.** Without the page title and date line the plate photo now shows mostly
   behind the week strip and the glance pane, so each page's weather is quieter than in the first build. The owner
   asked for the short header; a taller plate band under it would bring the mood back if wanted.
6. **The fixed-size bar and header text** stop growing at xxLarge on purpose (system-bar behaviour), which is a
   judgement call reviewers may not share.
7. **Atlas Intelligence is only reserved.** The glance panes have room for a proactive line and the chat has Atlas's
   face, but no new intelligence was built — correctly, by the brief's rules, but it means the "value" axis rests on
   layout, not on new help.
8. **Not on a phone.** Every check was in the simulator with fixture data; live data, real Health permissions and
   offline behaviour on a device are unverified.

## Weighted score (§16), self-assessed

| Axis | Weight | Score | Why |
|---|---|---|---|
| Uniqueness | 15 | 11 | A distinct idea (tarns, ridges, page weather), but the misty-lake mood is the reference's |
| Coherence | 15 | 10 | Main pages and key details are one system; the recoloured depths and Boop strings break it |
| Usability | 20 | 14 | Fewer swipes, one shared day, one-row header, parity kept; gestures and large text unverified |
| Hierarchy | 15 | 12 | Glance → explore → deep dive is clear on every page |
| Motion | 10 | 6 | Coherent tokens and real transitions; unmeasured, gestures unrecorded |
| Value | 15 | 10 | No invented features; a few real gains (weight ridge, sleep bars, Atlas's close line in Napló) |
| Technical | 10 | 7 | Host/face split, no duplicated logic, old look intact, builds green; 3175 of 3184 tests pass, the 9 timing tests pass on re-run (05 §2) |
| **Total** | **100** | **70** | |

## If this direction is chosen, next

Redesign the five most-visited sub-pages (A heted, Alvás room, Testadatok, the workout player, the chat) as faces;
decide the Atlas rename with its case forms and the server persona; one device pass with VoiceOver and the largest text;
Instruments on the heaviest page; replace the remaining glossy art with outline pebbles.
