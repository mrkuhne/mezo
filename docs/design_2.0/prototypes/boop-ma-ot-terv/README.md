# Ma oldal — öt terv (throwaway simulator spike, mezo-r36n9.427)

Owner request 2026-12-13: five different designs for the **Ma** page from his own references and principles.
Nothing in the shipped app changes; this folder is a self-contained spike (it cannot and does not import BoopKit).
This is a **different direction from the Atlas look** (graphite + watercolour drawings, mezo-r36n9.419/.421): real
photos instead of drawings, and a dominant colour per section. The owner decides after seeing the five.

## The owner's principles (verbatim)

- naturális színek
- irl igazi stock képek
- clean minimalistic design színekkel
- smooth edges
- három domináns szín (domináns szín, bézs / tört fehér) – többi színt az IRL képek
- domináns szín mindig változik – Ma rész sötét barna, kaja sötét zöld, edzés sötét narancssárga, napló sötét kék,
  de a bézs / tört fehér marad mindenhol háttérben, és ahova átlépsz az appban, a színből már tudod, hogy hol vagy
- különböző színekkel jelöljük az eltérő egységeket

His five reference pictures: glass tiles floating on beige (NAYDA) · "Good Morning / Stay Present" (white, tinted
unit tiles, thin ring) · "Calm / Kit" palette study (sage, moss, mist, ivory, sand) · dark dashboards with trees as
data · "Luma" (real photo hero with a question and a dial).

## Palette used in the spike

| Role | Colour |
|---|---|
| Ground (off-white) | `#F7F3EC` |
| Beige (cards, tiles) | `#E9E0D2`, deeper `#DDD1BF` |
| **Ma — dominant dark brown** | `#4A3426`, soft `#6B4A35`, sand accent `#B08D6E` |
| Ink | `#2B211B`, secondary `#6F6258`, tertiary `#A2968B` |
| Unit: Kaja — dark green | `#2F4A3A`, tint `#DCE5DA` |
| Unit: Edzés / Sport — dark orange | `#B5531F`, tint `#F1DCCB` |
| Unit: Napló (check-in, esti zárás, journal) — dark blue | `#23405C`, tint `#D9E1EA` |
| Unit: Test / Egészség / Alvás — **my proposal, not decided by the owner**: deep wine | `#6A2E3A`, tint `#EBD9DB` |

Corner radius 28 (cards), 22 (tiles), capsules for buttons. System fonts: serif for the Boop headline, rounded
digits for figures.

## What the Ma page does on main (parity list — every design keeps all of it)

Source: `ios/Boop/Ma/MaPage.swift`, block order `ios/Boop/Ma/MaSections.swift:12-23` (investigator report 2026-12-13).

0. **Fej**: date („Dec. 13., Vasárnap”), calendar button (day picker), account button („Fiók”); three dials
   **Terhelés · Regeneráció · Alvás** (percent, name, caption) — each opens its score page. Past day: pill
   „Vissza a mai napra”. No data: „Nincs mai adat”.
1. **Hibakártya** (offline / failed): „Nem frissült — nincs net.” + „Újra”.
2. **Boop üzenete**: face, „BOOP”, „ma 07:42”, serif headline, body ≤ 5 lines, pill „Beszéljük meg →” (opens the
   chat); quiet row „Boop a tegnapodról” + preview (opens the day review sheet).
3. **Tanulás** (today only): Monday „A heted” (range, title, ring done/steps, „N gyors kérdés vár”, streak chip,
   „Kezdjük” / „Folytatom”); other days „HETI TANULÁS” (week range, signed kcal figure, headline,
   „old → new kcal”, seven day dots H K Sz Cs P Sz V, „Megnézem”, „Rendben”).
4. **„A mai napod”** — three slides: **KAJA** (pill „N pont”, „1 240 / 2 400 kcal”, three macro bars in grams →
   Kaja room) · **SPORT** (time pill, title, „6 gyakorlat · kb. 60 perc”, „Indítás” or „Kész”, „6 240 lépés” with
   a tick bar → Edzés) · **EGÉSZSÉG** (ring „n/m normál”, headline, subline → Test).
5. **Szokások** (today only): chip, two chain halves (reggeli / esti), „Most jön” row with the next habit and its
   anchor line, tick; head opens the Szokások room.
6. **Rutin**: running scene — chips „Rutin”, „N. hét / M”, serif title, weeks road, weight „82,4 kg”, „cél 78,0 kg”,
   sparkline (solid history, dashed projection), three figures („kcal edzésnapon”, „alvás · 22:30”,
   „N× edzés a héten”); other states are one card. Opens the Rutin page.
7. **Szakértők** (premium): chips „Szakértők” + lead expert, experiment ring + prediction dots,
   „Kísérlet · egy mérés hiányzik”, „Jóslatok: 9/12 bejött”, „Most jön” question with „Igen” / „Nem”,
   „+N további ma”.
8. **Idővonal**: entries in clock order (sleep first) — time, title, detail, icon, macro chips, sleep score;
   planned entries marked („Még hátravan”). Titles: Alvás, Reggeli check-in, meals, workout, Esti zárás, Lefekvés.

