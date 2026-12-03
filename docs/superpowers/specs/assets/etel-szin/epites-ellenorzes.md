# Étel szín és élet — build check (step 9, `mezo-r36n9.229`)

One check round on the finished build of `feat/boop-etel-szin` (steps 4–8 plus the step 9 fixes), 2026-12-02.
Simulators: iPhone 17 Pro Max and iPhone SE (3rd generation), iOS 27.2, the app's preview data (invented content;
the preview's meal photo is a drawn plate). Screenshots stay in the session scratchpad; the ticket notes 47–64 hold
the details. „Not checked" items are listed at the end; nothing there is reported as passed.

| Item | How | Build | Result |
|---|---|---|---|
| A1 Ma, Receptek, Kamra, Hét, menu, pantry drawer | side by side with `kor1-vegso-*`, `kor2-vegso-*`, by eye | step 4–7 commits | Same tones, layout and marks; content differs (preview data). Value changes: meal picture 60 pt (spike record, not the plan's 68); „Bevéve", „Kihagyom" → soft white (calculated 3.36 / 3.93) |
| A2 Step 8 inventory | 14 rows on Pro Max, default size | `56f72f356` | Calm green, readable, macro tiles coloured; the score and blood-sugar drawers were dark → fixed (`56f72f356`) |
| A3 Picture order | `EtelPictureTests` (incl. `theMealHeadAsksForTheRightLargePicture`), pictures | `63b707ddb` | Own photo → one recipe's photo → drawing (row) / painted sky (meal head) |
| A6 Sizes | SE default, XXXL, AX5 on Ma, Receptek, Kamra | step 4–6 commits | Nothing cut or overlapping, no word broken; Kamra add buttons 2 × 2 and whole at AX5. Exception: the shared tab bar's own labels |
| A7 Grep | spike-remnant gate, visible „Mezo" | final | Empty |
| B1 Contrast | word-contrast tool on ~60 screenshots (it reads about 12 % low, validated on a known image) | step 4–8 | Fixed: placeholders 2.1–2.7 → white 70 % (pantry form 90 %), quiet „Kiveszem" 65 → 75 %, day drawer number. Remaining low readings are marks, disabled buttons, text under the header fade, the shared tab bar and the shared day-curve hour labels at AX5 (2.9, follow-up) |
| B5 Increase Contrast | pictures, Ma and Kamra | `9c8313bf4` | Secondary text full white, stronger card edges |
| B6 Colour blindness | protan, deutan, tritan, greyscale (approximate matrices) on Ma, Hét, Kamra | step 4–7 | Protein and carbs close in hue under protan/deutan; told apart by order, gap, legend and the grams in words. Tones, groups and NOVA carry words |
| C2, C3 Photos | `FoodPhotoStoreTests`, `EtelPictureTests` | final | Pass (see E1) |
| D1 Parity | per page: actions, labels, hints, traits compared with main's file; taps, swipe on screen | step 4–8 | Unchanged except the plan's changes (day ahead: no tap, no button trait; spoken bar labels add macro shares) |
| D2 Other rooms | Pénz, Energia, Alvás, Nap on plain main `19213de55` vs the branch | `9c8313bf4` | 0 pixels differ by more than 3/255 |
| D4 Server | `git diff origin/main -- backend api` | final | Empty |
| E1 Suites | full Boop and BoopKit, session-owned simulator | final | See the ticket note of step 9; the only failure is `mezo-r36n9.271` (also on plain main) |

**Not checked in this round:** B2 spoken VoiceOver walk (labels checked in code only), B3 Reduce Motion, B4 Reduce
Transparency, C1 Instruments with 30 large photos, C4 a real network cut (phone, step 10), A4/A5 states and pages not in
the preview (waiting and failed captures, past weeks, menu from the Sunday review, approved/seeding/missing menu, all 17
groups side by side), step 8 rows at SE and the large sizes, the long-press menu on a meal row (the simulator tool's
long-press showed no menu; its code is unchanged from main).
