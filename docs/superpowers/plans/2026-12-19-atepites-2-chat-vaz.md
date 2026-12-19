# Átépítés 2 — Beszélgetés · váz · `mezo-r36n9.421.15`

> `/atepites` map row 2. The chat's frame in Atlas · Porcelán, behind the „Új kinézet" switch: the head, the empty
> page, his own bubble, the input bar and the answer mode, attaching (the „+" sheet, files, photos), the conversation
> list with search, and Atlas's chat settings. Switch off stays today's app exactly. No server change, no data change.
> Colour: **neutral** (#274, `kanon.md` §9). Owner's seam decision (2026-12-19, his own answer in this session):
> **„Ajtó a válaszokkal"** — the frame is built and merged now, but with the switch on the chat keeps opening in its
> current look until row 3 („Beszélgetés · válaszok") lands; then both open together. No screen mixes the two looks.

## Size and cut: one rebuild unit

The map guessed ~2 300 lines; the frame's own view code is **~1 570 lines** (`BoopTabView` 708, `ChatPhotos` 214,
`ChatDrawer` 168, `ChatComposer` 167, `ChatFiles` 143, `ChatSettingsSheet` 103, `ChatSearchResults` 64) in **8
screens**: the page (empty · conversation), the mode menu, the list (groups · search results), the „+" sheet, the
settings sheet; the photo viewer, the file preview, the camera / library / file pickers stay as they are (black viewer,
system). No split.

**The seam with row 3.** The frame composes the answers at three points only: `ChatAnswerView` (the answer with its
steps, reactions, „Mélyebben", memory chips, detail sheet), `ChatRichText` (the streaming text) and `ChatActionCards`
(proposal / plan / daily cards). These stay untouched (row 3). `PChatDoor.opened` is `false` until row 3; `-pcChat YES`
opens the frame for stills and tests. Row 3 flips it to `true` in its own run.

**How it is built (never fork logic).** `BoopTabView` stays the one owner of every state, action and presentation
(sending, mic, photos and files, retry / drop, Rutin hand-over, the workout editor, credit, search focus, scrolling).
With the door open it draws the `P…` parts from `ios/Boop/Porcelan/Chat/` in place of the old ones. Shared helpers moved
out of views: `ChatDrawer.filtered` / `ChatDrawer.groups` (the list's filter and groups), `ChatBubblePhotos(porcelain:)`
(one loader, two grids).

## Entries (switch on → the chat's one door)

Every entry goes through `PorcelanShell.shellPage(.chat)` → `BoopTabView`, which picks the face:

| Entry | Path | Seen |
|---|---|---|
| „Kérdezz Atlastól" in the bottom bar (every main page) | `PCNavBar.onAsk` → `open(.chat)` | still |
| Ma's Atlas card, the score pages, the day review („Kérdezem Atlast róla") | `onChat` / `onAsk` → `open(.chat)` | code |
| An old page inside the Porcelán shell (Edzés, Étel, Sport, Alvás, Súly ask rows) | `openDestination(.chat)` → `RitmusRouter.go` → `route` → `open(.chat)` | code |
| Bell rows, notification and widget links („boop") | `BoopDestination` → `RitmusRouter` → `route` → `open(.chat)` | code |
| A chat card's screen link back out | `onScreen` → `PorcelanShell.openScreen` | code |

## Screens

`PChatTopBar` + `PChatPauseStrip` (head) · `PChatEmpty` (empty · drafting) · conversation: `PChatMine` (+ file card,
photos, failed, queued), `PChatLookingUp`, row 3's answers · `PChatOfflineLine` · `PChatComposer` (idle · typing ·
recording · transcribing · with file · with photos · credit price) · `PChatModeMenu` · `PChatDrawer` (groups · empty ·
searching · results · no results · offline title filter) · `PChatAttachSheet` (with / without camera) ·
`PChatSettingsSheet`.

## Parity list (63 rows)

**Page** — 1 „Vissza" when opened from a page · 2 „Beszélgetések" opens the list · 3 the conversation's name (Ma · Új
beszélgetés · its title), a heading · 4 today's date: moved from a visible subline into the head's VoiceOver label
(it never named the thread) · 5 „Atlas gondolkodik…" while answering, the pearl breathes (still under Reduce Motion) ·
6 „Új beszélgetés", dimmed while answering · 7 „Szünetel a tanulás · …" with „Újra tanulhatsz" · 8 pull to refresh ·
9 refresh when the app comes back · 10 opens the day's conversation · 11 follows the end while streaming, jumps to a new
line · 12 a search hit scrolls to its message and lights it for 1.5 s · 13 the suggestions step aside while he scrolls
back and the chat settles on the newest line · 14 „Nincs net · a kérdésed elküldöm, amint lesz" · 15 a credit refusal
opens the unlock sheet (row 7, old) · 16 the 80 % deep-answer note (handed to the answer) · 17 the toasts · 18 the
Rutin hand-over cover and „Lecseréled a félbehagyott Rutinodat?" · 19 the workout editor cover.

**Empty** — 20 the talking scene (`beszelget`; the pearl without a profile sex) · 21 the greeting by the hour · 22
„Ismerem a napjaidat. / Új beszélgetés. Miről beszéljünk?" · 23 the ready questions ask at once, closed while
answering.

**His question** — 24 the words, selectable · 25 the sent file opens the preview (label, hint) · 26 the photos 1 / 2 /
3–4, a loading tile, full screen on a tap (labels) · 27 a fuse refusal: its note and „Elvetem" · 28 a failed send:
„Újra" and „Elvetem" (labels) · 29 „Vár a netre" · 30 „Utánanéz: …" / „Atlas gondolkodik…" · 31 the streaming text,
the answers and their cards: row 3, passed through unchanged.

**Input bar** — 32 the suggested questions ask at once, step aside while scrolling, closed while answering · 33 the
field, 1–5 lines, send on return · 34 the prompt („Kérdezz Atlastól… · Hallgatlak… · Leírom… · Kérdezz a fájlról… ·
Kérdezz a képről…", the credit price on Free) · 35 „+" opens the attach sheet (label) · 36 the mode opens its menu
(„Válaszmód: …") · 37 the microphone: record and stop, dimmed when unavailable, closed while writing down (labels) · 38
send when there is something to send, closed while answering · 39 the file in the field with its remove button · 40
the picked photos with a remove button each (labels).

**Mode menu** — 41 Magától vált · Alapos · Gyors with their line, the chosen one marked and selected, a tap outside
closes.

**Conversation list** — 42 the dim closes it („Lista bezárása") · 43 search: words and meaning from the server, a
spinner („Keresés folyamatban") · 44 offline: „Net nélkül csak a címekben keresek" and the title filter · 45 „Új
beszélgetés" · 46 Napok · Külön beszélgetések · Korábban, a webes appban · 47 each row: its name and time, the open one
selected · 48 rename and delete (with or without what was learned) on a long press, not for a day's own · 49 „Még nincs
beszélgetésed." / „Nincs ilyen beszélgetés." · 50 „Atlas beállításai" · 51 search results: Találatok · Hasonló téma,
the snippet with the words bold, name · time, the spoken label, „Nincs találat erre: …" · 52 a hit opens its message.

**„+" sheet** — 53 „Mit küldenél?" · 54 Fotó (with a camera and room for a photo), Galéria (the four-photo limit
toast), Fájl (the importer and its error toasts), Étel rögzítése (the capture panel).

**Settings** — 55 „Mit tud rólam Atlas" opens today's Tudás screen (row 6) · 56 five personalities, the chosen one
marked, a tap saves · 57 „Lépések kinyitva" · 58 „Javasolt folytatások" · 59 „Amit Atlas lát": Naptár, Apple Health
(read only) · 60 the head „Atlas" (old: „Boop" and its tagline „A társad, aki ismeri a napjaidat.", cut as a subtitle,
#263 text diet).

**Viewers** — 61 the photo viewer (black, pinch, swipe, „Kész") · 62 the file preview · 63 the camera, library and
file pickers: unchanged.

## Az én döntéseim (the owner may correct them)

- **His question is pressed in** (it is read, never tapped); Atlas's answer stays flat on the table (row 3 decides its
  details). The input bar is the bottom bar's „Kérdezz Atlastól" row grown into one floating tray, the pearl at its
  start; send is the one filled button.
- **The list** slides in from the left as today, a porcelain panel over a dim: search in a well, the three groups as
  shelves on trays, the open conversation pressed in, „Atlas beállításai" raised at the foot.
- **The „+" sheet** is a Porcelán sheet with four doors on one shelf. Galéria and Fájl have no clay icon yet: after the
  OK two new icons are made (`gallery`, `file`); until then the drawn symbol stands in.
- **The mode menu** is a small floating tray with the chosen mode pressed in.
- **One scene**: the empty page and the settings sheet both use the existing `beszelget` scene (two different
  screens); no new scene.
- **Visible „Boop" → „Atlas"** in the new frame only („Atlas beállításai", „Atlas saját hangja", the head's default
  name); the old screens keep their words.

## New patterns (to `kanon.md` §10 after the OK)

1. **Chat page** (`PChatTopBar`, `PChatMine`, `PChatComposer`): his words pressed in on the right, Atlas flat on the
   table, the input bar the bar's Atlas row grown into a floating tray.
2. **Side list with search** (`PChatDrawer`): a panel from the left over a dim, the search in a well, shelves by group,
   the open one pressed in.

## Pictures

Two new clay icons, `gallery` (a small stack of photo prints) and `file` (a sheet of paper with a folded corner), round
`ch1`, `round_cap_usd` 0.10. Ledger committed before this run: **9.37 USD** (the OK message said 9.67 by a miscount); with this run at most **9.47 USD**, spent 0.018 of the 10 USD
ceiling (under `TOTAL_TARGET` 9.8, no script change). Wired through `PCIconSet.keys` (`photo.on.rectangle.angled`,
`doc.text.fill`) and `kepek.md` §3.

## Kész, ha…

- [ ] Parity: 63 / 63 rows *megvan*, each with a still or a test.
- [ ] Switch off: the old chat unchanged (app tests pass; one still).
- [ ] Door: with the switch on and the door closed the chat is today's chat; with `-pcChat YES` every entry lands on
      the new frame (stills / code paths above). A test pins `PChatDoor`.
- [ ] Looks: light and dark, the largest accessibility size, the smallest iPhone, empty / sending / failed / offline;
      Reduce Motion.
- [ ] VoiceOver: every control labelled, the cut date carried by the head's label, the figure hidden.
- [ ] Canon: neutral, one scene, symbols through `PCSymbol`, controls drawn; checked against `kanon.md`, `kepek.md`,
      `docs/IZLES.md`.
- [ ] Speed: lists lazy, nothing heavy at open (the search model is built on the first letter, as before).
- [ ] Gates: `xcodebuild test` BoopKit and Boop; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors.
- [ ] Books: `terkep.md` row 2 `kész` (door waits for row 3), `kanon.md` §10, `kepek.md`, `docs/features/boop-ios.md`,
      roadmap + milestone, decision in `14-decisions.md`.
- [ ] Shipped: merged to main. **Phone install: not in this run** (owner, 2026-12-19: „majd telepítjük később").

## Amire most adsz engedélyt

Merge to main (behind the switch and the closed door: nothing changes on the phone) · two new icons for at most 0.10 USD
(eddig 9,37, ezzel legfeljebb 9,47 dollár; a jóváhagyáskor tévesen 9,67 → 9,77 szerepelt, a napló a 9,37-et adja; elköltve 0,018) · no phone install · no files of another session.
