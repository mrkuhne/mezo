# Atlas · Porcelán — the canon (final, owner 2026-12-18)

> „megvan az elfogadott prototípus. a mostni Atlas Porcelán, ez lesz a végleges UI megoldás … Az amit felépítettünk az
> öt fő oldalra plusz vizuális nyelv, karakterek, grafikák, stílusok, design elvek, szöveg elrnedzések mind véglegesek."

Everything in §1–§8 is **settled**: a rebuild run applies it and never reopens it. What a run may add is in §9. The
long form (reasons, rounds, stills) is `docs/superpowers/research/atlas-porcelan/01`–`07`; until the *Alap* run lands
they exist only on the branch: `git show origin/spike/atlas-karakterkepek:docs/superpowers/research/atlas-porcelan/<file>`.

## 1. The idea

The body's data as cared-for objects behind dark glass (§1a). One dark ground for the whole app, one hue per area,
one character who is the user's mirror. Visible name **ATLAS**, the companion is "Atlas"; never "Boop", "Mezo" or an
emoji in a visible string.

## 1a. The material: glass, always dark (owner, 2026-12-28, #333, `mezo-r36n9.548`)

This section wins over every older line here that speaks of white cards, a light look or „no blur".

- **Always dark.** No light look and no setting for one („nem lesz light mode"); the widgets and the live workout card are
  dark on a light phone too. `Color.vk(dark, light:)` answers with the dark colour; new tokens need no light half.
- **A card is drawn glass** (`PCGlassPane` through `PCRaised`): smoke, a slanting shine, the page's coloured lights coming
  through (`PCGlassLights` in `PCGround`). It has no live blur, because nothing moves under it: that keeps scrolling cheap.
- **Real Liquid Glass only where content scrolls under it**: header buttons, bottom bar, toasts (`PCRaised(floating:)` or
  `.environment(\.pcGlassFloat, true)`). Frosted strips: the header's shelf, the chat's head, `PCFootFloor` under a sheet's
  pinned buttons. Never a real glass or a material on a card in a scrolling page.
- **The edge is a hairline** (0.6 pt, light top-left, fainter bottom-right). A thicker one was refused („nagyon bumbszli").
- **Use the kit's surfaces**, never a hand-made `PC.tile` / `PC.ground` fill on a card: it reads as a solid patch in the
  glass. A small pill on a card is `PCGlass.chip`.
- **Reduce Transparency** falls back to the solid porcelain surfaces; the kit does it, a hand-made surface must too.

## 2. Grammar (binding)

1. **Raised = tappable · pressed-in = read-only · flat = text.** `PCTile` always opens or does something; `PCWell`
   only shows. Never a raised tile that does nothing, never a tappable well.
   **The relief is quiet** (owner, 2026-12-23, #312: the first one „picit ilyen gyurma feelinget ad", then „Legyen
   50%"): the light and shade around a raised surface, inside a pressed-in one and on a round icon seat keep half of
   their first strength (`PCRelief`, `BoopDesign/Porcelan/PCRelief.swift`). Never strengthen a shadow locally to make
   a piece stand out; shapes, colours and the drawn objects are not part of it.
2. **One hero per page**: the scene card (or the page's gauge), at most one primary action. Everything else is quieter.
   On Ma the lead has no card: the figure and the message stand in the page's drawn landscape (`.pcLandscape(.dusk)`; owner,
   2026-12-31, #348). Drawn, never a photo; the words must stand on the hills, not on the sky.
   The figure stands right, the words left; nothing is drawn around the three rings, which have no card. Terhelés and
   Regeneráció have their own (`.peaks`, `.lake`), Alvás `.night`. The other four tabs have
   their own too: Étel `.fields`, Napló `.valley`, Edzés `.canyon`, Test `.aurora`. The figure looks towards the words: never
   mirror a picture. Inside a landscape `pcOnLandscape` is true: a lead that has a pane elsewhere draws none there (and gets it
   back under Reduce Transparency), only a foot panel with numbers keeps its own. Rich colours and small details (pines, a tiny
   house) at the edges, never flowers. The numbers of the first four: `PCLandscapeDrawings.swift`, exported by
   `docs/superpowers/research/atlas-tajak/export.cjs` (change the drawing there, not in Swift); the tabs' four are drawn in
   Swift, `PCLandscapeTabs.swift`.
3. **One coloured card per page**, in the page's hue: a tint counts only with `lead: true` or on a `PCSceneCard`. All
   other cards are clear glass; colour lives in rings, bars and icons.
4. **Another area's data wears its own hue, on its mark only** (Regeneráció teal, Terhelés rose, Alvás violet;
   szénhidrát honey, zsír blue, fehérje rose). Green and red are only small good/bad marks.
5. **Shelves over cards**: a list is open rows with hairlines on one tray, never a stack of small cards, never a card
   in a card. A swipeable row floats free with its page dots under it.
6. **Atlas speaks in its own surface** (`PCAtlasNote`, with the woven-ring mark `PCAtlasMark`) wherever intelligence shows up outside the chat.
7. **Three depths**: glance (header + hero + the one action, no scroll) → explore (3–5 groups, one idea each) → deep
   dive (pushed pages and sheets).

## 3. Colours (`PCTokens.swift`)

One ground on every page (`PCSkin`, one per main page; only the hue differs): one deep ink 121A26 with soft lights in the page's
hue, blue and rose. The light halves below are kept in the code but never shown (§1a). Five hues with the same OKLCH lightness and chroma (0.70 / 0.115, honey 0.76):

| Area | Hue (`PCHue`) | Strong light / dark | Text light / dark | Tint light / dark |
|---|---|---|---|---|
| Ma, Regeneráció | teal (`.recovery`) | 27B5A9 / 5BCDC1 | 015D56 / 9CE0D8 | D8F4F0 / 13363E |
| Étel, szénhidrát | honey (`.food`) | DDA741 / DBB066 | 694900 / E9CD9D | F9EBD4 / 3B2E18 |
| Napló, zsír | blue (`.sky`) | 64A3E3 / 83BDF8 | 205282 / AFD5FE | E0EFFE / 203244 |
| Edzés, Terhelés, fehérje | rose (`.load`) | DB8469 / F2A086 | 7B3B27 / FBC2B0 | FFE7E0 / 422921 |
| Test, Alvás | violet (`.lavender`) | A98DDB / C2A8F1 | 58427C / D8C7F9 | F0E9FF / 332C42 |

Contrast floor: body text ≥ 4.5 : 1 on every tint in both modes (measured: ink ≥ 11.3, secondary ≥ 4.9, hue text ≥ 6.7).
**A subpage, sheet or feature takes the hue of the main page it belongs to** (default for every run; where a
prototype subpage differs, as the teal weight page under Test, the owner sees both in that run). Never a sixth hue.
What a feature with no main page wears (chat, settings, sign-in) is not settled: see §9.

## 4. The frame

- **Header (`PCHeader`)**: one short pinned row: `ATLAS` wordmark · on another day the short date and „Ma" · one page
  control · calendar · settings. No page title, no date line, no subtitle, not even on scroll. Porcelán's own type
  (Outfit semibold wordmark, rounded labels).
- **No week strip on a main page** (owner, 2026-12-18, #267: „felesleges mindegyik oldalon a hétváltó sor a tetején.
  úgyis ott a naptár"). A day is chosen in the header's calendar, **`PCCalendarSheet`** (`pcSheetStyle`): the chosen
  day is pressed in, in the page's hue, as the chosen page is in the bottom menu; today is a thin ring; the page's
  marks are small dots; days to come are dimmed and closed (Edzés keeps them open to its block's end). Never bring a
  day strip back to a page's top.
- **One selected day for the whole app** (`PCChromeState.day`, nil = today).
- **Bottom navigation (`PCNavBar`)**: the „Kérdezz Atlastól" field in its own row, under it one porcelain tray with
  the five pages (Ma · Étel · Napló · Edzés · Test) and the „+". The chosen page is pressed in, in its hue. On scroll
  down the tray folds into the active page's icon and the Atlas row glides down between it and the „+"; a tap on the
  icon or scrolling up opens it. One number drives the whole move (`PCNavBarBody.p`, `PCMotion.fold`, 0.55 s), so it
  can turn back mid-way; Reduce Motion cross-fades. Main pages keep 184 pt free at the bottom.
- **Pushed pages** hide the bar, keep swipe-back, and open with the existing zoom from their card.
- **Cards run the full width of the screen** (owner, 2026-12-23, #311: „baromira tetszik hogy náluk full screen width
  minden kártya … ezt meg kéne csinálni mindenhol"; on the first cut: „tetszik"). A card that fills its page's column
  touches both screen edges, keeps its rounded corners and its relief, and its content starts on the page's margin
  (`PC.margin`, 20 pt), on one line with a bare title above it. Only the width is taken from that app: colours, type,
  character and icons stay Porcelán's. **The page keeps its side margin**; the card widens by itself (`PCWide.swift`):
  every kit card (`PCTile`, `PCWell`, `PCTray`, `PCSceneCard`, `PCAtlasNote`, `PCFieldTray`) does it with no edit, a
  hand-made card takes `.pcCard(padding:) { surface }` in place of `.background { … }` (`padding` = the side padding
  its content already has), a skeleton bone that stands for a card takes `.pcWide()`. Never drop a page's margin and
  never push a card out with a negative padding.
  **What keeps the margin:** titles and bare text; a carousel and any row he swipes sideways (`PCCarousel`, or
  `.pcNarrow()` on a hand-made one); two or three tiles side by side and a card beside the figure (they are offered
  less than the column, so they stay by themselves); controls: buttons, pills, chips, a search or text field, a
  segmented tray, a week stepper (`.pcNarrow()` on a field drawn as a well); everything in a sheet (`pcSheetStyle`,
  `PCSheetPage`); question and step pages (`PCStepPage`, `PCShowPage`, check-in, esti zárás, the wizards, meal
  logging); the conversation; the workout player; the block builder (an editor: rows he drags); pickers; the header and the floating bottom bar. A cover that is a
  page of its own (the briefing, the workout's closing, Tudás) asks for the width at its root with `.pcWidePage()`;
  anything presented from a page inherits the width, so a flow that must stay narrow says `.pcNarrow()` at its root.

## 5. Text (the „szövegdiéta")

1. Cut a text when a visual already says it or when it repeats something on screen (a headline restating the big
   number, an eyebrow restating the day, a subline restating the title).
2. Value, direction and scale are **drawn**: a dial with its band, bars, colour by direction, a small arrow.
   **It gives off a soft light in its own colours** (`PCWovenGlow`, inside `PCWovenRing`; owner, 2026-12-31, #348): only the
   filled part, painted once per value; never a second glow or shadow at the call site. The mark itself has none.
   **Every ring that measures is the woven ring of the mark** (#334, `mezo-r36n9.565`): `PCDial`, or `PCWovenRing` /
   `PCShareRing` for a seal or a share; never a trimmed `Circle`, a gradient arc or a bead at its head. What animates is a mask over
   bands painted once, never a `Canvas` that redraws on every frame. The area's own hue,
   each band a shade darker than the one before (`PCWoven.tones`, light at 12 o'clock); the five colours together only with `hue: .action` (Atlas's own). Counting a few things: pass
   `parts:` (one band each, up to ten). Over the limit the last band is `PC.worse`. A dial in a `PCWell` gets
   `.environment(\.pcGroove, PC.grooveInWell)`, or its empty part disappears.
3. Secondary actions are `PCRoundButton` icons (`checkmark`, `pencil`, `plus`, `arrow.right`, `play.fill`,
   `arrow.left.arrow.right`, `arrow.uturn.backward`); the page's one primary action may keep one short word.
4. **Nothing is lost for VoiceOver**: every removed text moves into the label / value / hint of the element that now
   carries the meaning; every icon-only button has a label.
5. Keep: values and units, names he cannot infer, Atlas's own texts, group heads only from three groups up, one-line
   empty / error / offline messages.
6. Also binding from `docs/IZLES.md`: no arrows next to values as sentences („A ↔ B"), no subtitle under everything,
   no category title the content gives away, no filler praise, Hungarian, human, short.

## 6. The character (`PCScene.swift`, `PCFigure`, `PCFigureImage`, `PCSceneCard`)

- **The character is Atlas himself** (owner, 2026-12-31, #360, `mezo-r36n9.611`): a small, chubby, matte robot in
  off-white with slate-blue joints, a dark visor with two amber eyes and no mouth, and the woven ring (`PCAtlasMark`,
  the app icon's five colours) on his chest. One figure for everyone: the profile's `sex` field feeds the calorie need
  only and never picks a picture. The man and the woman of rounds 7–8 are gone (the porcelain person of the proof was
  rejected: „nagyon személytelen”). Identity references for every new picture:
  `assets/raw/p1/pc-fig-atlas-lap-a-p1.webp` (from the thighs up) and `assets/raw/a1/pc-fig-atlas-lap-w-a1.webp` (whole body).
- **Atlas helps, he never does the user's activity** (owner: „most a robot guggol vagy fut ami szerintem furcsa”). He
  hands over, holds, times, writes down, points, greets and celebrates: the stopwatch and the bottle for a run, the
  plate for the bar, the bowl for the meal. On a check-in answer he reacts to it, he does not act it out.
- **Eyes on the user**, or on the thing he holds for them. Happy scenes close the eyes into two smiling arcs.
- **Two small motions, both from stills** (`PCFigureImage`): he blinks now and then (`<name>-pislog`, only the visor),
  and where he speaks to the user the chest ring lights up every few seconds (`<name>-ragyog`: the lit ring and a halo in its own four colours, since a
  whitish halo cannot be seen on the cream chest; `atlas_glow.py`, `mezo-r36n9.630`; shown at three quarters of its
  strength, slowly up and slowly out, about three seconds, `PCGlow`, `mezo-r36n9.641`, `.646`; a quick pass was rejected):
  the main pages, the chat, the celebrations and the full-screen openers. Both stills lie exactly over the picture, so
  nothing else moves. Still under Reduce Motion, in Low Power Mode and on the widgets. No video.
- **One scene per screen**, in the head or on the lead card. Words left, figure right (40–45 % of the card), numbers
  on a white panel in front; text never on the picture. Whole-body scenes (`PCFigure.wholeBody`) stand on the card's floor.
- The figure leaves at accessibility text sizes and while the user types; it is hidden from VoiceOver.
- 102 pictures exist (`pc-fig-<scene>`, full-screen `pc-ind-<scene>`; every scene key by group: `kepek.md` §2; what
  Atlas does in each: `08-atlas-robot-jelenetek.md`). **Reuse before you generate.** Deliberately without the
  character: sets during a workout, exercise video, small number editors, meal / recipe / pantry item pages (the food
  photo is the picture), the experts (own portraits).

## 7. Icons and objects (`PCIcons.swift`, `PCSymbol`, `PCObject`)

- **The icon set: 48 small objects in the character's own matte clay** (dusty denim blue, cream, sand, a little
  peach), `pc-ico-<key>` (owner, 2026-12-18: „Mehet a teljes készlet"). It covers the bottom bar, day and time, body,
  food and drink, movement and the common marks; the full list with what each stands for is `kepek.md` §3.
- **Every symbol in a Porcelán screen is written `PCSymbol("<system symbol>")`.** It shows the clay picture when the
  set knows the symbol and the drawn symbol otherwise, sized by the text around it. An unselected tab's picture is
  fainter, not grey.
- **Controls stay drawn** (one weight, rounded, semibold): arrows and chevrons, ticks, plus, close, pencil, trash,
  magnifier, microphone, swap, undo, the round buttons of §5.3; also the percent sign and anything smaller than a
  15-point letter. This is the approved exception to „no system icons" (#208).
- **Objects** `pc-obj-<thing>` (11, the older glazed family): the stand-in when the profile has no sex and the small
  hero of a few tiles. The family is closed: a new small thing is an icon, a new moment is a scene.
- A new icon must sit next to the existing ones and look like the same set (`kepek.md` §5). About 30 % less childish
  than a toy render (owner, 2026-12-14).
- Charts, rings and the body's muscle map stay native vector: a generated picture is never a data source.
- Never a photo on a head or card (recipes and his own meal photos excepted), never an emoji.

## 8. Motion and speed

- No page-wide `.animation(value:)`: only the seat and the dials move, content changes at once.
- Gradients are clipped or masked (`PCRaised`, `PCDial`), never filled into a shape that changes size.
- A hidden page follows a day change later, one by one; a page opened for the first time builds after the menu's dip.
- Check with `-pcSlide YES`: a day or tab change draws mostly 34–42 of 42 frames.
- Respect Reduce Motion.
- **A text Atlas has not finished has one sign: `PCWriting`** (`.block` in the place of paragraphs, `.line` in one row,
  `PCWritingMark` beside words of the page's own; owner 2027-01-02, `mezo-r36n9.634`). Never a `ProgressView`, a
  breathing mark or a bare „gondolkodom” sentence for it, and never words that will be replaced under the reader's eyes.
  Plain loading keeps `PCBone`; where Atlas reads a photo or a label the scanning looks stay. A wait for data, where
  nobody is writing yet („Még gyűjtöm a mai képet."), keeps its quiet sentence: the sign never stands for hours.
- **Every touch is felt, and only through the kit's player** (`PCHaptics`, owner 2026-12-30, decision #343): one touch, one
  haptic, on the finished tap, none while scrolling. Strength lives in one table (`PCHaptic.feel`): a notch < a tap < a
  main button. A page picks the kind, it never makes its own generator or `.sensoryFeedback`:

  | What he touches | How it is felt |
  |---|---|
  | Button, row, card | `PCPress()` or `PCPlain()` (`.tap`); a filled main button `PCPress(.primary)` |
  | A button the system draws (alert, confirmation, menu item, keyboard bar) | `PCSystemButton` instead of `Button` |
  | `Toggle`, `Stepper`, `Slider`, `Picker`, `DatePicker` | `$value.haptic()` |
  | A strip or a paged `TabView` | `$position.hapticPage()` |
  | The opening of a `Menu` or a compact date picker | `.pcOpenTap()` |
  | A tap on something that is not a button | `.pcTap { }` |
  | An outcome (saved, done, failed) | `.pcHaptic(.success / .warning / .error, trigger:)`; `PCToast` does it by its sentence |
  | A home-made ruler, dial or reorder drag | `PCHaptics.prepare()` as it starts (`.choice` when something is picked up), `.step` per notch or place |

  `node scripts/lint-ios-haptics.mjs` (in the cheap gates) finds a silent control; a wanted silence says why on its line:
  `// haptic: none, <why>`.

## 9. What a run may decide (and must write back here)

The canon covers five main pages. A subpage often needs something it does not have: a form, a wizard step, a long
list with search, a chat bubble, a chart page, a picker, a destructive confirm. Then:

1. Build it **from the existing parts first** (`PCTile`, `PCWell`, `PCSceneCard`, `PCRoundButton`, `PCDial`, shelves).
2. If a new pattern is really needed, the owner sees it in the simulator and OKs it **once**; then add it to §10 with
   its component name, the rule in one or two lines, and the run that introduced it. Later runs use it as canon.
3. A pattern that contradicts §1–§8 is not a new pattern, it is a change of the canon: only on the owner's explicit word.

**Settled (Keret, `mezo-r36n9.421.10`, #274 „Mehet, semleges”):** a feature with no main page (the „+" panel, the bell,
settings and account; later chat, sign-in and first run) wears **no area hue**: clear glass on the shared ground, the
action colour only, wells for what is read. A row inside it that opens another area wears that area's hue on its mark.
The rejected alternative was „the page it was opened from lends its hue".

## 10. Patterns added by runs

| Pattern | Component | Rule | Added by |
|---|---|---|---|
| Day picker | `PCCalendarSheet` + `pcSheetStyle` (`BoopDesign/Porcelan/PCCalendar.swift`) | The only way to change the day on a main page; the chosen day pressed in, in the page's hue; a page hands it its marks and its last open day. The week strip (`PCWeekStrip`) is removed | A1 (`mezo-r36n9.421.2`, #267) |
| Header doors | `PCBellButton`, `PCCreditCounter` via `pcBell` / `pcCredit` (`BoopDesign/Porcelan/PCChrome.swift`) | The bell on every main page, the credit counter on Ma and Napló, set by the shell, never by a page; between the page control and settings; the count in the page's hue | A2 (`mezo-r36n9.421.4`, #271) |
| Sheet | `PCSheetPage` + `PCSheetHead` + `PCSheetFoot` + `pcSheetStyle` (`BoopDesign/Porcelan/PCSheet.swift`) | Every Porcelán sheet: the title big on the left, one scene on the right that melts into the ground (hidden at accessibility sizes), a round close top right; the one saving action is a filled round button bottom right with its problem line beside it | Keret (`mezo-r36n9.421.10`, #274) |
| Form parts | `PCWhenPicker`, `PCStepper`, `PCSwitchRow`, `PCChoiceTiles`, `PCScale` (`PCSheet.swift`, `PCScale.swift`) | When: chips „Ma/Most · Tegnap" and a small calendar round button that drops the month open in a well, a picked day closes it (row 11, #276; a time choice keeps „Más időpont"); a number is a drawn ruler with the value pressed in, or two round buttons; a choice of a few is raised tiles with the chosen one pressed in; a switch row is plain text with the action colour | Keret (`mezo-r36n9.421.10`, #274) |
| Floating panel | `PCapturePanel` (`ios/Boop/Porcelan/Keret/`) | A menu of doors over a page: one raised tray above the tab bar on a dark dim, doors as clay icons on raised discs in a 4-column grid, groups separated by a rule, group names spoken only | Keret (`mezo-r36n9.421.10`, #274) |
| Read-only summary rows | `PNaploEveningSummary` (`ios/Boop/Porcelan/Naplo/PNaploPastDay.swift`) | Facts that only show (a closed evening) are shelf rows in one pressed-in well with a clay icon each, no title over them; a quoted line goes under a rule, and only if it is not already on the page | 11 (`mezo-r36n9.421.11`, #276) |
| Chat page | `PChatTopBar`, `PChatMine`, `PChatComposer` (`ios/Boop/Porcelan/Chat/`) | His words pressed in on the right, Atlas flat on the table; the input bar is the bottom bar's Atlas row grown into one floating tray (mark, field, „+", the mode, mic or the one filled send); suggested questions are raised pills above it; neutral | 2 (`mezo-r36n9.421.15`, #277) |
| Side list with search | `PChatDrawer` (`ios/Boop/Porcelan/Chat/`) | A floating panel rounded like the cards, almost the screen's width, slides in from the left over a dim (a tap on the dim or a swipe left closes it); the search in a well, shelves by group, the open item pressed in | 2 (`mezo-r36n9.421.15`, #277) |
| Score or reading page of an area | `PEtelReadingPage` + `PEtelInfoSheet` (`ios/Boop/Porcelan/Etel/PEtelReadingPage.swift`) | The Ma score frame (`PScoreDetailPage`) in the area's skin: back · wordmark · „i", the title, the scene beside the big dial, one word in a pill and one sentence; „Hogyan számolunk?" lives only behind the „i" sheet, never as a block on the page | Row 12 (`mezo-r36n9.421.17`) |
| Long list with search | `PEtelSearchPage` (`ios/Boop/Porcelan/Etel/`) | The field (a well), the kinds (one raised tray, the chosen kind pressed in, in the page's hue) and the filter chips are one pinned header of a lazy list; the header gets the ground behind it only while pinned; results in trays of 12 rows, each row opens and has its own round „+"; the scene steps out while he types | Row 12 |
| Day strip that picks a day | `PEtelFactorStrip`, `PEtelFactorPicker` (`ios/Boop/Porcelan/Etel/PEtelFactorPage.swift`) | Capsule bars a day each, the picked day pressed in, older days load as he scrolls back; siblings of the page (the other factors) are raised capsules above it, the open one pressed in with its name | Row 12 |
| Only what matters | `KajaFocus` + the goals and factors cards of `PEtelPage` | A main page never prints a whole list that has its own page: it shows what asks for attention (three rows at most) and a closing line that counts the rest („A többi 4 cél rendben"), or the two best and the two worst; the whole list is one tap away | Row 12 (owner: „Csak ami számít") |
| List of logged items | `PEtelMealShelf`, `PEtelScoreSeal`, `PEtelMacroValue`, `PEtelMacroIcon` (`ios/Boop/Porcelan/Etel/PEtelMealShelf.swift`) | What he logged is rows on one tray, never an hour grid and never with the log time: Atlas's score leads as a seal (the number, a rim filled as far as the score, a small still spark on its top right corner; nothing moves), then the name and one line of equal values (protein, carbohydrate, fat, energy), each macro with its own clay icon; one „+" in the head | Row 12 |
| Atlas's answer | `PChatAnswer`, `PChatTurnMemory` (`ios/Boop/Porcelan/Chat/PChatAnswer.swift`) | The words flat; under them raised mark pills (clay icon + count, pressed in while pending) and three drawn reactions, the picked one pressed in; what Atlas learned sits in a well with the Atlas mark and round Igen / Ne / Visszavonom | 3a (`mezo-r36n9.421.19`, #279) |
| Proposal card | `PChatCardFrame` + `PChatLook` (`ios/Boop/Porcelan/Chat/PChatCards.swift`) | One white raised tray: the thing's clay icon on a seat in the hue of the area it writes into, title, round close; its picture; at the foot the problem line, the round pencil and the one filled action. Read-only facts in one well with hairlines; a written card sinks into a well with its round undo | 3a (`mezo-r36n9.421.19`, #279) |
| Folded groups | `PChatMemoryGroups` (`ios/Boop/Porcelan/Chat/PChatDetailParts.swift`) | Many items in families: one raised tray, a row per family (name, count, a chevron that turns) opening in place to two-line previews; one item open at a time, its full text in a well under it. | 3b, #283 |
| Timeline | `PChatMemoryTimeline` (`ios/Boop/Porcelan/Chat/PChatDetailParts.swift`) | What happened in order (the memories an answer was built on): one well, a drawn rail with action-coloured dots, the day small beside each title, hairlines between. | 3b, #283 |
| Choice between plans | `PSzintValaszto` (`ios/Boop/Porcelan/Kredit/`) on `PCChoiceTiles` | The plans as raised tiles in one row (tag on top, price, „/ hó”), the chosen one pressed in; what it gives in one well under them, its one action the page's primary button; the legal lines and restore under a rule; never a swipe carousel | 7 (`mezo-r36n9.421.24`, #280) |
| Question deck | `PAHetedDeck` + the ask card of `PAHetedPage` (`ios/Boop/Porcelan/AHeted/`) | Questions to answer one by one: raised cards in a swipe row with dots and „n / N”, each with its clay seat, eyebrow in the kind's hue, the belief ring, title, detail and a „Mire alapozom” link; the yes is the filled action, the rest raised; it steps on by itself after an answer. Stacks at accessibility sizes |
| Answer stamp | `PAHetedStamp` (`ios/Boop/Porcelan/AHeted/PAHetedParts.swift`) | A given answer sinks into a well on the card: a coloured mark circle, the answer in words, a round „Visszavonom” while it can still be taken back |
| Chain of small steps | `PSzokasokPage` (`ios/Boop/Porcelan/Szokasok/PSzokasokPage.swift`) | The steps on one tray, each with a round tick on the left (raised when he ticks it, pressed in when data ticks it, filled in the chain's own hue when done) and a rope between the ticks, coloured where the next step hangs on the previous one; the row itself opens the step | 29 (`mezo-r36n9.421.25`, #282) |
| Days grid | `PSzokasHabitPage` (`ios/Boop/Porcelan/Szokasok/PSzokasHabitPage.swift`) | Weeks as rows of seven cells: a done day filled in the hue, a missed day an empty cell with a red rim (never a pale red fill, it melts into a rose hue), the rest quiet; a legend under it | 29 (`mezo-r36n9.421.25`, #282) |
| Inner pages of a pushed page | `PSportTabs` (`ios/Boop/Porcelan/Sport/PSportParts.swift`) | A pushed area page with inner pages (Ma · Hét · Napló · Test) carries them as one raised tray under its head, the open page pressed in, in the page's hue; 2×2 at the accessibility sizes. Each inner page has its own lead and at most one Atlas sentence; a door every inner page needs (Sport: „Sport rögzítése") sits as a round button in the head, never repeated per page. | Sport (row 23) |
| Step page (one question at a time) | `PCheckinQuestion` + `PCheckinSteps` (`ios/Boop/Porcelan/Ritmus/`) | A full-screen run of questions on the ground: round back / close top left, a drawn bar per step in the middle (the shown one longer), the leave-early capsule or a quiet label on the right; the item's name as a coloured overline, the question big, the character acting the answer out, the answer, then a secondary „Kihagyom" beside the one filled „Tovább" / „Kész". A yes/no gate is two big raised tiles; chips above the answer when the question has kinds. On the smallest iPhone the figure and the answer give way so the buttons stay on screen | 9 (`mezo-r36n9.421.22`, #285) |
| Answer dial | `PCheckinDial` (`ios/Boop/Porcelan/Ritmus/PCheckinAnswer.swift`) | A 1–10 answer is `PCDial` grown big on a raised plinth: drag up or down (a step every 26 pt) or tap the ring (from the top, clockwise; the middle is no answer), a firm click each step; the two ends' words under it; VoiceOver adjustable with both ends in the hint | 9 (`mezo-r36n9.421.22`, #285, owner: „A tárcsa") |
| Step run with chapter bar | `PCStepPage` + `PCStepProgress` + `PCStepFoot` + `PCStepClose` (`BoopDesign/Porcelan/PCStep.swift`) | A long first-time run: one question a page, the chapters as a drawn bar (the open chapter filling), round back on the left, the one action and its quiet second at the bottom on a fade, never a hard band; set `pcStepClose` on a flow that can be left (the replay) and every page shows a round „Bezárom" on the right | 30 (`mezo-r36n9.421.18`, #286) |
| Field tray | `PCFieldTray` + `PCField` (`PCStep.swift`) | A form is one raised tray of rows, label above the typed text, the problem in red under its own row; the keyboard's return moves to the next row, the last one submits | 30 (`mezo-r36n9.421.18`, #286) |
| Columns chart | `PCColumns` (`PCStep.swift`) | Two to seven bars in wells, the marked one in the action gradient with its difference in a badge; at the accessibility sizes the badge takes a row of its own; one spoken sentence for the whole chart | 30 (`mezo-r36n9.421.18`, #286) |
| Informative full-screen page | `PCShowPage` (`PCStep.swift`) | Between asking pages: a drawn scene from the top that melts into the ground with a mask (no painted fade, no seam), the live example under it, a big title and one line, the source small; dimmed 0.3 in dark | 30 (`mezo-r36n9.421.18`, #286) |
| Finding card | `PIInsightCard` (`ios/Boop/Porcelan/Indulas/PIndulasAdatok.swift`) | A finding from his own data on Atlas's surface: the Atlas mark, one drawing (columns, spark, band on the clock, two numbers), one sentence, its basis small; never a sentence without its own data | 30 (`mezo-r36n9.421.18`, #286) |
| Stat cards beside the figure | `PSulyTop` + `PSulyStatCard` (`ios/Boop/Porcelan/Test/PSulyCards.swift`) | A subpage's head: three small raised cards stacked on the left (clay seat, the word, the number big), each the door to its page or drawer; the area's scene large on the right, melting into the ground. No dial, no log button (the „+" logs). At the accessibility sizes the cards take the full width and the figure hides | 24, 24b (`mezo-r36n9.421.16`, #287) |
| One status card | `PSulyStatus`, `PAlvasPage.status` | The verdict and Atlas's sentence in one raised card (a mark or the score dial, the headline, the sentence; a goal's weeks as one bar in one hue); the tap opens the chat. Never a second Atlas card, an Atlas mark or a „Kérdezd Atlast" row beside it | 24, 24b (#287) |
| Lists as swipeable cards | `PCCarousel` of `PCTile` cards (days, weeks' averages, nights, findings) | Items of one kind are raised cards of one height in a swipe row, the latest first; an action list (steps to do, a switch) stays a list on a tray. A page that pages by week changes the week by its arrows only, so the two swipes never fight. Number rows stack at the accessibility sizes; chart labels stay at the standard size | 24, 24b (#287) |
| Base before → after in one size | `PHetiTanulasPage.baseLine`, `PHTDaySheet.done` (`ios/Boop/Porcelan/HetiTanulas/`) | A change of one number is one piece of information: the old value quiet, a drawn arrow, the new value, all in one size, the clay kcal flame by the new value; no unit text, no status pill, no separate step, ± or confidence and no sentence that repeats the numbers. On a subpage it sits under the title and the date, beside the figure, with no empty space above (owner, 2026-12-21, two rounds) | 26 (`mezo-r36n9.421.34`, #288, #290) |
| History behind an icon | `PHTHistoryPage` (`ios/Boop/Porcelan/HetiTanulas/PHetiTanulasParts.swift`) | The past of a page (earlier weeks) is not a section of it: a clock round button in the head opens its own page (the strip of bars, the legend, one row a week, latest first); a pick opens that week on the page | 26 (#290) |
| Wizard page after a step run | `PEsteWizardPage` (`ios/Boop/Porcelan/Ritmus/PEsteFace.swift`) | A short flow that continues a check-in is one answer per full-screen page in the check-in's frame: round back · the steps · round close on top, overline and big title, one figure, the answer as big raised tiles or keys, the one action pinned at the bottom with soft scroll edges; no step titles or ticks on one long page. A 1–5 rating over a stored 1–10 shows and stores ×2 (owner, 2026-12-21) | 10 (`mezo-r36n9.421.33`, #289) |
| Parts as tiles, a page each | `PRutinPartTile` + `PRutinPartPage` (`ios/Boop/Porcelan/Rutin/PRutinDetail.swift`) | A page whose subject has parts (Rutin: Edzés, Étel, Alvás, Súly) shows them as raised tiles two by two under the lead (one column at the accessibility sizes): the part's clay mark in its own hue, its name, one main number, one line, the last seven days as a bar with „3 / 4" (or a small course); a tap pushes the part's page: its tinted lead card with the plan's numbers, the seven days as marks, its sections, the Atlas insight that belongs to it. Never the parts lumped on one shelf (owner, 2026-12-21) | 27 (`mezo-r36n9.421.32`, #293) |
| Week of a run as a road | `PRutinWeekRoad` (`PRutinParts.swift`, the drawing of `PMaRutinScene.weeks`) | „7. hét" over the weeks as capsules: behind filled, this week taller in the action colour, the rest an empty groove; one unit, no dial, „hét / 12" or pill beside it (owner, 2026-12-21) | 27 (#293) |
| Area hub | `PSzakertokPage` + `PSzkTodayHero` + `PSzkDoorCard` (`ios/Boop/Porcelan/Szakertok/`) | An area with several kinds of content is a hub, never one long mixed page: back · title · „i" (who and how, in a sheet); the hero is today's to-do as the page's one coloured card, a swipe deck that steps on after an answer and works while the rest loads; then one raised door per kind (own clay icon, name, one line, round arrow), each to its own page with its own scene | 4 (`mezo-r36n9.421.30`, #294, owner: „túl sok minden keverdeik egy helyre") |
| One card structure | `PSzkCard` + `PSzkEyebrow` + `PSzkProgress` (`PSzakertokToday.swift`, `PSzkParts.swift`) | Mixed cards of one area read alike: the face and a small eyebrow (what · whose), one big plain sentence, at most one quieter line, one status line with a thin bar, then the answers or the stamp; no big raw number („> 4") and no baseline beside it | 4 (`mezo-r36n9.421.30`, #294, owner: „egységes struktúra", „minél kevesebb és értetőbb info") |
| Small doors under a name | `PKozbenQuickButton` (`ios/Boop/Porcelan/EdzesKozben/PKozbenParts.swift`) | What belongs to the thing in front (records, note, technique) sits as small clay icons in raised capsules under its name, a short value beside one only when it is the value (the medal with „10 kg × 8"); the „…" menu keeps only what acts (swap, later, skip, sets, finish) and shows the doors again only where the name is not on screen; never the same action twice in one menu (owner, 2026-12-21) | 18 (#296) |
| Entry scales in one row | `PKozbenScale` (`PKozbenParts.swift`) | The numbers logged together (weight, reps, reps in reserve) are three equal scales side by side, one neighbour each side to tap, drag to step, the number typed on tap; one under the other at the accessibility sizes; no plan card restating them, the plan shows as the starting values and the waiting rows (owner, 2026-12-21) | 18 (#296) |
| Wizard step head | `PRVStep` + `PRVHead` (`ios/Boop/Porcelan/RutinVarazslo/PRVWizard.swift`) | A long guided flow cut into chapters: the chapter bar on top (`PCStepMark`, one groove per chapter), then the chapter's clay mark and name as a coloured overline in its hue, the question big, at most one why line, the controls, the one action pinned with the step's problem above it; no step number, no character on an asking page | 28 (`mezo-r36n9.421.44`, #297) |
| Pace keys | `PRVPacePicker` (`PRVCel.swift`) | A choice of three speeds is three low raised keys side by side, each with drawn bars of its strength and its amount („0,42 kg"), the picked one in the action colour, a short line under them that the middle one suits most | 28 (#297) |
| Tier switch | `PRVTierSwitch` + `PRVBudget` (`PRVProgram.swift`) | Tartás · Építés · Hangsúly as one sunken track with a raised key in the tier's colour (Hangsúly rose, Építés teal, Tartás quiet); a raise the week's budget refuses is dimmed and answers with its reason under the row. The budget above is the step's one coloured card: used / capacity in one line, the tier split as one bar, the tier counts as its legend | 28 (#297) |
| Full-width food photo on top | `PEOPage` + `PEOLead` (`ios/Boop/Porcelan/EtelOldalak/PEOParts.swift`) | A page about one food opens with its photo edge to edge from the screen's top, behind the status bar and the round buttons, melting into a full-width light of the area's hue; seal, name, verdict word and sentence stand on the page itself, no hero card; the header's shelf appears only when the photo is gone (`PCPage(shelfAfter:)`); without a photo the light alone; no character here (owner, 2026-12-22) | 14 (`mezo-r36n9.421.45`, #298) |
| Value and score tiles | `PEOMacroTiles` + `PEOScoreTiles` (`PEOParts.swift`) | The values of one thing are four pressed-in tiles in a row (clay icon, number with unit), its score's parts are raised tiles four in a row (own clay icon, points, name) that open their sheet; both on the page, never behind a „Miért ennyi?" door (owner, 2026-12-22) | 14 (#298) |
| Door with its name only | `PEODoor` (`PEOParts.swift`) | A door tile on a detail page is a clay icon, the name and the arrow; no line of state under it, the state is VoiceOver's value (owner, 2026-12-22: „elég a cím") | 14 (#298) |
| Live verdict above the questions | `PSzEffortVerdict` | Short questions that add up show their result at once: one gauge and its word above them, stacked at the accessibility sizes | 29b (#299) |
| The chain you will have | `PSzChainRope` | The last step shows the result itself: the chain's beads on their rope with the new one in the chain's hue; on a full chain the rows can be tapped to rest one, otherwise they are plain rows, never dimmed | 29b (#299) |
| Structured result page | `PZarasSection` (`EdzesEleje/PZarasParts.swift`) | A long result is one page of equal parts: a title and one white card with the same edge, padding and hairlines; the lead card on top, the way out pinned (owner, 2026-12-22: „tagoltan, egységesen … minden legyen helye") | 19 (#300) |
| Taken card | the mission card in `PElejeBriefing.swift` | A card he takes or lets go carries a round check in the photo's corner when taken and fades when let go; under the photo only the name and the kind, no numbers | 19 (#300) |
| Reason in a sheet | `PElejeWhySheet` + `PElejeStep` + `PElejeWhy` | „Miért ez?" shows last time and today side by side in one frame, then the reason in whole Hungarian sentences built from the plan's own numbers; never the engine's shorthand, an arrow or a plus sign | 19 (#300) |
| Search list led by reasons | `PExerciseFinder` + `PFinderSuggestionCard` (`ios/Boop/Porcelan/EdzesAloldalak/`) | A long list he picks from opens with the few suggested ones as swipe cards, each with its reason, the first one the tinted card; under it trays of a dozen rows. The row opens the item's page, the round button on its right picks it. The button that clears the filters stands beside the chips, never inside the scrolling row | 17 (#302) |
| Choice of two or three as rows | `PAloldalRadio` rows in a tray (`PEdzesSettings.swift`) | A setting with two or three answers is a tray of rows (clay seat, the name, one line of what happens), the round mark on the right; the pick saves at once, no button | 17 (#302) |
| Icon seats | `PCGlyphSeat` (`PCSurfaces.swift`), `PCSeatDisc` (`PCRim.swift`) | An icon stands bare: no disc, ring or edge behind it (owner, 2026-12-30: „csak a szürke kör nem kell köré”; replaces the bevelled seat of #301). `disc: true` only where the seat itself is a state (picked or not, done or not); there the bevelled edge stays, without a shadow on a pressed-in surface (`.environment(\.pcSeatLift, false)`). A door ends in the plain faint `PCQuietChevron`, never an arrow on a disc; round buttons keep `PCRaised` | `mezo-r36n9.592`, #345 |
| Sheet with steps | `PMealStepPage` (`ios/Boop/Porcelan/EtelRogzites/PMealParts.swift`) | A step inside a sheet (a list, the barcode, the amount) keeps the sheet's ground and close, with a round back on the top left and the title beside the step's figure; the one action is the round button in the foot; the close is off while it saves | 13 (`mezo-r36n9.421.41`, #303) |
| Review sorted by need | `PRecipeReview` (`ios/Boop/Porcelan/Receptek/PRecipeReview.swift`) | A list Atlas read for him opens with „Ezeket nézd át”: only the lines that need an answer, each its own card with the question and its answers in place (the amount, „Ez az”, „Másik”); the settled ones follow as quiet rows under „Ezek rendben”, the rest behind „Részletek”; the foot says what is still open and why the save waits | 14b (#305) |
| Ways in as one row | `PRecipeWays` (`PRecipesPage.swift`) | Four equal ways to add something stand in one row of raised tiles, the clay icon over its name, so the list itself starts on the first screen; at large text sizes they fall under each other | 14b (#305) |
| Food card with four value tiles | `PMealFoodCard` + `PMealMacroTiles` (`PMealLists.swift`, `PMealParts.swift`) | Every food he can pick or has on the plate is its own raised card: picture, name, at most one badge, then four soft tiles (kcal · carbohydrate · protein · fat, in this order everywhere, spoken too), the round „+" or the amount. Foods never share one tray; at the accessibility sizes the tiles become one sentence | 13 (#303, owner: „nagyon egybefolyik", „mindenhol a kcal legyen elől") |
| The plate as the head | `PMealPlateHero` (`PMealDraft.swift`) | The confirmation card's head is the photo edge to edge from the top of the sheet, the food's name and the total's four tiles on it over a shade tied to the text; no step title (spoken only); without a photo the same head in the area's hue with the figure | 13 (#303) |
| Day keys with fill bars | `PRVMenu` (`ios/Boop/Porcelan/RutinVarazslo/PRVMenu.swift`) | A week of plans is seven raised keys, each with one short bar per meal, lit when the meal has a recipe; the picked day is pressed in and its meals stand below as cards. No numbers under the keys | 28b (`mezo-r36n9.421.47`, #304) |
| Chain as beads, new ones with „új" | `PRVLancaid` (`PRVAlvas.swift`) | A proposed chain is drawn as its beads on their cord, the new habits with „új"; a tap leaves one out (struck through, „kimarad"), another brings it back | 28b (#304) |
| A night in one well | `PRVNight` (`PRVAlvas.swift`) | Bedtime and waking are one sunken plate: the moon and the time, the cord of the night, the sun and the time; one under the other at the accessibility sizes | 28b (#304) |
| Number keys with „ajánlott" | `PRVKeys` (`PRVEtel.swift`) | A choice among a few numbers is one raised key each, the word „ajánlott" under the recommended one; at the accessibility sizes the word is its own line under the row | 28b (#304) |
| Page with its own foot | `pcOwnFoot()` (`BoopDesign/Porcelan/PCOwnFoot.swift`) | A page inside a tab whose main buttons are pinned at the bottom hides the floating bar while it is on screen; the bar returns on the way back. Any such page takes this one modifier, never its own offset | 20 (`mezo-r36n9.421.60`, #306) |
| Weeks as bars, one in words | `PMcWeekBars` (`ios/Boop/Porcelan/Mezociklusok/PMcParts.swift`) | A plan of weeks is one bar each: done soft, now full, ahead pressed in, the light week dashed. A tap picks a week and its meaning stands under the bars as a sentence; before the start, or when nobody knows, all bars share one soft tone and claim nothing | 20 (#306) |
| Proposal, one page per subject | `PMcReviewMuscle` (`PMcReview.swift`) | A set of proposed changes is a deck: one page per muscle with its figure, each change a card with the new value large, the old one under it and two raised answers; a second tap takes the answer back; nothing is sent before the last page | 20 (#306) |
| Late card moves nothing | `PMcReviewPlace` (`PMcHome.swift`) | A card that needs its own answer from the server gets a bone in its place for a moment; if it is late it comes under the rows, so no button slides away under his finger | 20 (#306) |
| A page opened from a pushed page | `navigationDestination(item:)` | Never `isPresented:` on a page that was itself pushed: on a busy phone its first opening can fall into an endless layout loop (measured: about 18 of 22 openings froze for seconds, by item 1 of 20). The other old uses: `mezo-r36n9.521` | 20 (`mezo-r36n9.421.60`) |
| Rarer actions in the page's head | `PKamraPage` (`ios/Boop/Porcelan/KamraMenu/PKamraPage.swift`), `PBevasarlasPage` | A list page keeps its first screen for the list: what he does now and then (overview, adding, sharing, earlier lists) stands as round buttons in the head's right corner, at most three | 15 (`mezo-r36n9.421.64`, #307) |
| Silence is not „all fine" | `pkmShelfWord`, `pkmAllergenWord` (`PKMParts.swift`) | Where Atlas would warn about something (an allergen), no mark also gets its reason: the rules are not reachable, none is set, or the food has no data. Never a sentence that says nothing conflicts | 15 (#307) |
| Result over the button | `PRVMacroRing` (`ios/Boop/Porcelan/RutinVarazslo/PRVEtel.swift`) | Where he picks from a long list and one total answers him, the list starts right under the title and the total stands in a raised card pinned over the action: a ring cut by share with the kcal in it, the amounts beside it. The cards then carry only their coloured bar. The card is raised because it floats over the list, though it does nothing on a tap (he saw it so) | 16 (`mezo-r36n9.421.62`, #308) |
| One bar with its shares in it | `PDietMacroBar` (`ios/Boop/Porcelan/EtelTobbi/PEtelTobbiParts.swift`) | Three amounts of one day are one thick bar cut by share, the percent in each piece, icon and grams over it; at the accessibility sizes three rows | 16 (#308) |
| Number pills in their own colour | `PBlokkNumbers` (`ios/Boop/Porcelan/Blokkepito/PBlokkAdvice.swift`) | Two or three different numbers side by side each stand in a pressed-in pill of their own hue, number and unit in one line (sets rose, reps blue, reserve violet), the same hue wherever that number returns; a value he set himself has a dot | 21 (`mezo-r36n9.421.63`, #309) |
| Drawer with live effects | `PBlokkExerciseSheet`, `PBlokkEffects`, `PlanAdvisor.effects` | A card only shows its numbers; a tap opens a drawer from below where they are set with minus and plus, and under them each effect on the plan is an icon and one sentence that changes as he steps; the ones to watch come first | 21 (#309) |
| Advice by rules | `PBlokkAdviceCard`, `PlanAdvisor.advice` | Atlas's own values with whole-sentence reasons and one button „Beállítom"; computed on the phone from the plan, never against the server's own proposal; while the plan is being evaluated the last advice stays and its button waits | 21 (#309) |
| Edit where he asked | `PBlokkMuscleRows` (`PBlokkIzmok.swift`) | A sheet that says „too little" also holds what changes it: the muscle's exercises by day, with the same cards as on the day page | 21 (#309) |
| Full-width cards | `PCWideCard`, `.pcCard(padding:)`, `.pcWide()`, `.pcNarrow()`, `.pcWidePage()` (`BoopDesign/Porcelan/PCWide.swift`) | §4: a card offered the page's whole column (a side margin of 1–26 pt) runs to the screen's edges in the same layout pass and still reports the column's width, so the page around it does not change; its content steps in to the 20 pt margin (rows in a padding-free kit card bring their own 16). Inside a card, a carousel, a sheet and a step page the width is off. A zoom source follows its card (`VKZoomSource`). `-pcWide NO` shows a page as it was | full-width cards (#311) |
| Relief strength | `PCRelief` (`BoopDesign/Porcelan/PCRelief.swift`), read by `PCRaised`, `PCPressed`, `PCSeatDisc` | One number for how strong the light and shade of every raised, pressed-in and seated piece is: 0.5 of the first relief. A hand-made surface goes through these three parts, so it follows by itself; a debug build compares with `-pcRelief 1` | 3D hatás (`mezo-r36n9.421.73`, #312) |
| A day's page with doors | `PNapiMozgasView`, `PNapiMozgasCard`, `PNapiMozgasBlockPage` (`ios/Boop/Porcelan/EdzesTobbi/`) | A page about one day opens with the day's shape on the lead card (date, three icon lines, the loads in the foot panel); each thing that happened is one card with its mark, its name and three equal values, and the card opens that thing's own page, built from the parts of the page where it was first shown (here the closing page's, #300). The explanation of the numbers is behind „i", another day behind the calendar button | 17b (`mezo-r36n9.421.75`, #317) |
| A list he acts on | `PEgyediPage`, `PEgyediCard` | The card is the door to look at and change the thing (no pencil), a filled round button on it does the main act, the „new" button is pinned at the bottom, and the empty state's lead card says how to make the first one | 17b (#317) |
| Waiting slot | `PCWaitTile` (slot size), `PCWaitLine` (inside a card), `PCNewMark` (`BoopDesign/Porcelan/PCWait.swift`), fed through `ios/Boop/Porcelan/Keret/PWait.swift` from `WaitProgress` | A result that is not ready keeps its place: the future card's own icon (quiet), its title, „have / need unit” with one capsule per unit up to fourteen (a bar above), and one sentence in Atlas's voice; pressed in, never raised. The counts are the real rule's (two rows when it has two conditions); never „még X nap”, never a date, never a word about a missed day. `noFinding` shows one line and no count. The first result after a seen wait carries the small „új” mark once (`NewMarkStore`); no counter, no badge list, no celebration. A page never writes its own „még tanulom…” line. `-previewWait YES` shows every state | `mezo-r36n9.526` |
| Outside the app | `PNextFace`, `PDayFace`, `PLockFace`, `PWorkoutCard`, `PWKind`, `PWSeat`, `PWIcon`, `PWFigure` (`ios/BoopLive/Porcelan/`), pictures in `ios/BoopWidgets/Assets.xcassets` | A widget or the live card is one porcelain piece: the ground is the next thing's area hue (small widget) or the plain ground, an icon on a seat says what it is, a time is the big number, a tick is a raised round that fills. Fixed type sizes (the system gives the widget its size); on a tinted Home Screen no seat, no raised part, pictures desaturated. The character only where a third of the widget is free; never on the live card. Pictures are downscaled copies in the extension's own catalog (icons 132 px, figures 420 px) | 31 (`mezo-r36n9.421.77`, #323) |
| Next-thing lead and foot doors | the lead of `PEmlekeztetokPage`, `PEmlBeads`, `ReminderLead` (`ios/Boop/Porcelan/Emlekeztetok/`) | A page of things that happen at a time leads with the next one by the clock: the time is the big number in the page's hue, the name beside it, its own icon on the right, one bead per item of today (done ones first, filled; they narrow when many); once every open one has passed it shows the earliest still open. At the largest text sizes the time and the name each take a line. What is behind a door sits in one tray of door rows at the page's foot when the figure owns the head's corner (no second round button under the figure). A feature with no main page that opens from Ma may take Ma's hue when the owner picks it over neutral (§9) | 32 (`mezo-r36n9.421.78`, #326) |
| Message on the lead card | `PMaAtlasCard`, `PMaUzenetSheet` (`ios/Boop/Porcelan/Ma/`) | Something to read is said on the card by one raised pill (clay speech bubble + „Új üzenet”, after reading „Atlas üzenete”) and a button under the words („Elolvasom” while new, „Tovább olvasom” once read; only when there is a longer text). The text itself begins under the sentence and fades out; a tap opens it in place. Never by a dot or a chevron alone, and never with the Atlas mark; earlier days live in the sheet's day changer, not in a second button on the page | `mezo-r36n9.574`, `.642`, `.648`, #360 |
| Card head | `PCCardHead`, `PCLeadIcon`, `PCAbout`, `PCCalmCard`, `PCQuietButton`, `PCQuietChevron`, `PCCalm` (`BoopDesign/Porcelan/PCCalm.swift`); Ma's `PMaDoorTile` | Every card about one subject, on every page, opens with one head inside the card (no `PCGroupHead` above it; that one stays over a carousel or a list): the clay icon small (22 pt) and bare (no disc or ring behind it), **starting on the card's own left edge so everything under the head lines up with it**, centred on the two lines beside it, the name, under it one short state in the area's hue, a chevron. On a page of its own, `PCCalmCard` is that head with the rows, chart or words under it (`pressed` for a card only read, `inset` for content without its own side padding, `quiet` for a grey line that explains instead of stating). Under the head at most one ring with one line, and at the foot one wide faint button; no well, tray or raised piece inside the card, no filled teal button. A card whose name alone does not say what it gives carries one quiet line under the head (`about:`; every text in `PAbout.swift`, rules in `docs/IZLES.md`), only in a state where it is true, and VoiceOver reads it once. The state is a word he can act on („Mostanra kész”, „2 vár még ma”), never a second copy of the ring's number. The lead card, the three rings and the movement card keep their own form. Corners in the whole app: `PC.tileRadius` 20, `PC.wellRadius` 15; a card that zooms open passes `radius: PC.tileRadius` to `vkZoomSource`, or its clip keeps the old corner. Rejected: large card icons, icons hanging off the corner | `mezo-r36n9.584`, #341; every page `mezo-r36n9.592`, #345 |
