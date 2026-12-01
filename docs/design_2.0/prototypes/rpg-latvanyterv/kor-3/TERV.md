# Round 3 build notes (`mezo-r36n9.247.1`, decisions #161 and #162)

**State 2026-12-01:** the art is drawn (`art/`, from `../round3.py`; contact sheets `muhely-*.png`). **The SwiftUI
prototype is not started; no screen, no simulator and no owner feedback yet.** Everything below is our proposal. The
parity list taken from Boop's code is in the series' shared notes folder: `rpg-kor-3-paritas.md`.

## Proposed cast (all names open to the owner)

| Who | Place | Function (nobody else does this) | Sees | Voice | Example questions |
|---|---|---|---|---|---|
| Boop | goes with you; camp fire | the whole day: what matters now, who to ask | a summary of every area | warm, short, never lectures | „Mi a legfontosabb ma?” · „Kihez forduljak, ha fáradt vagyok?” |
| Falat Béni | Kantin, shops at the Piac | food: today's plate, recipes, menu, shopping list | meals, pantry, recipes, day budget | curious gourmet, never scores a plate | „Mi fér még bele ma?” · „Mit főzzek a kamrából?” |
| Vas Vilma | Vaskohó | the gym: today's workout, sets, the block | gym sets, records, block plan | firm, calm, never pushes | „Mehet ma a nehezebb súly?” · „Mivel cseréljem le ezt?” |
| Mocor | Homokpálya | sport, and how sport and gym load fit in one week | sport sessions, weekly load | lively, no guilt | „Belefér holnap a röpi?” · „Túl sok ez a hét?” |
| Szunya | Otthon | sleep: timing, the night, winding down | sleep, bedtimes, resting pulse | quiet, a bit mysterious, never scolds | „Mitől aludtam jobban?” · „Mikor feküdjek le?” |
| Derű | Kert; keeps the Napló | how you feel: check-ins and journal lines | check-ins, journal | warm, asks for your own words | „Mi változott a kedvemben?” · „Miről írtam a héten?” |
| Ambrus | Hajnaltorony; keeps the Évad | the season: goal, path, what is next | season, weeks, goal | patient map maker | „Hol tartok az úton?” · „Mi jön a könnyítő hét után?” |
| A Szkeptikus | Csillagvizsgáló | tests a claim: other explanation, experiments | the evidence behind one claim, when asked | dry; never starts a talk | „Mi más magyarázhatja?” · „Mennyire biztos ez?” |

- **Béni is Falat and takes Falat's voice and job.** Vilma takes only the gym half of Mocor; Mocor keeps sport and the
  weekly load. Derű and Ambrus are round 1's unnamed villagers. The host is Boop.
- The Piac has no keeper of its own (two voices about food would overlap). The Szkeptikus is never in the daily flow: you
  visit, or tap „Mit mond a Szkeptikus?” under another answer. Pénz and Levél have no character or place.
- Quests are offered, never assigned („Elvállalom” / „Most nem”), expire quietly, and pause in kímélő mode. A finished
  one changes the valley (a new banner, a lit lantern), so progress is seen in the world instead of points.

## Design plan

- Navigation: floating glass bar Völgy · Társak · Napló · Te, plus a separate round „+”. Évad opens from the tower, sleep
  from Otthon, Boop from the light beside the hero. Place names on the map are glass capsules in SwiftUI.
- Ground: near black with two soft glows, tinted by the current place. System type, light large titles. Thin outlines,
  strongly rounded cards, real `.glassEffect` / material. Own line icons; no SF Symbols except chevrons and arrows.
- Where the styles meet: the scene is the page head, fades into black, and blurs as you scroll; it also blurs behind a
  sheet. `scrollTransition` blur on neighbouring carousel cards. Scenes are 220 px wide (2 pt per pixel on a 440 pt
  phone), always `.interpolation(.none)`. `boop_s` is an animated overlay (it is not baked into any scene), except under
  reduced motion.
- `BlurWheel`: vertical, sharp centre, blurred and dimmed neighbours, drag + snap, VoiceOver adjustable action. Used for
  weight and reps side by side, the check-in, and the rest clock (blurred next and previous second).
- Pixel progress: `bar_0…5` (a plate pair per finished exercise), `bloom_0…4` (check-in flower), `lamp_on/off` (quests),
  season node positions in `R.season()`'s `P`. Sleep: ring around the bedroom window, small ring in the bar on scroll.
- Charts: tested stage colours dream `#d98a3a`, light `#5f8fe0`, deep `#7a4fd0`. Colour-blind separation and contrast
  pass; **the validator still fails `#d98a3a` (lightness 0.701, outside the band)**, so darken it and re-run
  it. Awake = white. Always label stages in words.
- Launch argument `-screen 1…19` for screenshots. Build like `../Viewer.swift`, bundling `art/*.png`.
