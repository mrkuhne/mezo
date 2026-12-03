# RPG concept art, round 1 (`mezo-r36n9.247`, 2026-11-30)

Throwaway still pictures for a **separate** pixel-art life-RPG app next to Boop (decision #159). Boop is untouched and
nothing here is product code. All world, names, characters and art are original; every value is an invented example.

- `attekintes.png` shows all seven. `1` and `2` are the same canteen in two styles (16-bit with modern light, 220 × 478
  art pixels; chunky retro with 32 colours, 146 × 318). `3`–`7` use the 16-bit style.
- Redraw: `python3 scenes.py [name]` (Pillow only; macOS, the lettering is the system Geneva font at 10 px). A product
  would need its own licensed pixel font.
- `Viewer.swift` is a swipe-through viewer, compiled with `xcrun -sdk iphonesimulator swiftc -parse-as-library -target
  arm64-apple-ios18.0-simulator`; launch argument `-page 0…6`. Checked on the iPhone 18 Pro Max simulator only.
- Not done: motion, tapping, sound, other screen sizes, Dynamic Type, VoiceOver. Owner's pick: 16-bit (decision #160).

## Round 2 (2026-11-30, `kor-2/`, `round2.py`)

The owner chose 16-bit and the warm colours, rejected the battle (`4-csata.png`, kept as history) and logging by dialogue
(decision #160). 17 pictures, `kor-2/attekintes.png` shows the first screenful of each. Interface windows moved from navy to
warm plum (our call). Workout `03`–`06` copy the main flow's controls from `ios/Boop/Edzes/WorkoutPlayer.swift`: two drag scales,
reserve stepper, plan line, set list, rest bar + verdict + next, three questions, the twelve menu rows. **Not drawn yet:**
technique / challenge steps, editing a logged set, the swap / records / note sheets, the briefing, the ceremony, offline
and error states. `02`, `07`, `12`, `15` are tall and scroll. Labels on other pages are partly examples, not a parity list
(e.g. the „Mikor?” chips, the Edzés and Alvás tabs). Redraw: `python3 round2.py [name]`. `Viewer.swift` takes
`-page 0…16`; bundle the `kor-2/[0-9]*.png` files only. Checked on the iPhone 18 Pro Max simulator only.

## Round 3 (`mezo-r36n9.247.1`, `kor-3/`, `round3.py`)

Clean dark interface over pixel scenes, and a cast you can talk to (decisions #161, #162). A tryable SwiftUI prototype
with 19 screens; `kor-3/attekintes.jpg` shows them all, `kor-3/kepek/` one by one. The owner's first feedback
(2026-12-01) asks for a living world: lights, parallax, real weather and time of day, and characters that move. **Only the
Kantin is alive so far** (section below); the other pages are still pictures. **Approved on 2026-12-01:** the living Kantin (#166) and the Sleep Cycle-like look
(#167). The cast (names open) and the weather provider are **not** decided. #167 also asks for six areas of Boop with no
functional difference, so the on-purpose differences listed below no longer hold inside those areas. Nothing under `ios/` changed and nothing is product code.

- **Run:** `kor-3/build.sh <simulator udid> [screen] [launch arguments]` (Xcode 26 or newer, iOS 26 target, no Xcode project). Screens:
  1 valley, 2 cast, 3 profile, 4 conversation, 5 gym room, 6 set, 7 rest, 8 three questions, 9 exercise menu,
  10 canteen, 11 food sheet, 12 food draft, 13 quick log, 14 check-in, 15 sleep, 16 statistics, 17 Évad path,
  18 journal, 19 character sheet. 20–28 are the places, in the order of `Place` in `Data.swift` (extra to the 19).
  `-atEnd YES` is a test switch that opens pages at their bottom; on some pages it leaves the scene sharp.
- **Code:** `App/Kit.swift` (type, icons, glass, `BlurWheel`, `ScenePage`), `Data.swift` (cast, quests, places),
  `App.swift` (navigation), `World.swift`, `Gym.swift`, `Food.swift`, `Life.swift`.
- **Art:** `kor-3/art/`, native-size pixel PNGs without lettering, redrawn with `python3 round3.py [name]`. The
  prototype enlarges each by a whole number first, then fits it smoothly to the phone's width.
  `muhely-*.png` are contact sheets. `TERV.md` has the cast proposal, its relation to the old team and the design plan.
- **Really works:** tabs, places on the map, half and full sheets, scrolling, sideways cards, the draggable wheels
  (tapping a workout number is meant to open the keyboard), a whole workout with rest and questions, seven of the twelve
  menu rows (one set more or less, another exercise now, later, skip, finish; the rest say they are not drawn), the food
  amounts, the check-in, water, taking or declining a quest, and the two scripted questions of each character.
  Nothing is stored, nothing is sent, and there is no AI.

**Labels taken from Boop's code:** the workout's main flow from `WorkoutPlayer.swift` (read directly); the food sheet and
draft, quick log and check-in were spot-checked against their sources, and other Boop labels come from a parity list that
was not fully re-checked.
**Differences from Boop, on purpose:** weight and reps are vertical wheels, where Boop has scales; the rest clock is a
wheel; talking to Boop about food or sleep became talking to Béni or Szunya; deep sleep is at the **bottom** of the
sleep curve (Boop has it on top); the journal is its own tab. The set verdict is a simplified stand-in, not Boop's rule.

**Examples only, with no Boop source:** every character's text and answer, quests and their rewards, lanterns, memories,
the traits on the character sheet and their bars, the sleep score „84 · Nyugodt éjszaka” and the sleep tiles, the whole
statistics page, the season's name, stops and cards, the map hint, the canteen's „Ablakok” and „Most” lines, the picker
„Melyik jöjjön most?”, the finished-workout page, and all toasts. All values are invented.

**Not drawn:** technique and challenge steps, editing a logged set, note, swap, records, technique and briefing sheets,
the workout ceremony; tabs other than the first one in the gym, canteen, sleep and Évad; muscle load, „Következik” and
„Hol tartasz” in the gym; meal details, pending cards, drinks, recipe, pantry, barcode and usuals pages, allergens, adding
to a draft; the check-in's question of the day; the evening close, writing in the journal, sport, weight, supplement,
manual sleep, expense and reminder sheets; the shopping list; the weekly review; kímélő mode; offline, loading, empty
and error states; sound; money and mail (no character or place yet).

**Checked:** all 19 screens and seven of the nine other places (the gym and canteen are screens 5 and 10) on the iPhone 18 Pro Max
simulator. Scrolled ends were looked at on screens 1, 2, 3, 5, 8, 10–13, 15, 16, 18 and 19. Tried by touch: starting
a workout, dragging the weight and the reps wheel separately, logging a set, closing the player, scrolling the gym and
canteen pages, „+” and from there the food half sheet, switching tabs. Smallest iPhone (SE, 375 pt): every screen except
10. Large text (accessibility-large): 1–4, 6–8, 10 and 12–15, plus 19. Reduced motion: the valley is pixel-identical
one second apart; screens 7, 14 and 17 were viewed as stills.
**Not tried by touch:** the check-in wheel, the keyboard on a number, the menu actions, saving the food draft, the
finger readout on the charts, the edge swipe back. **Not checked:** VoiceOver, the largest text sizes, measured contrast
(viewed only), scroll performance, a real phone.

## The living Kantin (`mezo-r36n9.247.1`, 2026-12-01, `living.py`, approved by the owner, #166)

Screen 10 is now a moving scene. `kepek/elo-kantin-allapotok.jpg` shows eight hours and weathers (top: 6:48, 12:00, 17:36
and 22:00, clear; bottom: rain 10:00, snow 15:00, fog 9:00, storm 21:00); `kepek/elo-kantin-mozgas.jpg` shows one
run, about 1.2 seconds or more between the pictures. `kepek/10-kantin.jpg`, `attekintes.jpg` and Béni's profile still show the old still Kantin.

- **Art:** `python3 living.py [--sheet out.png]` redraws the Kantin as separate pieces in neutral light and 16 idle, walk
  and gesture frames for all eight figures (`art/living.png`), plus a surface map that says which way each pixel faces
  (`living_n.png`) and the piece list (`living.json`). The old scenes and `round3.py` are untouched.
- **Code:** `App/Living.metal` (light, the view outside, air), `App/LivingView.swift` (drawing, pausing, touch, test panel),
  `App/LivingWorld.swift` (hours, weather, everyone's round). `build.sh` compiles the shader.
- **Light:** each art pixel has a place in the room. The sun or moon shines through both windows, moves with the hour, and
  the counter, tables, stools and people block it. Lamps, stove, candle and Boop light what is near; they come up as it darkens.
- **Depth:** landscape, glass, wall, furniture, people, lamps and a front plant move by different amounts, and the floor
  stretches between them, on scroll, on a sideways drag and in a slow drift. This is layered depth, **not** parallax
  mapping with a height map. Phone tilt is coded but never ran (the simulator has no tilt).
- **People:** Béni, the hero with Boop, Derű, Ambrus and Vilma walk fixed rounds, breathe, blink, work or sip. Tapping one
  of the cast opens their profile. Their rounds are a timetable, not AI, and do not depend on the hour.
- **Time:** the phone's clock. **Sunrise 6:30 and sunset 18:30 are made up**, the same all year; the moon has no real phase.
- **Weather:** seven made-up states, chosen only in the test panel (the sliders button, top right), starting with clear.
  **It is not live: the prototype has no network or location code and no field for a city** (decision #164).
- **Test panel and arguments:** hour slider, „Mostani idő”, a whole day in half a minute, the weathers and measured
  speed. Arguments: `-hour 21.5 -weather clear|cloudy|fog|rain|storm|snow|wind -panel YES -lapse YES -look -1…1`.
- **Stops when not seen:** under a sheet or cover, when another page is on top, when the head is scrolled away, and when
  the app is not active. Reduced motion shows one still picture with the right hour and weather. Low Power Mode asks for 15
  instead of 30 frames a second. Lightning is one soft swell about every nine seconds, not a strobe.

**Checked** (iPhone 18 Pro Max simulator unless noted): frames over time at 17:12 and through the time lapse; stills of
all seven weathers in at least one hour; drag sideways, the „Derült” and time lapse chips, closing the panel, tapping Béni.
The log showed drawing stop under the „+” sheet, after scrolling away and after opening a profile. On the final build it
logged no drawing with the food sheet open (screen 11), stopped when another app came to the front, and went on after
coming back. Reduced motion, also on the final build: two pictures four seconds apart are identical below the status bar.
The SE and the contrast samples ran on the final code; most other stills and touches came just before the last small fix. Smallest iPhone (SE) and SE with accessibility-large text,
with and without the panel. White text contrast, sampled against the lightest 3% of the ground it sits on, at 12:00 snow,
12:00 clear and 17:36 clear: title at least 13:1, small label at least 8.8:1, beside the clock at least 7:1.
**Measured, simulator only:** 30 frames a second, about 0.3–0.4 ms processor and 0.1–0.2 ms graphics time per frame
(the app's own drawing, on the Mac's chip).
**Not measured:** battery, heat and frame rate on a real phone. **Not checked:** tilt, VoiceOver, Low Power Mode,
dragging the hour slider, coming back from a sheet, a scroll or another page, a lightning swell caught in a picture, contrast in
every other state, the largest text sizes.

**Weather provider, not chosen** (their public terms were read on 2026-12-01; no weather or city lookup was requested). Any
service called straight from the phone also sees its IP address. *Open-Meteo*: free for private non-commercial use, no key;
it can turn a city name into coordinates, so it would get the city name first, then the city's coordinates; credit
required; its logs may hold IP addresses and coordinates, and logs are deleted after 90 days. *Apple WeatherKit*: included in the paid
developer membership (500,000 calls a month); needs credentials and Apple's credit line; its page names no city search, so
the city's coordinates would have to come from elsewhere. *MET Norway*: its terms name no fee or key; it wants
coordinates and a contact email or website with every request, and logs the IP address and coordinates when called directly.
