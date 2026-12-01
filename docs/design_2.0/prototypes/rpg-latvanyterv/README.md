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

## Round 3 (`mezo-r36n9.247.1`, `kor-3/`, `round3.py`) — in progress

Clean dark interface over pixel scenes, and a cast you can talk to (decisions #161, #162). **Only the art is drawn so far;
the SwiftUI prototype with the 19 screens is not started, and nothing was checked in a simulator.**

- `kor-3/art/` holds native-size pixel PNGs: 12 scenes without lettering (`s_*`; garden, observatory, tower room and
  market are new, the village is redrawn at dusk, the rest are reused), 8 portraits (`p_*`, seven characters and the
  player), front and back sprites (`w_*`), Boop, item pictures and progress art. Redraw: `python3 round3.py [name]`.
- `kor-3/muhely-helyszinek.png` and `muhely-szereplok.png` are contact sheets, not screens.
- `kor-3/TERV.md` has the proposed cast (names open), how it relates to the old team, and the design plan.
