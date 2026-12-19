# Átépítés — 5 A heted (`mezo-r36n9.421.23`)

> Row 5 of the Atlas · Porcelán map. One run, one OK (look + plan together, `atepites` §5). Spec = this file's
> parity list; the look = the first cut behind the switch on branch `claude/atepites-5-a-heted-b74f30`.

## Scope

From today's code (`ios/Boop/AHeted/`, 1 259 lines): the weekly page `AHetedPage`, the refining sheet
`AHetedRefineSheet`, the evidence sheet („Mire alapozom", inside the page), the dock `AHetedDock`, the reward screen
`AHetedRewardScreen`. No prototype version (not a sync). The two entry cards are already Porcelán (`PMaHetedCard` on
Ma, A2; `PNaploHetedDoor` on Napló, A4). „Heti tanulás" (row 26) is opened from here but is not this run.

New files: `ios/Boop/Porcelan/AHeted/PAHetedPage.swift`, `PAHetedParts.swift`, `PAHetedSheets.swift`,
`PAHetedReward.swift`. Shared: `AHetedStore`, `AHetedWeek`, `ahHasHeti`, `ahHetiCard`, `ahWaitingLine`,
`AHetedMemoirSplit`, `TestadatokStore` — nothing forked, no server change.

## Entries (all go through one door)

| Entry | Path | With the switch on |
|---|---|---|
| Ma, Monday card | `PMaHetedCard` → `onHeted` → `push(.aHeted)` | `PAHetedPage` |
| Napló door, every day (today and a past day) | `PNaploHetedDoor` → `push(.aHeted)` | `PAHetedPage` |
| The bell's „Megnézem a hetet" | `CsengoModel` screen `a_heted` → `openScreen` → `push(.aHeted)` | `PAHetedPage` |
| A chat action card with screen `a_heted` | `BoopTabView(onScreen:)` → `openScreen` | `PAHetedPage` |
| DEBUG `-previewAHeted page|reward|empty|offline` | `applyPreview` → `push(.aHeted)` | `PAHetedPage` |

The door: `PorcelanShell` route `.aHeted` (one line). The old shell (`VilagosShell`, switch off) keeps `AHetedPage`.
No notification or `RitmusRouter` route leads here today.

## Parity list (54 rows)

**Page frame (7):** back (Vissza) · week pager ‹ › with the range, disabled at the ends, „Előző hét" / „Következő
hét" labels · earlier weeks read-only („Korábbi hét") · reload on `monday` change, on the card's week change, on
foreground · loading („Töltöm a hetedet") · empty („Erről a hétről még nincs mit átnézni" + Sunday/Monday line) ·
offline empty („Most nem érem el a hetedet" + „Ha újra lesz net, betöltöm.").