Spine (unchanged in every design): tabs **Ma · Napló · Edzés · Test**, the **+** (Rögzítés), and the
„Kérdezd Boopot” bar above the tab bar.

All sample content in the spike is **invented** (never the owner's real data).

## The five designs

| # | Name | The idea in one line | Closest reference |
|---|---|---|---|
| 1 | **Nyitókép** | A big real photo opens the day; Boop's message sits on it in a frosted panel. | Luma |
| 2 | **Csempék** | The whole day at a glance in soft tiles; one brown tile, unit tiles in their own colour, photo tiles. | NAYDA glass tiles, Calm Kit |
| 3 | **A nap útja** | The page is the day's path: a brown line with round photo stations; everything hangs on the time it belongs to. | fluid canvas |
| 4 | **Lapozó** | One big stage of swipeable photo cards (Kaja, Sport, Egészség), everything else in quiet colour-coded rows. | Good Morning / Stay Present |
| 5 | **Napív** | A dark brown block on top with the day's arc and the three scores; calm beige rows under it. | Luma dial, the dark tree dashboards |

## What each design does differently (short)

- **1 Nyitókép** — the photo fills the first screen, the date and the two buttons float on it, Boop's message is a
  frosted panel on the photo; the three dials are brown; „A mai napod” is a row of photo cards in the unit colours;
  the Rutin is the page's one dark brown card under its own photo; the timeline rows carry round photos.
- **2 Csempék** — no hero photo; one brown tile (Boop), three dial tiles in the **unit colours**, Kaja / Egészség /
  Sport / Szokások / Heti tanulás / Rutin / Szakértők as tiles with soft uneven corners; „Boop a tegnapodról” is a
  photo tile; the timeline is a row of small tiles (done = filled with the unit colour, planned = dashed outline).
- **3 A nap útja** — Boop speaks openly on top, then the dials with the health check; the timeline becomes the page:
  each station (round photo ringed in the unit colour) carries what belongs to that time (reggeli lánc, the day's
  food budget at lunch, the workout card at 17:30, esti lánc at the evening close); the long-running things
  (Rutin, Heti tanulás, Szakértők) come after the path.
- **4 Lapozó** — cream page, Boop's headline is the opening line with no card; the scores are one strip of thin
  rings; one big stage of tall photo cards; a colour-coded **„Most jön”** queue collects the next actions from every
  area (habit tick, expert question Igen / Nem, Heti tanulás Megnézem / Rendben); Szokások / Rutin / Heti tanulás /
  Szakértők are four tinted tiles. **Cost:** the Rutin's three figures and the habit chains' detail are one tap deeper.
- **5 Napív** — a dark brown head with a real landscape toned into it, the day as an arc (done part bright, events
  as dots in the unit colours, „most” as the sun), Boop inside the arc, the scores as figures with thin bars;
  under it the timeline as chips and every area as a band with its unit's colour block on the left.
  Fewest photos of the five (only the head).

Open points the owner has not decided: the colour of **Test / Egészség / Alvás** (deep wine here is a proposal),
whether the three dials wear the Ma brown (1, 3, 4) or the unit colours (2, 5), and the icons (plain system signs in
the spike; the shipped app uses drawn ones).

## Pictures

`kepek/ot-terv-egymas-mellett.jpg` (the five first screens) and `kepek/terv-N-*.jpg` (each design top to bottom),
simulator screenshots of iPhone 17 Pro Max, 2026-12-13.

## Build and run

No Xcode project: `build.sh` compiles the Swift files with `swiftc` for the simulator, assembles `build/MaOtTerv.app`
(git-ignored), copies the photos into it, signs ad hoc and installs it on the session's own simulator.

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
docs/design_2.0/prototypes/boop-ma-ot-terv/build.sh <simulator-udid>          # build + install
xcrun simctl launch <udid> io.mrkuhne.boop.spike.maotterv -terv 1             # 1…5
```

Launch switches: `-terv 1…5`, `-scroll <points>` (start position, for screenshots), `-valto NO` (hide the switcher),
`-allapot offline` (show the „Nem frissült — nincs net.” card). Inside the app the small „1 / 5” capsule at the top
right opens the list of the five designs. Take one screenshot per launch (`xcrun simctl io <udid> screenshot`).

## Photos

Real photos, **nothing downloaded**: `build.sh` copies ten pictures from the repo's own library
`../boop-ios-spike/BoopSpike/Res/` — `reggelfeny`, `zab`, `csirke-sq`, `edz-sulyzo`, `aura-erdo`, `nap-ebredes-sq`,
`aura-alkony`, `nap-lista`, `aura-futas`, `taj`. All are **CC0** (Unsplash pictures uploaded to Wikimedia Commons);
sources in that folder's `CREDITS.md` and in the original list at `9d70189f9:docs/design_2.0/prototypes/kepes/foto/CREDITS.md`.
They are 960×720 / 1200×800 / 480×480 crops, so the big cards are a little soft — a chosen design would need
sharper pictures. A missing photo falls back to a quiet tone, so every design is still right with no photo at all.
