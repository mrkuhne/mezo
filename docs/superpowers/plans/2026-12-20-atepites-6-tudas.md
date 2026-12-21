# Átépítés — 6 Mit tud rólam Atlas (`mezo-r36n9.421.35`)

> Row 6 of `.claude/skills/atepites/terkep.md`. Branch `feat/atepites-6-tudas`. One OK covers look and plan
> (`atepites` §5). Rebuilt from main of 2026-12-20 (`3db38d113`); no prototype version existed.

## Scope

`ios/Boop/Tudas/` (1 411 lines): the full-screen page (`TudasScreen` / `TudasShelfPage`), the deck of a group's facts
(`TudasDeck`, `TudasFactPage`), the edit sheet and „Honnan tudom" (`TudasFactSheets`), „Most ne tanulj" (`TudasPause`:
row, sheet, strip) and „Igaz még?" (`TudasReview`). New screens: `ios/Boop/Porcelan/Tudas/` — `PTudasLook` (pure
rules), `PTudasPage` (`PTudasScreen`), `PTudasFactPage` (`PTudasDeck`, `PTudasFactPage`), `PTudasSheets`
(`PTudasEditSheet`, `PTudasEvidence`, `PTudasPauseRow`, `PTudasPauseSheet`, `PTudasPauseStrip`), `PTudasReview`
(+ `PTudasStamp`). Same `TudasStore` and `LearningPauseStore`, no model or client fork; no kit, shell, server or data
change. The chat's own pause strip (`PChatFrame`, row 2) and the „Tudom rólad" detail sheet (row 3b) are not this area.

## Entries (all go through one door)

The door is `TudasScreen.body`: `PCLook.on ? PTudasScreen(initialDeck:) : classic`.

| Entry | Opens | With the switch on |
|---|---|---|
| Porcelán account sheet „Mit tud rólam Atlas" (`PAccountSheet`, Keret) | `TudasScreen()` | new page |
| Porcelán chat settings „Mit tud rólam Atlas" (`PChatSettingsSheet`, row 2) | `TudasScreen()` | new page |
| Old account sheet `TudasEntryRow` (`AccountSheet`) | `TudasScreen()` | new page (not reachable with the switch on: the shell shows `PAccountSheet`) |
| Old chat settings `TudasEntryRow` (`ChatSettingsSheet`) | `TudasScreen()` | new page (not reachable: the chat is Porcelán, `PChatDoor.opened`) |
| DEBUG `-previewTudas page|deck|review` | `TudasScreen` / `PTudasReview` | new page |

Checked, no entry: the chat's „Tudom rólad" sheet and memory groups (3a/3b, no link to the page), the first run's
„Mit tud Atlas" pages (row 30, showcase pages, no link), Ma (no card), `RitmusRouter` (no route).

## Parity list (71 rows) — all *megvan*

**Page** — 1 close „Bezárom" · 2 title „Így ismerlek" (header trait) · 3 the portrait in Atlas's words (`PCAtlasNote`)
· 4 „A képet rólad még most rakom össze…" while it is built · 5 counts per topic + „· N ember", spoken „N dolog M
témában, K ember" · 6 the `profil` figure (hidden at AX sizes) · 7 pause strip „Szünetel a tanulás · …" + „Újra
tanulhatsz" · 8 offline line · 9 empty state (title + line) · 10 failed tile + „Újra" · 11 loading skeleton, spoken
„Töltöm, amit tudok rólad" · 12 pull to refresh (facts + pause) · 13 „Igaz még?" entry with „N dolgot még csak egyszer
hallottam. Nézzük át? 1 perc" · 14 „Frissen tanultam / az elmúlt két hétben": cards open the deck on that fact, foot =
day or source · 15 „Legtöbbet használom / az elmúlt hónapban": count „N×", foot „leginkább: …" · 16 one group per topic
(name, „N dolog"), a row per group (drawing, name, first fact, count) opening the deck · 17 „Még nem kellett": cards
open the deck, „Ha már nem igaz, felejtsd el" · 18 „Akikről meséltél / N ember": initial, name, relationship or
count, disabled with no facts · 19 „Most ne tanulj" switch + its line („Szünetel · …") + error · 20 forget toast
„Elfelejtettem." + „Visszavonom", restarted per forget; pending forgets committed when the toast ends, the app leaves
the foreground or the page closes · 21 `initialDeck` · 22 load on open (cache first).

**Deck** — 23 close · 24 dots (or „n / N") with „n. a N-ből" · 25 paging, opens on the start fact · 26 closes when the
group empties · 27 a forget steps to a neighbour first.

**Fact page** — 28 group overline (+ index, spoken) · 29 the fact as header · 30 the group's drawing (dimmed when muted,
hidden at AX sizes) · 31 source chip · 32 date chip · 33 muted line · 34 certainty: three bars, word, „N× megerősítve ·
te is" / „Még egyszer sem…", spoken „Bizonyosság: …" · 35 „Igaz, megerősítem" / „Megerősítetted", disabled offline, its
error line · 36 use: title „Az elmúlt hónapban N-szor használtam", a bar per place, „Legutóbb ehhez kellett" with
quoted questions, „utoljára: …", the two no-use texts · 37 „Honnan tudom" (three records, nothing when none) · 38
„Javítom" · 39 „Most ne használd" / „Használd újra" + „Nem sikerült, próbáld újra." · 40 „Felejtsd el" · 41 all three
disabled offline · 42 a person's fact: no certainty, use, evidence or pause.