**Lead (6):** memoir title (fallback „Átnézzük a hetedet") · „N gyors kérdés · kb. X perc" · „Minden válaszoddal
pontosabb leszek." (moved into the VoiceOver label) · „Lezártad a hetet" · streak „N. hét sorban" · the scene
(`naptar`).

**Sections (10):** Számokban (5 numbers, value + label + icon) · A hét története (first paragraph, „Tovább olvasom" /
„Kevesebb") · A hónapod (same) · Tanulságok („Ami jól ment", „Erre figyelj") · offline line „Döntéshez net kell" ·
Ezekre építek (kept, count, „Igaz") · Ezeket tesztelem tovább (watched, „N×", VoiceOver „Eddig N alkalommal
igazolódott." / „Még teszteli.") · footer „Amire most nem válaszoltál, jövő héten visszajön." · section ids for
`-hetedScroll` · the lock's jump to Heti tanulás.

**Decks (14):** „Igaz ez rád?" with n / N · card: kind mark, eyebrow, belief ring hits/misses („N alkalomból M-szer
igaz"), title, detail · „Mire alapozom" → evidence sheet · Igaz / Figyeljük / Nem rólam szól · „Jól tudom?" with
n / N · Igen / Nem / Pontosítom → refine sheet · answered stamp texts (Igaz — beépítem, Megjegyeztem, Figyeljük
tovább, Nem rólad szól, Elfelejtettem, Pontosítva megjegyeztem) · Visszavonom while the hold lasts · auto-step to the
next unanswered card · buttons off offline (dimmed) and after closing · „Még N minta vár" / „Mutass még hármat" /
„Mutasd őket" with its hints · cards stack at accessibility sizes · equal card heights · dots · success haptic on
answer.

**Heti tanulás (8):** status „Átnézted" / „A zárás előtt nézd át" · signed kcal „kcal a napi alapodhoz" · old base
struck, new base · the explanation sentence · 7 day marks with VoiceOver per day · legend · action text „Újra
megnyitom" / „N napot még jelölj meg" / „Átnézem" → `markHetiReviewed` + haptic + opens Heti tanulás · hint „Megnyitja
a heti tanulást".

**Dock (5):** progress done/total · „Még N lépés" / „Minden kész" · locked „Heti tanulás" (scrolls there, hint) ·
„Kész" / „Kész a hetem" → flush, `closeWeek`, dismiss the card, reward · VoiceOver „N lépésből M kész".

**Sheets (4):** evidence: „N alkalomból M-szer volt igaz" + marks, detail, evidence lines, the few-cases line, the
rule line · refine: field prefilled with the fact, „Megjegyzem" off while empty, saves `.refined(text)`.

**Reward (6, from existing parts, no new pattern):** „Megvan a heted!" + thanks + streak with the `siker` scene · three
dials Minták / Rólad / Heti tanulás with their lines · „Mostantól erre építek" rows · „N kérdés jövő héten
visszajön." · „Bezárom" · success haptic.

## Az én döntéseim (he can correct them)

- **Hue: Napló's blue** — the every-day door is on Napló, the Monday card on Ma and the bell already wear blue. The
  alternative is the old page's violet (Test's hue). His pick in the look round; with blue the Napló door's mark
  turns blue too (one word in `PNaploParts.swift`).
- **Reward composed of existing parts** (scene card, dials in a well, rows in a well, the one action): no new pattern.
- **Left out on purpose:** the falling confetti, the spark bursts on a „yes" and the rainbow glow ring of the dock —
  the canon moves only the seat and the dials (`kanon.md` §8, IZLES 2026-12-19 „nem kell mozognia"). The haptics stay.
- The story and the month speak in Atlas's own surface (`PCAtlasNote`); numbers, lessons, kept and watched are
  read-only wells; deck cards and the Heti tanulás tile are raised (they act).
- No new picture: `naptar`, `siker`, `tervez`, `beszelget` scenes and existing clay icons. **Picture budget: 0 USD.**

## Kész, ha…

- [ ] Parity: all 54 rows *megvan* (stills or tests).
- [ ] Switch off: the old page unchanged (old shell untouched; app tests pass).
- [ ] Entries: Ma card, Napló door, bell, chat card land on the new page (switch on).
- [ ] Looks: light and dark, largest accessibility size, smallest iPhone, loading / empty / offline, Reduce Motion, an
      earlier week.
- [ ] VoiceOver: every control labelled, removed texts carried by labels, figure hidden.
- [ ] Canon: one coloured card, the area's hue, one scene, `PCSymbol` throughout, checked against `kanon.md`,
      `kepek.md`, `IZLES.md`.
- [ ] Gates: `xcodebuild test` BoopKit + app; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` row 5 + Állás, `kanon.md` §10 if anything new, `boop-ios.md`, roadmap, decision in
      `14-decisions.md`.
- [ ] Merged to main and pushed; phone install by the coordinator on the owner's word.

## Steps after the OK

1. Apply the hue answer (and the Napló door's mark), fix what the look round showed.
2. One verification round: stills for every state above, accessibility size, smallest phone, Reduce Motion, an
   earlier week; walk the entries in the simulator.
3. Gates; fresh-context review (most capable model) with this parity list and the diff; fixes.
4. Books in the last commit after `git fetch && git rebase origin/main`; merge `--no-ff` from detached `origin/main`,
   push, fast-forward the primary checkout, tracker backup, report.

## Amire most adsz engedélyt

Merge to main and push · one line in `PorcelanShell.swift` (the shared door) and, with blue, one word in
`PNaploParts.swift` · picture budget **0 USD** (running total stays 9.44 of 10) · the phone install is the
coordinator's, on your word.