**Edit sheet** — 43 title „Javítom", close „Mégse" · 44 „Írd át úgy, ahogy igaz. Ezután így emlékszem rá." · 45 the
text, „A tény szövege" · 46 „n / 500" (red over) · 47 error line · 48 „Mentés" / „Mentem…", off while unchanged · 49 a
person's fact saves to its own call · 50 the keyboard opens.

**Pause sheet** — 51 title, „Mégse" · 52 the promise (`LearningPauseState.promise`) · 53 „Meddig?" · 54 the three
durations start the pause and close · 55 off while busy · 56 error line.

**Review** — 57 close (commits pending forgets) · 58 „n / N", „Kész" · 59 „Igaz még?" + what to do · 60 a card: group,
fact, „source · day", drawing in the topic's hue · 61 „Igaz": confirms, counts, taken back if the call fails · 62 „Már
nem igaz" → „Mi a helyzet vele?" Javítom / Felejtsd el / Mégse · 63 answering by swipe → see *Eltér* below · 64
VoiceOver actions „Igaz", „Már nem igaz" · 65 a saved fix counts as fixed, a cancelled one leaves the card · 66 off
offline · 67 „Köszönöm!", the summary sentence, „Amit megerősítesz…", „Vissza az oldalra".

**Entries** — 68–71 the four rows of the table above.

## Az én döntéseim (he can correct them)

- **Semleges oldal** (#274): white trays on the shared ground; a topic's mark in its area's hue, the same as the chat's
  „Tudom rólad" (Egészség lila, Edzés rózsa, Étkezés méz, Életmód türkiz); people neutral.
- **One scene per screen**: `profil` on the page (as before), `beszelget` on the review, `siker` on its thank-you,
  `iras` on the edit sheet, `piheno` on the pause sheet; the fact page has the group's clay icon instead (a small item).
- **Shelves**: the fresh / most-used / resting facts stay swipeable cards (the canon's free carousel); the topics and the
  people become rows on one tray (not tiles in a carousel).
- **„Igaz még?" = the A heted question deck** (row 5's pattern): the cards in a swipe row, the answer sinks into the card
  as a stamp and the deck steps on. *Eltér*: a sideways swipe now pages between the cards instead of answering;
  answering is the two buttons (and VoiceOver's actions), as on A heted.
- Text diet: the eyebrow „Mit tud rólam Atlas" over the title is gone (the row that opened the page says it); the
  „ÚJ" / „PIHEN" eyebrows are gone (the group head says it); „Ha már nem igaz, felejtsd el" is said once in the group's
  line instead of on every card (still spoken per card).
- No profile sex → no figure (the old page showed the Boop face there).
- **Memória 3.3** (`mezo-r36n9.485.11`, „Korábban" and „Már nem érvényes" on a fact's page) has no date and needs its own
  spike: go now; 3.3 then adds its part to both fact pages (old and P), the skill's rule until Zárás.

## Kész, ha…

- [x] Parity: the 71 rows above *megvan*, with a still or a test.
- [x] Switch off: `TudasScreen` unchanged (app tests pass; one still).
- [x] Entries: account sheet and chat settings land on the new page with the switch on.
- [x] Looks: light, dark, AX XXXL, smallest iPhone, empty / loading / error / offline, Reduce Motion.
- [x] VoiceOver: every control labelled, removed texts carried by labels, figures hidden.
- [x] Canon: neutral, one scene, `PCSymbol` everywhere, controls drawn; `kanon.md`, `kepek.md`, `docs/IZLES.md`.
- [x] Gates: `xcodebuild test` BoopKit + Boop; `gen-codemap`; `lint-docs` 0 errors.
- [x] Books: `terkep.md` row 6, `kanon.md` §10 (no new pattern expected), `boop-ios.md`, roadmap + milestone,
      `14-decisions.md`.
- [ ] Shipped: merged to main and pushed. Phone install: the coordinator's, on the owner's word.

## Steps after the OK

1. `PTudasLookTests` (pure rules: hues, symbols, counts, summary, feet) — red then green.
2. Fixes from the verification round (smallest iPhone, Reduce Motion, VoiceOver pass).
3. Gates, fresh-context review (most capable model) with this parity list and the diff, fixes.
4. Books in the last commit after `git fetch && git rebase origin/main` (next free decision number then).
5. Local `--no-ff` merge from detached `origin/main`, push, fast-forward the primary checkout, delete the simulator,
   close the issue, tracker backup.

## Amire most adsz engedélyt

Merge to main and push. No picture (0 USD; ledger stays ~10.94 of 13). No file of another issue. Phone install: the
coordinator, on your word.

## Result (2026-12-21)

Owner OK „Mehet így” (decision #291). Evidence: stills light/dark, AX XXXL, iPhone SE, empty/error/offline/paused,
switch-off; VoiceOver tree read on the SE; `PTudasLookTests` 6/6; BoopKit 2197 green; Boop 1176 green, `EsteFlowTests`
flaky (mezo-r36n9.501) 24/24 alone. Deviations decided in the run: the use count's ending agrees with the number
(„7-szer”, „5-ször”); review answers stack where „Már nem igaz” would be cut; spoken labels without doubled stops; the
page hidden from VoiceOver under an open deck; review cards keep their group and fixed text; a failed confirm returns
to its card (fresh review on the most capable model). Phone install: the coordinator's.
