---
title: Boop — native iOS app
type: feature-domain
status: in-progress
updated: 2027-01-02
tags: [ios, sport-porcelan, a-heted, kaja, vk-dial-ring, terheles, daily-load, etel-ma, meal-detail, glucose-response, level, l1-l2-level, evad, b6-evad, season, penz, l5-penz, blokk-epito, heti-atnezes, kezdolap, area-kit, l0, elo-fal, l0b, b4-etel, food, barcode, meal-photos, sensitivities, b3-napi-ritmus, offline-first, outbox, dayclose, b1-adatalap, health-samples, apns, swiftui, boop, napkelte, lagy, auth, onboarding, healthkit, eventkit, wearable, morning-brief, energy-curve, voice]
key_files:
  - ios/Boop
  - ios/BoopKit/Sources
  - backend/src/main/java/io/mrkuhne/mezo/feature/wearable
  - api/feature/wearable/wearable.yml
  - backend/src/main/java/io/mrkuhne/mezo/feature/boop
  - api/feature/boop/boop.yml
  - backend/src/main/java/io/mrkuhne/mezo/feature/dayclose
  - api/feature/dayclose/dayclose.yml
related: [season, penz, mail, fuel, pantry, recipe, dayclose, intention, journal, companion, proactive, _platform-auth-security, _platform-api-backend, me, today]
---

# Boop — native iOS app — Feature Documentation

> **2027-01-02 — One shared week of gym and sport, part 1 (`mezo-r36n9.640`, plan
> [`2027-01-02-atlas-edzes-kozos-het.md`](../superpowers/plans/2027-01-02-atlas-edzes-kozos-het.md)).** The Rutin's sport step shows one
> card per sport and its sheet (`PHetiRendCard`, `PSportlapSheet`) instead of how-often and how-long steppers; every slot keeps its
> own hour, length, kind and place (`BoopCore/Rutin/RutinSports.swift`), and a new Rutin starts from the sports he has. The day
> card's check logs the day it shows (`SportLogDay`), a coming day has none, and a queued log of another day shows on that day at
> once. `SportScheduleStore.updateEvent` changes a one-off event. The rest of the shared week is still preview only.

> **2027-01-02 — Ma's message begins on the card and opens in place (`mezo-r36n9.648`, decision #369).** Owner: „a subtitle rész is
> nagyon rövid alatta, 1 mondat. lehetne hosszabb, fadelve és koppintásra expandel”. `PMaAtlasCard` shows the start of the text with a
> fading end; details in *Porcelán Ma: the layout*, **Lead**. App only.

> **2027-01-02 — Ma's lead says something, and shows that there is more to read (`mezo-r36n9.642`, decision #366).** The „Következik” row
> is off the card (`PMaNext.swift` removed); „Elolvasom” / „Tovább olvasom” stands in its place. The title and the one sentence come
> from the server, whose rules for them are new ([`proactive.md`](proactive.md) top entry). Details: *Porcelán Ma: the layout*.

> **2027-01-02 — The glow is back at its first, slow pace (`mezo-r36n9.646`).** Owner, after the quick pass on the phone:
> „legyen mégis az eredeti lassabb speed. ez így most picit gyors”. `PCGlow`: rise 1.1 s ease-in-out, the fade starts at
> 1.5 s and takes 1.6 s (3.1 s in all), as before `mezo-r36n9.641`. The strength stays at 0.75.

> **2027-01-02 — The midday picture on Ma glows too (`mezo-r36n9.645`).** Owner: „telefonon még mindig nem látom a ragyogsát
> csak a pislogást”. The Ma card shows the picture of the day's latest message (`DayMessage.Part.scene`: `reggel`, `kave`,
> `este`), and `pc-fig-kave` had no glow still, so between the midday and the evening message nothing glowed on the phone;
> the simulator preview stood on the evening picture. `pc-fig-kave-ragyog` is made from the base picture
> (`atlas_glow.py --from-base`, no drawing); `PCPictureTests.everyPartOfTheDayGlowsOnMa` pins all three parts.

> **2027-01-02 — The chest ring's glow is a quarter dimmer, quicker and shorter (`mezo-r36n9.641`).** Owner after seeing the
> stronger glow on the phone: „egy kicsit túl erős … 25%-al vegyük vissza. és túl sokáig marad úgy és lassan jön fel”. `PCGlow`
> (in `PCScene.swift`) holds the settled numbers: peak opacity 0.75 (was 1), rise 0.4 s ease-out (was 1.1 s), the fade starts
> at 0.7 s and takes 1 s (was 1.5 s and 1.6 s), so a pass lasts 1.7 s instead of 3.1 s. The stills are unchanged.
> `PCGlowTests` pins it.

> **2027-01-02 — One sign wherever a text of Atlas is not finished (`mezo-r36n9.634`, decision #363).** `PCWriting` (`BoopDesign/Porcelan/PCWriting.swift`): the Atlas mark draws itself band by band (`PCAtlasMark.draw(from:to:)`), stands whole, leaves the way it came, and under it three lines write themselves; `.block` stands in the place of paragraphs, `.line` is the mark and the words in one row, `PCWritingMark` is the mark alone. Still under Reduce Motion, in Low Power Mode and with `-pcStill YES`; VoiceOver reads its words only. It replaced every spinner, breathing mark and bare sentence of a waiting text: the sleep page's evaluation (see „Sleep evaluation” below: the rule words are not shown while Atlas's own are written), the chat's head and waiting row (`PChatMark`), the recipe's explanation (`PRecipePage`), the block report (`PMcReport`), the habit ideas (`PAtlasJavasolSheet`), the Rutin wizard's recipes (`PRVReceptek`), the recipe workshop (`PRecipeWorkshop`), the evening sentence (`PEsteFace`, `EsteFlow.writingLine`: only while it is being asked for, `RitmusEnvironment.closeLineAsking`, so a failed asking leaves the quiet sentence and not a sign that never stops) and the check-in's reply (`PCheckinDone`, which showed nothing). Today's message sheet (`PMaUzenet`) had it for a few hours and gave it back (`mezo-r36n9.637`): with no message yet nobody is writing, Atlas waits for the day's data, so the quiet sentence stands there. The sign is only for a text that is being written. Where Atlas reads a photo or a label the scanning looks stay, and plain loading keeps `PCBone`. Stills: `-previewNight writing|rewriting`, `-previewOpen chatAsk`, `-receptState writing`.
>
> **2027-01-02 — the night's text knows the day before it (`mezo-r36n9.585`, slice 7, [`lifelog.md`](lifelog.md); no app change).**
> `NightReviewWriter` gets the two days around the night in full from the common record (`AiFeature.NIGHT_REVIEW`: food, drinks,
> movement, check-ins, daytime sleep), in place of its own „[Tegnap]” line. The figures it is checked against are unchanged.
> **2027-01-02 — The slept time in one line, and numbers on the night's pulse (`mezo-r36n9.628`).** On the sleep page `PAlvasLength(besideFigure:)` tries one line at three sizes before it breaks between the hours and the minutes (`ViewThatFits`); at the accessibility sizes it stays stacked. `PCNightPulse` draws a scale of two to four round numbers at the right (`NightPulse.scale`, BoopCore; a flat night gets 12 beats) and numbers both its lowest and its highest point; `PAlvasText.pulse` says the range and the average in one sentence, which VoiceOver reads. Where the pulse is drawn, the steps and the hour axis keep the same `PCNightPulse.scaleWidth` free, so the three share one time axis. The curve is a 5-minute average; the night's one lowest and one highest reading are points of their own on it, so the two ends are what was measured. An hour label that would run into the bed or wake pill is left out.

> **2027-01-02 — A daytime sleep is its own sleep (`mezo-r36n9.618`, decision #359).** A sleep that begins at 10:00 or later
> and ends the same day is never the night. `SleepNightBuilder` splits one Health read into nights and
> `buildDaytimeSleeps` (this replaces „a session that ends between 14:00 and 18:00 is dropped”), `HealthSync` sends the
> second list whole for the days it read (`replaceDaytimeSleeps`) and reads the 60 days once again on the first run, so
> what an older app stored as a night moves by itself. Of several sleeps that ended on one day the longest is the night, and
> the order of sources decides only between apps that saw the same sleep (a doze on the Watch used to push out the ring's
> night). The card „Alvás napközben” („… este” from 18:00; `PAlvasNappal.swift`) stands on
> `PAlvasEjszakaPage` after the „Mi történt lefekvés előtt?” one: the last two weeks' three newest, and no card without one. It
> is in no average, no chart and no evaluation of a night; the next night's card and words mention it. One typed in on the
> „+” sheet (`PSleepSheet`, `isDaytimeSleep`) is filed the same way: the rating steps aside and the sheet says so; its two
> clocks stand under each other at the largest text. Stills: `-previewOpen sleep -previewBed 13 -previewWake 14` (the sheet),
> `-preview shell -previewScore alvas` (four of them), `-previewNight nap` (a day with no night, only a daytime sleep).

> **2027-01-02 — Váltott hetek: a block may alternate an A and a B week (`mezo-r36n9.593`, decision #357).** The
> switch „Váltott hetek” is on the *Mezociklus* tab of the block builder (`PBlokkMezo`, template or a block that has not
> started) and on the *Mezociklus* step of the Rutin wizard; once on, *Napok* and *Izmok* carry one „A hét · B hét”
> switch (`PBlokkHetek`). It asks the length from an even one (8 → 7 or 9) and gives the old length back when turned
> off; a saved block loses its B week only after a question. On a day: „N napon szerepel” (its days, and „Külön másolat”)
> and „Edzés cseréje” (the block's workouts, a rest day, a new one). The state is `BlockDraft` (rows with `week` +
> `workoutKey`; what is shown is the picked week, every index sent is the whole plan's) and `BlockBuilderModel` (one
> evaluator answer per week, a late answer of the other week is dropped). The weeks' chart names a phase once per round
> (`PBlokkColumns`, a small `Layout`). The Edzés card says „3. hét · most az A hét”, the template's and the block's page
> switch the week in their *Napok* card, a planned block tells its Monday instead of a start button. The week and its
> letter come from the calendar, not from the server's last count (`EdzesStore.plan`, `MezociklusokModel.groups`). The
> Rutin wizard opens again on the programme he had and keeps its block, B week too, as long as the programme and the
> muscles' weights are the same (`RTWizardFlow.lead` / `keeps`); switched off there, the block takes the Rutin's own
> length back; a running Rutin says that the new block waits for Monday (`PRVLines.approveMeans`). Server rules:
> [`train.md`](train.md) §4 *A–B weeks*. Review launches: `-previewBlokkAB sablon|egy|fut|konnyu|tervezett`, `-previewMezo
> nullarol` (the wizard from nothing to a planned block) and `detailPlanned` (one that waits behind a paused block).
>
> **Smaller rules of the same day (`mezo-r36n9.623`, `.624`).** The light last week is nobody's turn: no letter is marked
> as running (`BlockBuilderModel.currentLetter`, `BlockDraft.turn(of:)`). Once a letter does not come again, *Izmok* counts
> its days as they stand and names no heaviest week: the server's path always holds the whole block, the weeks that are
> over too (`PlanBudget.init`, `turn`). After the light week no next workout is named (`BlockPlan.nextWeek`). Switching a planned block on says the Monday it moves to
> (`movedStart`); a planned block behind a paused one says that it will not start by itself (`PMcWords.waits`). Two weeks
> with different counts are both told on the block's page (`PMcWords.size`). A row taken off and put back keeps its id
> (`BlockDraft.rowIds`), and a row from another day is saved whole, technique and rest included (`saveDays`). Text that
> stays pinned while the page scrolls stops growing at the second accessibility size (`PCStepFoot`, `PMcFootNote`), so
> the step or the block keeps room on a small phone. A title that has no room at the largest text on the smallest iPhone
> gives way to one whole word, never to „…" (`PMcPage.short`: „Tervezett", „Mozgás"; `mezo-r36n9.629`); VoiceOver still
> says the whole title.

> **2027-01-02 — The chest ring's glow can be seen (`mezo-r36n9.630`).** Owner after the install: „figyi a ragyogást egyáltalán nem látom”. The glow ran, but its still was a whitish halo on a cream chest. All 22 glow stills now carry the lit ring and a halo in the ring's own colours (`atlas_glow.py` in the picture scripts, made from the existing pictures); `PCPictureTests.aGlowStillIsColoured` holds it. No code change in `PCFigureImage`.

> **2027-01-02 — The character is Atlas himself, and he blinks (`mezo-r36n9.611`, decision #360).** The man and the woman are gone: every scene (`pc-fig-<scene>`, 95 cut-outs and 7 full-screen `pc-ind-<scene>`) shows the small robot with the woven ring on his chest, the same for everyone, in a helper's role (he hands over, holds, times, writes down, greets, celebrates; he never does the user's exercise). `PCFigure.name(scene)` lost its `sex` parameter, the `\.pcFigureSex` environment value and the widgets' `WidgetLook` are removed, and the two sex choices (Indulás, Testadatok) are plain tiles. `PCFigureImage` adds two motions from extra stills: a blink everywhere and a soft glow of the chest ring where Atlas speaks to the user. Details: §The character pictures and the icon set.

> **2026-12-31 — „Jól tudom?” says what it asks and what it rests on (`mezo-r36n9.606`, decision #355).** The non-pattern cards of A heted (`PAHetedPage.itemCard`). A life event asks `AHetedLifeEvent.cardSentence`, an older one its `title`; a chat fact shows his own words from `evidence`. A merge proposal has its own eyebrow („Összevonnám”) and lists the facts it would replace (`AHetedAsk.mergeSources`: nil = not a merge, empty = the members are unknown) in `PAHetedMergeSources`; its stamps say „Összevontam” and „Külön hagyom őket”. `FactCandidate.mergeSources` decodes leniently, so a week cached before it still opens. At the accessibility sizes `PAHetedText` gives long words soft hyphens at their Hungarian syllables (`aHetedSoftHyphens`; the display face breaks anywhere and iOS's own Hungarian breaks are often wrong), VoiceOver reads the plain text. „Pontosítom” stops at the server's 500 characters. Preview: `-previewAHeted page -hetedScroll facts -hetedCard f1|m1|f2|e1|f4`. Server side: [companion.md](companion.md).


> **2026-12-31 — A card says what it is for, on all five tabs (`mezo-r36n9.603`, decision #354; owner: „hiányoznak a feliratok a kártyákról … mi miért jó és mire való”, then „ilyesmiket szeretnék mindenhol, ahol releváns lehet”).** One quiet line on the cards whose name alone does not say what they give. **Every line stands in `Porcelan/PAbout.swift`** (rules in its header, held by `BoopTests/PAboutTests`); the kit draws it: `PCCardHead(about:)` puts a `PCAbout` under the head at the card's full width, a card without a head places `PCAbout` itself. **Ma:** the empty Szokások, the weekly card (both sources), the Rutin card while none runs (the sentences that were VoiceOver-only), Szakértők. **Étel:** Minőségi tényezők (only with a score), Keresés, Receptek and Kamra (`PMealDoor.line`), Étel-célok, Heti menü, Bevásárlólista. **Napló:** the four check-ins, the averages (their title „A napod átlaga” is back over the carousel), A heted, the rows that collect themselves. **Edzés:** the build card, the two free doors, A heted terhelése, Izmok terhelése (only over rows from the recovery answer, `EdzesFulModel.musclesFromRecovery`). **Test:** Egészségfigyelő, Alvás (today, with last night; it reads the bars and the band), Súly, Testadatok (with a daily base), the metric groups (only when something was measured). **A line stands only where it is true**; the conditions are small functions in `PAbout`. **No line under the rings of Ma and Étel** (his first look round). At the largest text sizes the line stops at accessibility3, and `PCGroupHead` (app-wide) stops at accessibility3 too, so no long word breaks. No line on a card that explains itself (Egészség on Ma, the habit chain, the energy and macro cards, the day's meals, the writing well, the day cards, A heti terv). A state stays coloured. **One left edge (same round; „fent van a bal sarokban mellette cím és utána minden balra zártan alatta”, after Oura):** `PCLeadIcon` (22 pt, `PCCalm.swift`) draws a card's small clay icon exactly on the leading edge, in `PCCardHead`, in the doors (`PMealDoorRow`, also Edzés's two free doors; `PRecipeDoor`; `PEtelWeekDoors`) and in the bare `PCGlyphSeat` of the list rows. A bare seat is 0.74 of its `size` wide (a 38 seat is 28), so a rule under a `PCShelfRow`'s words is `PCRule(inset: 56)`; `centered: true` keeps a seat that is a picture of its own (choice tiles, expert marks) in the middle.
>
> **2026-12-31 — The sleep page behind Ma's sleep score, and „Beszéljük meg” writes the question in (`mezo-r36n9.595`, decision #353).** `Porcelan/Alvas/PAlvasEjszakaPage.swift` replaces `PScoreDetailPage` for `.alvas` (the other two scores keep it): the night as steps through its stages with the night's pulse on the same clock and the stages by length; Atlas's longer evaluation with the score, tonight's advice as its own part; the last 14 nights as stacked bars (a tap opens that night on a sheet); when he sleeps against tonight's bedtime; month trends. Data: `NightStore` (`BoopCore/Alvas/`, `GET /api/boop/night` through `ServerCache`, polls while the evaluation is being written, the pulse from Health on the phone); until the first answer, or without one, the page stands on the brief's own copy of the night. The page's lead has no card: the length left and the sleeping figure right on the violet night (`.pcLandscape(.night)`; the moon and the house were moved out of the words' way, in `tajak.js` too), the charts in the tinted card under it. Charts: `BoopDesign/Porcelan/PCNight.swift`; words and rows: `PAlvasText`. Percentages are shares of the **time asleep**, so „Ébren” has a bar and no percent (also on the Test page's night sheet). There is no movement strip: Health carries no movement of the ring. **„Mi történt lefekvés előtt?”** (`PAlvasElotte.swift`, between the evaluation and the 14 nights) is a card that opens in place: closed it says how many things may have counted, open it holds a few sentences and the evening as a timeline (load, darkness, last meal, training, caffeine, alcohol, fluids, tension, evening pulse, bedtime), then one sentence on what was not logged. The rules and the words come from the server (`BoopNight.before`); **darkness is the phone's own**: `SunTimes.dusk` (`BoopCore/Alvas/NightBefore.swift`, civil dusk) from an approximate place that is asked for only by the card's own button, rounded to 0.1°, kept in `UserDefaults` (`alvas.place`), deleted when the permission is taken back and **never sent to the server** (`PAlvasPlace.swift`; `NSLocationDefaultAccuracyReduced`). Darkness is told, never flagged; without a place, or where it never gets dark, one sentence says so. A night whose only stage is light („asleep” from a device without stages) counts as a night without stages. Texts hold a number to its unit (`unparted`). **Every „Beszéljük meg”** sets `RitmusRouter.chatDraft` before the chat opens; `BoopTabView` takes it once into its input line and never sends it. Stills: `-preview shell -ptab ma -previewScore alvas [-previewNight empty|partial|writing|failed] [-previewNightOpen YES] [-previewPlace ask|refused|lost]`.
> Read on the real model with two invented nights (2026-12-31): 17–33 seconds a night (the page asks again for 46), every number from the facts; the prompt forbids speaking about „a tények” themselves.

> **2027-01-02 — Ma's words may quote an event's title (`mezo-r36n9.585`, slice 7, decision #69).** The text of the day gets the title in
> quotation marks with the other facts; who is invited, the place and the notes stay out. No app change.
>
> **2027-01-02 — Ma's words join the findings shelf (`mezo-r36n9.585`, slice 6, [`lifelog.md`](lifelog.md) §3).** `DayBriefFindingReader` tells the other features what the brief already said today; the brief itself is told what the seekers of connections concluded, and both stay out of `BriefKey` (only facts decide whether it is written again). No app change.
>
> **2027-01-01 — texts that follow a late log (`mezo-r36n9.585`, slice 4, [`lifelog.md`](lifelog.md)).** No app change: the words about a closed day, the memoir,
> the weekly review and the weekly suggestion may be newer at the next opening. When a new evening sentence cannot be
> written, the day-close call answers the old one instead of 503.
>
> **2026-12-31 — one source for every AI feature, the base (`mezo-r36n9.585`, slice 2).** The watch workouts, daily
> metrics, calendar events, planned sessions and the day close have one reader each for the common source, and the
> brief's and the day-close line's model calls are named by `AiFeature`. A watch workout that equals a logged one keeps
> only its heart rate there, so nothing is added up twice. The sleep page's evaluation is on the list too
> (`NIGHT_REVIEW`; its own listener still writes it again). No visible change. Details: [`lifelog.md`](lifelog.md).

> **2026-12-30 — Atlas notices raised pulse too, says so in a notification, and shows a ring's night pulse (`mezo-r36n9.587`, `mezo-r36n9.529`, decision #344).** The movement detector has a third source, raised pulse without steps (§9 *Porcelán Ma: the noticed movement*); the phone wakes on new pulse data and rings once per movement (§9 *The movement notification*); where Health has no resting pulse, the Test page and the score pages show the night's average under its own name, „Éjszakai pulzus” (§9 *A ring's night pulse on Test*).

> **2026-12-30 — Every touch is felt, and stronger (`mezo-r36n9.590`, decision #343).** One player, `PCHaptics` (`BoopDesign/Porcelan/PCHaptics.swift`), plays every haptic of the app on prepared UIKit generators: `.step` a rigid impact at full strength (the check-in dial's, `mezo-r36n9.356`: `.sensoryFeedback` was too faint on his phone), `.tap` and `.choice` a heavy one (the rigid click was „kicsit túl gyenge” there, same day), `.primary` both at once for filled main buttons and destructive answers, `.success` / `.warning` / `.error` the system's notification patterns. **One touch, one haptic:** `PCHapticGate` lets a second one through within 0.1 s only if it is stronger, and thins out notches closer than 0.02 s. **On the finished tap:** the button styles (`PCPress`, `PCPlain`, `VKPressStyle`, `PressStyle`) are primitive styles around the old looks, so a finger that lands on a card to scroll feels nothing; VoiceOver runs the action past the style and has its own haptic. **What no style reaches:** `PCSystemButton` (alerts, confirmations, menu items, the keyboard bar), `Binding.haptic()` (switches, steppers, sliders, pickers), `hapticPage()` (strips, paged tabs), `.pcTap`, and `.pcOpenTap()` (`PCOpenTap.swift`: a listening recogniser, because the system's control takes the touch that opens a `Menu` or a compact date picker). `PCPopHaptic` plays when an edge swipe back goes through, not when it is let go. `PCToast` is felt by its sentence (`haptic(for:)`): what did not work is an error. Voice recording allows haptics (`setAllowHapticsAndSystemSoundsDuringRecording`). Lock Screen and widget buttons cannot play any. **Guard:** `scripts/lint-ios-haptics.mjs` in the cheap gates fails on a silent control (a paste button and a drag included), a `.sensoryFeedback` or a home-made generator. **Review:** `-pcHapticLog YES` logs `haptic: <kind>` (the simulator has no motor). **Tests:** `PCHapticsTests`, `PCOpenTapTests`, `PCToastTests` (kit), `PCHapticsTouchTests` (app).

> **2026-12-31 — The four other tabs stand in landscapes too (`mezo-r36n9.610`, decision #356).** Étel `.fields` (golden fields, an orchard), Napló `.valley` (blue hills and the first stars; the check-ins and the writing share it), Edzés `.canyon` (red mesas at sunrise), Test `.aurora` (snowy peaks under northern lights), all in `BoopDesign/Porcelan/PCLandscapeTabs.swift`. `.pcLandscape(_:)` now also sets `\.pcOnLandscape` for what stands in it: `PCSceneCard`, `PNaploHero` and the loading leads then draw no pane, a foot panel spans the page, and `PCCarousel` shows one page a screen (without a pane the next card's edge would be a cut word). Reduce Transparency removes the drawing and gives the panes back. Ma's figure is no longer mirrored: every picture already looks left, towards the words. A whole figure in a landscape throws a soft shadow; Étel and Napló keep the landscape while loading, Étel also on an error. Étel's „Nincs net” note stands under the number, inside the scene (above the lead the drawing covered it), and only after a failed read (`KajaPage`), not at every open from cache. The sport page of Edzés, a tap target without a pane, wears a chevron; the carousel's dots turn its pages for VoiceOver there. At the largest text Étel's net scale shows three marks and Napló's check-in button takes its own line. Review switch `-previewStale YES`.

> **2026-12-31 — A drawn landscape behind Ma's lead, a light on the rings (`mezo-r36n9.600`, decisions #348, #349).** `PCLandscape` (`BoopDesign/Porcelan/PCLandscape.swift`): a Canvas painted once, put behind a page's lead with `.pcLandscape(_:)`; it starts `rise` points above the lead, behind the header and the status bar, and scrolls away with the content. Four scenes: `.dusk` (Ma), `.peaks` (Terhelés), `.lake` (Regeneráció), `.night` (Alvás, `mezo-r36n9.595`). Their numbers are in `PCLandscapeDrawings.swift`, exported from `docs/superpowers/research/atlas-tajak/tajak.js` by `export.cjs` beside it: change the drawing there. The words stand on the hills, never on the bright sky (`PCLandscapeTests`). On Ma the figure stands right (mirrored) and the words left, and the three rings have no card on the live day (a past day keeps its well, Reduce Transparency the tile). At accessibility sizes the figure and Ma's house go, because the words take the full width; the ring rows then reach 14 pt into the page's margin, because their zoom source clips to its own frame and would cut the light. `PMaAtlasCard` and the loading bones (`PMaSkeleton`, in the lead's shape) have no pane of their own any more; with Reduce Transparency the landscape is off and the pane is back. `PCWovenGlow` (`PCWoven.swift`, `strength` 0.8, `reach` 2.2 line widths so the blur never ends in a square edge): the light around the filled part of every `PCWovenRing`, painted for the value it ends at, never per frame (`PCWovenPaintTests`, counted by line width in `PCWoven.glowPaintings`, so give a test's ring a width no other ring has; `PCShareRing` glides its bands and lights the end state), and never on the empty groove; off with Reduce Transparency and Increase Contrast. `PCAtlasMark` has none.

> **2026-12-30 — The calm card on every page (`mezo-r36n9.592`, decision #345).** The head moved into the kit: `PCCardHead`, `PCQuietButton`, `PCQuietChevron` in `ios/BoopKit/Sources/BoopDesign/Porcelan/PCCalm.swift`, used by the four tabs. On the subpages `PCCalmCard` is one card with that head and its content (`pressed` = a read-only well, `inset` = pads content that has no side padding, `quiet` = a grey explaining line, `accessory` = an info button in the head's row); it replaced every `PCGroupHead` above a single tray, well or tile, and `PZarasSection` is built on it. `PCGroupHead` stays above carousels, rows of separate cards, forms and plain text. `PCGlyphSeat` and `PCSeatDisc` draw no disc unless `disc: true` (a state such as done / not done). Known: the clock column of the timelines breaks at large text (`mezo-r36n9.596`).

> **2026-12-30 — One calm line for every card on Ma (`mezo-r36n9.584`, decision #341).** The door cards (Rutin, Egészség, Szokások, Szakértők, Emlékeztetők, the week review, the unfinished „láncaid” run) share `PCCardHead` (now in the kit, `PCCalm.swift`): the clay icon small and bare, centred on the two lines beside it (its disc went the same day, `mezo-r36n9.584`), the name, one short coloured state, a chevron; `PMaDoorTile` puts one ring and one line under it and `PCQuietButton` closes the card. The three scores stand on one card, *A nap menete* lost its rail (also on the score detail pages, which share it). `PC.tileRadius` went from 28 to 20 and `PC.wellRadius` from 20 to 15, so every card of the app is a little less round (cards that carried their own 22–28 read `PC.tileRadius` now; buttons and input fields stay capsules); `vkZoomSource(_:radius:)` on Ma passes the card's own corner. Looks only: stores, routes and server calls did not change.

> **2026-12-28 — a memory note says when his tap did not go through (`mezo-r36n9.485.26`, Atlas 5.3).** „Igen”, „Ne” or „Visszavonom” on a „Megjegyezném” / „Megjegyeztem” note (`PChatTurnMemory`) used to put the note back silently when the request failed. `ChatStore2.turnMemoryProblems` now holds the reason by answer id (`TurnMemoryProblem`: offline or failed); one line under the note says it and VoiceOver announces it; the next tap clears it. Test: `ChatStore2Tests.testTurnMemory_failedUndo_bringsTheNoteBackAndSaysWhy`; to see it: `-preview shell -previewLayer chat -previewOpen chatLearnFail`.

> **2026-12-28 — The mark's woven ring is the measure (`mezo-r36n9.565`, decision #334).** `PCDial` draws the bands of the app icon instead of a gradient arc with a bead, so every dial follows. `BoopDesign/Porcelan/PCWoven.swift`: `PCWoven` (how many bands: `parts` 1–10 → one each, else five; `mostOpen` keeps 99 % visibly open), `PCWovenRing` (the bands are painted once and `PCWovenReach`, a moving mask, uncovers them: painted on every frame, a page of rings stuttered, `mezo-r36n9.586`; `BoopTests/PCWovenPaintTests` counts the paintings), `PCShareRing` (three shares whose cuts glide: the Rutin wizard's macro ring). Colour: the dial's `hue` stepping from light to dark, band by band (`PCWoven.tones(_:_:)`, `mezo-r36n9.575`, #337; the first two-tone version ran together); `.action` = the five area colours, Atlas's own only. `over` = the last band in `PC.worse`; on a well set `\.pcGroove` to `PC.grooveInWell`. Also woven: the meal seal, the meal moment, the chat's share ring. Bars are unchanged. Tests `BoopDesignTests/PCWovenTests`; stills `docs/superpowers/research/atlas-gyuru-merok/`.

> **2026-12-28 — Atlas · Porcelán in glass, always dark (`mezo-r36n9.548`, decision #333).** Every Porcelán surface is glass now and the light look is gone, with its setting („Kinézet” left the account sheet), its stored choice and the `-appearance` / `-boop.appearance` arguments. How it is built: §9 *The glass*. The older notes below about light mode are history.

> **2026-12-27 — One look: the Zárás (`mezo-r36n9.421.76`, decision #328, plan [`2026-12-25-atepites-zaras`](../superpowers/plans/2026-12-25-atepites-zaras.md)).** Atlas · Porcelán is the only look. The „Új kinézet” switch, the old shell, every old screen and most of the two old kits are gone (about 51,000 lines, 460 files); the last state with both looks is the tag `atlas-regi-kinezet-utolso`. Removed with the old look, on the owner's word: Új blokk, Éves terv and the pages only a switched-off Rutin showed; the Rutin is always on. Stores, models, clients and server calls did not change. The hidden areas (Pénz, Levél, Évad, Energia, Forma room, Kapacitás) keep their code and still draw with the rest of the old kits: who uses what is in `ios/BoopKit/Sources/BoopDesign/{Napkelte,Vilagos}/LEGACY.md` (`mezo-r36n9.559`). Some old view names stay as namespaces for shared rules (`RTJovahagy`, `UjBlokkDayBars`, …). One behaviour change: an early press of the exit button on the workout closing page finishes the opening animation instead of being ignored; a press after that leaves. Known gaps from before the removal: no door to a supplement group's edit sheet with its „Emlékeztess” switch, nor to the food sensitivity editor (`mezo-r36n9.558`).

> **2026-12-27 — „Mozgást észleltem”: Atlas notices an unlogged movement and asks once (`mezo-r36n9.547`, decision #329, spec [`2026-12-27-atlas-mozgas-eszleles-design`](../superpowers/specs/2026-12-27-atlas-mozgas-eszleles-design.md)).** The full description is in §9 *Porcelán Ma: the noticed movement*. `SportKind.walking` („Séta”) is the thirteenth sport kind; the sport it logs raises no food budget ([`train.md`](train.md) §4).

> **2026-12-27 — Emlékeztetők are back, in Atlas · Porcelán (`mezo-r36n9.421.78`, decision #326, plan [`2026-12-25-atepites-emlekeztetok`](../superpowers/plans/2026-12-25-atepites-emlekeztetok.md)).** The area was hidden on 2026-12-07 (`mezo-r36n9.288.3`); the guard also made `ReminderScheduler` clear its family and arm nothing, so saved reminders did not ring (Atlas's own nudges kept working). **Un-hidden for both looks:** `HiddenAreas.hidden` no longer holds `.emlekeztetok`, so `ReminderHub.Parts.hidden` is false, the launch refresh (`askPermission: false`) arms the stored `reminders.json` again, the „+” panels show the „Emlékeztető” door, the notification route `boop://emlekeztetok` opens the page, and `HiddenAreas.widgetReminders` feeds the widgets real rows. **One door:** `EmlekeztetokDoor` (`ios/Boop/Porcelan/Emlekeztetok/PEmlekeztetok.swift`) picks the face in `ShellView`'s cover and sheet: the old `EmlekeztetokPage` / `ReminderEditSheet` with the switch off, the new screens with it on; both take the app's light / dark choice (`.vkScheme()`). **New screens** (`ios/Boop/Porcelan/Emlekeztetok/`): `PEmlekeztetokPage` (lead card `ReminderLead`: what rings next by the clock, or the earliest still open once all have passed, with one bead per reminder of today; trays „Ma” with ticks, „Ismétlődő” and „Egyszeri” with switches; the arm-state line with the way to Settings; a foot tray with two doors), `PReminderEditSheet` (name and note, the time wheel, once / every day / chosen days, alarm or notification, delete with a confirmation; a supplement-linked one keeps its group's name and still edits its note), `PAtlasEmlekeztetoiSheet` (the three check-in nudges, the day close 15–180 and bedtime 5–120 minutes by 5; time and minutes stay in reach while off), `PEmlekeztetoInfoSheet` (the old footer lines as sentences), `PMaEmlekeztetokCard` (Ma's card on days when something rings: `MaSection.emlekeztetok`, `maSections(hasReminders:)`, at most three rows). **Shared, not forked:** `ReminderDraft.pick(mode:)` and `save(to:calendar:)` hold the editor's rules for both sheets. **Shell:** a cover asked for while another is up waits for it (a reminder's page under a check-in, the evening close or the weekly review, and the reverse). Hue: Ma's teal (the owner's pick over neutral); no new picture (`alarm.fill` → the clay clock). Parity: 44 rows, 33 in front, 7 behind a door, 4 texts dropped with the owner's OK. Debug flags: `-pEmlHue neutral`, `-pEmlOpen atlas|info|new|days`, `-pEmlState empty|signedout` (`ios/README.md`). Tests: `ReminderSchedulerTests` (a stored reminder arms again; the hub's flag), `ReminderPresentationTests` (the draft's rules, the lead by the clock, the look's sentences), `MaEmlekeztetokSectionTests`, `HiddenAreasTests`, `CaptureSheetTests`. Not provable in the simulator: ringing, an alarm through silent mode, the widget's tick. Follow-ups: `mezo-r36n9.536` (AlarmKit's stop button), `mezo-r36n9.537` (review minors).
>
> **2027-01-01 — Every open page follows its day (`mezo-r36n9.585`, `.582`).** One hub, `RitmusEnvironment.days` (`DayChanges`), replaces the hand-wired ticks; how it works and how to hang a page on it: §3 „A page and its day”.
>
> **2026-12-28 — A logged movement shows everywhere at once (`mezo-r36n9.581`).** A nap menete, Terhelés, Napló, Edzés and Étel read again when the server has a sport log (since 2027-01-01 through `DayChanges`, above); a forced read that arrives during a read runs after it (`reloadAgain` in the three sport stores). Napló's Sport row names what was done („Séta, Síelés”). `SportModel.fulfils` mirrors the server's rule: another sport hours away leaves the plan open; the Sport page's log sheet asks when. The morning brief (`BoopPrompts`) gets „[Sport] ma tervezett”, „[Elvégzett mozgás ma]” and „[Elvégzett mozgás tegnap]”, all in `inputHash` only when present; yesterday's minutes say that sport is included. DEBUG `-previewDaySport sieles`.

> **2026-12-24 — after the final review of the Oura work (`mezo-r36n9.526`).** Server: `WorkoutOverlap.distinct` keeps every row of a group that no better kept row covers (a long ring row over two separate watch sessions drops only itself; before, the second session went with it), and the day's done-ticks (`BoopDayAssembler.training`) read through it too; the fallback words (`RuleVerdicts`) and the capacity's reason (`CapacityReasonFacts`) say „éjszakai pulzus” on a ring-only day, the pulse row's learning detail counts „éjszaka”, and the brief's input hash carries the pulse kind (only for the night's, so a watch day's stored words are untouched); `patternsWait` is absent while a day still learns with both counts complete. The workout energy at the end of a session (`WatchWorkoutEnergyAdapter.best`) picks the rows that are this session first and only then reduces the copies to one, and equal copies fall to the one with more energy, never to the lower (random) id: three rows over one window (two strength copies and a run) had turned main's `WorkoutEnergyServiceIT` red at random. Contract: `BoopDay.pulseKind` is an open string (`resting` · `night`), read as resting when unknown. Phone: a waiting sentence names the rule's own number (`waitNumberWord(need)`: „Hat edzésnap után…”, „Hét éjszaka után…”), never a fixed word beside a server count; the Súly page's weekly pace reads the server's `dataSufficiency == "none"` as no pace (`PSulyPace`: the count „1 / 2 mérés” instead of a false „0,0”); the weight pace sentence is „Négy mérés után megmondom, a terv szerint haladsz-e.” (fits a hold too); a place first seen at „nem látok összefüggést” also earns its later note the „új” mark; Testadatok draws no count while it is unknown; the experts' hit-rate footnote shows always, as before.

> **2026-12-24 — one shared waiting tile on the phone (`mezo-r36n9.526`, parts B1–B2 of [the Oura design](../superpowers/specs/2026-12-23-atlas-oura-varakozo-design.md), decision #318).** A place whose result is not ready keeps its place and says **what there is of what the real rule needs** („4 / 6 edzésnap”), never a countdown, a date or a word about a missed day. Model: `BoopCore/Wait/WaitProgress` (lenient: `have` inside `0...need`, `need` ≥ 1, a unit this app does not know is kept as `.unknown` and shows the bare `have / need`, a state it does not know reads as no wait, so a newer server never fails a page), `waitUnitWord` (the Hungarian unit), `NewMarkStore` (per user, on the phone: a place seen waiting gives its first result the small „új” mark once; no counter, no list). Kit: `BoopDesign/Porcelan/PCWait.swift` (`PCWaitTile` slot size, `PCWaitLine` inside a card, `PCNewMark`, `PCWaitWords` for VoiceOver: „3 megvan az 5 rövid éjszaka közül”), bridged in `ios/Boop/Porcelan/Keret/PWait.swift` (`pNewMark` modifier; `-previewWait YES` shows every state). The models read the six server fields: `Brief.Terheles.weekWait`, `Brief.Regeneracio.pulseWait`, `BoopCapacity.learningProgress`, `EvadWeight.paceWait`, `EvadOverview.shortNightWait`, `KapacitasWeek.patternsWait`. **Places** (new look unless said): Terhelés page „Az elmúlt 7 nap” (full-width well while it waits; „új” mark `terheles.week`) · Regeneráció's pulse row · the health door on Ma and the health card on Test (days of the week the usual ranges need) · Test's body composition (measurements of 5) · the check-in's „Atlas tanul rólad” card (both looks lose „Még X nap, és megmondom.”) · the first-nights tile on Ma (**no target number any more**: nothing happens at the 14th night, so the sentence promising it is gone; it says the nights seen and what is watched) · the learned base on Testadatok and Heti tanulás (well-logged days of 10) · Szakértők (data days; closed predictions of the 10 a hit rate needs) · the habit estimate (repetitions) · the Edzés load dials (weeks of 3, `EdzesFulLoad.learnedWeeks`) · Rutin · Súly „Az utad” (weigh-ins of 4) and the Súly page's weekly pace (weigh-in days of 2) · Rutin · Alvás „Alvás és étel” (`PRutinLines.shortNightWait`, `noFinding` line included; „új” mark `rutin.shortNight`). **Two places are words only**, because their pages are still the classic look: the day capacity's learning line (`capacityLearningLine`) and Átrendezés „Ebből tanulok” (`kapacitasPatternsWaitLine`, which now keeps its place while empty). Preview data: `-previewTerheles learning`, `-previewRegen estimate`, `-evadQuiet YES` (+ `-evadNoFinding YES`). Tests: `WaitProgressTests`, `NewMarkStoreTests`, `WaitOnTheWireTests`, `CapacityWaitLineTests`, `PCWaitWordsTests` (BoopKit); `WaitPlacesTests` (app).

> **2026-12-24 — the waiting progress on the wire (`mezo-r36n9.526`, part B3 of [the Oura design](../superpowers/specs/2026-12-23-atlas-oura-varakozo-design.md)).** A result that is not ready says what it has of what it needs, in one shared shape: `WaitProgress {state: collecting | noFinding, counts: [{have, need, unit}]}` (schemas in `api/common/common-schemas.yml`; server type `common/wait/Waiting`, whose `Count` keeps `have` inside `0..need`). The field is **absent when the result is ready**; `noFinding` means enough data was looked at and nothing was found. Six optional fields, every target read from the rule's own constant or property: `BoopTerheles.weekWait` (unit `trainingDay`, of `BoopTerheles.MIN_TRAINING_DAYS` = 6 among the 28 days before the last week; while the comparison is missing for another reason — the history does not reach back — the count stops one short, never „6 / 6”) · `BoopRegeneracio.pulseWait` (unit `night` or `day` by the pulse kind, of `MIN_PULSE_READINGS` = 7 earlier readings) · `BoopCapacity.learningWait` (`day` of `learning.minDays` = 14 and `closedDay` of `learning.minLabels` = 5, see [capacity.md](capacity.md)) · `CapacityWeek.patternsWait` · `SeasonWeight.paceWait` · `SeasonOverview.shortNightWait` (see [season.md](season.md)). `weekWait` and `pulseWait` are laid over a stored brief on every read (they ride on the live `terheles` / `regeneracio`); `learningWait` refreshes with the day's new brief. The brief's input hash does not cover the counts, so a moving count never buys new words. The phone side (the shared waiting tile) follows in the next entries. Tests: `WaitingTest`, `BoopTerhelesTest`, `BoopRegeneracioTest`, `BoopBriefServiceIT.theBriefCarriesTheWaitingCounts…`.

> **2026-12-24 — A ring beside the watch: one workout once, the night's pulse as the pulse, two Health-intake fixes (`mezo-r36n9.526`, part A of [the Oura design](../superpowers/specs/2026-12-23-atlas-oura-varakozo-design.md); decision #318).** *One workout once:* a ring app and the watch can both write the same session to Apple Health under different ids. `wearable/service/WorkoutOverlap.distinct(rows)` groups rows whose windows overlap by at least half of the shorter one and keeps one per group (not a ring app → has kcal → longer → lower id); it wraps every reader of `wearable_workout` that sums or lists a day (`DayMovementHealthAdapter`, `WatchWorkoutEnergyAdapter`, `SportHealthAdapter`, `BoopDayAssembler` burned energy and loads, `KajaDayService`). Nothing is deleted from the table. *The night's pulse:* a ring writes no resting heart rate, only the night's (`sleep_log.sleeping_hr`). `wearable/service/PulseBasis.pick(day, resting, night)` gives a day **one kind** (the resting pulse when the day has one, else the night's; a day with neither keeps the kind of the latest earlier day) and a history of that kind only, so a baseline never mixes the two. `BoopDayAssembler` feeds `restingHr`, `restingHrWeek`, the baseline and `RegenInputs.restingHistory` from it and sets `RegenInputs.nightPulse`; `BoopRegeneracio` names the signal „Éjszakai pulzus”, `BoopBriefMapper` captions it „éjszakai pulzus”, `BoopPrompts` says „éjszakai ma”. The 7-reading minimum is unchanged, so the first ring week shows the usual „Még tanulom a szokásosat (n/7 nap)”. *Contract (additive):* `BoopDay.pulseKind` (`resting` | `night`, absent = resting; also laid over a stored brief by `overlay`) and `BoopSleep.sleepingHr`. *Phone:* `Brief.Day.nightPulse` + `pulseTitle` name the pulse on the Alvás page's pulse row (`PAlvasPage`), the old `PulseSheet` and the old rooms' stat rows; the night sheet shows a row „Éjszakai pulzus NN ütés/perc” in both looks (`PAlvasNightSheet`, `SleepSheet`) when the night has one, spoken as „Éjszakai pulzus, NN ütés percenként”. The vitals trend pages keep reading `daily_metric.resting_hr` only. *Health intake:* `MindfulMinutes.unionMinutes` counts overlapping mindful sessions once per day (two apps can write the same quiet time); `HealthSync.rereadDays = 7` re-reads the daily rows a week behind the mark so a ring that syncs days late still lands, while nights and heart-rate buckets stay at 2 days (`nightRereadDays`, `heartRateRereadDays`). Tests: `WorkoutOverlapTest`, `PulseBasisTest`, `BoopDayAssemblerIT`, `BoopBriefServiceIT` (the two pulse-kind tests), `BoopRegeneracioTest`, `DayMovementHealthAdapterIT`, `HealthBuildersTests`, `HealthSyncTests`, `MorningClientTests`.

> **2026-12-23 — „Felejtsd el” on a „Korábban” row (`mezo-r36n9.485.32`).** Each earlier wording on the fact page has a bin (both looks; 44 pt, its VoiceOver label names the sentence). `TudasStore.forgetWording` hides the row at once and sends `forgetFactVersion` when the undo window ends, like a whole fact; `TudasForgotten` (`fact` / `wording`) is what the toast's „Visszavonom” takes back, all of the open window at once (a double tap may hit two rows); a stale read cannot bring the sentence back, on screen or in the disk cache; a failed request brings the row back, a 404 counts as done. Dated captions name the year when it is not this year. Tests: `TudasStoreTests`, `TudasShelvesTests`.

> **2027-01-02 — what Atlas let go about a person (`mezo-r36n9.485.52`, decision #364; shows only while the server sends it, switch `mezo.people.way-back`).** Chat: a note „Már nem érvényes” under the answer, with the word button *Megint igaz* (`ChatStore2.restore`; a refusal puts the note back with its own sentence). „Mit tud rólam Atlas” → „Már nem érvényes”: the same shelf and deck as the ended facts, newest first, with the person's name on the card, „Most ezt tudom: …” and *Megint igaz* / *Felejtsd el* (no *Javítom*). `TudasFact.personName` and `replacedByText` (the line follows a correction of the newer fact and goes when that one is forgotten). At the accessibility text sizes the chat leaves the composer's measured height free, so the suggested questions no longer cover the newest notes (`BoopTabView.followUpRoom`). Previews: `-previewTudas deck -tudasGroup ended -tudasFact g1`, `-previewOpen chatLearn|chatLearnFail`.

> **2027-01-02 — „Mindkettő igaz” and „Megint igaz” (`mezo-r36n9.485.25`, decision #358; each shows only with its server flag, `canKeepBoth` / `canReopen`, switch `settle-conflicts`).** A „Jól tudom?” card that would replace a fact („Ezt váltja: …”) has four answers in two rows (`AHetedVerdict.both`, `PAHetedPage.itemCard`); the chat's „Megjegyezném” note has the third answer under its line, and at the accessibility sizes its answers go under the words (`PChatTurnMemory.note`). An ended fact's page has a third action, „Megint igaz” (`TudasStore.reopen`): the deck steps to a neighbour and the page says „Megint igaz, visszatettem.”; a refusal is said on the page. Previews: `-previewAHeted page -hetedScroll facts -hetedCard c1`, `-previewLayer chat -previewOpen chatLearn`, `-previewTudas deck -tudasGroup ended`.

> **2026-12-21 — „Korábban” and „Már nem érvényes” on „Mit tud rólam Atlas” (`mezo-r36n9.485.11`, Atlas 3.3; shows only when the server switch `change-history` is on).** `BoopAPI/openapi.yaml` re-synced (`KnowledgeFactResponse.validFrom` / `validTo` / `ended` / `endedHow` / `history[]`, `FactHistoryEntry`). `BoopCore/Tudas/TudasWire.swift` decodes them leniently (absent = no history); `TudasShelves.swift`: `TudasFact.earlier` (`TudasEarlier`: text, „eddig” word, how word), `TudasFact.ended` / `endedLine`, and the group `ended` on `TudasPage` — an ended fact leaves every other shelf, the topic trays and the „Igaz még?” queue. **Both looks:** a part „Korábban” on the fact page (old look `Tudas/TudasFactPage.swift`, Porcelán `Porcelan/Tudas/PTudasFactPage.swift` as `PCWell` rows; hidden when the list is empty), a shelf „Már nem érvényes” (`TudasPage.swift`; Porcelán `PTudasPage.swift` on `PCCarousel` with the existing fact card), and an ended fact's page offers only „Javítom” and „Felejtsd el” (no mute, no „Igaz még?”). No new component or colour. Preview: `-previewTudas page` carries one fact with two earlier versions and two ended facts; `-tudasGroup <id>` / `-tudasFact <id>` open a shelf or a fact directly (debug). Tests: `TudasChangeHistoryTests` (BoopKit), `PTudasLookTests`.

> **Change 2026-12-14 (credit refusals, `mezo-r36n9.476`):** a chat 402 reloads the credit overview first (`CreditPay.setRefresher`, wired in RootView) and offers the pack only when Free really lacks the credit, otherwise „Frissült a kereted. Kérdezd újra.”; a meal recognition 402 says „Ehhez a felismeréshez kevés a kredited.” (`FoodFetchError.needsCredit`).

> **Change 2026-12-14 (credit for the planned day, `mezo-r36n9.480`):** Keretem gets `Kredit/KeretemNap.swift` — „Ma ennyit gyűjthetsz” (today's items with done/open/not-part marks, today's sum against the day's 1,0, yesterday's credit, the perfect-day line) and „A heted” (Monday-first strip: perfect / short / kímélő / today / ahead, the perfect days still needed for the +1,0 week). Data: `GET /api/credit/day` via `CreditClient.day()` → `CreditStore.refreshDay(today:)`, cached per day in `ServerCache` `credit/day`; words in `BoopCore/Credit/CreditDay.swift` (`KeretemNapLabels`, one VoiceOver sentence per row). The hero stacks the ring above the words at the accessibility text sizes; the Free hero and the unlock sheet now say the planned day brings the credit. Preview: `-previewCreditDay kimelo`. See [credit](credit.md).

> **Change 2026-12-14 (prices at large text, `mezo-r36n9.458`):** the tier chooser's cards grow with Dynamic Type (`@ScaledMetric`), the price shrinks before it would be cut, and Keretem's pack button drops its lead-in at the accessibility sizes so the price stays on screen.

> **Change 2026-12-14 (tier chooser, purchases, Free doors, `mezo-r36n9.458` Task 11):** `BoopCore/Credit/StorePurchaser.swift` (StoreKit 2 behind `StoreBackend`: purchase with `appAccountToken` = user id → `POST /api/credit/apple/transactions` → `finish()` only after the server applied it → counter refresh; `Transaction.updates` started off the launch path in `RootView`; restore = `AppStore.sync` + current entitlements), `Kredit/SzintValaszto.swift` (spike `FSzintek`; lines from the server's tier rows via `KeretemLabels.tierLines`, App Store prices, the trial tag while eligible) and `Kredit/CreditPackSheet.swift`, opened from Keretem and from the unlock sheet only when `storeEnabled`. `CreditPay` (Free with the gates on) adds `payWithCredit` to every chat question and `pay=true` to meal recognition, and the chat prompt / photo line show the price; a Free question refused for credit (stream 402) raises the unlock sheet. Preview: `-previewCreditStore YES`. See [credit](credit.md).

> **Change 2026-12-14 (App Store purchases, `mezo-r36n9.458` Task 10):** the synced contract carries `postAppleTransaction` / `postAppleNotification` (the app posts StoreKit transactions in Task 11). See [credit](credit.md).

> **Change 2026-12-14 (credit for logging, `mezo-r36n9.458`):** every outbox delivery is a round of `RitmusEnvironment.days`; `CreditTriggers` re-reads the credit overview then (and on a finished meal or workout), so the header counter rolls up after a log earns; `-previewCreditEarn YES` simulates it.

> **Change 2026-12-14 (paid tiers + credit, `mezo-r36n9.458`):** `CreditStore` + `CreditClient` (`BoopCore/Credit`), the header counter (`VKCreditCounter`) on Ma and Napló, the Keretem sheet, `CreditUnlockSheet`, „Mélyebben · 1” under a quick answer standing in for a deep one (`ChatStore2.deepen`), the 80 % note, the fuse note on a failed question; `-previewCredit pro|plus|plus80|free|offline`. Brief refresh and meal drafts handle 402. See [credit](credit.md).

> **2026-12-19 — auto-learned facts as „Megjegyeztem” (`mezo-r36n9.485.7`, Atlas 2.3).** `BoopAPI/openapi.yaml` re-synced: `KnowledgeFactResponse.autoLearned` (`auto` | `remember`). `ChatAPI` `TurnMemory.Candidate` decodes a proposal's `userDecision`, `promotedFactId` and `refinedText`; `TurnMemory.from(learned:candidates:forgotten:)` shows a decided candidate with a fact as a learned item (the „Megjegyeztem” chip with „Visszavonom”) — also an owner-accepted one after a reload, which used to come back as a proposal — and drops a decided one without a fact. `TudasWire` `KnowledgeFact.autoLearned`; `TudasShelves.fact` says „magától tanultam” or „te kérted” in place of the source word. No view changed; the preview Tudás fixture (`TudasPreview`, `-preview YES`) marks one fact `auto` and one `remember`. Nothing new while the server switches `auto-learn` / `explicit-remember` are off. Tests `TurnMemoryWireTests.testTurnMemory_showsDecidedCandidatesAsLearnedWithTheirFact`, `TudasShelvesTests.autoLearnedFactsSayHowTheyWereLearned`.

> **2026-12-18 — the phone install renews its 7-day profile (`mezo-r36n9.502`).** A free-team profile lasts 7 days from its *creation* and Xcode re-uses the cached one until it has expired, so daily installs never moved the expiry, and after an expiry iOS also drops the developer trust. `ios/scripts/install-on-phone.sh` now moves its own cached profiles (name ending `io.mrkuhne.boop` / `.widgets`, in `~/Library/Developer/Xcode/UserData/Provisioning Profiles`) aside when older than `BOOP_RENEW_AFTER_HOURS` (20), which makes `-allowProvisioningUpdates` mint new ones (measured: new UUID, fresh 7 days, no re-trust needed on the phone); a failed build puts them back and retries. It prints the real `ExpirationDate` read from the built app instead of today + 7. `install-rpg-on-phone.sh` is unchanged.

> **2026-12-18 — Jóga, the twelfth sport kind (`mezo-r36n9.500`).** `SportKind.yoga` (`BoopCore/Sport/SportWire.swift`): name „Jóga", `sportAccusative` „jógát", the chip sits before „Egyéb" in `SportKind.chips`, so the log sheet, the weekly slot and event sheets (`SportKindCard`) and the „Milyen sportot írhatsz be" card all show it with no view change. `ChatActionCard.sportArt` → `kaja-ikon-yoga`; `NapiMozgasBlocks` draws `figure.yoga` (→ `ikon-yoga`); `MovementCopy.activityName("yoga")` now reads „Jóga" (was the generic „Mozgás"); `evadSportWord` knows „jóga", and `evadSportName` (the Évad screens' slot rows and summary) now names every known kind in Hungarian instead of showing the wire value („futás", „jóga"; it used to show „running"). `BoopAPI/openapi.yaml` re-synced (the five sport patterns). The character picture `pc-fig-joga` from the unmerged `spike/atlas-karakterkepek` (`mezo-r36n9.495`) is not wired here: when that branch lands, `TrainScene.sport` should map `.yoga` directly instead of matching the label. `ios/RpgKit` (the separate Rpg app) is untouched and decodes `yoga` as `other`.

> **2026-12-18 — the server's relation line on a proposal (`mezo-r36n9.485.6`, Atlas 2.2).** `BoopAPI/openapi.yaml` re-synced: `FactCandidateResponse.relationLine` (optional). `ChatAPI` `TurnMemory.Item.relationLine` + `note` and `TudasWire` `FactCandidate.relationLine` decode it (empty = nil); `AHetedLogic.proposalNote(relationLine:replaces:)` prefers the server's whole line („Ezt pontosítja: …”, „Ezt zárja le: …”, „Ezt váltja: …”) and falls back to the 1.2 `replacesLine` when an older server sends only `replacesText`. The chat chip and the A heted card show it in the same caption element; nothing new on screen while the server switch `decision-engine` is off (then only the 1.2 line can appear). Test `TurnMemoryWireTests.testTurnMemory_prefersTheServersRelationLine`.
>
> **2026-12-17 — „Ezt váltja: …” on a correction proposal (`mezo-r36n9.485.20`, Atlas 2.1).** `ChatAPI` `TurnMemory.Item.replaces` (decoded from a proposal's `replacesText`; empty = nil) and `TudasWire` `FactCandidate.replacesText`; `AHetedLogic.replacesLine` builds „Ezt váltja: <régi tény>”. `ChatAnswerView.chip(…, note:)` draws it as a caption line under the „Megjegyezném” chip; A heted shows it as the candidate's detail in place of the evidence. Nothing shows while the server switch `supersede-on-correction` is off or the replaced fact is no longer current. Tests `TurnMemoryWireTests`, `AHetedLogicTests.candidateAskSaysWhatItReplacesInsteadOfTheEvidence`.

> **2026-12-15 — contract only (`mezo-r36n9.485.2`).** `BoopAPI/openapi.yaml` re-synced: `FactCandidateResponse.replacesText` (optional, null while the server switch is off). The hand-written `FactCandidate` decoder ignores it; showing „ezt váltja: …” on the candidate card is a follow-up before the switch goes live.

> **2026-12-14 — The smart model's mark in the chat (`mezo-r36n9.458`, D7).** `ChatMessage.smartModel` (stored as optional `servedSmart`, so saved conversations still load) from the server's `smartModel`; `ChatAnswerView.pills` leads the row with `VKSmartGlyph` (a drawn double spark, `VK.ink2`, 13 pt in a 22×30 frame, VoiceOver „Okos modell”) on smart answers only. `VKCreditGlyph` / `VKSmartGlyph` live in `BoopDesign/Vilagos/VKCreditGlyphs.swift` (ported from the approved spike). Test `ChatSmartModelTests`.

> **2026-12-14 — A workout for today from the chat (`mezo-r36n9.449`).** Two new card kinds: `questions` (tap chips, `NKFlowRow` + `VKChip`; *Kész, rakd össze* only when every question has an answer; on a successful confirm `BoopTabView` sends `ChatActionText.answerMessage` as his message) and `custom_workout` (`WorkoutFace`: rows with sets × reps, kb. weight, reserve, „Utolsó: <technique>” and „Kihívás” tags, the style line, the „… mára kimarad” row; second button *Módosítom*). *Módosítom* opens `BlockBuilderPage` in custom mode over the chat with `BlockBuilderModel.source = .custom(id: nil)`, `seed` = the card's rows and `saveDraft` = confirm the card with `ChatActionText.workoutPayload(...)` (a refusal, or a card the server expired, keeps the editor open: `ChatStore2.status(of:)` must read `done`). An untouched row comes back from the editor without its technique trio and rest (carried over), so `workoutPayload` takes them from the card's own row. The done card's **Indítom** routes `edzes_indit:<id>` → `RitmusRouter.ownWorkoutStart` → `EdzesRoom.startOwnWorkout` (the same start as the Egyedi edzés page; „Már fut egy edzés” when one runs). The custom editor now evaluates with the running block's style (else `balanced`), so the rep range shows „ajánlott” and the technique picker „Boop ajánlása”. Until it is started, the Edzés tab's hero leads with it (`PlanClient.boopWorkoutToday()` → `EdzesRoom.boopToday` → `fulTodayCard`, label „boop · mára", Indítás = `startOwnWorkout`; beside a planned one the link „Inkább a tervezettet csinálom" sets it aside for the visit; `-previewBoopWorkout YES`). DEBUG: `-chatCard workout|workoutdone|workoutq|workoutq2`, `-chatCardEdit YES` opens the editor from the workout card.

> **2026-12-13 — Boop's chat opens the Saját edzés page (`mezo-r36n9.447`).** `VilagosShell.openScreen("sajat_edzes")` sets `RitmusRouter.ownWorkoutAsked` and opens the Edzés tab; `EdzesRoom` takes the flag once (`onChange(initial:)`) and sets `fulLayer = .custom` after the tab settles (a destination set in the same tick is dropped). DEBUG: `-previewOwnWorkout YES`. The open card uses the barbell art.

> **2026-12-12 — Everyday cards in the chat, and the weekly menu is back (`mezo-r36n9.417`).** Ticks, sport, pantry,
> supplements, food settings, corrections and deletions as cards; the week's menu and its shopping list open from the Kaja
> page. Details: §Action cards.

> **2026-12-12 — Plan cards in the chat (`mezo-r36n9.414`).** A habit, an experiment, a recipe, a weekly menu and a Rutin
> draft as cards; the Rutin opens in the guided flow on its summary. Details: §Action cards.

> **2026-12-12 — Action cards in the chat (`mezo-r36n9.407`).** Under an answer Boop shows what he would write: meal, water,
> weight, check-in, journal, evening close, workout move / time / skip, meal skip, kímélő mód, or a screen to open. One tap
> writes, *Módosítom* edits on the card, *Visszavonom* for 24 h. Details: §Action cards.

> **2026-12-12 — Regeneráció from the signals that arrive (`mezo-r36n9.288.21`, plan [`2026-12-12-boop-regeneracio.md`](../superpowers/plans/2026-12-12-boop-regeneracio.md)).** No 14-night gate and no stand-in pulse: the score is the weighted mean of what is known, and the page explains it as a sum („Miből jött össze”, `RegeneracioSumCard`) with the week's sleep, a „Több jel egyszerre” card and an honest „Nincs mai adat” (the „14/14 éjszaka” bug is gone, `ScoreRing.learning` removed). The HRV card and trend show only when a device sends HRV. The check-in summary row says how the morning answers moved it. Preview: `-previewRegen full|nopulse|estimate|warning|nodata|kimelo|absent`.

> **2026-12-14 — Boop's weekly predictions on Ma and the Szakértők page (`mezo-r36n9.457`, decisions #245–#247, spec [`2026-12-14-boop-heti-joslatok-design.md`](../superpowers/specs/2026-12-14-boop-heti-joslatok-design.md)).** New card kind **`.weekly`** (`SzKind.weekly`, wire `SzWeeklyHalf` result / prediction + `more`): it leads `SzMaDigest` over everything, and `SzakertokMaCard` shows „A héted jóslata” + `SzWeeklyBlock` (`ios/Boop/Szakertok/SzakertokWeekly.swift`: „Múlt hét” Bejött / Nem jött be + the week's value + `SzFeedbackRow` „Hasznos volt ez a jóslat?” Hasznos / Nem hasznos; „Ezen a héten (jósolok)” big threshold, sentence, „múlt héten … · hétfő reggel kiderül”) and „+N heti jóslat a Szakértőknél”; the today sheet renders the same block. The page's Jóslatok carousel shows weekly predictions („Boop · heti jóslat”) first, a resolved one with the feedback row; `SzPredictionData` gained `weekly`, `baseline`, `feedback`. Core: `SzakertokClient.rate(predictionID:verdict:)` = `PUT /api/companion/feedback` (`putFeedback`, artifactKind `prediction`), `SzakertokStore.rate(predictionID:_:)` (optimistic on the card and the page, kept across refresh, outbox action `feedback`; before every send any older waiting or refused answer for the same prediction is dropped, so a stale offline answer never follows a newer online one; 404 = sent). VoiceOver reads the big threshold as words („több mint 7 óra alvás, heti átlag”, `szSpokenThreshold`). Review flags: `-szakertok weekly|weeklynew|weeklymiss|weeklydone`. Tests: `SzakertokWireTests`, `SzakertokSenderTests`, `SzakertokStoreTests`, `SzakertokMaCardTests`.

> **2026-12-14 — The bell: notifications behind it (`mezo-r36n9.460`, spec `2026-12-14-boop-csengo-ertesitesek-design.md`, plan `2026-12-14-boop-csengo-ertesitesek.md`).** Every tab head (Ma, Napló, Edzés, Test) carries `CsengoBell` → `VKBellButton(count:action:)` (`BoopDesign/Vilagos/VKBell.swift`: 44 pt glass circle, red `VK.worse` count capsule capped „9+”, VoiceOver „Értesítések” + „N teendő”). Tapping opens `CsengoSheet` (`Boop/Csengo/`), hung once on `VilagosShell` (`\.openBell`): one `VKCard` per open to-do with one `VKButton` to its place and a „Később” capsule (stacked at accessibility sizes), „Mind olvasott”, a „Korábban” list and an empty state. A card's button sets `bellScreen` and closes the sheet; `onDismiss` calls `openScreen` (`menu`, `a_heted` — now only when the store exists, never an empty page — `naplo`, `suly`). **Rules (pure, `BoopCore/Csengo/CsengoRules.swift`):** `csengoOpen(CsengoInputs, now:calendar:)` → menu (`evadMenuDueWeekStart`: proposed, menu day reached, week not started; id `menu-<weekStart>`), heted (`AHetedStore.cardOpen`, id `heted-<monday>`), este (from 18:00 while today's 20:00 moment of `DayFour` is not done, id `este-<date>`), meres (Wed–Sat from 18:00 while this Mon–Sun week has fewer distinct weigh-in days than `TDWeeklyCard.minWeighInDays`, default 2; off while the Súly snapshot is not loaded; id `meres-<date>`); `csengoListReady` adds the approved menu's shopping list to „Korábban”. **Memory (`CsengoState`, per account `csengo.json` next to `aheted-flags.json`, cleared with the account):** seen ids (the count is open minus set aside, the red dot is unseen), `later` until next midnight, `handle` (a card's button: into „Korábban” and hidden until midnight; still open after that → waits again), `reconcile` (an id that left the open set counts as handled now), 14-day prune. **Phone (`CsengoRings.swift` + `Boop/Csengo/CsengoNotifier.swift`):** local notifications only (no APNs), ids `csengo-menu-<weekStart>` at menu day + menu time + 30 min (skipped within an hour of the wall's own menu ring, `WallRingTime.fire`) and `csengo-meres-<date>` at 20:00 for each remaining Wed–Sat evening (now + 1 min before 22:00); every sync cancels the stale `csengo-` requests, never prompts for permission; a tap routes `csengo:menu` → Étel › menü and `csengo:suly` → Súly (`BedtimeReminder.handleTap`). `CsengoModel.refresh` runs on launch, on any change of the menu state, A heted, today's ledger, the weigh-ins or the tab, on foreground and when the sheet opens; the shell loads the Évad overview and the Súly snapshot itself so the bell is right from any tab. Review switches (DEBUG): `-previewCsengo all` (invented inputs through the real rules; add `-previewEvening YES -previewAHeted card`), `-previewBell YES` (opens the sheet). Tests: `CsengoRulesTests`, `CsengoStateTests`, `CsengoRingsTests` (BoopKit), `CsengoModelTests`, `CsengoNotifierTests` (Boop).
>
> **2026-12-12 — Uniform pages: head, transition, loading, button, sheet (`mezo-r36n9.405`, decision #239).** New pages use only these kit pieces (`ios/BoopKit/Sources/BoopDesign/Vilagos/`): `VKPageHead(title, line:)` + `.vkPageBar(onBack:trailing:)` (`VKPage.swift`; the buttons stay pinned, the title scrolls), `VKRoundButton`, `VKPressStyle` / `VKMotion`; `VKSkeleton` / `VKSkeletonCard` / `VKSkeletonList` / `VKBone` + `.vkShimmer()` (`VKSkeleton.swift`; appears after 200 ms, only for a first load with nothing saved, still under Reduce Motion); `VKButton(_:style:icon:trailing:busy:height:)` + `.vkHug()` (content-wide, full row at accessibility sizes) and `.vkSheetStyle(_:)` (`VKSheet.swift`). Spinners remain only inside a pressed button or row and while the AI works. Removed: `VKWButton`, `MezoButton`, `NaploPillButton`, `EdzesFulBigButton`, `VKTopButtons`, `KVBackButton`. Egyedi edzés, Aznapi mozgás and the Szakértők page became real pushes (one-step swipe back); Tudás stays a full-screen cover because it opens from inside sheets. `MorningStore(cache:)` serves the same local day's saved brief first (`ServerCache`, endpoint `brief`, per-user folder, never another day's), then refreshes. Not covered: Étel composer, recipe, meal and pantry pages (round 2). Review switch `-holdLoading YES` (`ReviewSwitch`, DEBUG) holds Ma, Kaja and Testadatok in their loading look. A pushed page covers its host's overlays, so it carries its own toast and „+” (Kaja: `KajaSubPageChrome`); the saved brief is dropped when the owner moves the session or judges a pattern.

> **2026-12-12 — Terhelés on the owner's own scale (`mezo-r36n9.288.20`, plan [`2026-12-12-boop-terheles-szemelyes.md`](../superpowers/plans/2026-12-12-boop-terheles-szemelyes.md)).** Gym load counts working sets instead of clock minutes; sport and gym share one scale; an unlogged Health workout's effort comes from its kcal per minute; movement alone reads at most 25 %; 100 % is the owner's hard day of the last 28 days. The Terhelés page (`ScoreDetailContent.week`) shows „Az elmúlt 7 nap” against the usual week, with a new ⓘ text. Heart rate is not used: the Huawei watch's workouts carry none, and its day samples arrive only when it is worn (back since 2026-12-01, with gaps). Formula: §Formulas.

> **2026-12-11 — Ma painted cards (`mezo-r36n9.400`, owner: „Boop a hős, minden más festett kártya”).** Boop's message is the only open scene; under it every block shares the Heti tanulás shape: `MaPaintedCard` / `MaChip` / `.maPainted(_:art:)` (`ios/Boop/Ma/MaPaintedCard.swift` — painted ground, glossy object top right, dark chip eyebrow, radius 28, hairline stroke). `SzakertokMaCard` is that card in the lead expert's mesh sky (chips „Szakértők” + expert name open the page; serif headline = the lead card; mini graphic = experiment `SzDayDots` / prediction `SzHitDots` / council orbs; wide buttons); `MaRutinScene` is the green card (art `kaja-ikon-trend`, no more full-bleed); `SzokasokMaCard` uses `.maPainted(hue.color, art: "kaja-ikon-morning|evening")` with a „Szokások” chip (agreed with the habits session). The timeline stays a glass list.

> **2026-12-11 — Compact Szakértők card + Ma in daily-priority order (`mezo-r36n9.400`).** Owner: the experts carousel took too much room; „le kéne cserélni valami olyasmire mint a Szokásokat”. `SzakertokRow` now draws `SzakertokMaCard` (`ios/Boop/Szakertok/SzakertokMaCard.swift`): head „Szakértők ›” + a two-half summary (running experiment ring `SzRing` with done days · prediction `SzHitDots`) open the page; one „Most jön” row from the pure `SzMaDigest` (lead order: open tick → experiment result → confirm → offer, then news predictionResult → predictionNew → waiting → record; a tick with a missing measurement stays open), tick answered inline (Igen / Nem), other kinds one pill that opens `SzakertokTodaySheet` (the old carousel with every callback, the „Megtartom” wizard cover moved there); „+N további ma” opens the same sheet. `maSections` order: problem · boop · tanulas · napCarousel · szokasok · rutin (scene when running, card otherwise — the not-running card no longer leads) · szakertok · timeline. Review flags: `-szakertok …` as before, `-szakertokToday YES` opens the sheet. Tests `SzakertokMaCardTests`, `MaPriorityOrderTests`.

> **2026-12-11 — Pills come with the answer (`mezo-r36n9.388`).** Owner: the answer arrived before the „Emlékek” / „Tudom rólad” pills and it looked as if Boop had not used them. `ChatMessage.countsPending` (= `attributionPending`); `showsMemories` no longer waits for the check (any offered memory shows it); `showsFacts` is true while pending (which facts will be named is unknown, so the pill leaves again when the check names none). `ChatAnswerView.pill(pending:)`: a small `ProgressView` stands for the count, the pill is disabled, VoiceOver „Emlékek, számolom”, crossfade off under Reduce Motion. Failed/skipped/timeout unchanged. Preview: `-preview shell -previewOpen chatAnswer -previewAttribution pending`. Tests in `ChatStore2Tests`. Shots: `docs/superpowers/specs/assets/2026-12-11-jelolesek-{szamolom,kesz}.png`.

> **2026-12-11 — Memories folded by family (`mezo-r36n9.384`).** Owner: Emlékek and Utánanézett scrolled without end (~45 memories, whole past talks). `BoopCore/Chat/ChatMemoryGroups` (`group(_:kind:)` in a fixed family order — talks, days, own writing, weeks/months, insights, „Egyéb”; `preview(kind:_:)` = his first question of a past talk or the first words, cut at 140) + `Boop/BoopChat/MemoryGroupsView` (one disclosure row per family, short lines, one line open at a time with its full `MemoryGistView`). `ChatDetailSheet`: „Erre építettem” keeps the timeline; „Ezeket is megkaptam · N” and the unattributed list (old answers with more than five) fold; the Emlékeim search card folds its hits the same way (`openHits` / `showReceived` gone); `memoryFooter` shared. Preview fixtures carry ~40 memories. Tests: `ChatMemoryGroupsTests`. Shots: `docs/superpowers/specs/assets/2026-12-11-{emlekek-osszecsukva,emlekek-sor-nyitva,utananezett-osszecsukva}.png`.

> **2026-12-11 — Login renewal + expired sign-in (`mezo-r36n9.381`).** `BoopCore/SessionTransport.swift` wraps the transport in `Session.init` for both the generated client and `raw`: a response header `X-Mezo-Token` replaces the stored token; a 401 on a call made with the stored token fires `LoginExpiry` → `Session.loginRanOut()` → `loginExpired = true` + `signOut()`. `loadMe` treats the server's bare 401 (decode failure) as expired too, so the app no longer sticks on „Nem érem el a szervert”. `SignInView` shows `LoginExpiredNote` while `loginExpired`; a successful sign-in clears it. Server side: [`_platform-auth-security.md`](_platform-auth-security.md). Tests: `SessionTests`.

> **2026-12-11 — Szakértők „adatra vár” card (`mezo-r36n9.362`).** New card kind `.waiting` (Boop sky, big „2/4 nap”, one bar per value with VoiceOver „alvás: 14 napból 2, 4 kell”, button „Reggeli kérdés kitöltése” through `RitmusRouter.open(.checkin)`); the page shows „Adatra vár: két hétből 4 nap kell, most 2.” under Futó kísérlet (none running) and above Mérleg (no records). Wire: `SzDataStatus`, `SzCardData.dataStatus`, `SzakertokPageData.dataStatus`. Fixture `-szakertok waiting`.

> **2026-12-11 — Szakértők S3: predictions and records (`mezo-r36n9.362`).** Two new cards: **PREDICTION_NEW** („Boop · az Edződ jósol”, big `< 6 óra alvás`, the sentence, „Holnapután reggel kiderül.”; no buttons) and **PREDICTION_RESULT** (big „Bejött” / „Nem jött be”, the sentence, „mért: 5,7 óra”, last-5 dots + „az utolsó 5-ből 4”). The quiet RECORD card shows the best expert's record when one exists. The page's „Mérleg szakértőnként” fills from `records` (dots, „12-ből 9”, percentage only when the server sends one). VoiceOver reads dot rows as „az utolsó 5 jóslatból 4 bejött” (`szRecordLabel`). Wire: `SzCardData.note`. Fixtures: `-szakertok predictionnew|predictionhit|predictionmiss|scoreboard` (+ `-maScroll szakertok`).

> **2026-12-11 — Szakértők S2: experiments (`mezo-r36n9.362`).** Three new cards in the Ma „Szakértők” row: **TICK** („6/14 nap”, 14 dots, yesterday's Igen / Nem; when the day after has no value for the measured metric a one-tap row asks for it — alvásminőség / energia 1–10, or sleep hours with a ±0.5 stepper), **EXPERIMENT_OFFER** („14 napos próba”, Belevágok / Most nem) and **EXPERIMENT_RESULT** (big `7,4 vs 6,6`, Megtartom / Elengedem, or Még 7 nap when data was thin). The page gained „Futó kísérlet” and „Lezárt kísérletek”. Core: `SzakertokClient.tick` / `.decide`, `SzakertokStore.tick(did:)` / `.measure(_:)` / `.decide(experimentID:_:)` (optimistic, kept across refresh, outbox actions `tick` · `measure` · `decide`, 409 / 404 = sent). The carousel is taller (470) while a tick card carries the measurement row. A11y: dots read as „14 napból 5 kész, 1 kihagyva”, wrap to two rows at accessibility sizes. Generator filter gained `tickSzakertokExperiment`, `decideSzakertokExperiment`. Review flags: `-szakertok tick|tickhours|tickplain|offer|result|resultthin`, `-szakertokScroll futo|lezart`.

> **2026-12-11 — Szakértők S1: the row and the question (`mezo-r36n9.362`, spec [`2026-12-10-boop-szakertok-design.md`](../superpowers/specs/2026-12-10-boop-szakertok-design.md), plan [`2026-12-10-boop-szakertok.md`](../superpowers/plans/2026-12-10-boop-szakertok.md)).** **Ma:** a permanent full-width „Szakértők” carousel right under Boop's message (`MaSection.szakertok`, today only, only when `SzakertokStore.rowAvailable`; non-premium or no council yet → hidden). S1 cards: the „Így van?” question (Így van / Már nem igaz / Nem tudom, then „Rögzítve”) and the quiet fallback „Hét szakértő figyel rád”; the title + chevron opens **Boop szakértői** (hero „Hét szakértő figyel rád”, per-expert record, current opinions with Így van / Már nem igaz). All seven experts have their own painted sky + glossy object (`ios/Boop/Szakertok/SzakertokExperts.swift`, the only table). **Core:** `BoopCore/Szakertok/{SzakertokWire,SzakertokClient,SzakertokStore}.swift` on the `TudasClient` pattern (lenient decode, unknown card kind dropped, cache first, optimistic answer with rollback on a 400); offline answers queue as `OutboxKind.szakertokAnswer` (chain per opinion; the sender treats 409/404 as sent). Generator filter gained `getSzakertokToday`, `getSzakertokPage`, `submitCharacterClaimFeedback`. **A11y:** header chips stack at accessibility sizes and never break a word; the carousel folds to a stack (`VKSceneCarousel`); reduced motion drops the answer animation. Review flags: `-preview shell -szakertok confirm|answered|record|empty|offline|error` (`-szakertokPage YES`, `-szakertokScroll velemeny|merleg`).

> **2026-12-10 — One page transition (`mezo-r36n9.358`, plan [`2026-12-10-boop-atmenet.md`](../superpowers/plans/2026-12-10-boop-atmenet.md), decision #232).** **Kit:** `BoopDesign/Vilagos/VKTransition.swift` — `.vkZoomScope(ns)` on a stack, `.vkZoomSource(id)` on a card, `.vkZoomPage(id)` on its page (`navigationTransition(.zoom)`, Reduce Motion → plain push), `.vkPage()` on every pushed page (hides the navigation bar, the tab bar and its „Kérdezd Boopot” accessory; `VKSwipeBack` re-arms the edge pop recogniser behind the hidden bar with a guard that never pops the root; iOS 26 content swipe works natively). **Shell:** `VilagosShell` no longer stacks rooms / score pages / chat / Testadatok / A heted as `ZStack` layers — each tab is a `NavigationStack(path:)` of `ShellPage` (`push`, `pop`, `.tab(t)` empties that tab's path); `ShellPage` values are also the zoom ids the Ma and Test cards use. **Rule from now on:** a new page is pushed with `navigationDestination` + `.vkPage()` (zoom only when opened from a card or tile); `fullScreenCover` only for flows that take over the screen (Rutin wizard, workout briefing/player/ceremony/result, camera, check-in moments, weekly review, Tudás review, Connect, capture); short forms stay sheets. A cover that hosts pages gives its content its own `NavigationStack`. `navigationDestination` outside a stack silently does nothing — check a host's call sites.

> **2026-12-10 — Shared exercise finder (`mezo-r36n9.372`, spec [`2026-12-10-boop-gyakorlatkereso-design.md`](../superpowers/specs/2026-12-10-boop-gyakorlatkereso-design.md), plan [`2026-12-10-boop-gyakorlatkereso.md`](../superpowers/plans/2026-12-10-boop-gyakorlatkereso.md)).** One `ExerciseFinder` (`Edzes/Kereso/`: `ExerciseFinder`, `FinderRow`, `FinderDetail`, `FinderPreview`) in three places: Egyedi edzés and the block builder's day **add** (multi-select, a „{n} hozzáadása” bar; picks keep their order and the server's prescription when it was suggested), the builder's **replace until the end of the block** (`DayEditSwapSheet`, single pick) and the **swap during a workout** (`SwapSheet`, single pick, the *ehhez nincs eszközöm* / *nem esik jól* chips, undo, the gym link kept on top). Layout: hero with the title and, in replace modes, the „Ezt cseréled” card (today's plan, last weight); pinned search (accent-insensitive) + muscle chips (second level: part pills; „kevés” badge for groups under their weekly band); summary line „N gyakorlat · …” with *Szűrők törlése*; toggles *Ami a termemben van* (on by default, per search, never writes the gym profile) and *Csináltam már*; **Ajánlom** carousel = the server's suggestions (only while the search is empty; on failure the line „Most nem érem el az ajánlásokat — a teljes listából választhatsz.”); **Legutóbb csináltad** (up to 8, newest first); muscle-group sections; „N gyakorlat elrejtve — nincs hozzá eszközöd · mutasd”; empty state *Nincs találat* with one-tap fixes. Each row: photo (or the drawn body map), name, role line (*Hát · középső · rúd*), *Legutóbb 80 kg × 8* / *Még nem csináltad*; a tap opens `FinderDetail` (technique video — YouTube / Instagram, starts muted — or the start/end pictures, *A te történeted*: last, best, weight sparkline, recent sets, session count; worked muscles with the body map; kit / type / fatigue; one big button). **Data, phone only, no backend change:** history from `GET /api/train/exercise-records` (player: `EdzesStore.loadRecords` via `SwapActions.records`; planner: new `PlanClient.records()` + `BlockBuilderModel.loadFinderHistory()`, lazy when the finder opens); pure logic in BoopKit `BoopCore/Train/FinderItem`, `FinderSections`, `FinderPlan` (the phone ranks nothing — order comes from the server's suggestions and the catalogue). **Removed:** the old *Minden gyakorlat* full list, the planner's muscle dropdown (`DayEditMusclePanel` / `DayEditFullList`), `ExercisePickRow`, EdzesRoom's legacy „Egyedi edzés — hamarosan” menu item, the `-previewBlokkEdit addOpen` flag. DEBUG: `-previewKereso hozzaad|kijelolve|nap|csere|ures|rejtett|hibas|adatlap|adatlap-uj|nagybetu` (invented fixtures); planner `-previewBlokk YES -previewBlokkOpen epito -previewBlokkTab napok -previewBlokkEdit add|addEmpty|swap`; player `-preview shell -previewEdzesSwap YES` → Edzés → Indítás. Tests (BoopKit): `FinderItemTests`, `FinderSectionsTests`, `FinderHistoryLoadTests`, `FinderPlanTests`. Handbook: `07-edzes/23-gyakorlatkereso`.

> **2026-12-10 — Edzés: free cards and the rest-day poster (`mezo-r36n9.368`).** `EdzesFulPlanButtons` is replaced by `EdzesFulFreeCards` (`EdzesFulView.swift`): „Egyedi edzés” and „Egyedi sport” as two `VKSceneCarousel` pages (0.8 width, 210 pt), each a single button with a hue gradient, drawn art bleeding off the top-right (`kaja-edzes-barbell`, `kaja-ikon-ball`), eyebrow „Szabadon”, serif title, one line and a CTA capsule (Választok / Rögzítem); same actions as before (`customWorkout`, `customSport`); stacks at accessibility sizes. The „Heti terv készítése” button and its page are cut (the Rutin plans the week): `EdzesFulActions.weekPlan`, `EdzesFulLayer.plan`, `EdzesFulPlanLayer`, `EdzesFulGymTimesSheet`, `EdzesFulWeekPlanPage` + its model types, the `EdzesFulBuild.weekPlan`/`weekTitle`/`weekRange`/`gymTimesLine` builders and their tests are removed (the gym-schedule client endpoints stay). `EdzesFulToday.showsPoster` is now also true for `.rest`: `EdzesPosterScene` draws the rest day in `VKHue.regeneracio` with `kaja-ikon-sleep`. A future day outside the known week now says „Ezt a napot a naptárban nézheted meg.”

> **2026-12-10 — One page transition (`mezo-r36n9.358`, plan [`2026-12-10-boop-atmenet.md`](../superpowers/plans/2026-12-10-boop-atmenet.md), decision #232).** **Kit:** `BoopDesign/Vilagos/VKTransition.swift` — `.vkZoomScope(ns)` on a stack, `.vkZoomSource(id)` on a card (its clip `VKZoomClip` clamps the corner radius to half the card's shorter side, so no caller can turn a card into a diamond — `mezo-r36n9.373`/`.375`), `.vkZoomPage(id)` on its page (`navigationTransition(.zoom)`, Reduce Motion → plain push), `.vkPage()` on every pushed page (hides the navigation bar and the tab bar — the „Kérdezd Boopot” accessory is switched off by the shell instead: `askBoopAccessory(shown:)` = `tabViewBottomAccessory(isEnabled:)` (iOS 26.1+) false while the visible tab's path is non-empty, because an accessory left on survives the hidden bar as a lone row and the bar then failed to return after the pop, `mezo-r36n9.367`; `VKSwipeBack` re-arms the edge pop recogniser behind the hidden bar with a guard that never pops the root; iOS 26 content swipe works natively). **Shell:** `VilagosShell` no longer stacks rooms / score pages / chat / Testadatok / A heted as `ZStack` layers — each tab is a `NavigationStack(path:)` of `ShellPage` (`push`, `pop`, `.tab(t)` empties that tab's path); `ShellPage` values are also the zoom ids the Ma and Test cards use. **Rule from now on:** a new page is pushed with `navigationDestination` + `.vkPage()` (zoom only when opened from a card or tile); `fullScreenCover` only for flows that take over the screen (Rutin wizard, workout briefing/player/ceremony/result, camera, check-in moments, weekly review, Tudás review, Connect, capture); short forms stay sheets. A cover that hosts pages gives its content its own `NavigationStack`. `navigationDestination` outside a stack silently does nothing — check a host's call sites.

> **2026-12-10 — Egyedi edzés on the block builder's day editor (`mezo-r36n9.352`, plan [`2026-12-10-boop-egyedi-edzes-epito.md`](../superpowers/plans/2026-12-10-boop-egyedi-edzes-epito.md), spec [`2026-12-10-boop-egyedi-edzes-epito-design.md`](../superpowers/specs/2026-12-10-boop-egyedi-edzes-epito-design.md)).** `BlockBuilderModel.Source.custom(id: String?)` (nil = new) wraps one custom workout as a one-day draft (`block(of: WireCustomWorkout)`: day `c0`, rows `c0-<i>`, `techniquesEnabled` true, weeks 1); `customName` / `savedCustomName` join `hasChanges`; `canSaveCustom` = trimmed name + ≥ 1 exercise + a change; `save()` POSTs (then keeps the returned id) or PUTs `WireCustomWorkoutUpsert(name, dayInput(day0, forSave: true).exercises)` and re-reads; `deleteCustom()`. `isDetached` (template or custom) replaces the template-only checks (suggestions block id, proposals, coverage, discard). `BlockBuilderPage` takes `custom: CustomChrome(back:onSaved:onDeleted:)`: no head/tabs/budget, `BuilderDaysView(pager: false, hero:)`, `BuilderDayCard(hero:)` draws the head + `summaryBody(inHero: true)` on `VKHeroPanel(.terheles)` (no card, no „aznap sport is”, the custom empty line), `customBar` (Mentés disabled until `canSaveCustom`, progress, failure line, delete failure line), ⋯ → „Edzés törlése” confirmation, unsaved-changes guard on back. `EdzesFulCustomLayer` opens it as a `fullScreenCover`; `EdzesFulCustomEditor` and `EdzesFulCatalogPicker` are gone. Server: a custom day prescribes its technique (`docs/features/train.md`). DEBUG `-previewEgyedi YES|uj` (preview transport routes `list/create/update/deleteCustomWorkout`). Tests: `BlockBuilderCustomTests`, `CustomWorkoutIT`.

> **2026-12-11 — Minták: „Figyeljük” reaches the engine, monitoring leaves the deck (`mezo-r36n9.401`).** Backend: `PatternService.decide(monitor)` on a tested reflection-owned row (`isReflectionOwned()` + `testPlan != null`) appends one `user_reply` (`channel=decision`, `choice=watch`) — the positive reply `HypothesisLifecycle` needs (hit streak AND ≥ 1 positive reply) before it confirms; repeated taps add none, statistical and plan-less rows none. Liquibase `202612111800_mezo-r36n9.401_pattern_watch_backfill` gave today's monitoring rows the missing reply (`channel=decision_backfill`, exact rollback). iOS: `aHetedPatternPool` = every `proposed` pattern (≤ 30 days, belief → hits → newest); the deck is its first 3 (`aHetedPatternAsks`); `monitoring` patterns go to the new read-only „Figyelem” shelf (`aHetedWatched`, ≤ 6, hits first); `AHetedStore.morePatterns()` / `morePatternsWaiting` drive the „Még N minta vár” button (next 3 on request); `merge` never drops an answered card past the cap. `AHetedWeek.watched`/`patternPool` are optional on disk (old caches decode). Tests: `PatternServiceConfirmIT`, `HypothesisEvaluationServiceIT` (phone „Figyeljük” → engine confirm), `AHetedLogicTests`, `AHetedStoreTests`. **`.402`:** the server retires true-by-construction hypotheses (status `trivial`, hidden from `GET …/pattern`); `BoopAPI/openapi.yaml` re-synced (the pattern status patterns now allow `trivial`) — no app code change, the decks only read `proposed`/`monitoring`/`confirmed`.
> **2026-12-10 — „A heted” phone-walk fixes (`mezo-r36n9.364`).** `AHetedDeck` sizes every card to the tallest natural card (hidden `fixedSize` copies → `AHetedTallest` preference; no fixed 330/250 heights, no `lineLimit` on details). `aHetedReadableEvidence` drops internal evidence refs (`key:value`, UUIDs) from „Mire alapozom”. Heti tanulás shows even when the week's card was dismissed on Ma: `ahHetiCard` falls back to `TestadatokStore.explanation` for the reviewed week (new `loadExplanation()`). The dock's tick bar is replaced by `AHetedGlowRing` (`TimelineView` hue-drifting `AngularGradient` arc, glow growing with the fraction; still under Reduce Motion — the tip flame was dropped on the owner's word). `AHetedNaploRow` now sits under the day's check-ins (`NaploFourScene` + `NaploAverageCarousel`), not at the Napló top.
> **2026-12-10 — „A heted”: the weekly page (`mezo-r36n9.320`, decisions #228–#230).** On Monday Ma's `.tanulas` slot shows `AHetedMaScene` (memoir title, a `VKDialRing` of answered/steps, the streak, „Kezdjük”) while `AHetedStore.cardOpen` (reviewed week has content and is not closed); the Napló top carries `AHetedNaploRow` every day; the shell layer `AHetedPage` (zIndex 3.4, its Heti tanulás opens `TDLayerStart.het` above it). Page: Számokban tiles (`aHetedNumbers` from `GET /api/me/week/{monday}`), A hónapod (new `GET /api/companion/memory/period-summary`, only on the month's first-Monday week), the memoir (`/api/proactive/memoir/archive`), lessons (`weekly-review` wentWell/watchOut), the Új minták deck (≤ 3, `aHetedPatternAsks`, `POST …/pattern/{id}/decision` confirm|monitor|reject) and the Ezt tanultam rólad deck (≤ 5 fact candidates via `.319`'s `TudasClient` + `LIFE_EVENT` graph candidates, `aHetedCandidateAsks`), kept patterns, the required Heti tanulás scene (live `TDWeeklyCard` + the week's `TDIntakeDay` marks). `AHetedDock` (Ma's tick bar, glow grows with the fraction) locks „Kész a hetem” until the Heti tanulás was opened; closing stores the week in the account folder (`aheted-flags.json`: done, heti, sent verdicts) and shows `AHetedRewardScreen` (three dials + „Mostantól erre építek”). Verdicts are held 4 s (Visszavonom) then sent; 400/404/409 drop the card, offline disables the buttons. Decks stack at accessibility sizes. Review flags `-previewAHeted card|page|reward|empty|offline|naplo`, `-hetedAnswered N`, `-hetedHetiDone YES`, `-hetedScroll <id>` (seeded store, no transport). Tests: `AHetedClientTests`, `AHetedLogicTests`, `AHetedStoreTests`; backend `CompanionPeriodSummaryApiIT`.

> **2026-12-10 — Test gets the same day-switcher head (`mezo-r36n9.349`, decision #224).** `TestPage.hero` now holds only `VKCalendarButton` + „Test” (title2) + `EdzesFulBuild.dateLine` and `NaploWeekStrip` (new params `hue` — `.regeneracio` here — and `markWords`; Napló's defaults unchanged). Mark = a weigh-in that day (`SulySnapshot.logs`, `TestWeek.days`); tap = that day (`TestTab.pick`), swipe = ±1 week clamped to today (`NaploWeek.shift`), future days disabled. The Egészségfigyelő summary (headline, sentence, `VKDialRing` 96 pt, off chips, connect button) is `summaryCard`, a `VKGlassCard` right under `TestSceneCarousel`; the hero keeps its tone. „Vissza a mai napra” is gone. Review hook `-testScroll summary`. Tests `TestWeekTests`.

> **2026-12-10 — Napló hero as approved (`mezo-r36n9.353`, decision #222).** `.340` shipped the small `NaploFourStrip`; the approved spike was missed. Replaced by `NaploFourScene` (full-width `vkSceneFade` scene from `DayFour` moments: drawn tiles, done = check + time + energy and tap → `VKCheckInDetail`, now = gold ring, missed = dashed + Pótlom, big white *Most kitöltöm*, *Új bejelentkezés* when the open one is done) and `NaploAverageCarousel` (`VKSceneCarousel` 320 pt, one slide per energy/mood/stress/body: drawing, day average, vs the previous 7 days' average — stress inverted — and four 72 pt `VKDialRing`s in the moments' own hues). Pure builder `NaploDayAverages` (`NaploDayAveragesTests`).

> **2026-12-10 — One head for Napló and Edzés; Ma shows only the date (`mezo-r36n9.346`, decision #223).** `NaploPage.hero` copies `EdzesFulHero`'s head: calendar button, „Napló" in title2 bold, the day under it in `EdzesFulBuild.dateLine` wording; `NaploWeekStrip` reserves the Edzés strip's 6 pt sport-dot row so both strips are the same height; `naploDaySoFar` (the „Még nincs mai bejegyzés" line) removed. Ma head: no greeting, no „Ma" label — `maHeadDate(_:)` („Dec. 10., Csütörtök"). Test: `MaHeadDateTests`.

> **2026-12-10 — Page rhythm: Ma, Edzés, Test with full-width scenes and carousels (`mezo-r36n9.342`, spike `mezo-r36n9.336`, plan [`2026-12-10-boop-ritmus-oldalak.md`](../superpowers/plans/2026-12-10-boop-ritmus-oldalak.md), decisions #219–#221).** Kit `BoopDesign/Vilagos/VKScene.swift`: `VKSceneCarousel` (bare carousel, dots under it, stacks at accessibility sizes; `fullBleed` = one page per screen width, paging), `vkSceneFade()` (top/bottom mask 0 → 16 % → 80 % → 100 %), `VKSceneBand`, `VKEyebrow`. **Ma** (`Ma/MaSections.swift` `maSections(isToday:hasBrief:hasTanulasCard:rutin:hasProblem:)`, `MaScenes.swift`, `MaNapCarousel.swift`): Boop scene (with the „Boop a tegnapodról” row) → Heti tanulás → running-Rutin scene → „A mai napod” (Kaja · Sport · Egészség, 300 pt) → Idővonal; a non-running Rutin keeps `RutinMaCard` on top; old `MaKajaCard`/`MaSportCard`/`MaHealthCard` removed. **Edzés** (`EdzesFul/EdzesFulScenes.swift`): `EdzesPosterScene` when `EdzesFulToday.showsPoster` (workout/pótlás with a primary act; keeps Másik nap, Aznapi mozgás, Mégis a mai napot, offline age), `EdzesWeekCarousel` „A heted" (Kardió · Izom dials · Sport with Részletek/Rögzítés) replacing `EdzesFulLoads` + `EdzesFulSportCard`. **Test** (`Test/TestScenes.swift`, `TestScenesModel.swift`): `TestSceneCarousel` Alvás · Súly · Testadatok full-bleed 450 pt, `TestGroupCarousel` per metric group; `testBodyScene(...)` decides the Testadatok wording and wizard button. Tests: `MaSectionsTests`, `EdzesFulScenesTests`, `TestScenesModelTests`.

> **2026-12-10 — Súly: trend and the latest weigh-in on one card (`mezo-r36n9.337`, spec [`2026-12-10-boop-suly-trend-kartya-design.md`](../superpowers/specs/2026-12-10-boop-suly-trend-kartya-design.md), plan [`2026-12-10-boop-suly-trend-kartya.md`](../superpowers/plans/2026-12-10-boop-suly-trend-kartya.md)).** **Core:** `WeightReading.latestKg` (the latest weigh-in day's mean from `SulySnapshot.logs`). **App:** `TestWeightCard` (owner-approved spike v3) — goal headline (`title2` bold), a hue-lit *Trend* tile (kg, arrow + kg/hét in the verdict colour) beside a quiet *Ma mérve / Tegnap mérve / N napja mérve* tile (kg + `±x kg a trendhez` / `pont a trenden`), `Még x kg a célig` / `Elérted a célt` (season only; signed by the course, so a trend past the goal counts as reached), the action row; no chart; tiles stack at accessibility sizes; one VoiceOver element. `TestState.Weight` gained `paceUp`, `latestKg`, `latestWhen`, `latestDelta`, `toGoal`. Rutin page: hero `· trend X kg`, the *Súlyod* card shows `Trend X kg` + the latest weigh-in line from the shared `SulyStore`. Forma room: the testsúly arrow is the sign of scale − trend (±0,1; it compared the trend's kilograms to ±0,05 and always pointed up). Server side: the trend is time-based now ([`goal-engine.md`](goal-engine.md) §2 `WeightTrendService`). Tests: `VitalsBodyTests` (latest = day mean, three days back, none), `TestTabTests` (latest vs trend, past the goal on cut/bulk, no season). Checked in the simulator (`-preview shell`, Test tab and Rutin page) at the default size and at AccessibilityXXXL, where the two tiles stack.

> **2026-12-09 — Aznapi mozgás S3: heart section + protein note (`mezo-r36n9.326`).** `MovementBlock.Heart` (`maxHr`, 5-minute `points`, `zones` 1–5 in seconds, `recovery1min`) mapped from the server; `NapiMozgasHeartSection` (`ios/Boop/Edzes/NapiMozgas/NapiMozgasHeart.swift`) draws the curve over the five zone floors (one VoiceOver element „Pulzus: átlag N, csúcs M, a legtöbb idő a 3-as zónában”, drawn without animation under Reduce Motion), the zone rows 5 → 1 (longest bar full width; at accessibility text sizes name and time on one line with the bar under them) and the recovery line; gym and sport blocks show it when `heart != nil`, else the heart-missing line. `MovementCopy.recoveryLine` (≥ 30 / 20–29 / < 20) and `proteinLine(proteinG:targetG:)` on the cross-effects card. Tests: `DayMovementClientTests` (heart mapped), `MovementCopyTests`, `NapiMozgasHeartTests`.

> **2026-12-09 — Aznapi mozgás S2: ceremony page 2 on the shared block (`mezo-r36n9.326`).** `BoopCore/Train/DayMovement+Session.swift` `MovementBlock.gym(session:energy:closedAt:title:)` builds the gym block from the frozen session (id `gym:<ref>`, stars/verdict from `WorkoutResult`, volume Σ kg × reps, working sets, record from `.record` verdicts; no comparison/effort/HR). `WorkoutCeremonyDetails` (now given `session` + `closedAt`) shows `NapiMozgasGymBlock(starsRow: false)` in place of the kcal card and opens a `NapiMozgasStore` for the close's day (re-read when the server kcal arrives and 6 s later); `pick(local:day:sessionStart:)` swaps in the server's gym block starting within 2 min (keeping the close's stars when the server has none), and `showsSummary` replaces the muscle card with `NapiMozgasSummaryCard(short: true)` only once the day answer holds a block. The heart line waits for the server block. Grid cells are one VoiceOver element each („kb. 380 kilokalória, becslés”); an estimate shows „kb.”. Tests: `MovementLocalBlockTests`, `WorkoutCeremonyDetailsTests`, `WorkoutCeremonyPageTests.eachPartIsOneElement` (new wording).

> **2026-12-09 — Aznapi mozgás: a past day's every workout on one page (`mezo-r36n9.326`, spec [`2026-12-09-boop-napi-mozgas-design.md`](../superpowers/specs/2026-12-09-boop-napi-mozgas-design.md), plan [`2026-12-09-boop-napi-mozgas.md`](../superpowers/plans/2026-12-09-boop-napi-mozgas.md)).** **Core** (`BoopCore/Train/DayMovement.swift`): `DayMovement` / `MovementBlock` (public inits for app tests), `TrainClient.dayMovement(date:)` (`getDayMovement`) and `movementDays(from:to:) -> Set<String>` (`listMovementDays`), `MovementCopy` (energy label per source, the heart-missing line, durations, load/cardio words, the formula line, activity names). `WorkoutFinishPayload` gained optional `stars` / `verdict`; `EdzesRoom.sendFinish` sends the ceremony's `WorkoutResult` with the finish, so a later re-read shows the same stars. **App** (`ios/Boop/Edzes/NapiMozgas/`): `NapiMozgasStore` (cache-first `ServerCache` endpoint `train-movement`, stale note when offline, `.offline` / `.failed` without a cache), `NapiMozgasPage` (hero with back, date, a week strip where only marked days are tappable — capped at xxLarge —, three stats that stack at accessibility sizes; summary card with muscle/cardio dot bars, body map + muscle lines merged by Hungarian name; cross effects; empty / loading / offline / failed states), `NapiMozgasBlocks` (gym block: stars, grid, records, comparison, effort ring, exercises with set capsules, heart-missing line; sport block: distance, pace, time, kcal, HR). **Entry:** `EdzesFulBuild.otherDay(…, movementDays:)` sets `EdzesFulToday.movement` for a past day in `movementDays` (an other-week day says „Ezen a napon mozogtál.”); today gets it once a workout is done and none runs; the card shows a quiet „Aznapi mozgás” button (or a link under the primary); `EdzesFulLayer.movement(date)` opens the page; `EdzesRoom` loads 180 days of `movementDays` (cache `train-movement-days`) and adds them to the calendar marks, so watch-only days get a dot. Server side: [`train.md`](train.md) §4 *Day movement*. Preview: `-previewNapiMozgas <date>`; `-preview shell` answers both calls. Tests: `DayMovementClientTests`, `MovementCopyTests`, `NapiMozgasStoreTests`, `NapiMozgasPageTests`, `EdzesFulBuilderTests` (movement cases).

> **2026-12-10 — „Most ne tanulj”: the learning pause (`mezo-r36n9.319` release 2, `mezo-rrjxe`).** `BoopCore/Tudas/LearningPause.swift`: `LearningPauseDuration` (TODAY „ma estig” · UNTIL_MORNING „holnap reggelig” · UNTIL_RESUMED „amíg vissza nem kapcsolom”), `LearningPauseState` (lenient; `isPaused(now:)` treats a past `plannedEndAt` as not paused; `label` „eddig: ma 24:00” / „eddig: holnap 7:00” / „amíg vissza nem kapcsolod”; `promise` verbatim), `LearningPauseClient` (`GET/PUT/DELETE /api/auth/learning-pause`), `LearningPauseStore` (`@MainActor @Observable`, no cache on purpose — a stale „paused” is worse than none; cleared on sign-out). Screens `ios/Boop/Tudas/TudasPause.swift`: `TudasPauseRow` (switch at the foot of the „Mit tud rólam Boop” page; on → `TudasPauseSheet` with Boop's face, the promise and the three durations), `TudasPauseStrip` („Szünetel a tanulás · eddig: …” + „Újra tanulhatsz”) on the page top and under the Boop chat top bar (`BoopTabView.topInset` grows 76 → 128 while paused). Preview: `-previewTudas page -tudasPaused YES`. When a timed pause runs out the store bumps `expiredTick` and reloads, so the strips leave by themselves. Server gates: [`companion.md`](companion.md). Tests: `LearningPauseTests`.

> **2026-12-10 — „Mit tud rólam Boop”: what Boop knows, on shelves (`mezo-r36n9.319`, spec [`2026-12-10-boop-mit-tud-rolam-design.md`](../superpowers/specs/2026-12-10-boop-mit-tud-rolam-design.md), plan [`2026-12-10-boop-mit-tud-rolam.md`](../superpowers/plans/2026-12-10-boop-mit-tud-rolam.md)).** `BoopCore/Tudas/`: `TudasWire` (lenient `KnowledgeFact`, `FactCandidate`, `FactEvidenceItem`, `PersonSummary`/`PersonFact`, `KnowledgePortrait`, `FactUsage` with `recent`; `LenientList` skips bad rows), `TudasClient` (the ONE client for facts, candidates — shared with „A heted” `.320` —, evidence, people, portrait, `confirmFact`, `factUsage(days:)`), `TudasShelves` (pure builder: fixed topic order health/train/fuel/life, unknown category → life; refuted/superseded/merged hidden, owner-muted dimmed at the end; portrait groups claim facts, the rest → „Egyéb”; fresh = 14 days max 6; most used / unused (only when use data exists, muted excluded); review queue = never reinforced, never owner-confirmed, in prompt, max 10; certainty strong = owner-confirmed or manual/question or ≥ 3, confirmed ≥ 1, else once; `deckIndicator` dots ≤ 12 else „7 / 41”), `TudasStore` (`@MainActor @Observable`, cache `tudas/page`, facts+people+portrait+use read together — a failed portrait/use still builds the page; optimistic confirm with rollback; forget hides at once and sends the DELETE only on `commitPendingForgets()` — toast end, page close, app leaving foreground). Screens `ios/Boop/Tudas/`: `TudasPage` (`TudasEntryRow` in the account sheet and chat settings → full-screen `TudasScreen`; hero „Így ismerlek”, „Igaz még?” entry, shelves on `VKSceneCarousel`, people, empty/failed/offline), `TudasFactPage` (`TudasDeck` paged full-screen pages: head art, source/date chips, certainty + „Igaz, megerősítem”, use bars + „Legutóbb ehhez kellett”, three round actions), `TudasFactSheets` (edit sheet, „Honnan tudom”), `TudasReview` (swipe deck, VoiceOver actions „Igaz”/„Már nem igaz”, Javítom/Felejtsd el dialog, summary), `TudasPreview` (fixtures; `-previewTudas page|deck|review`, `-tudas empty|offline|error`, `-tudasFact <id>`). Server: `GET /api/companion/portrait`, `POST /api/companion/fact/{id}/confirm`, `GET /api/companion/fact/usage` (see [`companion.md`](companion.md)). The learning-pause switch: the entry above.

> **2026-12-09 — „Boop a napról”: the server's day review in the morning and in Napló (`mezo-r36n9.327`, spec [`2026-12-09-boop-ai-megjelenes-design.md`](../superpowers/specs/2026-12-09-boop-ai-megjelenes-design.md) §5.3, plan [`2026-12-09-boop-a-naprol.md`](../superpowers/plans/2026-12-09-boop-a-naprol.md), decisions #217–#218).** `BoopCore/Napertekeles/DayReview.swift`: `DayReviewWire` (lenient decode of `GET /api/me/day/{date}/evaluation`, `getDayEvaluation`; the score fields are never decoded), `DayReview` (only `state == scored` with a non-empty narrative; paragraph 1 → `good`, the rest → `next`; chip tone win → good, key → watch, else neutral; a defensive filter drops any highlight containing „pont”), `DayReviewClient` over `RawJSONClient`, and `DayReviewStore` (`@MainActor @Observable`, cache-first `ServerCache` endpoint `naperteke`, 30-day max age, a day without text clears the entry, offline keeps the cache and retries on the next visit; injected from `RootView`). **Ma:** `VKBoopMessageCard` gained an optional bottom row (`VKBoopCardRow` + `onRow`, its own button under a thin rule — the main area stays one button, no nesting); `MaPage` shows „Boop a tegnapodról” + the first sentence only on today's view and only when yesterday's text exists, opening `Napertekeles/NapErtekelesViews.swift` `NapErtekelesSheet` (eyebrow „Tegnap · <date>”, chips, „Ami jól ment”, „Ma erre figyelj”, „Kérdezem Boopot róla” closes it and opens the chat). **Napló:** a past day (`NaploPage` and the older-day `NaploDayDetail`) starts with `NapErtekelesCard` („Boop a napról”, chips, paragraph 1, „Másnapra” + paragraph 2). Preview: `-preview shell` answers every past day with invented text; `-napErtekeles none|error`. The evening close keeps its one sentence. Server side: `DayReviewService.PROMPT_VERSION` `v3-boop` keeps points out of the prose (see [`companion.md`](companion.md)).

> **2026-12-09 — The Rutin (`mezo-r36n9.317`, spec [`2026-12-09-boop-rutin-design.md`](../superpowers/specs/2026-12-09-boop-rutin-design.md) §5a/§5b/§7, plan [`2026-12-09-boop-rutin.md`](../superpowers/plans/2026-12-09-boop-rutin.md)).** The season is called **Rutin** in everything he reads (code, wire and tables keep `season`); one Rutin = one goal + one mezociklus of the same length (4–8 weeks), the year plan is dropped (decision R2). Code `ios/Boop/Rutin/` + `ios/BoopKit/Sources/BoopCore/Rutin/`; the release switch `RutinFeature` (`RutinHub.swift`; `defaultOn` is true in this release; test launches override with `-rutinEnabled YES|NO`; review launches `-previewRutin wizard|ma|oldal [-rutinStep N]` open the fixture-fed `RutinMotion` preview, nothing is sent).
> - **Ma card** (`RutinMaCard`, top of Ma): five states from `RutinCardState.of(season:week:saved:today:)` — *none* („Építsük fel a Rutinod”), *half-done* („Folytasd (N / 21)”, wins over everything), *planned* („indul: <nap>”), *active* („N. hét / M”, kcal line), *ended*. Tap: planned / active → the Rutin page, otherwise the wizard (`RutinWizardCover`, a `fullScreenCover`).
> - **Rutin page** (`RutinPage`): week ring, title, dates, current weight, pace pill, weight curve, tiles for block / food / sleep; **„Rutin módosítása”** opens the wizard on the summary step prefilled from the running Rutin (`RutinDraft.init(modifying:seasonId:)` keeps the running block and its first day, `fixedStart`, unless he picks a new programme); **„Rutin lezárása”** (confirm) calls `RutinHub.close` → the existing `EvadClient.close` (`closeSeason`), which closes the season today; the season close itself never ends the block. Since 2026-12-10 (`mezo-r36n9.357`) the page reads `PlanClient.runningBlock()` on load and, when a block runs, the confirm offers **„Lezárom az edzésblokkal együtt”** (`RutinClose.run`: season first, then `closeBlock` = `POST /mesocycles/{id}/close`, no self-eval; a block failure after the season closed returns `.blockStillRunning` instead of throwing) or **„Csak a Rutint zárom le”**; with no block it is the plain „Lezárom”. If the block close fails, the page stays on its empty state with the message and a **„Leállítom az edzésblokkot”** button (its own confirm) — Edzés no longer ends blocks, so this is the recovery path. All logged data stays.
> - **Wizard** (`RutinSteps.swift`, `RTModel` in `RutinModel.swift` / `RutinFoodModel.swift`, flow in `BoopCore/Rutin/RutinFlow.swift`): 21 numbered steps plus intro, interstitials, building and done (spec §5a; ruling R6: hangsúly → program → Mező-mód). Each step previews through the server; the draft is a versioned JSON file per user (`RutinDraftStore`), so it can be left at any step (**„Félbehagyod?”**) and resumed from the Ma card; an unreadable older draft is dropped and the wizard restarts prefilled. **One approve** (`RTModel.approve` → `RutinClient.approve`, `POST /api/seasons/rutin`) writes season + block + meals per day + sensitivities + his own goal values in one server transaction (a failure writes nothing, the draft stays); the supplements (one protocol item per dose slot, creatine goal follows) and the first weekly menu are written right after by `afterApprove`, best-effort. A new Rutin starts next Monday (or today if chosen); before that the card says „Hétfőn indul”.
> - **Diet-style step** (`mezo-r36n9.339`, 2026-12-10; `RutinArany.swift`, `BoopCore/Rutin/MacroMath.swift`, `RutinMacroModel`): step **„Milyen arányokat szeretnél megcélozni?”** (until 2026-12-23 „Milyen arányban eszel?”) sits after „Izmok” and before „Így oszlik el a heted”, so the wizard has 21 numbered steps. Six cards — Kiegyensúlyozott, Magas fehérje, Sportolói (`high_carb`), Kevesebb szénhidrát, Keto (carbs ≤ 50 g every day), Egyéni (protein 1.6–2.6 g/kg + a fat-share slider from max(20 %, fat-floor share) to 45 %; an older `low_fat` setting shows as Egyéni) — each with a bar and grams for his average day from the local `MacroMath` mirror of the server maths; Boop's pick carries a „miért” line (≥ 3 hard/match sport days or ≥ 5 sport days → Sportolói; cut with gym → Magas fehérje; lean_bulk/bulk with ≥ 4 gym days → Magas fehérje; else Kiegyensúlyozott; keto / low-carb never recommended) and a „szűk” line shows when carbs are squeezed. The style rides `SeasonRutin.macroStyle/proteinGkgX10/fatPctX10`; approve writes it into the diet settings, a modify sends it only if he changed it. **Recipe fill:** in the recipes step, when fewer than 2 picked recipes per meal fit the window, Boop offers to write recipes (≤ 2 per short meal, ≤ 6 in all, once per wizard visit) through the recipe workshop; each kept one goes through the normal recipe review and joins the Rutin's recipes, dropped ones are discarded. **Étel → Étrend-beállítások:** the macro profile is read-only while the Rutin is on, with „A Rutinban módosítod” opening the wizard on the new step. The draft file is version 2; a version-1 half-done draft migrates (+1 page from the old index 13). Server side: [`season.md`](season.md), [`goal-engine.md`](goal-engine.md), [`fuel.md`](fuel.md).
> - **Removed or moved** (only the Rutin edits them now): goal and sleep-goal on the Test (Testadatok) page — the cards open the Rutin, text „A Rutinban módosítod”; the old guided setup there and on the Test tab opens the Rutin wizard; in Edzés the block's *Indítás ma / Újraindítás / Lezárás / Törlés*, the empty-state ways to start a block, the Éves terv menu item / tile and the Következik card are gone (Szünet, Folytatás, Szerkesztés, Mentés sablonba stay; a line says the block starts and ends with the Rutin); Kaja goals show „A Rutinban módosítod” instead of „Átírom”; meals per day in the Étel rhythm sheet is read-only (the caffeine cutoff stays editable); since 2026-12-10 (`mezo-r36n9.341`) the Testadatok Cél and Alvás cards are plain read-only cards (no tap target, no head arrow) wrapped in `TDRutinOwned` with a `TDRutinLink` „A Rutinban módosítod” capsule that opens the Rutin wizard, and the Kaja part shows „Koffein-stop” (editable) + „Napi étkezések” (read-only, Rutin link) instead of the „Napi ritmus” row; Rutin off keeps the old tappable cards; first-run onboarding builds the first Rutin. Visible „Évad” copy is „Rutin” across the app (the old Évad room stays hidden; its own strings keep „Évad”).
> - **Out of scope, follow-up:** the weekly Sunday Rutin review („Vasárnapi heti Rutin-átnézés”). Server side: [`season.md`](season.md), [`goal-engine.md`](goal-engine.md), [`fuel.md`](fuel.md).

> **2026-12-11 — readable memory text (`mezo-r36n9.379`).** `BoopCore/Chat/ChatMemoryText`: `turns(_:)` splits a stored past conversation (`Felhasználó:` / `Mezo:` / `Boop:` line prefixes) into Te/Boop turns, `searchHits(_:)` parses the `search_personal_memory` tool output (`- kind|yyyy-MM-dd|text [source=…]`, continuation lines joined, tag dropped, `A --REL--> B` → `A → B`), `label(_:_:)` names every production memory kind in Hungarian (fallback „Emlék”, never a raw `snake_case`). `MemoryGistView` draws the dialogue (Boop turns with a lilac rule, VoiceOver „Te: …” / „Boop: …”); the *Utánanézett* card of `search_personal_memory` (now „Emlékeim”, domain `memory`) shows dated memory cards, three then *Mind a N emlék*. Shots: `docs/superpowers/specs/assets/2026-12-11-*.png`.
>
> **2026-12-10 — „Erre építettem” / „Ezeket is megkaptam” (`mezo-r36n9.371`).** The server now checks after each answer which memories and facts it built on. `ChatMemory.used` (optional) and `ChatMessage.attribution` (`pending|done|failed|skipped`, nil on older answers) come from the wire; accessors `isLegacy`, `isAttributed`, `attributionPending`, `builtOnMemories`, `receivedMemories`, `showsFacts`, `showsMemories`, `memoryCount`. `ChatStore2.pollFollowUps` (now 3/4/6/8 s) also brings over memories (keeping local „Nem ide illik”), facts and the status, and keeps asking while `pending`. Pills: „Emlékek” and „Tudom rólad” stay hidden while pending; „Emlékek” counts the used memories once done; „Tudom rólad” only when done (or on an older answer). `ChatDetailSheet` memories: done → „Erre építettem” timeline, then a folding „Ezeket is megkaptam” (VoiceOver „Ezeket is megkaptam, N emlék”, hint „Kibontja”, no animation under Reduce Motion); failed/skipped → only „Ezeket is megkaptam”; older answers as before. Facts intro „Ezeket vettem figyelembe a válasznál.” Preview: the tiredness answer in `PreviewTransport` carries an attributed sample. Tests in `ChatStore2Tests`.

> **2026-12-10 — the answer-icon detail sheets redrawn (`mezo-r36n9.360`, plan [`2026-12-10-boop-chat-reszlet-lapok.md`](../superpowers/plans/2026-12-10-boop-chat-reszlet-lapok.md)).** Owner: the sheets were „csak végtelen scroll” and „béna és lista”. `ChatMapping.message` now keeps each `knowledge_fact` item's `label` as `ChatMessage.factTopics` (parallel to `facts`, optional so older caches decode → those facts fall into „Egyéb”). Pure builders `BoopCore/Chat/ChatDetailGroups.swift`: `facts(_:)` (fixed order health · train · fuel · life · other → Egészség · Edzés · Táplálkozás · Élet · Egyéb), `council(_:)` (by expert, first-seen order), `isLong`/`lineCount` (≥ 8 lines is long). `ChatDetailSheet` opens each sheet on a hero — `ChatDonut` (topic share + total), `ChatLookupPath` (look-ups in order, drawn icons on a line), `ChatExpertFace` stack, a memory timeline with a match bar — then `VKTintCard`s: a topic card shows 3 facts (all when ≤ 4) and *Mind a N tény*; a source card shows a one-line finding big, a long one its part chips (`ChatChipRow` over the `ChatFlow` layout), 3 lines and *Mind a N sor*. A long group opens `ChatDetailPageView` inside the same card (*Vissza*; slide, fade under Reduce Motion): facts as numbered tiles, 3+ short titled parts (a week's days) as a `VKSceneCarousel` with dots, otherwise stacked part cards with „Elkészítés/Lépés” lines numbered. Preview data has 21 topic-tagged facts, a week plan and a recipe (`-previewOpen chatAnswer -previewDetail chatFacts|chatSources|chatCouncil|chatMemories`). Tests `ChatDetailGroupsTests`, `ChatDetailPreviewTests`.
>
> **2026-12-10 — follow-ups step aside on scroll (`mezo-r36n9.335`).** The suggested next questions above the composer fade out (opacity + a 12-pt drop, opacity only under Reduce Motion; no hit-testing, hidden from VoiceOver) while he scrolls up through older lines, and come back only within 60 pt of the bottom (since `mezo-r36n9.383`, 2026-12-11: scrolling down mid-conversation used to bring them back over the text). Since `mezo-r36n9.387` the view widens that bottom zone by the suggestions' own room (`nearBottom:` = 60 + n×52), so they return as soon as the last line is in view, and when they return short of the bottom the chat glides to `end` once the scroll phase goes idle (`settleToBottom`), so they never cover text. Since `mezo-r36n9.390` the fling's coast (`.decelerating`) counts as his motion too, so a fast flick up hides them; programmatic scrolls (`.animating`) still never do. `BoopTabView` feeds `onScrollGeometryChange` into the pure `BoopCore/Chat/FollowUpVisibility` (they hide only while the finger drags — `onScrollPhaseChange` `.interacting` — and after 60 pt up, so a fling's rubber-band bounce or coasting never hides them; once hidden they return only near the bottom; `FollowUpVisibilityTests`); `ChatComposer.followUpsShown` applies it. The bottom spacer keeps its follow-up room, so nothing jumps.

> **2026-12-10 — search over the chat's text (`mezo-r36n9.315`).** The drawer's search field (`ChatDrawer`) now asks the server (`ChatAPI.search` → `GET /api/companion/search`, [`companion.md`](companion.md)) through `BoopCore/Chat/ChatSearch.swift` `ChatSearchModel` (≥ 2 chars, 300 ms debounce, newest query wins). `ChatSearchResults` replaces the three groups: *Találatok* (word hits, match bold in `VK.ink` via UTF-16 `highlightRanges`) then *Hasonló téma* (meaning hits); each row = snippet (3 lines, 8 at accessibility sizes) + „title · date”; spinner in the field; „Nincs találat erre: „…””. Server error/offline → the old title filter with „Net nélkül csak a címekben keresek”. A tap closes the drawer and calls `ChatStore2.open(_:focus:)`; `focusMessageId` makes `BoopTabView` scroll the message to the centre (no animation under reduced motion) and light it for 1.5 s. Preview: `-previewOpen chatDrawer -previewSearch térdem` (`nincs` = no hits). Tests `ChatSearchTests`.
> **2026-12-10 — files in the chat (`mezo-r36n9.314`, `.329`).** `ChatAttachSheet` gains a *Fájl* row (detent 370) → `.fileImporter` with `ChatFileTypes.all` (PDF, DOCX, XLSX, CSV, plain text, Markdown); `BoopCore/Chat/ChatFiles.swift` `ChatPickedFile.make(url:)` reads it security-scoped and checks kind/size (≤ 20 MB, Word/Excel ≤ 10 MB; toasts via `ChatFileTypes.line`). The composer shows `ChatFileCard` (drawn file icon, middle-truncated name, „PDF · 1,2 MB”, remove) above the field; a file alone sends „Mit gondolsz erről a fájlról?”. `ChatStore2.ask(_:photos:file:online:)` refuses a file offline („Fájlt csak nettel tudok elküldeni”), otherwise uploads it first (`ChatAPI.uploadFile`, multipart), then streams with `fileId`; a failed upload marks the question failed and *Újra* uploads it once (after a relaunch from the `chat-files/` cache). `ChatMessage.file: ChatFileRef?` (`{id,name,pages}`, „PDF · 4 oldal”) shows the card in his bubble; tap → `ChatFilePreview` (QuickLook over a temp copy under the file's own name). **.329:** the no-stream fallback now sends `photoIds` and `fileId` (`ChatAPI.sendWith`); `ChatAPI.deleteUpload` exists for abandoned uploads (no drop-question control yet). Previews: `-previewDetail chatFilePick|chatFileSent`. Tests `ChatFilesTests`.
>
> **2026-12-10 — „Szakértők” under the answer (`mezo-r36n9.321`).** `ChatMapping.message` splits `recalled[]` items of `kind = council_claim` into `ChatMessage.councilLines` (`ChatCouncilLine(expert, verdict)`, optional so older caches decode; accessor `council`). `ChatAnswerView` shows a fourth pill (icon `kaja-ikon-experts`, amber card with three figures; „N vélemény”) when there are lines, and with four pills the reactions move to their own line; it opens `ChatDetailSheet` `.council` (intro „A szakértőim ezt gondolják rólad…”, one row per expert). The views are written after the answer, so `ChatStore2.pollFollowUps` (3/4/6 s) now brings over follow-ups and council lines alike and stops early only when both are there. Preview `-previewDetail chatCouncil`. Tests in `ChatStore2Tests` (`ChatTurnMemoryTests`).
> **2026-12-09 — photos in the chat (`mezo-r36n9.313`, spec [`2026-12-09-boop-chat-kepkuldes-design.md`](../superpowers/specs/2026-12-09-boop-chat-kepkuldes-design.md)).** The composer's „+” opens `ChatAttachSheet` (Fotó — `CameraPicker`, hidden without a camera · Galéria — `.photoLibrary(limit:)` · Étel rögzítése — the capture sheet as before). Picked pictures are prepared off the main actor by `BoopCore/Chat/ChatPhotos.swift` `ChatPhotoPrep.jpeg` (ImageIO thumbnail, upright, 2048 px long edge, JPEG 0.8, no metadata so no GPS) into `ChatPickedPhoto`s shown in `ChatPhotoStrip` above the field (≤ 4, each removable; send works with photos alone — the question becomes „Mit látsz a képen?”). `ChatStore2.ask(_:photos:online:)` refuses photos offline (the view toasts „Képet csak nettel tudok elküldeni”, the photos stay; a photo question never enters the outbox), otherwise uploads each (`ChatAPI.uploadPhoto`, hand-built multipart over `RawJSONClient.sendRaw(contentType:)`), then streams with `photoIds`; an upload failure marks the question failed and *Újra* uploads again. `ChatPhotoCache` (memory + `chat-photos/` folder, ids are immutable) holds just-sent bytes under their new ids, so `ChatBubblePhotos` → `ChatPhotoGrid` shows them at once and loads older ones from `GET /api/companion/photo/{id}`; tap → `ChatPhotoViewer` (black, paged, pinch/double-tap zoom). `ChatMessage.photoIds` is optional so older caches still decode. Previews: `-previewDetail chatAttach|chatPhotoPick|chatPhotoSent|chatPhotoView`. Tests `ChatPhotosTests`.

> **2026-12-09 — chat refinements (`mezo-r36n9.318`).** Answers render Markdown (`ChatText.blocks/inline` + `ChatRichText`: headings, bullet/numbered lists, bold/italic); the three answer icons open `ChatDetailSheet`, a near-full-screen card over a blurred chat (`fullScreenCover` + clear presentation background) with sources split by `ChatText.sections` ("label: a, b, c" → titled list), numbered facts and memory cards — the 320-pt popover is gone, and *Lépések kinyitva* now shows an inline „Utánanéztem: …” line instead of auto-opening. `ChatStore2.pollFollowUps` re-reads the conversation at 3/4/6 s because follow-ups are now written after the answer commits.

> **2026-12-09 — „Az egy AI” slice 1: the chat (`mezo-r36n9.18`, spec [`2026-12-09-boop-egy-ai-chat-design.md`](../superpowers/specs/2026-12-09-boop-egy-ai-chat-design.md), plan [`2026-12-09-boop-egy-ai-chat.md`](../superpowers/plans/2026-12-09-boop-egy-ai-chat.md)).** The Boop tab (`ios/Boop/BoopChat/BoopTabView.swift` + `ChatAnswerView`, `ChatComposer`, `ChatDrawer`, `ChatSettingsSheet`, DEBUG `ChatPreview`) runs on `BoopCore/Chat/` — `ChatStore2` (day's own conversation by default, threads, streamed answer, outbox fallback `chatQuestion` with title + mode, reactions, „Nem ide illik”, turn memory polled at 2/3/5 s and read once on open, preferences optimistic with rollback, refresh skipped while an answer arrives, cache `chat-cache.json`), `ChatAPI` (lenient hand-decoded calls over `Session.raw`), `ChatStream` (`SSEParser` + its own `URLSession`, 60 s / 300 s). `VKBoopFace` (Napszem) is the chat's face; `VKBoopDot` stays elsewhere. Eight new drawn 3D icons (`kaja-ikon-{search,memory,facts,react-good,react-neutral,react-bad,gallery,file}`, light variants). Wired via `RitmusEnvironment.attachChat2` (live only when `raw` is given); the old `ChatStore` stays for the paused RPG target. Server side: [`companion.md`](companion.md) 2026-12-09. Previews: `-preview shell -previewLayer chat -previewOpen chatEmpty|chatAnswer|chatAsk|chatStream|chatBroken|chatLearn|chatDrawer|chatSettings`.

> **2026-12-08 — Mezociklus életút: the whole life cycle in one place (`mezo-r36n9.288.28`, spec [`2026-12-08-boop-mezociklus-eletut-design.md`](../superpowers/specs/2026-12-08-boop-mezociklus-eletut-design.md), plan [`2026-12-08-boop-mezociklus-eletut.md`](../superpowers/plans/2026-12-08-boop-mezociklus-eletut.md)).** **Home** (`Edzes/Mezociklus/MezoHomePage.swift`, replaces `MezociklusokPage` and the Edzés tab's one-tap `EdzesFulStartPage`, both deleted): four states from the pure `mezoHomeState` — running · paused (14+ days = long pause, `MezoHomeState.longPauseDays`) · planned-only · empty („Hogyan kezdjük?": Boop javasol, Sablonból / Korábbiból via `MezoPickSheet`, Éves terv). Hero with `VKWeekStrip` + a tapped week's summary, one primary button per state (Szerkesztés / Folytatás / Megnézem), two stat cards → `MezoStatSheet`, Teendők 2×2 tiles, red Törlés row; „…" → `MezoLibrarySheet` (Boop javasol, Tervezett, Sablonok/Lezártak carousel, Éves terv). **Confirmations** (`MezoDeleteConfirm.swift`): pause is instant with a „Visszavonás" toast (resumes the same day — no date change), resume confirms the new end date (`MezociklusokModel.resumeEnd`, whole-week shift) and a planned run it pushes later, starting over a current run says it closes it, deletes say what stays (the template, every logged workout). **Detail** (`MezoDetailPage.swift`) restyled, per-kind bottom bars, `onDeleted`. **Editor** (`EdzesTerv/`): `DayPager` (edge-to-edge day titles, pencil rename alert → `BlockDraft.renameDay`), day summary with per-muscle bars, each exercise its own card with reps + RIR always visible and amber warnings from `EditorRules` (5 sets/exercise, 8/muscle/session, 22/day), `ExerciseSettingsSheet` (sets + RIR wheels, the 8 `RepRange`s with AJÁNLOTT), `MuscleCard` (body strip crop — a local wrapper, the kit untouched — `PlanArcGauge`, H…V week row), `WeeksEditor` on the Mezociklus tab (4–8 weeks, light-week tiles, started weeks locked; `BlockDraft.setWeeks`). Save sends `renameDay` per changed name and `updateWeeks` (run mode); a template writes `weeks` + `phaseCurve`. **Ma wall:** `mezoLongPauseWallCandidates` — one `.improves` card at 14+ paused days, read from the Mezociklus list's saved copy (`MezociklusokModel.cachedGroups`, no call of its own), tap → `RoomEntry(.mozgas, sub: "mezo")` opens the home; no push. **Client** (`PlanClient`): `pause`, `resume`, `deleteBlock`, `updateWeeks`, `renameDay` (PATCH), `deleteTemplate`; `WireBlock.pausedOn/pausedWeek`; new refusal texts for `TRAIN_MESO_NOT_PAUSED`, `…_WEEKS_OVERLAP`, `…_WEEKS_INVALID`, `TRAIN_DAY_NAME_INVALID`. Server: [`train.md`](train.md) §4 *Life cycle*. **Not shown on purpose:** records and per-week done counts of a running run (no server read yet — the Rekordok card shows „–" and points to the zárójelentés). Previews: `-previewMezo list|paused|pausedLong|plannedOnly|empty|detail|detailClosed`, `-previewBlokkTab mezociklus`. Tests: `MezoLifeCycleTests`, `PlanLifeCycleClientTests`. **Review fixes:** the editor counts started weeks as the server does (`BlockDraft.startedWeek` — the paused week, else the live calendar week; the stored `currentWeek` lags the rollover), a light week already under way is spent (no second one, `lightWeek(after:)` is what is sent), a consolidation block keeps its 1–3 range with a light week on it, and the resume confirmation moves a planned run only when it is in the way (`resumedPlannedStart`).

> **2026-12-10 — Check-in dial arc follows the finger (`mezo-r36n9.365`).** `VKDialRing` animated every value change with the 1 s score fill, so the dragged check-in arc trailed the finger. New `followsTouch:` (default false, every other dial unchanged): the first fill stays 1 s, later changes use `spring(response: 0.15, dampingFraction: 0.95)`; `CheckinDial` passes `true`.

> **2026-12-10 — Check-in dial haptic fixed; since 2026-12-30 it plays through `PCHaptics` (`mezo-r36n9.356`).** The owner felt nothing on the phone while dragging `CheckinDial`: the SwiftUI `.sensoryFeedback(.impact(flexibility: .soft, intensity: 0.45), trigger: value)` was too weak/unreliable. The dial now holds a `UIImpactFeedbackGenerator(style: .rigid)` in `@State`, prepares it at touch-down and fires `impactOccurred(intensity: 1.0)` in `set(_:)` on every real step change (drag, tap, VoiceOver adjust); the same dial serves the Este „A nap mérlege”.

> **2026-12-10 — The four daily check-ins redesigned (`mezo-r36n9.340`, decisions #225–#227; spec [`2026-12-10-boop-napi-negy-bejelentkezes-design.md`](../superpowers/specs/2026-12-10-boop-napi-negy-bejelentkezes-design.md), plan [`2026-12-10-boop-napi-negy-bejelentkezes.md`](../superpowers/plans/2026-12-10-boop-napi-negy-bejelentkezes.md)).** **Question set:** the server's `mezo.checkin.plan.slots` now asks eight always-items (energy, mood, stress, body, mental, motivation, hunger, craving) plus per-moment extras; `adaptive.enabled: false` (the question of the day is off, the plan returns `adaptive: null`; the app sets `adaptiveItem` nil). **Core:** `BoopCore/Ritmus/QuestionFlow.swift` (value type shared by the check-in and the close: index, value, pain gate, picks, answers with skipped, `back`, `shownItems` for a quick exit's `askedItems`), `CheckinMood` (15 states, priority pick, `why` with the week comparison when it differs by ≥ 1), `CheckinSeries` (pager order mood · stress · energy · mental · body · motivation · hunger · craving, opens on energy, week average from ≥ 3 days), `CheckinInsights` (`PatternLite`/`ReadinessLite`, `mostMoved`, the learning card = a checkin- series hypothesis closest to its gate, `suggestion` = the readiness OFFER first, else today's open capacity proposal), `CheckinExtrasClient` (`getTodayReadiness`, `POST` choose LIGHTEN/KEEP, `listPatterns`), `DayFour` (the Napló strip's states: done · missed(catchUp ≤ 7 days) · now · upcoming „10:00-tól” / „14:30 után” / „18:00-tól”), `EveningCheckInPayload` + `DayClosePayload.dayBalance`. **App:** `Ritmus/Checkin/` — `CheckinQuestionScreen` (closures in; mesh ground per item `CheckinPalette.look`, `CheckinFigure` 16 drawn kinds, `CheckinDial` drag 26 pt/step + tap + VoiceOver adjustable, pain Nem/Igen gate, craving/pain chips, back arrow + left-edge swipe, „Most csak ennyi” from the second item; buttons capped at AX1, anchors at xxxLarge), `BoopMoodView`, `CheckinSummaryModel`, `CheckinChartPager` (screen-to-screen, neighbours peek, predicted curve + dashed week average, tap a dot → `VKCheckInDetail`), `CheckinInfoPager` (computed · learning · suggestion cards; lighten Marad/Kérem, capacity Hagyjuk/Jóváhagyom). `CheckinView` and `EsteView` both use the question screen; `CheckinDone` is rebuilt (mood hero with the four-moment pills and a glow + haptic when all four are done → Boop line → chart pager → info pager → voice row → Kész). **Este:** `EsteFlow.Phase` questions → page; the page has the evening check-in as a done step with „Módosítom” (`editQuestions`), the goal, **„A nap mérlege”** 1–10 on `CheckinDial` with the scale figure (required), Mesélj; the close sends `dayBalance` + `eveningCheckIn` (local close keeps `dayRating = (balance+1)/2`, a local 20:00 `LedgerCheckIn` restored/removed on failure; `relinkIfNeeded` resends `dayBalance`). **Napló:** `NaploFourStrip` replaces `NaploCheckinCard` (2 × 2 at AX sizes; a missed moment's *Pótlom* opens the catch-up cover on the page, the open one *Most kitöltöm*; „Új bejelentkezés” stays when the open moment is done). **Review fixes:** `DayLedger.merged` fills a server close's `dayBalance` from the 20:00 check-in's `day` (not for web closes), so a journal relink after a refresh resends the balance, not the 1–5 rating; `CheckinDial` reads its two ends as a VoiceOver hint and „még nincs megadva” for an unset balance; on a short screen at AX sizes the question page hides the figure, shrinks the dial and caps the header and chips at AX1 (checked on an iPhone SE). The spike (`ios/Boop/Spike/`) is deleted. Tests: `DayLedgerTests.serverCloseGetsTheBalanceFromTheEveningCheckIn`, Boop `CheckinDialTests`, BoopKit `QuestionFlowTests`, `CheckinMoodTests`, `CheckinSeriesTests`, `CheckinInsightsTests`, `CheckinExtrasClientTests`, `DayFourTests`; Boop `CheckinFlowTests`, `EsteFlowTests`, `RitmusSyncTests`, `CheckinDoneModelTests`, `NaploPageTests`.

> **2026-12-08 — meal-job review fixes (`mezo-r36n9.303`).** `DraftItem.swapped(to:)` keeps an alternative with neither a shelf item nor a recipe as `.estimate`; `MealCapture.slot` (optional, decoded if present) carries a back-dated capture's chosen window through the job path, and `MealDraftSender` applies `kind.fixedSlot ?? capture.slot`; a `CancellationError` (the background window closing mid-poll) is `.offline`, so it never spends a retry.

> **2026-12-08 — light look for the meal-job surfaces (`mezo-r36n9.303`).** `Kaja/KajaJobCards.swift` and `Etel/DraftSwapSheet.swift` use `VK.fg` / `VK.ink` inks so the job cards, the progress line and the „Melyik volt?” sheet follow the Kinézet switch.

> **2026-12-08 — Testadatok és célok: the setup wizard, the Testadatok page, Tanult alap and the Monday learning card (`mezo-r36n9.288.29`, spec [`2026-12-08-boop-testadatok-design.md`](../superpowers/specs/2026-12-08-boop-testadatok-design.md), plan [`2026-12-08-boop-testadatok.md`](../superpowers/plans/2026-12-08-boop-testadatok.md); decisions `d-2026-12-08-testadatok`, `d-2026-12-08-heti-tanulas`).** App only — no server change. **Core** (`BoopCore/Testadatok/`): lenient `TestadatokClient` over `RawJSONClient` (profile GET/PUT, `GET /api/fuel/day/{date}` → `TDDayEnergy`, sleep goal, expenditure history / weekly card + dismiss / explanation / intake days / day marks), pure `TestadatokLogic` (`tdMissing`, `TDTempo` cut 0.25/0.5/0.75 · bulk 0.1/0.25/0.4 %BW/week, `tdGoalDraft` changes only trajectory, target, pace and sleep anchor of the season draft, `tdDayTiles` — markable = logged, past, ≤ 56 days —, `tdGauge` with the new-learner 10-day collecting state, `tdCardHeadline` / `tdSuspiciousLine`), cache-first `TestadatokStore` (`saveProfile` always read-merge-PUTs the whole profile — the PUT is a full replace —, `tempoPreviews` runs three season previews in parallel, `applyGoal` throws `TDGoalError` `.failed` / `.stale(newPreview)` and re-previews once on `SEASON_PREVIEW_STALE`, no season → first draft + create + activate, `mark` / `dismissCard` / `loadCard` / `usableLast28`). **App** (`ios/Boop/Testadatok/`): the Test tab card under the Súly card (goal line, base, sleep need, „N adat hiányzik”) and the one-time nudge for an existing user without goal or activity level; `TestadatokPage` (a shell layer: hero with the base, confidence and the Alap + Mozgás ± Cél bar from `FuelDayEnergy`; Cél card with the course line; Tanult alap card with formula → learned, ± kcal, status word, 12-week sparkline; Testem rows → sheets incl. body fat „Átveszem” from Health and the three activity cards; Alvás card — need read-only, anchor editable through the goal draft; Kaja settings rows; offline / empty / error states); the goal editor sheet; `TDWizard` (8 steps on `VKFlowFrame`; steps 2–4 save as they go, 5–7 together on Mentés; Tartás skips Tempó; onboarding hands over at step 4 after Health connect); `HetiTanulasPage` (hero, 7 day tiles with weigh-in dots from `SulyStore`, the day sheet with „Teljes volt” / „Hiányos volt” / „Jelölés törlése” and before → after, Miért from the latest explanation, the gauge, 12-week chart with older weeks in reduced form, „Hogyan számolok?”) and the Monday `Heti tanulás` card on Ma (shown while the weekly card is not dismissed). Sex / birth date / height are not pre-filled from Health (not in the read types; adding them would show a new permission screen). Review hooks `-previewTestadatok page|wizard|het|macard|empty`, `-tdStep N`, `-tdOpen page`; `PreviewTransport` answers every call. Tests `TestadatokClientTests`, `TestadatokLogicTests`, `TestadatokStoreTests`, `TestadatokPathTests`.

> **2026-12-08 — Light mode, step 3: the Kinézet switch is on (`mezo-r36n9.288.27`).** Fiók sheet → **Kinézet** (`Shell/AppearanceCard.swift`): three drawn tiles (Sötét · Világos · Rendszer szerint, the last split diagonally), each drawing its own look with fixed colours whatever the current look is; the picked one has an Alvás-violet ring and a drawn check; tiles stack at accessibility text sizes; selection haptic; VoiceOver reads the name + „kijelölve” (`isSelected`). **Rendszer szerint** follows a live phone switch: the root override hides the phone's look from every view and scene trait and UIKit has no change callback for `UIScreen` traits, so `SystemSchemeReader` reads `UIScreen.main.traitCollection` once a second only while system is chosen, plus on every `didBecomeActive`. 3D icons (`kaja-*`, `kaja-ikon-*`, `kaja-edzes-*`, `food-*`, 105 imagesets) carry a `-light.svg` luminosity variant with the contact shadow at 0.44× (`.5` → `.22`). DEBUG `-appearance light|dark|system` stores the choice before the first view (README launch flags).

> **2026-12-08 — Light mode, step 2: every screen answers per look (`mezo-r36n9.288.27`).** The literal `.white` / `.black` inks, fills and strokes across `ios/Boop/**` and the Napkelte kit now use `VK.fg` / `VK.fg.opacity(x)` / `VK.shade(x)` (real white over photos, solid colour and icon highlights stays white); `Hue.glowText` is the Napkelte glow as small text (a deeper shade in light); `NKCloseButton`, Canvas tick/line colours, the meal moment ground (`MealMomentGround.base`, its mesh now `VKHeroTone.kaja.colors` + base) answer per look. Checked in the simulator in both looks: Ma, Napló, Edzés, Test, score pages, Kaja, Súly/Sport rooms, the „+” panel and every capture sheet, check-in, este, Napló day, the player (rest, debrief, menu, note, records), briefing, ceremony, swap, Mezociklus, barcode, meal moment. Hidden areas (Pénz, Levél, Évad, Energia, Forma, Kapacitás, Emlékeztetők) are swept but not reachable to check. The Kinézet card stays hidden.

> **2026-12-08 — Light mode, step 1: the pillow look in dark and the appearance plumbing (`mezo-r36n9.288.27`, spec [`2026-12-07-boop-vilagos-ujrahuzas-design.md`](../superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md) §13, plan [`2026-12-08-boop-vilagos-mod.md`](../superpowers/plans/2026-12-08-boop-vilagos-mod.md)).** Kit `Vilagos/VKAppearance.swift`: `VKAppearance` (dark · light · system, `UserDefaults` key `boop.appearance`, default dark), `.vkAppearanceRoot()` on the app root (applies the scheme, puts the resolved one in `\.vkScheme`), `.vkScheme()` replaces every former `.preferredColorScheme(.dark)` (44 files), date pickers no longer force `.colorScheme(.dark)`; `Color.vk(_:light:)` builds every token's two answers. `VK` tokens answer per look (§13.2; `VK.fg` = the contrast ink behind every old literal white, `VK.shade(_:)` / `VK.scrim(_:)` for shadows and veils, `VKHue.text` = the hue as AA text). **`VKGlass` is now `VKPillow`** in both looks (opaque pillow: top rim, glint, inner underside shade, wide shadow + contact shadow; `VKPillowPaint.dark/.light`); the Napkelte `NKGlassModifier` draws it too (except tinted non-shine room paints in dark). **`VKDialRing`** sits on `VKDialPlate` with a `VKDialGloss` swoosh. `NK.ground`/`deepGround`, `NKRoomLook.soft`, `EtelLook.room/.kaja`, `EtelSoft` answer per look. Tests `VKAppearanceTests` (setting, ground, AA for ink/ink2/ink3/fg/hue text on the light ground and pillow) and `EtelLookTests` (dark-env fills + light pillow). The Fiók sheet's **Kinézet** card (`Shell/AppearanceCard.swift`) exists but is hidden until the screen sweep lands (DEBUG `-appearanceCard YES`).

> **2026-12-08 — AI meal logging in the background (Boop, `mezo-r36n9.303`; spec `2026-12-08-boop-etel-ai-naplozas-design.md`).** The Étel write path no longer waits on the model. **Slow ≠ offline:** a timeout is `NetworkFailure.slow` / `FoodFetchError.slow` and never the „Nincs net" state (that is `offline` only). A text or photo capture goes to the outbox as a **server job** (`BoopCore/Etel/DraftJobs.swift`, `DraftJobRunner`: submit `POST /api/meal/ai-draft-jobs`, poll 1.5 s then 3 s, at most 60 s, a retry reuses the **same `clientRef`** so the server never makes two jobs); the composer closes at once with the toast „Köszi, elküldtem — szólok, ha kész." The **Kaja page** shows job cards (`Kaja/KajaJobCards.swift`): *Boop elemzi* · *Kész · jóváhagyásra vár* · *Nem sikerült* · *A telefonon van*. `Etel/MealJobWatcher.swift` raises the drawer „Kész a naplózás — megnézed?" with **[Megnézem] [Később]** once per capture, and a **local notification** when the answer lands inside the ~25 s background window; a server push (APNs, [`_platform-notifications.md`](_platform-notifications.md)) covers a longer wait, and tapping either opens the Kaja page. In the draft, a line the server marked LOW confidence shows the pill „Nem vagyok biztos · koppints" → sheet „MELYIK VOLT?" listing his own alternatives (+ „Amit választasz, megjegyzem — legközelebb ezzel kezdek."); the swap sends `saidName` on save so the server learns the alias ([`fuel.md`](fuel.md)). A line whose amount came from his habit shows the pill „nálad szokásos <amount>". Owner decisions 2026-12-08: uncertain match → „Okos tipp + csere"; app left before ready → notification **and** a hint on return; default amount → „Szokásod + amit mondasz". Tests: `DraftJobRunnerTests` (BoopCore), `MealJobWatcherTests` (BoopTests).

> **2026-12-08 — Kaja-minta slice B: 33 drawn icons for the non-Kaja pages (`mezo-r36n9.288.23`, spec [`2026-12-07-boop-vilagos-ujrahuzas-design.md`](../superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md) §12.6).** New SVG vector imagesets `Assets.xcassets/Ikon/kaja-ikon-*` (sleep, deep-sleep, hrv, heart-rate, steps, load, recovery, weight, body-fat, caffeine, supplements, checkin, journal, morning, evening, photo, text, chat, barcode, mic, cycling, swim, yoga, ball, hike, target, gear, bell, trend, plus bed, sleep-time, ecg, question asked for by slice C); used as `VKGlossIcon(…, art: "ikon-<name>")` (the kit prepends `kaja-`). Existing drawings are reused rather than redrawn (bolt, timer, run, dumbbell, alcohol, recipe, pantry, drink, water). No Swift change; slices C and D wire them. Sources + gallery `docs/design_2.0/prototypes/boop-ios-spike/kaja/ikonok/`.

> **2026-12-08 — Kaja-minta slice C: Ma and the three score pages (`mezo-r36n9.288.24`, spec §12).** **Kit** (`Vilagos/VKTimeline.swift`): `VKTimelineItem` — the §12.4 timeline item without an hour grid (owner decision): time column 40 pt, `VKGlass(16)` + `.vkTint(hue, .leading, 0.14, radius: 16)`, `VKGlossIcon` 17 in 32, name, a `.caption2` detail or `VKMacroChip`s (bare, icon 12), optional `VKMiniScore`; `planned` dims glass/wash/icon. `VKGlossCardHead` — a card head with a gloss icon (15 in 28). **Fix:** the second, unclipped `View.vkTint(_:at:strength:)` in `VKDialRing.swift` is removed — it won overload resolution whenever `radius:` was omitted and painted a square corner past every tinted card's rounded rim (Kaja page included); the `VKGlass.swift` one now clips the wash with `clipShape`. **App** (`ios/Boop/Ma/`): Kaja/Sport/Egészségfigyelő cards are tinted (Kaja `VKHue.kaja.strong`+protein, Sport terhelés, Egészség regen) with `VKGlossCardHead`s; the Kaja card shows `VKMacroIcon(.kcal)` + three `VKMacroChip`s over a 5 pt `MaMacroBar` (no `VKDots`, no macro words); `MaTimeline(entries:brief:)` renders `VKTimelineItem`s — meal chips from `brief.day.meals[i]` (kcal, protein), the sleep item carries the Alvás score; `TimelineEntry.Kind.art` maps every kind to a drawn asset (`meal-main`, `edzes-dumbbell`, `edzes-run`, and slice B's `ikon-checkin`, `ikon-sleep`, `ikon-bed`); Egészségfigyelő head `ikon-ecg`, „Miért nincs adat?" head `ikon-question`; value cards `ikon-steps`/`ikon-hrv`/`ikon-heart-rate`/`ikon-sleep-time`/`ikon-deep-sleep` (`ScoreDetailContent.Value.art`) (slice B's imagesets, `Assets.xcassets/Ikon/`). Score pages: `ScoreValueCard` (tinted glass, gloss head; aktív energia = `burnedEnergyArt`), tinted „Miért nincs adat?" and trend cards.
>
> **2026-12-08 — Kaja-minta slice A: the glass and the shared Kaja pieces move into the kit (`mezo-r36n9.288.22`, survey `mezo-r36n9.288.19`, spec [`2026-12-07-boop-vilagos-ujrahuzas-design.md`](../superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md) §12.7).** New kit files `BoopDesign/Vilagos/VKGlass.swift` (`VKGlass`, `VKGlassCard`, `.vkTint(_:at:strength:radius:)`, `VKGlossIcon` with the `kaja-<art>` asset lookup + `bySymbol` table, `VKTickColumn`, `VKMiniScore(hue:)`) and `VKMacro.swift` (`VKMacro` — the app's `DayMacro` is now `typealias DayMacro = VKMacro` —, `VKMacroIcon`, `VKMacroTile`, `VKMacroChip`); `VKHeroTone.kaja` replaces the Kaja page's private `KVHeroPanel`. `ios/Boop/Kaja/KajaGloss.swift` is deleted; the `Kaja*`/`KV*` view names are renamed at every call site (Kaja, Etel, Edzes, EdzesFul, EdzesTerv) with no behaviour change. **`VKCard`/`VKCardBackground` now draw `VKGlass`** (rim, sheen, halo, drop shadow) instead of the flat §11 card, so every kit page — Ma, Napló, Test, the Alvás/Súly/Sport rooms, the score pages, check-in, Este, quick sheets, the chat — wears the Kaja glass at once. Tint, drawn icons and the Kaja timeline items on those pages are slices B–D (`mezo-r36n9.288.23`–`.25`).

> **2026-12-08 — The past-day sheet in the Kaja-minta look (`mezo-r36n9.288.26`, owner: „húzd át a régi napi részletlapot is az új kinézetre”).** `NaploDayDetail` (`Naplo/NapokTab.swift`) now sits on `VKSheetFrame(tone: .naplo)` instead of `NKGround` + a serif title; the energy curve is a private `NaploDayEnergy` on `VKEnergyCurveCard` + `VKCheckInDetail` (no prediction, no "most" line; `MaEnergyCard` stays for its other callers); `NaploCatchUpBlock` is a regen `VKTintCard` with moment chips and tinted glass door rows with drawn icons (check-in, dumbbell, evening); `NaploJournalLines` an alvas2 `VKTintCard`; the meal photos cards on `VKCardBackground` + Kaja tint under a `VKGlossCardHead`; the gym catch-up sheet uses `vkSheetStyle`. Blocks, order, covers and data are unchanged. The unused `NapokTab` list rows are left in Napkelte.

> **2026-12-08 — Kaja-minta slice D: tint, drawn icons and white primaries on the remaining pages (`mezo-r36n9.288.25`, spec §12).** Kit: `VKTintCard(hue:at:strength:padding:)` (`Vilagos/VKArea.swift`; card heads use slice C's `VKGlossCardHead`); `VKGlyphDisc` now draws `VKGlossIcon` (no hue disc) and takes `art:`, with `VKArt.forSymbol` mapping SF glyphs to the shipped `kaja-*` drawings, slice B's `kaja-ikon-*` set included (`VKSheet.swift`); `VKTile` tinted; `VKButton(icon:)`; `VKSheetFoot` floats on a clear → ground 90 % fade; `VKStatRow`/`VKList`/`VKDayList`/`VKWhenRow`/`VKEnergyCurveCard`/`VKCheckInDetail`/`VKBoopMessageCard`/`VKAskRow` carry their hue's tint. App: Napló (check-in card regen, journal alvas2, rows in their own hue + drawn icons; `NaploPillButton` prominent = white 95 % capsule, ground ink, 50 pt), Test (sleep/weight `VKGlossCardHead` + tint, trend cards tinted, lead action white), Alvás/Súly/Sport rooms (cards `VKTintCard` in the room hue), check-in done, Este, closed-day card, quick sheets (water drop = drawn `kaja-water`), „+" panel (`CaptureSheet.art(_:)`), chat (chips with drawn icons + hue tint, suggestion rows terheles tint). Empty / loading / error cards stay plain `VKCard` (owner decision). **Trap fixed:** `VKDialRing.swift` carried a second, unclipped `vkTint(_:at:strength:)`; it won overload resolution whenever `radius:` was left out and painted square tint corners past the glass (Kaja too) — removed, the clipped `VKGlass.swift` one is the only `vkTint`. Not touched: `VKCardHead` (VKCard.swift), `VKTrendCard`'s head (VKChart.swift), the old Napkelte `NaploDayDetail`.

> **2026-12-08 — Edzés in the Kaja-minta look (`mezo-r36n9.288.17`, plan [`2026-12-08-boop-edzes-kaja-minta.md`](../superpowers/plans/2026-12-08-boop-edzes-kaja-minta.md)).** Every screen under `ios/Boop/EdzesFul`, `ios/Boop/Edzes` and `ios/Boop/EdzesTerv` uses the Kaja glass from the app target (`KajaCard`, `KajaGlass`) instead of `VKCard`/`VKCardBackground`; icons go through `EdzesArt.swift` — `edzesIcon(_:hue:size:)` maps the Edzés SF Symbols to 17 drawn assets (`Assets.xcassets/Edzes/kaja-edzes-*`, sources `docs/design_2.0/prototypes/boop-ios-spike/edzes/ikonok/`) and falls back to `KajaGlossIcon`'s code-drawn gloss; `EdzesCardHead` replaces `VKCardHead`. Production does not duplicate the Kaja views; moving them into the kit is a separate issue. **Kit `VKScale`** (owner 2026-12-08): two faint neighbours a side (one under 190 pt, none at accessibility sizes; tap takes one; a plan dot under the near one), a 22 pt equalizer strip in `VKTickBar` style (lit tick under the value, plan-to-value ticks half-lit), a `UISelectionFeedbackGenerator` tick on each committed step (`commit`, only when the value changes); pure `neighbours`/`snap` are `nonisolated static` (a MainActor static on a View crashed Swift Testing). **Player:** the plan head (`planLine`, „A terv erre a szettre" / „Különleges szett jön", best in gold, three `planChip`s, per-set capsules); `VKSetRow(special:)` washes rows by verdict, violet for a technique set; `VKRestBar` and `TechniqueStepCard`'s countdown are `VKTickBar`s; no `TechniqueStepCard` before the technique set starts; `PartialsCounter` uses `PartialsWheel` (vertical drag, `count(start:dragHeight:rowHeight:)`, faint ±1/±2, selection haptic, adjustable action kept).

> **2026-12-08 — The folding bottom bar (`mezo-r36n9.288.18`, plan [`2026-12-08-boop-osszecsukodo-sav.md`](../superpowers/plans/2026-12-08-boop-osszecsukodo-sav.md)).** `VilagosShell` now hosts a **native `TabView`** instead of the custom `VKBottomChrome` (removed from the kit): four `Tab`s (Ma · Napló · Edzés · Test) + a „Rögzítés" tab with role **`.prominent`** (iOS 27; `.search` on iOS 26) that is never selected — the selection binding (`ShellTab`) turns it into `openCapture()`. `.tabBarMinimizeBehavior(.onScrollDown)` folds the bar on scroll into one row: the selected tab's icon · the **`.tabViewBottomAccessory`** (`AskBoopAccessory`, „Kérdezd Boopot", mic hidden when `tabViewBottomAccessoryPlacement == .inline`) · the „+" circle; scrolling up or tapping the icon expands it (no scroll-to-top). The system detects every tab's scroll view, so **no page needed a hook**; Reduce Motion, VoiceOver labels and Dynamic Type of the bar are the system's (accessory clamped at `.xxLarge`). `BarFloor` (overlay inside each tab, under the bar) keeps the old fade into `VK.ground` + the green → amber glow. TabView keeps opened tabs alive (the `visited` set is gone); the Edzés tab lost its 150 pt bottom inset. Rooms, score pages and the chat still lie over the whole TabView as ZStack layers, covering the bar. The bar glass is the system's Liquid Glass — §12's rim/halo values apply to cards, not to it.

> **2026-12-08 — Burned energy is the bolt (`mezo-r36n9.300`).** `burnedEnergyArt` (`kaja-edzes-bolt`) / `burnedEnergySymbol` (`bolt.fill`) in `Kaja/KajaMacro.swift` replace `flame.fill` on the Kaja net-energy card (`KVNetEnergyCard.label` now takes an asset name; eaten = `DayMacro.kcal.art`), `WorkoutCeremonyDetails.kcalCard` and Ma's „Aktív energia” value/trend (`ScoreDetailContent`).

> **2026-12-08 — Date-fragile tests fixed (`mezo-r36n9.297`, `.299`, `.290`).** `ReminderStore` prunes done keys older than 14 days and `Outbox` fails items dated over `maxAgeDays` (7) before its clock, both against their injected `clock`; tests with fixed 2026-11 fixtures must pass that clock. `HeadlessContext.parts(…, clock:)` (default `Date.init`) forwards it to the reminder store.

> **2026-12-08 — Kaja polish, second half (`mezo-r36n9.298`).** Meal / recipe / pantry pages share one pattern (`PantryItemDetail` rewritten on `NKAreaSubPage`; `ScoreSubject.food`; recipe action bar). `EtelRoom.loadWords(food:)` loads Boop's verdicts for the Kaja page. The composer (`MealComposerSheet(look: EtelLook.kaja)` from the shell and Kaja) and the reward sheet (`MealMomentSheet`: `VKDialRing` hue `.kaja`, `KajaGlass` tiles, own footer) wear the Kaja look. **Macro icons:** `Kaja/KajaMacro.swift` — `DayMacro.art` (`kaja-macro-kcal`, `kaja-protein`, `kaja-macro-carbs`, `kaja-macro-fat`), `KajaMacroIcon`, `KajaMacroTile` (also behind `EtelMacroTiles`), `KajaMacroChip`, `KVGoal.art`; used on the reward, composer totals + plate lines, pick rows, pending cards, Kaja timeline / Makrók / goals / search. Canon: spec `2026-12-07-boop-vilagos-ujrahuzas-design.md` §12.

> **2026-12-08 — Net-energy scale with one side only (`mezo-r36n9.302`).** `KVNetEnergyCard` draws `KVNetScale` as soon as either side has a number (`burned != nil || eaten > 0`); without a server net it places `eaten − (burned ?? 0)`, so a morning with no movement data yet still shows the eaten kcal on the scale (owner: „legyen akkor is csík, ha csak az egyik van”).
> **2026-12-08 — Kaja shine, 3D icons and the factor history (`mezo-r36n9.298`).** **Always listed:** every quality factor is on the Kaja page even without data (`KVFactor.all(_:)` = the sent ones by |points|, then the missing in `KVFactor.order`; `KVFactor(missing:)` = `hasData == false`, shown dimmed with „–”). **Glass:** `Kaja/KajaGloss.swift` — `KajaGlass` (white fill, diagonal sheen, bright rim, light halo + dark drop shadow), `KajaCard`, `KajaGlossIcon` (no circle; a `kaja-<name>` asset when one exists, else a code-drawn gloss). The kit's `NKCardPaint.shine` (default false) gives `nkGlass` the same rim/sheen/halo; only `EtelLook.kaja` turns it on, so the meal detail, recipe and pantry pages opened from Kaja wear it; `MealComposerSheet(look:)` (default `EtelLook.room`, Kaja and a Kaja-opened meal page pass `.kaja`) stops forcing Étel's look, its plate tiles take `KajaGlass`, `EtelMedallion` shows the 3D art for its glyph (`kajaArt`), and `NKSheetFrame` paints a glow of the look's accent instead of the sky under the shine (`NKAreaSubPage` likewise: accent glow without a photo, the look's ground, no mirrored land). **Search:** a card opens the thing — `RecipeDetailPage` full screen (recipes loaded into `KajaRoot.etel` first) or `PantryItemDetailSheet` (eat → composer, refine → `PantryAddSheet`) — and its own „+” logs it; usuals still log on tap. The composer's source pill shortens a long recipe name (it used to widen the whole sheet past the screen) and `ScoreTilesCard` shows the 3D art (`ScoreDimensionLook.art`). **Icons:** 31 hand-drawn SVG vector imagesets in `Assets.xcassets/Kaja/` (factors, meal kinds, search kinds; sources and brief in `docs/design_2.0/prototypes/boop-ios-spike/kaja/ikonok/`, gallery `ikoncsomag.html`); the renderer forbids filters/masks/clipPaths. **Factor page:** a pill row of every factor (`KVFactorPills`, switch in place) and `KVFactorWeekChart` — no card, the day columns run edge to edge, seven clear and the neighbour on each side faded by a mask; each column is `KVTickColumn` (20 glowing ticks, „the equalizer”, owner's pick over mini dials); scroll back loads 14 more days at a time up to 63 (`KajaRoot.loadFactorWeek(count:)`, parallel `kajaDay(_:week: false)`, the strip is held on its day while the front grows); the title and average follow the seven clear days. Tapping a day switches the detail below (hero, „Ami aznap adta” from `factorMeals`, a „Vissza a naphoz” link). Preview: `PreviewTransport.getKajaDay` scales the points per weekday so the history varies.

> **2026-12-07 — Világos S7 follow-up: the dial in the rooms (`mezo-r36n9.288.16`).** `VKDialRing` replaces `VKRing` + `VKRingCenter` in the Alvás room head (190, hue `.alvas`), the Súly room head (170, the Ütem score, hue terheles/`sulyGold`), the Sport room head (170, `max: 1`, value = `sportRing().level`, `valueText` = „done/planned", no end labels) and the Sport Ma card (88, same; the centre now shows the count instead of the court glyph), and inside `MezoRing` (Mezociklus list 60 / detail 76 / report 120; share × 100, end labels from 100 pt). Each keeps its own VoiceOver sentence. `VKRing` stays for progress, not scores: the Health backfill and sync rings, the workout ceremony stage (the day's fill under the star arc) and the weekly review deck counter.

> **2026-12-07 — Világos S7: one calendar and one dial on Ma, Napló, Test and the score pages (`mezo-r36n9.288.15`).** **Calendar:** `VKCalendarButton` top-left + `VKCalendarSheet` (`latest` = today) on Ma (replaces the 14-day `Menu`; `MaPage.pick` treats today as back-to-live; hue `.terheles`), Napló (marks = days of the last 90 with a check-in / close / journal line, `NaploWeek.hasEntry`; picks through the existing `pick(_:)`), Test (new past-day support: `TestTab.pastDay` + `pastBrief` via `morning.brief(for:)`; `VitalsStore.days` keeps Health's 90 daily rows and `readings(on:)` re-runs `vitalReadings` for a past day; `bodyInputs(…, past:)` cuts the Súly snapshot with `sulyAsOf` — trend/logs/body samples up to the day, `latestTrendKg` = that day's EWMA, `last4wRateKgPerWeek` from the EWMA 28 days back, nil without one; hue `.regeneracio`). DEBUG: `-maCalendar YES`, `-naploCalendar YES`, `-testDay yyyy-MM-dd`, `-testCalendar YES`. **Dial:** `VKDialRing` on Ma's three scores (`MaDialScore`, size 100, no end labels), the score pages (size 230, end labels, the verdict as its word) and the Egészségfigyelő counters (Ma card 96, Test hero 108, `valueText` „n/m”, word „normál”). `ScoreRing.dialState/dialHue/dialBand/dialText` map learning → `.learning`, nil → `.nodata`; numbers without „%” (Kaja's way; captions and VoiceOver keep the percent). Kit: `VKDialRing(over:)` (default false) draws a bright bar across the arc's end when the value is past the top (Terhelés > 100). `VKRing`/`VKScoreRing`/`VKTickDial` stay in the kit for the rooms outside this slice (Alvás, Súly, Sport, ceremony, progress rings). Info sheet copy now says „világító sáv”. Test: `TestTabTests.sulyAsOfCutsAtThePickedDay`.

> **2026-12-07 — Világos S6 step 10: the Edzés deep screens in the new look (`mezo-r36n9.288.10`).** Five parallel sub-steps, logic / data / routes / texts / accessibility actions unchanged, each with its own app-side helper file instead of kit edits. **10a workout flow** (`Edzes/`): briefing, player (lifting, rest, debrief, technique, menu), swap / pick / edit-set, records, rest-end, closing note, technique video and the two-page ceremony; helpers in `Edzes/VKWorkoutParts.swift` (set table, rest bar, set strip, inline stepper, mission card, `VKWButton`, `vkWorkoutCard`, ceremony footer / veil, `VKWGlyph`, `vkGold` #F2C94C for records and stars only). The ceremony's sky and rising orb are a `VKHeroPanel(.terheles)` + `VKRing` filled to the day's ratio; stars, sparks and haptic unchanged; primaries are the white kit button. `ExercisePickCard`/`ExercisePickRow` repainted in place (shared with the builder). **10b sport** (`Sport/**`, `Edzes/WorkoutAsPlanned.swift`): the Sport room (lit head with the week's done/planned `VKRing` and the two actions, `VKSegments` Ma · Hét · Napló · Test), log / skip / slot / event / edit / why sheets on `VKSheetFrame`, Megvolt on `VKSheetFoot`; sport is `EdzesFulHue.sport` blue, gym `VK.terheles`; helpers in `Sport/VKSportParts.swift`; the Test body map stays `NKBodyMap`. **10c mezociklus** (`Edzes/Mezociklus/**`, `GymSettings`, `OtherDaySheet`, `EdzesBlokk`, `EdzesWeeksArc`, `EdzesMuscleBars`): pages on `VKFlowFrame(.terheles)`, charts in `VK.terheles`, warnings `VK.worse`, card rows in `VKMezoCarousel` outside cards; helpers in `Mezociklus/VKMezoParts.swift`. **10d builder** (`EdzesTerv/`): `BlockBuilderPage` (Izmok · Napok · Mezociklus moved from the bottom bar to `VKSegments` under the head), day sheets, technique picker, muscle-why, week review (summary progress on `VKRing`), `PlanKit` converted in place (`planWarn`/`planGood` now kit colours), `VKMuscleMark` for muscles; helpers in `EdzesTerv/VKPlanParts.swift`. **10e** (`EdzesTerv/UjBlokk/**`, `EdzesTerv/EvesTerv/**`): the new-block flow and the yearly plan, head scrolls with the content; helpers in `EdzesTerv/VKUjBlokkParts.swift`. The Edzés tab's rest-end / gym / other-day / slot / event sheets present on `VK.ground`. Screenshots: `docs/superpowers/plans/assets/2026-12-07-mely-kepernyok/10*.jpg`.

> **2026-12-07 — Világos S6 steps 8–9: health connect, the empty room page and the first run in the new look (`mezo-r36n9.288.10`).** **Kit** (`BoopDesign/Vilagos/VKFlow.swift`): `VKFlowFrame` (`NKFlowFrame`'s step: back, crumb, lit head with eyebrow / bold title / line, content on the ground), `VKTag` + `VKTagRow` (`NKRow`'s card row with chips; warn chips in `VK.worse`), `VKField` (label above, card-fill box, problem in `VK.worse`), `VKScreen` (full screen on the ground with a soft lit top and an optional back). **Connect** (`Connect/`): `PermissionsStep`, `BackfillStep` (progress on a `VKRing(sweeps: false)` instead of the still orb), `ConnectCard` and `calendarTags` (now `[VKTag]`). **Empty room page** (`NapView.page`): back + account glass buttons, a `.nodata` head with a still neutral ring (filled by the backfill progress or the nights learned, `NapEmptyState.syncFraction`), the state's words and its one action, the Health row and the calendar note as a `VKNote`. **First run:** `AuthFlow` (sign-in, register, the server-error card) on `VKScreen` + `VKField` + `VKButton`, Boop's face is `VKBoopDot`; `OnboardingFlow` (loading, failed, hello — its line now says „Ez a kis fény vagyok én — itt találsz, ha kérdeznél." instead of the rising-orb sentence), `ProfileStep`, `WeightStep`, `RulerDial` labels, `problemCard`; `RootView`'s `Splash` (the dot on the ground) and `OfflineView`.

> **2026-12-07 — Világos S6 step 6: the Súly room in the new look (`mezo-r36n9.288.10`).** **Kit** (`VKArea.swift`): `VKListRow`/`VKList` (a titled card of rows, chevron when tappable), `VKBlockState` (loading / failed + „Újra"), `VKPlanCurve` (a line in a hue, dashed target, now point, the plan after now dashed); `VKStat` gains `upIsGood` (arrows are neutral direction marks unless a caller says which way is better — Alvás's deep sleep does). **App** (`Suly/`): `SulyRoom` is a VK page — back / refresh / „Súly rögzítése" glass buttons, a lit `.terheles` head with the pace score on a gold `VKRing` (`sulyGold` = `VK.terheles2`, the Test page's weight colour), `VKSegments` Ma · Test · Napló (the old bar's Boop tab lives on as `VKAskRow`), info sheets on `VKSheetFrame`, `vkToast`. `SulyMa`/`SulyTest`/`SulyNaplo` keep their data and words on `VKCard`, `VKStatRow`, `VKPlanCurve`, `VKList`, `VKBlockState`, `VKNote`; staleness is a footnote (offline in `VK.worse`); an empty Napló offers „Súly rögzítése". `sulyLogRow` returns a `VKListRow`. **Step 7 — the account sheet:** `AccountSheet` on `VKSheetFrame(.ma)`, `EnAccountSection` a `VKCard` (initial in a violet disc, name, e-mail, glass „Kijelentkezés" → the same confirmation), presented with `.vkSheetStyle()`.

> **2026-12-07 — Világos S6 step 5: the Alvás room and the sleep sheet in the new look (`mezo-r36n9.288.10`).** **Kit** (`BoopDesign/Vilagos/VKArea.swift`): `VKSegments` (the room's inner tabs, one glass capsule), `VKWeekBars` (a week in a hue, lit last bar with its number, dashed stub for a missing day, dashed average), `VKHypnogram` + `VKHypnogramLegend` (`vkStageColors`: awake white → deep violet), `VKStat`/`VKStatRow` (three numbers in one card, stacked at accessibility sizes), `VKIconItem`/`VKIconGrid` (every grid of choices is one card), `VKAskRow`, `VKDayRow`/`VKDayList`. **App:** `Nap/AlvasRoom.swift` replaces `AreaRoom`'s Alvás branch (`NapView` routes `.alvas` there; the hidden hues keep `AreaRoom`): `VKTopButtons` (info → `ScoreInfoSheet(.alvas)`), lit `.alvas` head with the score ring, `VKSegments` Ma · Hét · Előzmények (the old bar's Boop tab lives on as the `VKAskRow`s), the night card → sleep sheet, the stat row, the hypnogram, the area's icon card (Lefekvés toggles the bedtime reminder), the week bars + numbers + observations, the day list, and „Mit tehetsz" as `VKTimelineRow`s from `PathBuilder.steps(.alvas)` with the bedtime tip and reminder button. The old page's search / settings „hamarosan" actions are dropped. `SleepSheet` is on `VKSheetFrame(.alvas)` (`DetailSheetView` gives it `VK.ground`). DEBUG: `-previewRoomTab Hét|Előzmények`.

> **2026-12-07 — Világos S4 steps 2–3: the Edzés tab (`mezo-r36n9.288.6`, plan [`2026-12-07-boop-vilagos-s4-edzes.md`](../superpowers/plans/2026-12-07-boop-vilagos-s4-edzes.md)).** **Wiring:** `VilagosShell`'s `.edzes` tab sets `.environment(\.edzesVilagos, true)` on the existing `NapView(.mozgas)`; `EdzesRoom` then renders `vilagosFace` (an `EdzesFulView` + in-place layers) instead of the `NKAreaPage`, keeping every cover, sheet and phase (briefing, player, ceremony, result, other day, block builder, review, mezociklus flows) as it was. **Pure builder** `EdzesFul/EdzesFulBuilder.swift` (`enum EdzesFulBuild`, Monday-first Europe/Budapest dates): week strip marks (planned before today = missed, SKIPPED ignored, gym done also from the workout's week list), other-day card (past / missed / future / sport / rest), badge „N. hét · M. nap”, facts, focus words, the two load dials (`/api/train/sport/load`: band 0.8–1.3× the mean of the previous ≤4 weeks with load, <3 such weeks = calibrating, top = max(value, band top)×1.35 rounded to tens) and the eight muscle groups from `SportBodyWeek` (keyword map, level = max `together`, gym/sport share). `EdzesFulLayers.swift`: the `edzesVilagos` env key, `EdzesFulLayer` (`.start/.plan/.custom`), **Heti terv** (`EdzesFulPlanLayer` + `EdzesFulBuild.weekPlan`: mezo sessions from the overview this week, weekly gym times otherwise, weekly sport slots, one-off events; „+” → `EdzesFulGymTimesSheet` (`PUT /api/train/gym-schedule`, full replace) · `SportSlotSheet` (new slot on that weekday) · `SportEventSheet(date:)` (new optional `date:` pre-fill)), **Egyedi edzés** (`EdzesFulCustomLayer`: list/create/update/delete `/api/train/custom-workouts`, `EdzesFulCustomEditor` + `EdzesFulCatalogPicker` on `plan.catalog()`, rows `WireExerciseInput.own` = 3×8–12 RIR 2; start = `store.pick(id)` → `startOrResume()`), **Egyedi sport** = `SportLogSheet`. Client: `BoopCore/Train/WeekPlanClient.swift` (`PlanClient.gymSchedule/putGymSchedule/customWorkouts/create/update/deleteCustomWorkout`, lenient). The mezo card falls back to `store.block` while the mezociklus list is not loaded. `EdzesStore.day` is internal now. **Step 4:** the muscle card reads `GET /api/train/sport/recovery` (`PlanClient.sportRecovery()`, `WireSportRecovery`) once per face appearance into `fulRecovery`; `EdzesFulBuild.muscles(recovery:)` = per group the most tired token's fatigue and its gym/sport parts; no answer (offline, older server) falls back to the week's heat. The two load dials are Kaja's shared `VKDialRing` (hue `.terheles`, max = scale top, band = the optimal range, none while learning; the spike's `EdzesFulGauge` is gone). DEBUG fixtures stay (`-edzesFul …`); the preview transport has no gym-schedule / custom-workouts routes, so those pages show their error card in `-preview shell`. **Review fixes:** the gym-times sheet opens only after a successful read (it saves a full replace) and keeps a day's extra times; an own workout starts straight into the briefing even when today's mezociklus day is done, and is refused with a toast while a workout runs; a picked day outside the overview's week says so instead of „Pihenőnap”; editing an own workout keeps each exercise's rest, overrides, technique and style; fatigue re-reads after a sport log; the tab's today is Budapest's, like the strip and the dials. Tests: `EdzesFulBuilderTests`, `EdzesFulWeekPlanTests`, `EdzesFulRecoveryTests`.

> **2026-12-07 — Világos S6 step 3–4: the check-in payoff and the evening close in the new look (`mezo-r36n9.288.10`).** **Kit** (`BoopDesign/Vilagos/VKRitmus.swift`): `VKEnergyCurveCard`, `VKCheckInDetail`, `VKLevelRow` (lit circles, no orb), `VKOfflineChip`, `VKVoiceRecorderRow` + `VKVoiceWave` (same API as the NK twins, Dynamic Type text styles), `vkSymbol` (NK glyph → SF Symbol) and `vkSentence` (old mono labels → sentence case). **Check-in payoff** (`Ritmus/CheckinDone.swift`): `VKHeroPanel(.terheles)` head, the curve card in `VK.terheles`, `VKCheckInDetail`, the voice row, a Boop card with `VKBoopDot`, a white „Kész". **Este** (`Ritmus/EsteView.swift`, `ClosedDayCard.swift`): ground `VK.ground`, a `VKHeroPanel(.alvas)` head with the eyebrow in sentence case, the four steps on `VKCardBackground` with numbered circles, energy as `VKLevelRow(VK.terheles)`, the day rating as five violet circles of rising strength (Nehéz · Rendben · Remek kept, same accessibility), goal outcomes as capsules in the card, Boop's goals with SF check marks, `VKButton` „Lezárom a napot" / „Kész" / „Módosítom", the bedtime line with a `VKGlyphDisc("bell.fill")`. Logic, saves, mic and texts unchanged; the painted sky, `LivingOrb`s and `nkTopBounceLock` are gone from these screens.

> **2026-12-07 — Világos S6 step 1–2: the „+" panel and the quick-log sheets in the new look (`mezo-r36n9.288.10`, plan [`2026-12-07-boop-mely-kepernyok.md`](../superpowers/plans/2026-12-07-boop-mely-kepernyok.md)).** **Kit** (`BoopDesign/Vilagos/`): `VKSheet.swift` — `VKSheetFrame` (lit head on `VKHeroPanel`, eyebrow + bold title, glass close), `VKCloseButton`, `VKButton` (white primary / glass secondary), `VKChip`, `VKTile`, `VKGlyphDisc` (hue-25 % disc with glow), `VKToast` / `.vkToast` (the shell's toast), `VKFloatingPlus`, `.vkSheetStyle`; `VKInputs.swift` — `VKWhenRow`, `VKStepper`, `VKNote`, `VKSheetFoot`; `VKScale` (`NKScale`'s ruler in §11 dress); `VKRing(sweeps: false)` for a ring dragged as an answer. **„+"** (owner 2026-12-07): no sheet any more — `CapturePanel`, a layer of `ShellView` over the tabs (dimmed ground closes it, VoiceOver modal + escape), one glass panel above the „+" holding only icon buttons with their names (Étkezés: Fotó · Szöveg · Vonalkód · Ital; Gyors rögzítés: the eight doors); the head and the free-text line are gone (free-text meals start from „Szöveg"); a pick opens its target at once (`handle(_:afterSheet: false)`). **Quick sheets** (`Capture/QuickSheets.swift`): Víz, Kiegészítők, Súly, Alvás, Napló on `VKSheetFrame`, one card per choice grid, `VWhenRow` (app binding of `VKWhenRow`; the old `WhenRow`/`QuickFoot` stay for the Sport and Edzés sheets until S4). The shell's toast is `vkToast`; the room's floating „+" is `VKFloatingPlus`; the chat's last two NK glyphs are SF Symbols (`ChipFace.symbol`). **Check-in questions** (built with step 1 for the plan's screenshots, payoff in step 3): lit head per item (`CheckinView.look(for:)`), the orb replaced by a 200 pt `VKRing` dial (drag 26 pt a step, haptic, adjustable action unchanged), `VKButton`s and `VKChip`s.

> **2026-12-07 — Világos S6 Kaja (`mezo-r36n9.288.8`, spec [`2026-12-07-boop-kaja-design.md`](../superpowers/specs/2026-12-07-boop-kaja-design.md), plan [`2026-12-07-boop-kaja.md`](../superpowers/plans/2026-12-07-boop-kaja.md); decisions „minden pontszám ugyanazt a számlapot kapja” and the daily 20 g creatine goal).** The food room on Ma's Kaja card now opens the **Kaja page** (`ios/Boop/Kaja/`): `KajaRoot` loads `KajaStore` (BoopCore, cached per day, fresh behind it) over `FoodClient.kajaDay(on:)` / `setKajaGoal` (`BoopCore/Etel/KajaClient.swift`, models `KajaModels.swift`) and `KVModel` turns the server's `KajaDay` into cards: the hero dial (`BoopDesign/Vilagos/VKDialRing.swift` — the one score dial every page will share; states normal / locked / nodata, cutlery glyph `KajaCutlery`), small cards (quality, glucose, goals met), one search door, macros, net energy (eaten − active), the glucose day curve (`GlucoseDayCurve`), every contributor with its own colour (tap → `KajaFactorPage`), the meal timeline (tap → the existing meal detail), the score page, and the goals page with an editor (`KVGoalEditor`; water typed in litres, stored in ml; „Vissza az automatikusra” clears the override). `KajaSearchPage` is one search over recipes / usuals / pantry with mode pills and filter chips; a pick opens the composer pre-filled (`MealStart.recipe` / `.usual`). The meal detail and composer opened from Kaja wear `EtelLook.kaja` (grey ground, Kaja accent) through `\.nkRoomLook`. Ma's card and Napló's food number show the Kaja score (score-only read, `kajaDay(on:week: false)`; Napló drops a late answer for a day no longer picked). Step 2 adds the copy for the processed-meat and fried contributors in `KVFactorCopy`; the micro goals arrive from the server in the „Érd el” group. Recipes and pantry are visible again (`HiddenArea.receptek` → `.menu`; only Étel › Hét stays hidden). Preview: `-preview shell` serves an invented Kaja day (`PreviewTransport` `getKajaDay` / `setKajaGoal`).

> **2026-12-07 — Világos kit additions for S4 Edzés (`mezo-r36n9.288.6`, plan [`2026-12-07-boop-vilagos-s4-edzes.md`](../superpowers/plans/2026-12-07-boop-vilagos-s4-edzes.md)).** `BoopDesign/Vilagos/`: `VKCalendarButton` + `VKCalendarSheet` (the top-left calendar of every tab — Monday-first month grid, Hungarian weekday letters, picked day lit in the tab's hue, today ringed, mark dots by `yyyy-MM-dd`, future days locked with `latest`, „Ma” button); `VKWeekStrip` + `VKWeekDay` (seven tappable days, selected glass pill, today underline, mark `.done|.planned|.missed|.none|.ring(Double)`, optional lane dot) + `VKWeekDayMark`; `VKMuscleMark` (a muscle group on the small body map, `crop:` zooms onto it — one side for arms/shoulders —, fill split in two colours by share, e.g. gym orange over sport blue). **`VK.ground` is now `#202125`** (owner 2026-12-07: a softer grey dark on every tab, was `#0D0C0F`); cards are white overlays, so they lighten with it.

> **2026-12-07 — Világos S5: the Test tab and the shared body summary (`mezo-r36n9.288.7`, spec [`2026-12-07-boop-vilagos-ujrahuzas-design.md`](../superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md) §5.2 item 6, §5.7, §6, §11; plan [`2026-12-07-boop-vilagos-s5-test.md`](../superpowers/plans/2026-12-07-boop-vilagos-s5-test.md); decision #203).** **Core** (`BoopCore/Vitals/Body.swift`, pure): `SparseKind` + `sparseReading` (body fat ↓, lean mass ↑, VO₂max ↑; same-day values averaged, 90-day window, usual range p20–p80 of the earlier measurements from 5 of them, stale after 7 / 21 days), `sleepReading` (Health nights via `buildNights`, the brief's night replaces today's so a hand-logged night counts, 14 shown, range from 30 nights; shorter = worse, longer = neutral), `weightVerdict`/`weightReading` (pace by `SulyCourse`: toward the goal = better, ≥ 0.05 kg/week), `bodySummary` + `bodySummaryText` (fresh verdicts of the overnight five + sleep + fresh sparse values; names what is off with its direction; the „fáradtság, kevés alvás vagy készülő betegség” line only for ≥ 2 strain signals — Apple Vitals' two-signal rule). `VitalReading` gained `baseline` (median) / `deviation` and a public init; `vitalReadings(_:today:window:)` judges the last 30 days; `HealthWatch`/`healthWatch` are replaced by `bodySummary`. `VitalsStore` now reads 90 days of day totals (`vo2`) and 31 nights of sleep samples (`nights`, a failed sleep read keeps the vitals) and exposes `today`. **App** (`ios/Boop/Test/`): `TestTab` (environment stores → `bodyInputs` → `testState` → `TestPage`; reads on appear and on return to the foreground, never at launch), hero summary + off chips + dial (connect button without Health — it wins over an old scale picture), Alvás lead card (`TestNightBars`) → the Alvás room / quick sleep entry, Súly lead card → the Súly room / quick weight entry, three groups of `VKTrendCard`s (wrist temperature as ± °C against the median; a group with nothing measured shows one line). `MaHealthCard` uses the same `bodyInputs(...).summary` (and loads the Súly snapshot once, 2 s after appearing), so Ma's count equals the Test hero's. The shell's `.test` entry is `TestTab`; `TestPlaceholder` is gone. Review hooks: `-vtab test`, `-previewTest default|off|empty|nohealth` (static spike states), `-testScroll sleep|weight|comp|heart|other`, `-previewVitals none` (the real-data path in `-preview shell`: `PreviewVitalsReader` now also gives 30 nights and VO₂max rows). Tests: `VitalsBodyTests`, `VitalsTests` (summary + window), `TestTabTests`.

> **2026-12-07 — Napló reshaped on the owner's feedback (`mezo-r36n9.288.9`, after S3).** `NaploPage` now has a **week strip** in the hero (`NaploRows.swift`: `NaploWeek.days/shift/hasEntry`, `NaploWeekStrip` — the Edzés spike's look, local copy until the kit has a shared strip; Mon–Sun, future disabled, a gold ticked disc = the ledger holds a check-in, journal line or close; swipe / VoiceOver actions move a week, never past today) that switches **every section to the chosen day** (`selected`; past days read `morning.brief(for:)` and `EtelStore.loadDay(now: noon of the day)`). Sections are **one-line rows** (`NaploRow`: glyph, title, value, accessory stepper / add / arrow / ring): **Kézi rögzítés** — Víz (+2 dl, vs target), Koffein, Alkohol (− / +, only inside the server's 7-day window: `NaploPage.markWritable`), Kiegészítők (today only), Sport rögzítése; **Mai bejegyzések** (past day: lines + „Hozzáírás” → journal sheet); **Automatikus** — Lépés (ring to goal), Edzés (→ Edzés tab), Kardió, Stressz (vs his average), Kaja-pontszám (ring). The check-in card is read-only on a past day. **Korábbi napok, Aktivitások and the Mai számok grid are gone** (older days: the strip, later the calendar). Review hooks `-naploDay yyyy-MM-dd`, `-naploScroll manual|auto`. Tests: Boop `NaploWeekTests` (3).

> **2026-12-07 — Világos S3 Napló (`mezo-r36n9.288.5`, programme `mezo-r36n9.288`; spec [`2026-12-07-boop-vilagos-ujrahuzas-design.md`](../superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md) §5.5, §8, §11; plan [`2026-12-07-boop-vilagos-s3-naplo.md`](../superpowers/plans/2026-12-07-boop-vilagos-s3-naplo.md)).** The shell's Napló tab now shows `Naplo/NaploPage.swift` (was the old Napok room): a lit header (new `VKHeroTone.naplo`), **Bejelentkezés** (latest answer per item of today's check-ins as five 1–10 bars; Bejelentkezés / Napzárás after 18:00 open the existing check-in and evening-close covers), **Gyors jelölők** (Víz +2 dl via the existing water log — still online-only —, Koffein +1, Alkohol +1 with „Egy levonása” by long press / VoiceOver action, Kiegészítők opens the existing supplements sheet), **Mai bejegyzések** (inline journal field + Mentés, also in the keyboard bar; „Másik napra” opens the existing journal sheet; today's lines newest first with a pending mark), **Aktivitások** (today's gym session + sport from the brief → Edzés tab; Sport rögzítése opens the sport log), **Mai számok** and **Korábbi napok** (13 days before today, empty days as rows, summary incl. coffee/drink counts; tap opens the existing `NaploDayDetail`). Cards in `NaploCards.swift`, marks in `NaploMarks.swift`. **Core:** `BoopCore/Ritmus/DayMarks.swift` (`DayMarkKind`, `DayMarkerPayload`, `DayMarksStore` = per-user `day-marks.json`; the server merge keeps day/kinds still queued in the outbox), `OutboxKind.dayMarker` (group `daymark|day|kind`, in order), `RitmusClient.sendDayMarker/fetchDayMarkers`, and `NaploNumbers.swift` (Mai számok: kaja = mean meal score like Ma's Kaja card; stressz = latest check-in STRESS 1–10, higher = worse, coloured against his 14-day average — ≥ avg+2 worse, ≤ avg−2 better, needs ≥ 3 days; edzés = finished gym session minutes; kardió = finished sport sessions' minutes summed; lépés = brief steps vs goal; missing → „–”, never 0). **Server:** the new „napi jelölők” store, [`day-markers.md`](day-markers.md). **Shell:** the bottom chrome ignores the keyboard safe area. Largest Dynamic Type → tiles/numbers in one column. Still the old dark screens: check-in, Napzárás, the day detail, the journal and supplements sheets (lightened later). Left out: water undo, a voice note from the tab. Tests: BoopKit `NaploNumbersTests` (11), Boop `NaploPageTests` (3).

> **2026-12-07 — Világos S1: the dark Világos kit, the four-tab shell, the Ma page and three score pages, the hidden-area guard (`mezo-r36n9.288.3`, programme `mezo-r36n9.288`, decision #202; spec [`2026-12-07-boop-vilagos-ujrahuzas-design.md`](../superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md) §5.1–5.3, §5.8, §8, §11; plan [`2026-12-07-boop-vilagos-s1-kit-shell-ma.md`](../superpowers/plans/2026-12-07-boop-vilagos-s1-kit-shell-ma.md)).** **Kit:** `BoopDesign/Vilagos/` (`VK` tokens, `VKCard`, `VKRing`/`VKScoreRing` with target band, learning dots and the over-100 marker, `VKGlowLine`/`VKTrendCard`, tick bars and dials, `VKHeroPanel`, `VKTimelineRow`, `VKBottomChrome`), the dark §11 port of the spike `VilagosKit.swift`. **Core:** `Brief.terheles` (`Brief.Terheles`: score, target band, state) mapped from the generated brief (contract `BoopBrief.terheles` in `api/feature/boop/boop.yml`, server half `mezo-r36n9.288.2`); `dailyScores(_:) -> [ScoreRing]` (Terhelés · Regeneráció · Alvás, learning = 14 nights, captions „Mai cél 20–40 %” / „Tanulom a célod” / „Még tanulja a szokásod” / „Nincs mai adat”); `dayTimeline(_:)`; `Vitals` + `VitalsStore` (30 days of HealthKit day totals, personal normal band = p20–p80, 7 days to calibrate, the overnight five fall back to last night) and `healthWatch(_:)` — the Egészségfigyelő is computed on the phone. **Shell:** `ShellView` now renders `VilagosShell` — tabs Ma · Napló · Edzés · Test (`@SceneStorage("vtab")`, visited tabs stay alive), the separate „+”, the „Kérdezd Boopot” bar; rooms, score pages and the chat are ZStack layers (page-level presentations, §9). Napló = the old Napok room, Edzés = `NapView(initialRoom: .mozgas)`, Test = Alvás and Súly doors (placeholders until S3–S5). Every destination goes through `shellPlace(for:)`; `KezdolapView` is kept, unreferenced. **Ma:** `Ma/MaPage.swift` (date menu over 14 days — a past day is fetched with `morning.brief(for:)` without replacing the store —, three ring buttons, Boop card, Kaja/Sport/Egészség cards, timeline, problem card with retry) and `ScoreDetailPage` per score (hero ring, value cards, reading, „Miért nincs adat?”, timeline, 30-day trends; cumulative steps/kcal show no delta against a full-day normal). **Hidden areas:** `Shell/HiddenAreas.swift` — Pénz, Levél, Évad, Energia, Forma room, kapacitás, Emlékeztetők, Receptek; guards at the „+” sheet (`CaptureSheet.doors`/`foodChips` filter `allDoors`/`allFoodChips`), notification taps, the reminders/review covers, the widget snapshot (`widgetReminders`), `ReminderScheduler(hidden:)` (clears its own family, the bedtime reminder and rest-end alarm stay), the weekly-review reminder (signed out), and the doors inside the Étel/Edzés/Nap rooms. **Deviations:** no per-day score curve (no score history on the server); no ghosted neighbour days. **Chat:** `BoopTabView` restyled on the kit. Review hooks: `-preview shell`, `-vtab`, `-previewScore`, `-previewLayer chat`, `-previewRoom`, `-previewTerheles over|nodata|learning|absent`, `-previewVitals none|calibrating|off`, `-maScroll mid|bottom`. Tests: `BriefTerhelesTests`, `DailyScoresTests`, `DayTimelineTests`, `VitalsTests`, `VilagosKitTests`, `HiddenAreasTests`, `ReminderSchedulerTests.schedulesNothingWhileHidden`.

> **2026-12-02 — Étel in colour: tinted meal cards, drawn food, pictures that arrive fast (`mezo-r36n9.229`, decisions #187–#195; spec [`2026-11-29-boop-etel-szin-design.md`](../superpowers/specs/2026-11-29-boop-etel-szin-design.md), plan [`2026-11-30-boop-etel-szin.md`](../superpowers/plans/2026-11-30-boop-etel-szin.md)).** Every Étel page (Ma, Receptek, Kamra, Hét, the weekly menu, the list, the recipe and meal pages, the composer, the settings, every drawer) now wears Étel's own look: static tinted card fills per meal, a drawing per food group, the orb-with-a-spark score icon, Hét bars split by macro, drawers on the green ground, secondary text at white 90 %. It is the one exception to Napkelte's „colour only in the sky and the orbs" (#187); other rooms are untouched. **Pictures:** a per-account disk store with ETag revalidation, off-main downsampling, and the order own photo → the meal's one recipe photo → drawing. **No server, API or data change.** Details: §2 *The Étel look*, §3 *Room look*, §8, §9.

> **2026-12-02 — Per-day records: gold against a real best, per block day (`mezo-r36n9.235`, spec [`2026-11-30-boop-napi-rekord-design.md`](../superpowers/specs/2026-11-30-boop-napi-rekord-design.md), decisions #144–#147, plan OK #163).** **Contract (additive):** `TodayExercise.catalogId`, `TodayExercise.recordBaseline {scope DAY|SHARED, source SHARED|DAY|FIRST_ON_DAY|DAY_STALE, allTimeBest, days[{templateSessionId, dayLabel, isCurrent, best}]}` and `LastWeekRef.date`; `scope`/`source` are plain strings, so the phone maps them to its own enums with an `.unknown` case (`RecordBaseline.swift`). **Gold:** `RecordJudge.mark(kg:reps:kind:before:baseline:)` judges every working set against the day record (DAY) or the all-time best, moving the bar with today's own working sets; carried, warm-up and weightless sets never count; no bar = never gold. The level and the beaten bar are frozen on the set (`SessionSet.recordMark`, `RecordMark`), so a moving bar, a swap or a fresh plan can't change „az eddigi legjobb" later; an edit re-judges that exercise's own sets from the edited one on (carried sets keep their verdict). A swap marks the old exercise's sets with `SessionSet.carriedFrom`. `bestKg`/`bestReps` are only the last-time prefill now. **Saved data:** `PlannedExercise` and `SessionExercise` store `catalogId` and `recordBaseline`; a baseline with a scope or source this version doesn't know reads as none (an internal `KeyedDecodingContainer.decodeIfPresent(_: RecordBaseline.Type, forKey:)` overload that the generated decoders use too); older plans and workouts open unchanged, their old gold stays `.record` without a mark („Rekord", no level). **Missions:** `trainMissions(_:)` (no records argument) calls a step a *Rekordkísérlet* only when the target beats the server bar; `FIRST_ON_DAY`/`DAY_STALE` make no mission. **Screens:** the Rekordok sheet (`RecordsSheet`, `RecordsSheetModel`: hero = the day record or the all-time best, the all-time row, the block's days on one weight scale, then the all-time numbers from `GET /exercise-records` matched by catalog id, else by name; `EdzesStore.recordsLoad` = loading/failed/loaded, one shared request that a closed sheet doesn't cancel, retried after a failure); the rest card's title and line from the mark (`recordTitle`/`recordLine`); the closing rows' gold level label (`WorkoutRecord.label`, `WorkoutCeremonyFacts.records`, `WorkoutRecordRows`); the briefing says „legutóbb". DEBUG: `-previewEdzesSheet records -previewRekord nap|elso|kozos|tolt|hiba|regi|ures`, `-previewEdzesStep rest -previewRekordVerdict nap|ossz`, `-previewEdzesCeremony none -previewRekord zaras` (described in `RecordsSheet.swift`). Tests: `RecordJudgeTests`, `RecordBaselineCodingTests`, `RecordsSheetModelTests`, `MissionsTests`, `WorkoutSessionTests`, `TrainClientReadTests`, `EdzesStoreTests`, `RecordsSheetTests`, `ClosingRecordRowsTests`. Server side: [`train.md`](train.md) §4 *Per-day history*.
>
> **2026-12-03 — Ceremonial pages, steps 6–8: the meal result sheet (`mezo-r36n9.240.10`, spec §5, look #157).** **Which saves:** the composer's `save()`, `EtelStore.saveCard` and `logRecipe` return `MealSaveOutcome` (`.saved(MealSaved)` / `.failed(today's text)`); `MealSaved.of(meal:toast:quiet:)` is `.moment` for a non-drink meal with `score != nil` (0 counts), else `.toast`; a correction is always `.toast`. Every moment keeps the full old toast for when the sheet can't open. Quiet lines: „a fotó még a telefonon vár”, „<recept> elmentve” (`savedAndLoggedResult`). **Presentation (`Etel/MealMoment.swift`):** one `MealMomentModel` per host (ShellView, EtelRoom, RecipeDetailPage) and the shared `.mealMoment(model)` presenter (a native sheet, then a full-screen `MealMomentDetail` for „Részletek” after the sheet's `onDismiss`). `MealMomentGate` (`clear/open/closing`): composer hosts call `opened()` on the composer's appear, `composerDone(_:current:)` (sets `.closing`) and `surfaceClosed()` in the composer's `onDismiss`, so the sheet never opens over the composer (#143); `current: false` (the composer was swiped away before the answer) is only the toast; a moment arriving while something is `.open` is the toast. Save-and-log sets `.closing` before its recipe sheet goes. The recipe page presents over itself. **Sheet (`MealMomentSheet`):** ring 148 pt, stars 36 pt, number 54 pt capped `.large`, name capped `.accessibility2` (a long word broke mid-word on the SE), values two columns from `.xxLarge`, detents content+footer (`.large` at accessibility sizes); `CeremonyPass` (0.5 s landing, 1.0 s pass, light haptic at 0.8 s or on skip, Reduce Motion still); stars focused first for VoiceOver. **Detail:** `MealMomentDetail` wraps `MealDetailPage` with its own `EtelStore`, shows the saved meal at once and loads noon of `mealDate` (`mealDayNoon`). **Delete:** the room's deferred delete moved to `MealUndo` (shared; same 6 s toast, „Visszavonás”, refusal text, reload after commit, commit on disappear/background); Törlés before the page's read waits for it, a read without the meal says „Most nem tudom törölni — próbáld újra.” DEBUG `-previewMealMoment ot|ketto|foto`. Tests `MealMomentTests`, `MealMomentSaveTests`, `MealMomentPageTests`, the `MealUndo` part of `EtelStoreDeleteTests`. A sheet not on screen within 1.5 s (`shownTimeout`; SwiftUI drops one asked for while another presentation of the host is up, e.g. the room's kamra, settings or week cover) falls back to its toast and clears the gate. From the room, „Részletek” uses the room's own store when its day holds the meal (`mealDetailStore`), so a delete leaves the list at once; otherwise the page reads the meal's day in its own store. Minors: `mezo-r36n9.240.11`.

> **2026-12-02 — A closing workout survives an app kill (`mezo-r36n9.240.4`, decision #186).** `EdzesStore.beginClosing()` writes `workout-closing.json` (`ClosingMarker`: workout ref + closing time) beside `workout.json`; `endWorkout()` removes it. A store built (`init`) or attached (`attach(folder:)`) with a saved session and a matching marker ends that workout at once with the marker's time (`endIfClosedBefore`): no ceremony replay, no note, `finished` keeps the result he saw, so review shows the same stars and minutes; the finish was queued when the page opened. `readClosing(in:for:)` is a check only (a damaged or another workout's file changes nothing; the next `beginClosing` overwrites it). `WorkoutLiveActions.runOnFile` returns early on a matching marker and ends the card and the rest alarm, so a killed app's Lock Screen card writes nothing. `EdzesRoom` only adds `spendAskWithoutWorkout()` after `resumeAsked()` (in `.task` and on the folder change): with the store built, its folder known and no saved workout, a waiting „back to the workout” ask is spent (`workoutAskIsSpent`), so a tap made after the kill can't open a later workout's player when a cover closes. Residual: an app killed between `beginClosing()` and the finish being queued (the same turn) ends quietly without a finish in the outbox. Tests `EdzesClosingMarkerTests`.
>
> **2026-12-01 — Ceremonial pages, step 4 of 8: Részletek and the closing note (`mezo-r36n9.240.7`, look #157).** **Built on `feat/unnepi-edzes`; it ships with step 5.** `WorkoutCeremonyDetails(facts:energy:notes:review:safeTop:onNote:onBack:onDone:)` replaces step one in the same cover: recap (VoiceOver is pointed at it once, 0.6 s after it appears), kcal (fades in over 0.6 s when it comes late, at once with Reduce Motion), body map and muscle rows, note row, small print (only with stars); an empty section is left out. At accessibility sizes the quiet „Vissza az értékeléshez” scrolls with the page. **The note sheet must never close the ceremony**, because that ends the workout: `ClosingNoteSheet(initial:onSave:)` never dismisses anything, the ceremony shows it with its own `editingNote`, and „Mentem” only sets that flag back. Closing it any other way drops the edit. Past 1000 UTF-16 units the field uses `ClosingNotes.clean`; below that it must not, because `clean` trims and would eat a typed space. The ceremony copies its flag into the room's `noteOpen`, also when it appears, and `covered` counts it only while there is a `closingNotes`: a „back to the workout” ask (`mezo-r36n9.233`) waits for the sheet to close. The sheet draws its own hint, because the field cuts its own to one line. At large text the field is 2–3 lines and scrolls inside, the sheet follows size changes, and the button strip is solid, so the line he types stays in sight on the smallest phone. `CeremonyFooter` is solid from its middle down, so large text can't show through below the pinned button. DEBUG: with the ceremony hook the note's save goes nowhere. The way out does nothing for 0.6 s after „Részletek”, because at large text it appears right where „Részletek” was, and a double tap ended the workout. When the closing ends (`closingNotes` is cleared) and no workout is running, a waiting „back to the workout” ask is dropped: a dismissal forced on the ceremony with the sheet open left it waiting (iOS doing this by itself is not shown). `WorkoutCeremonyPageTests` hosts the page in a real cover, with its own copy of the room's close rule, not `EdzesRoom`. It needs the private test-automation switch, a simulator setting that outlives the tests: the suite's `AccessibilityAutomation` trait puts the old value back, so don't run it on a simulator used for VoiceOver checks.
>
> **2026-12-01 — Ceremonial pages, step 3 of 8: the workout page's first step (`mezo-r36n9.240.6`, look #157).** **Built on `feat/unnepi-edzes`; it ships with step 5.** `WorkoutCeremony(session:hue:energy:closedAt:review:notes:noteOpen:onDone:)` takes its time from `store.closingSince`, or from `finished.finishedAt` in review. The first `WorkoutCeremonyFacts` of a cover is kept (`@State`) and frozen; a redraw of the room builds one more and drops it: only the stars leave skipped exercises out, while totals, records and muscles count them. `CeremonyPass` (total, haptic beat, skip, settled) is the one pass, and the meal sheet will reuse it. The haptic waits for the last **earned** star, which lights at 1.3 s for a single star and at 1.7 s otherwise. `WorkoutCeremonyStage.swift` draws the sky, rays, orb and star arc in a `TimelineView` that pauses when the pass settles. `CeremonyArrival` moves only a part's opacity, scale and offset, so its text and buttons stay the same views. It starts fully clear; only with VoiceOver on does it start at 0.011, so every value can be read from the start (without VoiceOver that showed the verdict as a ghost; the VoiceOver effect itself is not checked yet). `WorkoutRecordRows` is the only view that draws record rows. DEBUG switches, all with `-previewHome edzes`: `-previewCeremonyState eros|rendben|testsuly|ures|kihagyott|visszanezes`, `-previewCeremonyAt <s>`, `-previewCeremonySlow <n>`, `-previewCeremonyStep 2`, `-previewCeremonyLateKcal <s>` (together with `-previewEdzesCeremony estimate|watch`).
>
> **2026-12-01 — Ceremonial pages, step 2 of 8: safe finish (`mezo-r36n9.240.3`, decisions #158 #168).** **The last open exercise can't be postponed:** `WorkoutSession.canPostpone(_:)`; `postpone` then changes nothing (not even a running technique set), and the player says „Ez az utolsó hátralévő gyakorlat, nincs mögé mit tenni." Before, it left an empty player. **A `.finish` session can always be closed:** `WorkoutPlayer.allDone` („Minden gyakorlat végére értél." + „Lezárom az edzést"), shown 0.8 s late so it never flashes up on a normal finish. **A closing workout is frozen:** `openCeremony()` runs `EdzesStore.beginClosing()`, then `.ceremony`, then `sendFinish()`. While `closingSince` is set, `load` takes today's plan and kcal but skips `apply(plan:)` (also for a session the server has finished, `isFinishedOnServer`), `endIfFinishedOnServer` waits, `WorkoutLiveActions.run` does nothing and the player can't write. The result keeps the ceremony's opening time; a session ended after a relaunch takes the server's finish time. **Covers** (`Edzes/WorkoutClosing.swift`): they follow `shown`, not `phase` (`shownPhase`: only the ceremony while closing), and `coverClosed` ignores a late dismissal of a cover that is no longer up. **`ClosingNotes`** queues the closing note (no exercise, own ref, one after another, at most 1000 UTF-16 units, empty clears); its sheet comes in step 4, and the ceremony page is unchanged. Known gaps, older than this: an app kill before the server has the finish (`.240.4`), a late swap answer (`.240.5`). The other-day tests no longer fail on Tuesdays. Not yet on the phone (step 5).

> **2026-12-01 — The logged meal's page in the recipe page's look (`mezo-r36n9.227`, `mezo-r36n9.245`; decisions #156 #165 #175 #177; spec [`2026-11-29-boop-etkezes-oldal-design.md`](../superpowers/specs/2026-11-29-boop-etkezes-oldal-design.md), plan [`2026-11-29-boop-etkezes-oldal.md`](../superpowers/plans/2026-11-29-boop-etkezes-oldal.md)).** `MealDetailPage` and the recipe page now share one hero card, tile card, ingredient row (`Etel/ScoreBlocks.swift`) and dimension drawer (`Etel/ScoreDimensionDetail.swift`, renamed from `RecipeDimensionDetail`). The third card is the expected blood-sugar response. The shared macro drawer now reads the server's whole percents as they are (`macroShare`), on recipes too. No server change. Details: §2 *The logged meal's page*; the tile-tap fix: §9.

> **2026-11-30 — Ceremonial pages, step 1 of 8: rules and star kit (`mezo-r36n9.240.1`, decisions #153 #154 #157 #158; plan [`2026-11-30-boop-unnepi-oldalak.md`](../superpowers/plans/2026-11-30-boop-unnepi-oldalak.md)).** **No screen uses any of this yet; nothing changed in the app.** `BoopCore/Train/WorkoutResult.swift` gives a closed `WorkoutSession` its stars (halves, at least 0.5; none without a counted set), verdict and muscle rows. The ratio is the mean of the set, reps and weight shares, each capped at 1; a share without a target is left out. A tiny nudge before rounding keeps floating-point error from costing half a star (19 of 20 equal sets is 5 stars). Skipped exercises do not affect the stars, only the main part of a technique set counts, and warm-ups from older builds are ignored. Muscle rows are merged by displayed name and include the sets of skipped exercises. `BoopCore/Etel/MealResult.swift` turns a meal's 0…1 score into points, 1–5 whole stars (from the rounded points) and a verdict. In `BoopDesign/Napkelte/`: `CeremonyStars` (`GoldStar`, `IgnitingStar`, `StarRow`, `StarSparks`, `StarFill`, `starsSpoken`), `CeremonyClock` (all pass times; moving parts are pure functions of it) and `CeremonyKit` (`CeremonyCard`, `CeremonyStatusVeil`, `CeremonyFooter`, `CeremonyButton`).

> **2026-11-30 — A meal from the global "+" shows on the open Étel room (`mezo-r36n9.239`).** There are two hosts of `MealComposerSheet` over the room: its own (reloads when it closes) and the shell's (the floating "+", `openMeal`), which only set the toast; `mealDraftsTick` refreshes the pending cards, never the day. Now `ShellView.mealDone` calls `RitmusEnvironment.shellMealDone()` when the composer closes with a result (not when he backs out), and `EtelRoom` runs its existing `reload()` on `shellMealTick`. Only the shell bumps that tick, so the room's own composer still reloads once; with the room closed nothing extra is read (it reads when it opens). Tests: `BoopTests/EtelRoomReloadTests` (the real room hosted, its reads counted).

> **2026-11-29 — The recipe explanation is waited out (`mezo-r36n9.231`).** A production text took 243 s, but the phone stopped at 180 s, so the writing line vanished and the text only showed on reopening. `RecipeProsePoll.maxWait` is now 330 s (two of the server's 150 s attempts and the pause between them). If the server is still writing after that, `RecipeScoreCard` says „A magyarázat a szokásosnál lassabban készül.” with „Megnézem újra”: one fetch, and the automatic wait restarts if the text is still being written. If a re-fetch finds that the server stopped without a text, or the manual fetch fails, the card says so in place (`proseProblem`). Server side: [`recipe.md`](recipe.md).

> **2026-11-29 — Recipe evaluation text quality (`mezo-r36n9.225`, server only, no app build).** Prose v3: the AI gets the engine's own facts, explanations no longer carry suggestions, tips must be concrete and cookable, and the Hungarian follows sentence patterns. The card also says the meal's fibre share and the plant categories in Hungarian (`mezo-r36n9.220`). Older texts are rewritten on the next open. Details and the blind comparison: [`recipe.md`](recipe.md).

> **2026-11-28 — A recipe is a page, not a drawer (`mezo-r36n9.226`, decision #143).** Tapping a recipe in Receptek opens `RecipeDetailPage` — an `NKAreaSubPage` in a full-screen cover (`EtelRoom.recipePage`, like `MealDetailPage`), its photo in the head, its own toast. The only drawer over it is one evaluation dimension: `ScoreDimensionDetail` (then `RecipeDimensionDetail`) in a real `.sheet(item:)` (one 0.85 detent, the page blurred behind). Cause of the bug: that detail used to be an `.overlay` drawn inside the recipe's sheet, so its drag-down dismissed the recipe. **Never draw a drawer as an overlay inside a sheet** — guarded by `RecipeDetailPageTests`. At accessibility sizes `EtelPill` wraps and `EtelMacroTiles` is 2 × 2.

> **2026-12-02 — Technique videos (`mezo-r36n9.234`, spec [`2026-11-30-boop-technika-video-design.md`](../superpowers/specs/2026-11-30-boop-technika-video-design.md), plan [`2026-12-01-boop-technika-video.md`](../superpowers/plans/2026-12-01-boop-technika-video.md), decisions #148–#152 #179 #181 #185).** A catalog exercise can carry one YouTube or Instagram link. In the player, card B: when the exercise has a link, its 58 pt photo is a button with a white play badge (VoiceOver „Technikavideó megnyitása"); it opens the **Technika** sheet at full height — our own poster until a tap (nothing loads from YouTube/Instagram before it), then the official IFrame player muted and inline, or the post's `/embed/` with its own height; „Megnyitás kint", „Csere", „Törlés" + „Visszavonom", the stills (by catalog id) and the note, and a live „Pihenő 1:24 / Lejárt a pihenő" line read from `WorkoutSession.currentRestEndsAt`. The same sheet opens from Edzés → Mezociklus → a day → an exercise's **Beállítások** („Technika" card, switches in place; a video never touches the block draft). Pure logic in `BoopCore/Train/{TechniqueVideoLink,TechniqueVideoModel,TechniquePlayback}.swift` (link parsing + the server pattern, the one catalog owner with last-save > row > copy, playback attempts, the rest line); the web view (`Edzes/TechniqueVideo/TechniqueWebPlayer.swift`) sits behind the `techniquePlayer` environment factory with a fresh non-persistent store, and every navigation goes through `TechniqueWebPolicy` (login pages blocked in any frame, a tapped link opens outside). Saving is online only through `RawJSONClient.sendStatus` (`PUT /api/train/exercises/{catalogId}/video`, explicit `{"videoUrl":null}` to remove); a timeout re-reads the catalog before saying anything. `EdzesStore.applyVideo` updates today's plan copy and the running session **without** `update(_:)` (no rest signal, no Live Activity) and never touches a workout whose ceremony opened. Gotcha found on the way: a filled `NKRemoteBanner` still swallowed taps on the buttons above it (`allowsHitTesting(false)`). Review: `-previewTechnique <state>` (stub player; `-previewTechniqueLive YES` for the real one), `-previewTechniqueVideo yt|ig` in `-preview shell`.

> **2026-11-28 — Sport S6: gym and sport as two layers everywhere (`mezo-r36n9.206`, last step of six; spec §5.7, plan [`2026-11-28-boop-sport-s6-app-wide.md`](../superpowers/plans/2026-11-28-boop-sport-s6-app-wide.md)).** `Brief.Day.sport` (`Brief.Sport`) maps the server's `BoopDay.sport` (absent key → `[]`). **Day page:** `DayPlan.rows` / `DayPlan.goals` and `PathBuilder.mozgas` add one `sport-<i>` row / goal / station per sport (glyph `ball-sun`, done only by its own tick — the gym's `session` never moves it, nor it the gym); `MaiPath` hangs a `sportCard` with „Megnyitom" → the Sport room. **Ma wall:** the `sport` source (`BoopCore/Sport/SportWall.swift`, `sportWallCandidates(SportStore.week)`) — BEFORE later today `.improves` (0.9 within two hours, else 0.5), RECORDED `.improves` 0.95 „Az órád felvette a *röpit* — egészítsd ki" (tap → `RoomEntry(.sport, tab: "Ma", sub: "log")`, which `SportRoom` turns into the Log sheet on arrival), DONE / SKIPPED `.happened`; a stale overview (another day) says nothing; `hue(.sport)`. **Edzés room:** a day with sport and no gym session reads „Ma sport van" + `edzesSportDayLine` („Röpi 18:00") + „Sport megnyitása", never „Pihenőnap"; the start toast names the sport too. **„+" sheet:** the Sport door opens `SportLogSheet(tonight:lastRpe:withWhen: true)` from `ShellView` (Watch pre-fill; the „Mikor sportoltál?" row only without a Watch workout, `SportLogSheet.dated`); the old `QuickSheets.SportSheet` is gone. Tests: `SportAppWideTests` (BoopCore), `QuickSheetsWhenTests` moved onto `dated`.

> **2026-11-28 — Workout flow rendrakás (`mezo-r36n9.197.5`, step 5 of the Edzés redesign, decisions #119 #129).** Briefing, player, ceremony and their sheets group content into cards with **no control moved or resized**: `Edzes/WorkoutCards.swift` draws `workoutCard(.card|.quiet|.hero)` *behind* a group, outset into the existing gaps, so layout is untouched; proven by the DEBUG frame dump `-previewFrameDump <name>` (`frameProbe(id)` → `Documents/frames-<name>.json`) diffed before/after. New review flags: `-previewEdzesBriefing YES`, `-previewEdzesStep rest|debrief`, `-previewEdzesSheet edit|records|technique|pick`.

> **2026-11-28 — Recipe evaluation answers at once, the AI text follows (`mezo-r36n9.219`).** The prose v2 call takes ~110 s and the phone gave up at 40 s, so the card never appeared. The server now returns the deterministic envelope at once with `prosePending` and writes the prose in the background (one call per recipe); `RecipeDetailPage` shows the card with the local verdict and „Boop most írja a részletes magyarázatot…”, re-fetching every 8 s for at most 3 min (`RecipeProsePoll`). Server side: [`recipe.md`](recipe.md) §3.

> **2026-11-28 — Block builder + day-edit sheets alignment (`mezo-r36n9.197.6`, step 6 of the Edzés redesign, decisions #119 #129 #141).** The builder's Mezociklus tab sections, the day-edit settings groups and the Gyakorlatok / Előzmények messages sit in `NKSectionCard`s; kit: `NKMono(wraps:)` (card heads wrap at accessibility sizes), `NKNotLiveYet(glass:)`, `NKSheetFrame` title capped at `accessibility1`. Review: `-previewBlokk YES -previewBlokkOpen epito -previewBlokkTab mezociklus|napok`. See *Block builder alignment* below.

> **2026-11-28 — Mezociklus sub-pages + sheets redesign (`mezo-r36n9.197.4`, step 4 of the Edzés redesign, decisions #119 #129).** Mezociklusaim, the detail page, the zárójelentés and the two Terhelés pages each open with one `MezoPageHero` and put every group in an `NKSectionCard` (rows inside, inner cards for carousels); the restart / close sheets' sections sit in `nkInnerCard`s. Review: `-previewMezo list|detail|detailClosed|report|pending|restart|close|offline|empty|load|muscle` (`load`/`muscle` are new: the Terhelés pages on the shell fixture's block).

> **2026-11-28 — Ma tab redesign (`mezo-r36n9.197.3`, step 3 of the Edzés redesign, decisions #119 #129).** `EdzesRoom.ma` renders the `NKPagedHero` „A mai edzés" (label · title · time · perc/gyakorlat/éles sorozat · one `NKCardActions` primary · the in-hero „Másik napot" / „Mégis a mai napot" links; page 2 the body map), then Következik, „A mai gyakorlatok", „Hol tartasz" (`EdzesWeeksArc(compact:)` → Mezociklus tab), „Az Edzés terület", ask row. Decisions in `MaHeroKind` / `MaHeroPrimary`. See *Ma tab redesign* below.

> **2026-11-28 — The last sideways rows follow the carousel rule (`mezo-r36n9.223`).** `SportMa.weekCarousel` („Ezen a héten") is now `NKCarousel` under `NKBare(.sport)`, opening on today, `widthFraction` 0.44 (0.86 at accessibility sizes), height `@ScaledMetric` 112 capped at 300; `dayCard` fills the given height. `SessionCard` (`Nap/SessionMove.swift`, the Mozgás path card — not reachable today, since the Mozgás drill opens `EdzesRoom`) lists its exercises as rows (name · N sorozat) instead of an undotted sideways strip inside its glass.
> **2026-11-28 — A carousel is never inside a card (`mezo-r36n9.221`, owner rule, app-wide, decision #142).** Every swipeable card row is `NKCarousel` under a bare `NKBare` head with its dots; never wrapped in `NKSectionCard`/`nkGlass`. Edzés: „A mai gyakorlatok" and „A heted" (`EdzesRoom`), „Sablonjaim" (`MezociklusokPage`), „A hét napjai" (`MezoDetailPage`) moved from `NKSectionCard` to `NKBare`. The rule sits in `NKCarousel`'s doc comment and the `atlas` skill §2.

> **2026-11-28 — Mezociklus tab redesign (`mezo-r36n9.197.2`, step 2 of the Edzés redesign, decisions #119 #129).** One hero (`MezoHero`: title, week line, `EdzesWeeksArc`, Szerkesztés; Újraindítás · Lezárás · Mentés a sablonba in its `NKMoreMenu`), then the week review entrance, „A heted" and „Izmok ezen a héten" (`EdzesMuscleBars`) as `NKSectionCard`s, the two tiles, the ask row. `MezoHeroState.resolve` keeps the hero in a calm loading state until `EdzesStore.blockAnswered`; `NKFlowRow` now wraps an item wider than the row (the „ÚJ HÉT" capsule at XXXL). Review: `-edzesTab Mezociklus -previewEdzesState nincs|hiba|offline`.

> **2026-11-28 — Sport S5: the Napló and Test tabs (`mezo-r36n9.205`, step 5 of six; spec §5.4/§5.5, plan [`2026-11-28-boop-sport-s5-naplo-test.md`](../superpowers/plans/2026-11-28-boop-sport-s5-naplo-test.md)).** `Sport/Naplo/SportNaplo` replaces the Napló `NKNotLiveYet`: the **AZ ELMÚLT 4 HÉT** hero (sessions, average effort, shoulder average from `sportJournalHero`; the effort line of the last 13 sessions with a VoiceOver summary; one shoulder sentence) and every logged session of the last 84 days as a card (`sportJournalCard`: date, weekday, time, sport, load, chips, measured kcal or „kb. … — becslés”, note). A tap opens **`SportLogSheet(editing:)`** — „Alkalom javítása”, pre-filled; Mentés sends `PUT /api/train/sport-sessions/{id}`, „Alkalom törlése” (after a confirmation) `DELETE`; both need the net (offline message, the sheet stays open); a measured kcal is kept only when length and sport are unchanged (`SportSessionEdit.of`). Outbox logs the server does not have yet show as „a telefonon vár” (not tappable). Empty: „Még nincs rögzített sportod” + Sport rögzítése. `Sport/Test/SportTest` replaces the Test block: the Edzés `NKBodyMap` switched **Együtt · Kondi · Röpi** (`sportBodyHeat` capped at full; the sport chip is named after the week's kind, „Sport” for a mix), the map sentence, an honest line for sport that adds no heat (`sportUnknownNote`), shared-muscle / shoulder / shortest-rest figures; **A VÁLLAD · 6 HÉT** bars against a dashed 7 line; **PIHENŐ A KETTŐ KÖZÖTT** 6–23 strips per day (gym `sportGymColor`, sport coral, planned dimmed); **AMIRE FIGYELEK** = `sportHints(week)` with a „miért?” per hint that has one, opening `SportWhySheet` (`NKWhyBody` + `sportWhy`); the ask row. Area heads: `sportJournalHead` / `sportTestHead`. Data: `SportStore.journal` (`SportJournalStore`, cache `sport/journal`) and `SportStore.bodyWeek` (`SportBodyStore`, cache `sport/body|shoulder|gaps`), loaded (force) on tab entry; a correction or delete re-reads the week, the rhythm and the body. The room's own offline banner shows only on Ma and Hét (Napló and Test say their own). Preview: `-sportTab Napló|Test`, `-sportSheet edit|why`, `-sportJournalEmpty YES`, `-sportMap Együtt|Kondi|Röpi`; the transport answers `listSportSessions`, `updateSportSession`, `deleteSportSession`, `getSportBody`, `getSportShoulder`, `getSportGaps`.
>
> **2026-11-28 — Sport S4: the Hét tab and the weekly rhythm (`mezo-r36n9.204`, step 4 of six; spec §5.3, plan [`2026-11-28-boop-sport-s4-het.md`](../superpowers/plans/2026-11-28-boop-sport-s4-het.md)).** `Sport/Het/SportHet` replaces the Hét `NKNotLiveYet`: hero totals (heti mozgás · kondi · sport) + the two-lane week (filled = done, outlined = planned, today coral; skipped items leave the lane), **TERHELÉS · 6 HÉT** stacked bars (`GET /api/train/sport/load?weeks=6`, sport over gym on one scale, a line when sessions have no load), **A HETI REND** → **RENDSZERES ALKALMAK** (row → `SportSlotSheet`: eleven sport chips, day tiles, start/length steppers, edzés/meccs, place, „Ez változik" = the gap to that weekday's gym by the server's rule + a same-day clash; delete with a Visszavonás row), **EGYSZERI ESEMÉNYEK** (`SportEventSheet`: new = form, existing = read-only + delete; the server has no event edit), **MILYEN SPORTOT ÍRHATSZ BE** (kinds in the rhythm lit). The area head on Hét is `sportWeekHead` („Négy röpi, öt kondi"). Data: `SportStore.schedule` = `BoopCore/Sport/SportScheduleStore` (cache first `sport/schedule`, `sport/events`, `sport/load`; writes need the net, throw and keep the sheet open with the entered values + „Újra próbálom"; a write re-reads the overview). `PUT /api/train/sport-schedule` is a full replace: `sportScheduleSaving`/`sportScheduleRemoving` send every other slot back field-for-field (incl. `intensityLabel`). Client ops in `SportScheduleClient.swift`, wire in `SportScheduleWire.swift`, pure builders in `SportScheduleLogic.swift`. Honest-copy deviations from the spike: „Mostantól" (not „a jövő héttől"), no „a másnapi kondit ehhez igazítom", and the event line says only what the app does. Preview: `-sportSheet slot|slotNew|event|eventNew`, `-sportSaveFail YES`, `-sportAutoSave YES`.
> **2026-11-28 — Sport S3: the Sport area and its Ma tab (`mezo-r36n9.203`, step 3 of six; spec [`2026-11-27-boop-sport-design.md`](../superpowers/specs/2026-11-27-boop-sport-design.md) §5.1/5.2/5.6/5.9, plan [`2026-11-28-boop-sport-s3.md`](../superpowers/plans/2026-11-28-boop-sport-s3.md)).** The **eleventh ring orb, right after Edzés** (`Area.sport`, `Hue.sport` coral, the outlined `ball-sun` glyph; the orb shows the week's sport done / planned, „–" without a rhythm) opens `Sport/SportRoom` on the shared area page: Ma · Hét · Napló · Test (the last three are `NKNotLiveYet` until S4/S5), actions „Sport rögzítése" + „Heti rend". **Ma** (`Sport/SportMa`) is the approved spike's: the hero for tonight's moment (before · the watch recorded it, with a badge on the Ma tab · logged · skipped with Visszavonás · „Ma nincs sport" + the next one), the ring of the week, **A NAPOD** (gym and sport as two separate blocks on a 6–23 strip), **EZEN A HÉTEN** (seven day cards, two lanes), **AMIRE FIGYELEK** (the server's hints in words, a calm line when none), the ask row. Every word comes from the pure `BoopCore/Sport/SportLogic`; data from `SportStore` (`SportModel.swift`): cache first (`ServerCache` `sport/overview`), fresh read behind, offline keeps the week with its age, a fault only with nothing to show. **Log sheet** (`Sport/SportSheets`): with tonight's Health workout the time, length and kcal are pre-filled („Az órádról", sent as `kcalOverride`), else sport chips + length; effort 1–10 defaulting to the last one (two rows of five at accessibility sizes), sets + shoulder for volleyball, note → `RitmusEnvironment.captureSport` (`OutboxKind.sportSession`) → `SportStore.noteLogged` shows it done at once. **Skip sheet**: eight reasons → `PUT /api/train/skips` (kind SPORT) through `SportClient`; undo `DELETE`. Wiring: `RootView` (store), `KezdolapView` (ring + `-previewHome sport`), `NapView` (room). Preview: `-preview shell -previewHome sport` with `-sportMoment before|recorded|done|skipped|nosport|sportonly`, `-sportState ready|empty|loading|error|offline`, `-sportSheet log|skip`, `-sportTab` (`Sport/SportPreview.swift`). Known gap: `POST /api/train/sport-sessions` has no `clientRef`, so a lost 2xx reply can duplicate a log (follow-up filed).

> **2026-11-28 — The recipe evaluation card (`mezo-r36n9.199`; spec [`2026-11-27-boop-receptertekeles-design.md`](../superpowers/specs/2026-11-27-boop-receptertekeles-design.md), plan [`2026-11-28-boop-receptertekeles.md`](../superpowers/plans/2026-11-28-boop-receptertekeles.md), decisions #139–#140).** `RecipeDetail`'s *BOOP ÉRTÉKELÉSE* is now `RecipeScoreCard` (`Etel/RecipeScoreCard.swift`) in the Étel palette (`EtelPalette`: green #3FBF8F, honey #F4C860, coral #F28B6E, one colour per dimension): a **rosette** hero (one petal per dimension, length = score, a degraded one a faint stub) with the verdict (server `tagline`, else `recipeVerdict` = score band + weakest dimension), confidence bar, `fitsFor` pills and summary; **HA MA MEGENNÉD** (`recipeDayImpact` over today's `FoodDay`: eaten → after per kcal/protein/carbs/fat, „felett” wording in the same hue when over, a kímélő GUIDANCE day shows no target); **MIBŐL ÁLL ÖSSZE** (2×4 tiles, the weakest marked amber; tap → `ScoreDimensionDetail` over the blurred page: MIT MÉR / MIÉRT ENNYI / A SZÁMOK / HONNAN JÖN (server `contributors`) / ÍGY JAVÍTHATÓ, tap outside to close, no animation under reduced motion); **A RECEPTJEID KÖZÖTT** (`recipeRank`: ≥ 3 scored recipes, ties share a rank, strip dot at `stripIndex`, standout macro, eaten line); **ÍGY LENNE JOBB** (tip + dimension pill + impact tag); **Hasznos volt?** (`FoodClient.breakdownVote` / `setBreakdownVote`, companion feedback kind `recipe_breakdown`; writes serialized, a late read never overwrites a tap). At accessibility text sizes the day rows and `EtelSheetCard` headers stack. Review hooks: `-etelSheet detail -previewScroll N`, `-receptDim <id>`, `-receptState slow|error` (`NKSheetFrame` honours `nkInitialScrollY`). Server half: [`recipe.md`](recipe.md) §3 *Prose v2*.

> **2026-11-28 — Kit: hero + glass-card pieces and the lighter Edzés sky (`mezo-r36n9.197.1`, step 1 of the Edzés redesign, decision #119).** `NKSectionCard`, `NKPagedHero`, `NKCardActions`, `NKMoreMenu`, `nkInnerCard` join the Napkelte kit; the Edzés room paints `Hue.mozgas.roomSky`; Étel Ma runs on the new pieces unchanged. See §2 *Area kit*.

> **2026-11-28 — The barless home (`mezo-r36n9.196`, step 1 of the Évad-szoba work; decisions #132–#138; spec [`2026-11-27-boop-evad-szoba-kezdolap-design.md`](../superpowers/specs/2026-11-27-boop-evad-szoba-kezdolap-design.md)).** **Current navigation — this supersedes every "spine / place / bar / quick doors" description below.** There is **no bottom bar, no `ShellTab`, no `NKSpineBar`, no `PlacePage`, no panorama place switch and no quick doors**: `ShellView` hosts `KezdolapView` as the root. The ring has **ten orbs** clockwise from the top — Nap, Alvás, Étel, Edzés, Energia, **Évad** (new, violet, shows this week's adherence %, „–" with no season or nothing judged yet), Súly, Forma, Pénz, Levél. The centre orb and Boop's line (caption „KÉRDEZD BOOPOT") open Boop's chat (back button to the ring); the **Nap orb opens the Nap room** (`Nap/NapRoom.swift`: `NapTab`, `napRoomHead`, `NapRoomPage`) with its own bar **Ma** (the day page) · **Napok** (`Naplo/NapokTab.swift`, replaces `NaploView`: the last 14 days, each row opens that day's sheet) · **Boop**; the Évad orb opens today's Évad page in a room frame with a back button (its own tabbed room followed the same day, see the next note). A floating glass  (`NKFloatingPlus`, BoopKit `Napkelte/FloatingPlus.swift`, a11y „Rögzítés") sits bottom-right on the ring, raised above a room's bar, hidden on the chat, and opens the unchanged capture sheet — the five former quick doors are gone from the ring and remain on that sheet. One destination type, `BoopDestination` (`Shell/BoopDestination.swift`: `RoomEntry`, `homeDestination(restored:)`, env `openDestination`), replaces `openPlace`; an old remembered place maps once on launch (Napló → Nap › Napok, Boop → chat, Évad → Évad room, else the ring). Simulator: `-previewTab` and `-previewSwitch` are removed; `-previewHome nap|napok|chat|evad|alvas|etel|edzes|energia|suly|forma|penz|level` opens the home moved on (`nap-oldal` aliases `nap`). See §9 *One destination type, no spine*.

> **2026-11-28 — The Évad room (`mezo-r36n9.196`, step 2; decisions #132–#138).** The Évad orb now opens **`EvadRoom`** (`Evad/EvadRoom.swift`, `EvadRoomTab`) with four tabs **Most · Hét · Terv · Kísérlet** (`EvadMost`, `EvadHet`/`EvadHetPages`, `EvadTerv`/`EvadYearStrip`, `EvadKiserlet`; shared cards in `EvadParts`/`EvadShared`): each tab is a hero + one *what you see here* sentence + at most five cards. The old single Évad page and its Menü · Lista · Hatás tabs (`EvadPage`, `EvadOverviewTab`, `EvadMenuTab`, `EvadListTab`, `EvadRecipesPage`) are deleted. A **guided five-page Sunday weekly review** (`Evad/Review/WeeklyReview{Flow,Pages,Reminder}.swift`, pure logic `BoopCore/Evad/{EvadReview,EvadRoomLogic}.swift`; window Sunday 18:00 – Monday 23:59 phone time, done stored per week on the phone only; local notification Sunday 18:00 only with a season and only if notifications are already allowed) opens from a Ma wall card, the Hét tab card and that notification. The **weekly menu + shopping list moved to Étel › Hét** (`Etel/EtelMenu.swift`, `Etel/EtelList.swift`), and every recipe gets a **„Menübe jöhet" toggle** (Receptek row + recipe detail) with a filter chip. Wall cards re-routed (§2 *Évad room*). **No backend change, no new API.** See §2 *Évad room*, §9 *Recipe toggle = full-set write*.

> **2026-11-27 — The player says the challenge and the special last set in words, also on a day that skips them (`mezo-r36n9.195`).** Contract: `TodayExercise.skippedToday` (`SkippedTechnique {technique?, challenge, reason DELOAD|GENTLE|SPORT}`), set in `WorkoutService.getToday` where the technique overlay is suppressed — deload week → DELOAD, comeback / readiness lighten → GENTLE (an invalid catalog pick gets none), sport day → SPORT with the dropped challenge (and a dropped planner technique); null on a normal day. App: `PlannedExercise`/`SessionExercise.skippedToday`; the pure `BoopCore/Train/TechniqueHeadline` builds the head's sentence (`today(technique:challenge:best:)`) and the dim skipped line (`skipped(_:keptTechnique:)`); `TechniqueHeadlineRow` / `TechniqueSkippedRow` (`Edzes/PlayerTechnique.swift`) replace `TechniquePill`/`ChallengePill` under the name in `WorkoutPlayer.exerciseHead`. Preview: `-previewEdzesSkipped deload|gentle|sport` (with `-previewEdzesTechnique YES`), `-previewEdzesAt N`. Tests: `TechniqueHeadlineTests`, `WorkoutTodayTechniqueIT` (deload/comeback/sport assertions).

> **2026-11-27 — The top of a page no longer pulls down; a tap outside closes the keyboard (`mezo-r36n9.191`).** New kit modifier `nkTopBounceLock()` (`BoopDesign/Napkelte/TopBounceLock.swift`): a zero-size `UIViewRepresentable` probe inside the scroll content finds its hosting `UIScrollView` and KVO-clamps `contentOffset.y` at `-adjustedContentInset.top` (not the delegate — SwiftUI owns it), so the top bar and the sky stop following an overscroll and no empty band opens above them; the bottom still bounces. No page pulls to refresh any more (owner, same day): `.refreshable` was removed from the Étel room (its head's Frissítés action reloads) and Mezociklusok (reloads in `.task` on every open), and the lock has no `refreshControl` exemption. Applied inside `NKTabPage`, `NKAreaPage`, `NKAreaSubPage`, `NKDrillPage`, `NKFlowFrame` and the full-screen pages with their own scroll (`WorkoutCeremony`, `EsteView`, `EvesTervLetrehozas`, `EvesTervTerkep`, `UjBlokkAlapok`, `UjBlokkJeloltek`); never in sheets (their pull-down closes them). Keyboard: `Boop/App/KeyboardDismiss.swift`, installed in `BoopApp.init`, puts one `UITapGestureRecognizer` (`cancelsTouchesInView = false`) on every app window; it only receives while the keyboard is up, ignores touches inside a `UITextField`/`UITextView`/`UISearchBar` and inside views marked `.keepsKeyboard()` (the Boop chat composer), and calls `endEditing(true)`. Checked in the Simulator (pull-down held on Ma and the Alvás room; chat keyboard closed by a tap, text kept).

> **2026-11-27 — Étel Ma redesign: three tiers, meal pages, correction and delete (`mezo-r36n9.184`; spec [`2026-11-27-boop-etel-ma-ujratervezes-design.md`](../superpowers/specs/2026-11-27-boop-etel-ma-ujratervezes-design.md), plan `2026-11-27-boop-etel-ma-ujratervezes.md`).** `EtelMa` is rebuilt in three tiers. **(1) Hero glass card** — a kcal ring (centre „még N kcal”; over budget „−N kcal” in the normal colour; kímélő day „ma nincs keret”) + Fehérje/Szénhidrát/Zsír bars („120/176 g” — eaten/target, since 2026-11-27 `mezo-r36n9.198`; was „még N g”) on page 1 of a paging `TabView`, the „A NAP MENETE” `NKCurve` (eaten vs plan vs budget) on page 2; at accessibility text sizes and with VoiceOver the pages stack and the curve is read as words. **(2) One glass card per plan window** — header with **+** (logs into that window), logged meal rows (time, F/Sz/Zs, kcal, points), open later windows with suggestion + *Kihagyom*, skipped-window undo, the pending/outbox cards kept. **(3)** Víz (+250/+500), Kiegészítők (*Bevettem* groups), Italok cards, then the ask row. A meal or drink opens its own full-screen page `Etel/MealDetailPage.swift` (numbers, ingredients card, Boop's evaluation — cached words first, the dimension grid explains on tap) with **Javítás** and **Törlés**. *Javítás* opens the composer pre-filled in **edit mode** (`MealComposerModel`) and saves through `FoodClient.updateMeal` (`PUT /api/meal/{id}`): the same meal, its time and window kept, never a duplicate or an outbox card (tests `MealEditTests` in BoopCore, `MealComposerEditTests`). *Törlés* — from the page, the custom row swipe (`MealRowActions`), the context menu or VoiceOver actions — removes the meal at once (`EtelStore` `removeLocally`) and raises a „Visszavonás” toast for 6 s (same as `NKToast`'s action toast) that restores it with **no server call**; after 6 s the deferred `FoodClient.deleteMeal` (`DELETE /api/meal/{id}`, soft delete `is_deleted` server-side) runs, and a failed delete restores the meal and the numbers with a calm line (`EtelStoreDeleteTests`, `EtelMaTests`). Offline, Javítás/Törlés are dimmed with a spoken reason. The Étel room alone gets a lighter sky, `NKSky.room(hue)` („világos 2”, used by `NKAreaPage`/`NKAreaSubPage`). **No backend change** — the PUT/DELETE meal endpoints already existed. Known kit-wide follow-ups, not fixed: the room tab bar truncates at XXXL, `NKCurve` hour labels crowd at XXXL, `Font.nkSerif` does not scale. Final review: a correction never parks an outbox card (`MealComposerModel.ensureParked` guards `editingId`; `MealComposerEditTests.addingMoreWordsWhileCorrectingNeverParksACard`), Visszavonás rides only on the delete's own toast line (`undoLine`), waiting deletes commit on `.background` (not `.inactive`) inside a `beginBackgroundTask`, and a refused delete restores from the freshest record. Under VoiceOver both hero pages stack and the curve is read through its note.
> **2026-11-27 — B7 K4 „Előrejelzés” (`mezo-r36n9.17`).** `KapacitasWire` reads the K4 fields leniently (an older server still decodes): `KapacitasPattern` + `body`/`consistent`/`weekday`, `KapacitasWeek.history` (`KapacitasHistoryItem`, default `[]`), `KapacitasProposal.outcomeWord/outcomeSub`, `KapacitasSeasonLoad.patterns` + `deloadForward` (`KapacitasDeloadHint`); `KapacitasClient.seasonHints()` (`getCapacitySeasonHints`). Átrendezés: *Korábban áttettük* („és hogyan sült el”) shows the server's outcome word + line for this week's lived moves and the decided proposals of the eight weeks before (`kapacitasHistory`); *Ebből tanulok* shows title + evidence sentence (`kapacitasPatternRows`). Évad (`EvadTeher`): the advisory lighter-week card (`NKHighlight` „Boop javaslata”, only „Megbeszélem Boop-pal” → the Boop place; decision #121, nothing is written) under *Teher és pihenés*, and *Amit a mozgatásokból tanultam* at the bottom. Új évad step 2 lists the hints („AMIT A MOZGATÁSOKBÓL TANULTAM”). From Sunday 18:00 local the wall card, the Ma wall's week read and the day page's Átrendezés use next week (`kapacitasWallMonday`). The Ma wall then also loads this week, so an urgent today-proposal about Sunday still reaches the wall (`kapacitasWallCandidates(currentWeek:)`). Previews: `-previewKapacitas YES -kapState settled` (history + a pattern), `-preview shell -previewTab terv -evadState full [-evadOpen uj]` (season K4 fields, hints). See [`capacity.md`](capacity.md) §4 *Outcomes and patterns (K4)*.

> **2026-11-26 — A recipe logged ingredient by ingredient (`mezo-r36n9.181`).** Picking a recipe in the composer (`MealComposerModel.useRecipe`) and the recipe page's one-tap log (`EtelRoom.logRecipe`) now put **one shelf line per ingredient** on the plate — `DraftItem.ingredientLines(of:shelf:)` in `BoopCore/Etel/MealDraft.swift`: grams = recipe amount ÷ servings (kg/l scaled; whole above 10, one decimal below), numbers from the shelf row, each line carrying `recipeId` + `recipeName` as the marker. Any ingredient without a shelf row (the shelf list holds foods only — a supplement ingredient falls back), without numbers or in a non-mass unit → the old single `DraftItem(recipe:)` "1 adag" line. The draft tile's pill reads „<recept> része” (`draftSourceTag`), its medallion the book glyph; `MealItem` decodes `recipeId`/`recipeName` and the meal's page (`MealDetailPage`) lists each such recipe as „<recept> receptből” with its lines (`recipePartGroups`, `huQuantity`). Tests: `RecipeIngredientLinesTests`.

> **2026-11-26 — K3 final review (`mezo-r36n9.17`).** `clockSublative` reads minutes ending in 3, 6, 8 with „-ra” (három, hat, nyolc); the contract copy was re-synced after each rebase (`sync-openapi.sh`, `check-ios-contract.mjs` green). Étel's skip undo answers a capacity-owned skip (409) with „Ezt az Átrendezés oldalon tudod visszavonni” instead of a retry message (`EtelSettingsTests.aCapacityOwnedSkipPointsToTheAtrendezesPage`).

> **2026-11-25 — Évad: one accept moves the running block too (`mezo-r36n9.122`, spec §5.12-1).** Módosítás no longer locks the gym days while a block runs: the preview shows **A blokkod új hete** and *Elfogadom* re-arranges the block (same count = days move in order; more = the evaluator's best repeat; fewer = the day whose loss the evaluator minds least) with the goal, slots and sleep need in one transaction — see the Módosítás entry in §2 and [`season.md`](season.md).

> **2026-11-25 — Levél: Google sign-in to his own Gmail (`mezo-r36n9.38`/`.39`, owner 2026-11-25: no mirror mailbox, „Belépés Google-lel”; spec §12).** *Fiókok* is now one **Google button** (states *not connected · unconfigured · connected · auth_failed*), signing in through `ASWebAuthenticationSession` + PKCE (`BoopCore/Level/GooglePKCE.swift`, `ios/Boop/Level/GoogleSignIn`) with **no Google SDK**; the six-step mirror guide and app-password fields are gone from the app. Server side: [`mail.md`](mail.md) §3.10.

> **2026-11-25 — No warm-ups in the app; kcal at the end of a workout (`mezo-r36n9.170`, owner 2026-11-25: „vegyük ki mindenhonnan a bemelegítő szettek mutatását… becslés, utána óra").** **Warm-ups:** `PlannedExercise.init` drops every `kind == .warmup` prescribed set (wire, cache and preview alike), keeping only `warmupCount` so a swap (`EdzesStore.swapExercise`) hands the server's count back untouched; `WorkoutSession.init` ignores logged warm-ups of an open instance from an older build; the player's „BEMELEGÍTŐ n/m" step line, the day-edit sheet's „Bemelegítő sorozat" stepper and the `more_warmups` candidate reason are gone, and the Új blokk minutes copy no longer says „bemelegítéssel". The server still prescribes warm-ups (its minutes model counts them) — only the app hides them. **kcal:** `WorkoutInstance.energy` (`WorkoutEnergy {kcal, source estimate|watch}`, from the new optional `WorkoutInstanceResponse.energy`) is read off today's `completedWorkout`; `EdzesStore.energy(for:)` accepts it only for today's completed instance of the same template day. To have it while the ceremony is open, `EdzesRoom` now **sends the finish when the ceremony opens** (`sendFinish`, guarded by `finishSent`), not on its „Kész"; closing the ceremony any way ends the workout locally. `WorkoutCeremony(energy:)` shows a glass line under the three counters — „kb. N kcal · becslés · az órád pontosítja" or „N kcal · az órád mérte" — fading in when it arrives, absent when unknown (nothing is computed on the phone). Server side: [`train.md`](train.md).

> **2026-11-25 — Another day of the week, started today (`mezo-r36n9.163`, owner 2026-11-25: Tuesday's gym day was missed, Wednesday he does it live without the week slipping; approach 1 of three — not shifting the week, not only marking it missed; screenshots `docs/superpowers/specs/assets/masik-nap/`).** Under the Ma card a quiet row **„Másik napot csinálok ma"** (while nothing runs, today is not done and no other day is on the card — also on a rest day) opens `Edzes/OtherDaySheet.swift` „Melyik napot csinálod ma?": BoopCore `otherDayChoices` (`Train/OtherDay.swift`) lists the block's days with an id and at least one exercise that are not today's weekday and not done this week — missed first, the most recent first („KEDD · KIMARADT"), then the later ones („KÉSŐBB"). A pick → `EdzesStore.pick(_:)` reads `todayWorkout(templateSessionId:)` (the server's cross-day read, `mezo-p7rp`) and keeps `pickedDay` for every later `load` (never written to the offline cache as today's plan; offline → „Most nem érem el a szervert, a másik nap tervét nem tudom letölteni."); the card turns **PÓTLÁS** with „keddi nap, ma pótolod · …" (`isAnotherDay`: the plan's `dayLabel` is not today's weekday — also true after a relaunch while that day runs), Indítás starts it through the usual briefing and player, **„Mégis a mai napot csinálom"** goes back (`pick(nil)`). `EdzesStore.loadWeek(queued:)` reads the Mon–Sun history (`weekDoneTemplates`: completed instances of the week by template day + queued Napló bookings + a finished session on the phone), so **A heted ticks the template day done, not the date** (a Tuesday done on Wednesday ticked Wednesday before), and a done card names the workout actually done today (`doneTodayTitle`) when it was another weekday's. No server change. Preview: `-previewOtherDay sheet|pick`; the preview block now carries `weeklyReviewMode` (it had stopped decoding, so the preview's Blokk tab and the week were empty). App-target tests (`EdzesStoreTests` additions) run on the Xcode Mac (`mezo-r36n9.150`).

> **2026-11-24 — Backdated capture, the Napló's catch-ups, the gym catch-up and drinks (`mezo-r36n9.159`–`.161`, decisions #103–#105; spec [`2026-11-24-boop-visszamenoleg-ital-design.md`](../superpowers/specs/2026-11-24-boop-visszamenoleg-ital-design.md), plan [`2026-11-24-boop-visszamenoleg-ital.md`](../superpowers/plans/2026-11-24-boop-visszamenoleg-ital.md), built on `feat/boop-visszamenoleg-ital`).** (1) **The „Mikor" row** — the kit's `NKWhenRow` (`BoopDesign/Napkelte/When.swift`, primitives only: the design kit has no BoopCore dependency) bound by the app's `Capture/WhenRow.swift` to BoopCore's `WhenChoice` and the pure rules in `BoopCore/When/When.swift` (`whenEarliest` = start of today − 6 days, `whenClamp`, `whenResolved`, `whenLabel` „ma / tegnap / nov. 22. · vasárnap" and the time form „most / tegnap · 13:11", `whenToast` „… rögzítve · tegnap", `whenSleepNote`) — on the Súly, Alvás, Sport and Napló quick sheets (payload dates from the chosen moment; the sleep's day is the chosen morning; a past morning shows the Health-keeps-its-times note) and a **Tegnap** chip on the composer's `MealTimeRow` (`MealComposerModel.setYesterday`). (2) **The Napló lists today and the previous six days always** (`NaploDays.weekEntries` → `NaploListEntry.day/.empty`); a day's sheet (`NaploDayDetail`) carries the **PÓTLÁS** block (`Naplo/NaploCatchUp.swift`: `NaploCatchUpModel` reads the ledger, the block's template day for the weekday via `TrainClient.blockPlan`/`todayWorkout(templateSessionId:)`, the date's Mon–Sun week of history via `history(from:to:)` plus the outbox's queued bookings (`gymDone`, `asPlannedBookings`), the phone's live session file (`EdzesStore.sessionFile`), the day's journal lines via `RitmusClient.journalLines(on:)` (`listJournalEntries`) merged with the ledger's pending ones, and that day's brief via `MorningStore.brief(for:)`; the pure `NaploCatchUps.compute` decides: today only the passed, missing check-in moments; a past day inside the week every missing moment, the close when none, the gym day when there is a template day not done in that week — neither completed on the server nor booked in the queue — and no workout open on the phone) and **A NAP SORAI**. The covers hang on the sheet itself (`fullScreenCover` for the check-in and the close, `sheet` for the Megvolt sheet); after a catch-up the sheet stays and re-reads its block. (3) **`CheckinFlow(env:catchUp:)`** fixes the day and the moment and stamps `capturedAt` at the moment's own time (`CheckInMoment.time(on:calendar:)`: 06:30 · 10:00 · 14:00 — the energy dot and the Health snapshot belong to that day); eyebrow `catchUpLabel` „PÓTLÁS · TEGNAP · DÉL", line „Ahogy akkor voltál."; **`EsteFlow(env:brief:date:)`** closes a past day with its own goal and brief at `esteCatchUpInstant` (21:00). (4) **Drinks (`mezo-r36n9.160`)** — `MealKind.drink` (`BoopCore/Etel/MealDraft.swift`; `MealCapture.kind`, decoding `.meal` for older queues; `FoodClient.slot(at:cal:kind:)` pins `drink`; `MealDraftSender` stamps it on the computed draft, so an offline drink stays a drink); `MealStart.Entrance.drink` opens the composer in drink mode (eyebrow „Ital · HH:mm", „Mit ittál?", MIKOR ITTAD, the **SZOKÁSOS ITALAID** chips from `usuals(slot: "drink")` filtered to drinks, the same photo/words/Recept · Kamra · Vonalkód doors, every draft saved with `slot = "drink"`); the Ital chip on the „+" sheet and „Ital rögzítése" in the Étel room's menu; `etelWindowItems` leaves drinks out of the windows, `etelDrinks`/`etelDrinkKcal` feed the **ITALOK** `NKBare` on Étel · Ma (cup glyph `cup-cream`, no ring), `etelStats` counts meals only, the Hét day sheet draws no ring for a drink; the orb's mean skips the nil score. (5) **The Megvolt sheet (`mezo-r36n9.161`, `Edzes/WorkoutAsPlanned.swift`)** — `WorkoutAsPlannedModel` loads `todayWorkout(templateSessionId:)`, `asPlannedRows` says „3 × 8 · 60 kg" / „3 × 15 · – kg · írd be" (`BoopCore/Train/AsPlanned.swift`), a tap opens a weight field (one override per exercise), MIKOR = the plan's session time else 18:00 (`asPlannedDefaultTime`), `book` enqueues `OutboxKind.workoutAsPlanned` (`WorkoutAsPlannedPayload`, group `workout|<id>`, stands alone) → `TrainClient.sendAsPlanned` → `POST /api/train/workouts/as-planned` with the item id as `clientRef`; a 409/400 is final and carries the server's own words, a 404 (the template day's block rotated or ended) is final in the owner's words. Preview flags: `-previewWhen tegnap`, `-previewOpen naploDay|drink|megvolt`, `-previewCatchup YES`, `-previewDrinks YES`. The app-target tests (`QuickSheetsWhenTests`, `NaploCatchUpModelTests`, `CheckinFlowTests`/`EsteFlowTests` additions, `MealComposerDrinkTests`, `EtelDrinkRowsTests`, `WorkoutAsPlannedModelTests`) run on the Xcode Mac (`mezo-r36n9.150`).

> **2026-11-21 — Levél final review.** Signing out (or switching account) cancels every pending `wall.*` notification and clears the notifier's stored state (`WallNotifier.signedOut`, called from `RootView`).

> **2026-11-21 — Boop Levél L1 + L2 (`mezo-r36n9.38` + `.39`), built on `feat/level-posta`.** The Levél area is real: the
> morning post (four groups, scored deals, a learned taste, the mirror-Gmail setup in Fiókok — replaced 2026-11-25 by Google sign-in) and the **first wall source
> from a life area** — and the wall's ring (`WallNotifier`) is built for the first time, for every `.expires` source. See
> **Levél** in §2 and [`mail.md`](mail.md); deploy and the phone install pending at the time of writing.
> **2026-11-21 — Boop B7 K3 Task 17 (`mezo-r36n9.17`, server only).** The synced `BoopAPI/openapi.yaml` gained the Átrendezés operations (`getCapacityWeek`, accept / decline / regenerate); the phone does not call them yet (the Kapacitás client is hand-written; Task 19 builds the page). See [`capacity.md`](capacity.md) §4.
> **2026-11-25 — Boop B7 K3 Task 20 (`mezo-r36n9.17`).** The Ma wall gains the `kapacitas` source (`WallSources.kapacitas`, hue `.pulzus`, `BoopCore/Kapacitas/KapacitasWall.swift`): while the current week has an open proposal, one `.improves` card `kapacitas-het` (rank 0.85, the spike's KapMaPreview copy — „A csütörtök *túl sok* lenne. Négy dolgot tennék át a héten.", sub the moves in brief, „Megnézem"); an open proposal about today while today's session (the brief's) is under three hours away replaces it with `.expires` `kapacitas-ma-<id>` (deadline = the session start; the wall's two-a-day cap applies). Offline-queued accepts are not counted. `MaWall` reads the week on appear (`.task` on its non-empty body) and on return to the foreground; a tap opens Átrendezés, presented by `NapView`'s page-level sheets (`\.openAtrendezes`, crumb „Ma"). The server's live loop may add a today-proposal meanwhile (see [`capacity.md`](capacity.md) §4). Screenshot `docs/superpowers/specs/assets/kapacitas/built/k3-ma-wall-440.png`.
> **2026-11-25 — Boop B7 K3 Task 20 (`mezo-r36n9.17`).** The Ma wall gains the `kapacitas` source (`WallSources.kapacitas`, hue `.pulzus`, `BoopCore/Kapacitas/KapacitasWall.swift`): while the current week has an open proposal, one `.improves` card `kapacitas-het-<hash of the open proposal ids>` (rank 0.85, the spike's KapMaPreview copy — „A csütörtök *túl sok* lenne. Négy dolgot tennék át a héten.", sub the moves in brief, „Megnézem" · „Most nem"; a new open proposal is a new id, so it comes back after he settled the old one); an open proposal about today while today's session (the brief's) is under three hours away replaces it with `.expires` `kapacitas-ma-<id>` (deadline = the session start; the wall's two-a-day cap applies). Offline-queued accepts are not counted. `MaWall` reads the week on appear (`.task` on its non-empty body) and on return to the foreground; „Most nem" settles the card for the day and opens nothing (the pressed label now reaches `MaWall.act`; `NKWallRows` shows a card's secondary as a quiet link — only `.improves`/`.happened` cards are rows, and none of the others has one); „Megnézem" opens Átrendezés, presented by `NapView`'s page-level sheets (`\.openAtrendezes`, crumb „Ma"). The server's live loop may add a today-proposal meanwhile (see [`capacity.md`](capacity.md) §4). Screenshot `docs/superpowers/specs/assets/kapacitas/built/k3-ma-wall-440.png`.
>
> **2026-11-25 — K3 Task 19 fix round 1.** *Ha mindet jóváhagyod* draws the server's `CapacityWeek.allEffects` (≥ 2 open proposals); *Megbeszélem Boop-pal* closes the page and opens the Boop place (`openPlace(.boop)`, the Pénz pattern); *Minden hatása* gains *Ha jóváhagyod, itt látod* (`kapacitasWhereYouSee`: fixed words per step kind naming the days from the step payload, never the kcal target). A replay refused with `CAPACITY_DAY_STARTED` / `TRAIN_DAY_WORKOUT_RUNNING` says the day started; a stale one runs the same refresh as an online stale accept. „vissza” on an accept the outbox is sending right now waits (disabled, one line). `kapacitasMonday(for:)` is always Gregorian in the given zone.
>
> **2026-11-25 — Boop B7 K3 Task 19 (`mezo-r36n9.17`).** The Átrendezés page (`Boop/Kapacitas/AtrendezesPage.swift`, hue `.pulzus`) and *Minden hatása* (`MindenHatasaPage.swift`) are built: `KapacitasClient` gained `week` / `regenerate` / `accept` / `decline` / `undo`; `KapacitasStore` holds the weeks by Monday (`ServerCache` key `kapacitas/week`, cached week shown with its age offline). An offline accept goes into the outbox as `OutboxKind.dayAdjustment` (`DayAdjustmentPayload {proposalId, clientRef}`, the item id = the clientRef, sent by `KapacitasOutboxSender`); a replay refused with 409 is dropped and the week refreshed. A 409 `CAPACITY_PROPOSAL_STALE` refreshes the week (regenerates when that day has no open card) with one quiet line. Entry points: the day page's *Mit tennél át?* (presented by `DaySheet`) and Évad's *A jövő heted* (`EvadSub.atrendezes`, only while the next week has open proposals). *Ha mindet jóváhagyod* is left out (no server figures) and *Ebből tanulok* waits for patterns (K4). Review: `-previewKapacitas YES -kapOpen atrendezes|hatas -kapState full|settled|empty|offline [-kapStale YES]`.
>
> **2026-11-21 — Boop B7 K3 Task 17 (`mezo-r36n9.17`, server only).** The synced `BoopAPI/openapi.yaml` gained the Átrendezés operations (`getCapacityWeek`, accept / decline / regenerate); the phone does not call them yet (the Kapacitás client is hand-written; Task 19 builds the page). Fix round 1: `upsertPlannedSkip` documents a 409 `TRAIN_SKIP_CAPACITY_OWNED` (a capacity skip cannot be re-reasoned from the skip sheet); the stale-card rule means a week read may return a proposal as `expired`. See [`capacity.md`](capacity.md) §4.

> **2026-11-21 — Boop B6 Évad S4 (`mezo-r36n9.16`).** The Évad page's **Hatás** tab is live: Boop's one open
> experiment proposal (*Indulhat* / *Most nem*), the running experiment (day X / L, *Ma megvolt*, overlaps, *Leállítom*),
> past experiments, *Új kísérlet*, and the result page (Előtte | Közben with day counts, the honest verdict, *Megtartom
> szokásnak* / *Újra kipróbálom*). Code `BoopCore/Evad/EvadExperiment{Wire,Store,Logic}.swift` (ServerCache
> `evad/experiments`), `Evad/{EvadEffectTab,EvadExperimentPage,EvadExperimentPreview}.swift`. The `evad` wall source adds
> the proposal (`.improves`, primary „Indulhat” starts it) and a fresh result (`.happened`) — see [`season.md`](season.md) §3.14.

> **2026-11-21 — Boop B6 Évad S3 (`mezo-r36n9.16`).** The Évad page's **Menü** and **Lista** tabs are live: next week's
> menu as a carousel of seven day cards (approve, swap a meal, another menu, „Kiválasztott receptek"), and the approved
> week's shopping list (shelves, „mihez kell", check-off, „Változott", staples on tap, plain-text share, past lists). The
> Ma wall's `evad` source adds the menu waiting for approval as an `.expires` card on the menu day — see **Évad** in §2
> and [`season.md`](season.md) §3.11–§3.13.

> **2026-11-21 — Évad: a gym + sport day is two sessions (`mezo-r36n9.131`).** Hogy megy counts training and sport
> apart („3 / 4 edzés megvolt", „1 / 2 sport megvolt"; an older server's total alone still shows as „edzés"), the food
> row, the *Mi mire hat* Edzés sentence, the new-season summary (`evadKcalSentence`) and *Ennyi változna* („Edzés +
> sport napon") show a gym + sport day's own kcal when the season has one, and `EvadAdherenceDay` decodes the server's
> `dayKind` + `sessions`; `evadDayKindLabel` names the four kinds (edzésnap · sportnap · edzés + sport nap ·
> pihenőnap). Server side: [`season.md`](season.md) §3.7.

> **2026-11-21 — reviewed after the Évad S2 review round (`mezo-r36n9.16`).** A reasoned skip excuses only the session (food and night still count), today's night is never judged, the season title is made inert before it reaches a prompt, the learned-expenditure wall card is keyed on the ISO week, and the Hét tab no longer waits on the day judgement — all described below.

> **2026-11-21 — Boop B6 Évad S2 (`mezo-r36n9.16`).** The Évad tab's **Hogy megy** and **Amit Boop észrevett** are now
> filled from the server (adherence + gated insights), the *Mi mire hat* Alvás → Étel link shows the server's number,
> the **Étel Hét tab reads the server's day judgement** (`GET /api/seasons/adherence`, its own rule kept as the offline
> fallback), and the Ma wall has an **`evad` source** (the learned-expenditure proposal, the season ending soon) — see
> **Évad** in §2. Backend: the season's `[Évad]` rules now reach the chat snapshot, the morning brief and the meal coach
> ([`season.md`](season.md) §3.7–§3.10).

> **2026-11-20 — Boop B6 Évad S1 (`mezo-r36n9.16`).** The spine's second place is **Évad** (was Terv; the tab key stays
> `terv`, the VoiceOver label is „Évad"): `Terv/TervView` is deleted and the Évad page (replaced by `EvadRoom` on 2026-11-28) takes its place — see **Évad** in §2.
> The old Terv frame's weight, today's-session and read-only Pénz cards are gone with it (the Pénz area itself is
> unchanged). Backend: [`season.md`](season.md).

> **2026-11-20 — Pénz cash account on first use (`mezo-r36n9.103`).** Production starts with no Pénz account (the old app's import is `mezo-r36n9.107`), so the cash sheet offers *Készpénz számla létrehozása* when no forint account exists: `PenzClient.createAccount(.cash)` → `POST /api/penz/accounts` `{name: "Készpénz", type: "cash", currency: "HUF", isDefault: true}`, then a forced reload shows the form. *Kiadás* stays active with no account (so the sheet that creates it can open), and the empty Pénz card carries the same *Készpénz számla létrehozása* button itself while no account exists (`PenzRoom.swift`), so the create step is never hidden behind *Kiadás*.

> **2026-11-20 — Boop Pénz L5 (`mezo-r36n9.103`).** `BoopAPI/openapi.yaml` re-synced with the savings-goal paths (server v3.16.0); the generator filter still excludes every Pénz operation — the area reads them through the hand-written `BoopCore/Penz/PenzClient` (see *The Pénz area* below).

> **2026-11-19 — Boop Pénz L4 (`mezo-r36n9.102`, no app change).** `ios/BoopKit/Sources/BoopAPI/openapi.yaml` was regenerated with the new Pénz paths (again after the review round added amount caps and two error codes); the openapi-generator filter does not include them, so no Swift client code changed. The Pénz area's screens are L5 (`mezo-r36n9.103`); the backend they will read is [`penz.md`](penz.md).

> **Owner-facing handbook (2026-11-12, `mezo-r36n9.29`; frozen 2026-12-18, `mezo-r36n9.504`):** the Hungarian
> handbook in [`docs/boop-handbook/`](../boop-handbook/README.md) and its one-way Notion mirror stopped being updated
> on the owner's decision; they describe the app as of 2026-12-18. This doc is the current description.

> **Re-planned 2026-11-11 (`mezo-r36n9.9`):** S4 is cancelled; Boop continues as a standalone app in slices
> **B0–B8** (repair → data foundation → new spine Ma · Terv · Napló · Boop → daily loop → food → training + Watch →
> the Plan → day capacity → one AI) — spec [`2026-11-11-boop-standalone-design.md`](../superpowers/specs/2026-11-11-boop-standalone-design.md),
> research [`boop-standalone/`](../superpowers/research/boop-standalone/13-synthesis.md). **B2 Gerinc (the new shell) shipped 2026-11-11** (`mezo-r36n9.12`, §2 "The spine"); **B3 Napi ritmus (the daily loop) shipped 2026-11-12** (`mezo-r36n9.13`, §2 "The daily loop"); **B4 Étel (food) shipped 2026-11-13** (`mezo-r36n9.14`, §2 "The Étel room"); **the home screen + the shared area-page kit shipped 2026-11-16** (`mezo-r36n9.47` / `.51` / `.37`, §2 "The home screen" and "The area-page kit"); **Ma became the living wall the same day** (`mezo-r36n9.45`, §2 "The living wall"); the older S1–S3 shell text below is superseded where it names the five-domain bar.

> One-line: the native SwiftUI iPhone app that replaces the web app once complete (epic `mezo-r36n9`).
> Design canon **Napkelte** since S2.5 (dark glass, painted sky, the orb rising as the sun — spec
> [`2026-11-10-boop-napkelte-design.md`](../superpowers/specs/2026-11-10-boop-napkelte-design.md); Lágy before), companion named **Boop**, same backend with a new account. Slice **S1** (the frame)
> is shipped: project, Lágy kit, sign-in / register with invite, onboarding (profile + first weight),
> the five-domain shell, a one-command weekly install. Slice **S2** (data) adds Apple Health (60-day
> backfill, then refresh on every open) and the calendar (since B7 K1: yesterday … today + 8 days, every event field) into new `wearable` endpoints;
> plan [`2026-11-09-boop-s2-adatok.md`](../superpowers/plans/2026-11-09-boop-s2-adatok.md). Spec:
> [`2026-11-09-boop-ios-v1-design.md`](../superpowers/specs/2026-11-09-boop-ios-v1-design.md) · plan:
> [`2026-11-09-boop-ios-v1.md`](../superpowers/plans/2026-11-09-boop-ios-v1.md) · approved look:
> [`boop-ios-spike`](../design_2.0/prototypes/boop-ios-spike/README.md) (`Aura*.swift`). Slice **S2.5** (the look) moved
> every shipped screen onto the Napkelte kit; plan [`2026-11-10-boop-napkelte-kit.md`](../superpowers/plans/2026-11-10-boop-napkelte-kit.md).
> Slice **S3** (reggel, shipped 2026-11-10) adds the real **Nap · Mai**: a new backend `boop` feature (the morning brief: five scores,
> an energy curve, Hungarian verdicts, today's day data) and the SwiftUI morning built on it; plan
> [`2026-11-10-boop-s3-reggel.md`](../superpowers/plans/2026-11-10-boop-s3-reggel.md).

## 1. Summary

Boop is built in four slices (spec §, plan "Slice map"): **S1 Alap**, **S2 Adatok** (Apple Health +
calendar ingestion), **S2.5 Napkelte** (the look) and **S3 Reggel** (the morning brief: five orbs, Boop's voice,
energy curve, paths) are this doc's base state; **B2 Gerinc** (2026-11-11) then replaced the five-domain shell with the
spine Ma · Terv · Napló · Boop + "+" (S4 is cancelled); **B3 Napi ritmus** (2026-11-12) then added the offline-first daily loop (check-in, goal, evening close, journal, Boop chat, reminders); **B4 Étel** (2026-11-13) then added the food room (Ma · Receptek · Kamra · Hét, offline-first meal capture, barcode, photos, sensitivities); and the **home screen + area-page kit** (2026-11-16) put a ring of eight area orbs in front of Ma and gave every area one frame to be built from, with **Ma itself becoming a living wall** of at most three cards; **B6 Évad S1** (2026-11-20) turned Terv into **Évad** — the season page with its live consequence preview; B5's remaining parts, B6 S2–S4, B7 and B8 follow. The web PWA keeps running until Boop covers it.


> **2026-12-14 (`mezo-r36n9.481`):** every user-visible „Évad/évad” string in the app (incl. the hidden Évad room, the Súly tab, the new-block flow, the menu sheet and the weekly review) now reads „Rutin”, with the Hungarian article fixed („a Rutin”); type, file and asset names (`Evad*`, `evad-ink`) are unchanged.

## 2. User-facing behavior

- **The app's name on the phone is Atlas (`mezo-r36n9.421.28`, 2026-12-23, #315):** `CFBundleDisplayName` of the app and
  the widget extension, every permission text (`project.pbxproj`, `Boop-Info.plist`), the widget gallery, the Live
  Activity lines, the expiry notification and every „Beállítások › Atlas” / „Appok › Atlas” path. Unchanged: target,
  scheme and bundle names (`Boop`, `io.mrkuhne.boop`), and the separate Rpg app.
- **The app icon and Atlas's mark (`mezo-r36n9.523`, 2026-12-23, #313):** the woven ring — five bands in the area colours
  (Ma teal, Étel honey, Napló blue, Edzés rose, Test violet), each one's round head lying on the next one's tail, open
  centre — with dark and tinted variants. Generated by `swift ios/tools/genatlasicon.swift` (`ios/README.md` §App icon).
  The same drawing is `PCAtlasMark`: beside ATLAS in the header, on Atlas's notes, in the chat and on the bottom bar's
  „Kérdezz Atlastól". No watchOS icon yet (`mezo-r36n9.35`).
- **The look (S2.5, Napkelte):** near-black ground that keeps the page's hue all the way down, a painted landscape
  backdrop per page, white type on glass cards, colour only in the sky and the orbs. Bottom bar = five icons, no
  labels. Sign-in/register, offline, onboarding (profile, first weight, "Szia, Boop vagyok"), Health + calendar
  connect and backfill, the four web-only tabs and Nap · Mai all use it. **Nap · Mai** without a brief still shows
  one state: not connected ("Összekötöm" opens the connect flow), syncing, learning (< 14 nights:
  a still "még tanulom" orb with "9 / 14 éjszaka", no score), no calendar, offline, ready. With a brief loaded the
  real Mai (below) stays through syncing / failed / offline / no-calendar (no flip back on every foreground sync).
  Bell / "+" / avatar, Beszélgetés and Rutin answer "hamarosan" until S4.

- **Emlékeztetők és ébresztők (step 1, `mezo-r36n9.172`, 2026-11-25; spec `docs/superpowers/specs/2026-11-25-boop-ebreszto-widget-design.md`, plan `docs/superpowers/plans/2026-11-25-boop-ebreszto-widget.md`).** The phone can now remind the owner of anything he chooses, ring a real alarm through silent mode, and signal the end of a rest on a locked phone. Built for the **free Apple team** (D7); widgets and the workout card are step 2. Owner decisions D1–D8 are in the spec §2 and `docs/boop-handbook/_dontesek.json`.
  - **Model (`BoopCore/Reminders/`).** `Reminder` (title, time, `ReminderRepeat` once/daily/weekdays, `ReminderStrength` alarm|notification, `ReminderLink` none|`supplement(daypart:)`). `ReminderPlanner` turns the list into a **rolling window**: alarms for the next **7 days**, dated notifications for the next **3 days**, capped at **24** notifications (`notificationCap`; the plan also says which reminders the cap `cut`, and whose ring *today* it cut — `cutToday`); with alarms not allowed an alarm reminder falls back to a notification inside the 3-day window; a pure function over an injected calendar. `ReminderStore` keeps one `reminders.json` per user (`RitmusEnvironment.userRoot(for:)`), plus `BoopReminderSettings` (the built-in reminders' on/off and lead times — bedtime's `bedtimeEnabled` is the single source of truth, default off) in the same `ReminderFile` — a change on the page re-arms at once: `RitmusTriggers` keys its refresh on the settings (`RitmusRefreshKey`) and Ma's bedtime refresh on `BedtimeRefreshKey` (target + on/off + lead), and a bedtime refresh asked for while one is running goes round once more instead of being dropped; `changes` ticks on every edit/reload, write failures are swallowed (memory stays authoritative). An unreadable `reminders.json` is never overwritten silently: its bytes are copied to `reminders.json.corrupt` first (`recoveredFromCorrupt`), and if that copy fails nothing is written over it.
  - **`ReminderHub` (`ios/Boop/Emlekeztetok/ReminderHub.swift`).** The one per-user owner of the live `store`, `scheduler` and `restEnd`, set by `RootView` when the user's folders exist (`ReminderHub.activate` in the `.ready` branch, before the shell). **Only `signedOut` deactivates** (cancels every alarm/notification of the old user and drops the instances); `loading` and `offline` keep everything armed — an offline session must not silence the owner's alarms. A user switch activates the new scheduler and hands the old clear to it as `startingAfter`, so the new refresh queues behind the old clear. A sign-out **retires** the old scheduler synchronously (`retire()`): a refresh queued later by anyone still holding it (an alarm press awaiting the supplement tick, a trigger task) arms nothing; only its clear runs. The notification's „10 perc múlva” and „Kész” act only on a reminder of the signed-in user's store (`ReminderActions.currentStore()`), so with nobody signed in, or another account's leftover notification, nothing rings again with the old title.
   - **`ReminderScheduler` (+ `AlarmScheduling.swift`).** Re-arming through a serialized task chain: `refresh(askPermission:)` clears this app's reminder notifications and re-adds the planned window (`boop.rem.<uuid>|<day>` notification ids; pending `boop.rem.snooze.` one-offs are kept, only sign-out clears them). Alarms go through AlarmKit (`SystemAlarmScheduler`, stateless); the AlarmKit id is a **SHA-256 of `boop.rem|<key>`** (AlarmKit wants a UUID and the key is `<uuid>|<day>`). Which ids are ours, with a fingerprint of what each was armed as (moment, title, button), is kept **per user** by the MainActor-isolated `AlarmIdBook` in `UserDefaults` (`boop.rem.alarms.<userKey>`; the old `boop.rem.alarmIds.<userKey>` list migrates once) — every change is one synchronous read-modify-write, so two schedulers never lose an id. A refresh **keeps an alarm that still stands as planned**, cancels only the ones that left the plan or changed (or that the system lost: they are armed again), and **never cancels an alarm that is ringing right now** (`alertingIds`) — a Health wake or an unrelated edit must not silence it; it is tidied away on the first refresh after he silenced it. Sign-out cancels every remembered alarm, every pending `boop.rem.` request and takes the delivered ones out of Notification Center. Each reminder reports an `ArmState`: `armed(until:)`, `fellBackToNotification`, `failed(String)`, `notificationsDenied` — the page draws it ("Ébresztő helyett értesítés", "Nem sikerült beállítani"); an AlarmKit limit failure marks the row failed without a notification fallback. A reminder whose ring today the cap cut is marked `failed("Ma már nem fér több értesítés")` (one left with nothing armed by the cap: „Most nem fér több értesítés”), and `todayOverflow` puts a warning line above the page's footer. The footer's „Előre beállítva” is honest per kind: `ArmHorizon` keeps the last armed alarm and the last armed notification separately, so with both it reads „az ébresztők dec. 2-ig, az értesítések nov. 28-ig” instead of one alarm stretching the date for every notification. **Permission flow:** the alarm prompt is asked only when an enabled alarm reminder exists, and `ReminderTriggers` (RootView) asks only when the reminder *list* changed — launch, foreground, background wake, ticks and built-in-settings edits never prompt (they refresh with `askPermission: false`).
  - **The alarm's buttons (`ReminderIntents.swift`).** `ReminderSilenceIntent` is AlarmKit's stop action: it logs only. `ReminderDoneIntent(key:)` is the secondary button, **„Kész" / „Bevettem"**, and is the **only alarm path that ticks** (D8: silencing never ticks — an accidental "taken" would spoil the later vitamin ↔ sleep/form comparison; no snooze on the alarm screen). Both are `LiveActivityIntent`s that run in the app process without opening it, with `isDiscoverable = false` (not offered in Shortcuts or Spotlight). **A `.custom` secondary button does not dismiss the alert** (on-phone probe 2026-11-26: the intent ran and recorded, the full-screen alarm kept ringing), so `ReminderDoneIntent` goes through `ReminderActions.alarmDone(key:alarms:done:)`: it first **stops the ringing alarm** (`AlarmScheduling.stop(id:)` → `AlarmManager.stop`, falling back to `cancel`; the id is `ReminderOccurrence.alarmId(forKey:)`, the same SHA-256 derivation the arming used), whatever the key, then ticks.
  - **Notifications.** Category **`boop.rem`** with two actions, **Kész** and **10 perc múlva**; `SystemReminderCenter.scheduleOnce` sets the category and `userInfo["key"]` for ids with the `boop.rem.` prefix. A snooze is a `boop.rem.snooze.<rid>` one-off whose **route query carries the originating key** (`boop://emlekeztetok?key=…`, `ReminderActions.snoozeRoute`/`key(inRoute:)`), so a snooze across midnight still ticks the original day; ticking cancels the pending snooze; a body tap strips the query before routing. `ReminderActions.toggleTick` is the one tick path for the page, the Ma fold and the intents (untick stays reminder-only).
  - **`HeadlessContext`.** When an intent or a notification action runs with no live environment (app killed), `HeadlessContext` builds the minimum — the user's reminder store, `supplements-taken.json` and an outbox that only writes `queue.json` — cached per (user, base) and invalidated by `ReminderHub.deactivate`. It also caches **one headless `ReminderScheduler`** per user, so back-to-back presses queue on one chain; when the UI comes up, `ReminderHub.activate` retires it (`HeadlessContext.handOver()`) and starts the live scheduler after its queued work. `HeadlessContext.activeScheduler()` (the live one, else the headless one over the re-read file) is what a **HealthKit background wake** refreshes — on a cold launch there is no scene and no hub, and those wakes are what keep the 3-day notification window topped up on a phone left alone. `ReminderActions.done(key:)` takes the live branch (and logs a capture failure) or the headless one.
  - **The supplement tick (D1).** `OutboxKind.supplementTick` (appended, in the same sender group as the food writes) carries a `SupplementTickPayload` (`day`, daypart group): a **one-way** offline write of "this supplement group was taken on this day", shared by the Étel room's supplement list and the alarm's „Bevettem". `SupplementTakenStore` (`supplements-taken.json` per user, 14-day prune, migrates the old `UserDefaults` flag once) is the phone-side "taken" state; `SupplementTickHub` (`Etel/EtelRoom.swift`) binds the user's store and capture to every `EtelStore`; an `EtelStore` without a hub (previews, tests) falls back to the direct `FoodClient` write. **An early tick (the room, before the alarm rings) cancels that day's ring.** A reminder's „Kész” / „Bevettem” files the intake on **the occurrence's day** (from its key, `SupplementPress`), not the press day: clearing yesterday's notification the next morning logs yesterday's intake at yesterday's ring time and ticks only yesterday's linked occurrence, so today's alarm still rings (D8: the data must say when it happened). The live path (`captureSupplementTick(daypart:at:day:)`) and the headless one (`HeadlessContext.Parts.tick(_:)`) do the same. Undo in the room unticks the linked reminder; undo has no server op beyond the protocol, so an unknown-undo says so.
  - **Screens.** The **Emlékeztetők** page and the edit sheet are `PEmlekeztetokPage` and `PReminderEditSheet` (2026-12-27 entry above, `mezo-r36n9.421.78`; the supplement-linked variant shows the daypart and fixes the title). The „+” panel's `CapturePick.reminder` opens the page, so it is reachable on a day with no reminder too; Ma's `PMaEmlekeztetokCard` shows when something rings today. The **„Emlékeztess” switch** of a supplement group sits in `SupplementEditSheet`, which has no door (Étel · többi, below); it creates or removes the linked alarm reminder (default 08:00 ÉBRESZTŐ), shows the arming line (`ReminderArmLine`) and saves its time once the wheel rests (`Debouncer`, 0.6 s). When a successfully loaded protocol no longer has a group, its linked reminder is deleted (`ReminderStore.removeLinked(keeping:)`, called by `EtelStore` after a protocol read) and the page says so once (`ReminderFile.notices`, cleared when the page closes); a failed read, offline or an empty group list never deletes anything. A tick of a linked reminder on the page also takes the supplement.
  - **Install expiry (`InstallExpiry.swift`, notification id `boop.expiry`).** A free-team install stops opening after seven days and its alarms stop with it; the date is read from `embedded.mobileprovision` (nil on a simulator or App Store build), and one notification „Holnap lejár a Boop telepítése" is queued for 10:00 the day before, re-queued on every launch/foreground.
  - **Rest end (`Edzes/RestEndSignal.swift`, notification id `boop.rest`; D5).** A serial task chain armed from `EdzesStore.update/endWorkout/attach` and the scene phase: **vibrate** (default) = a `boop.rest` notification at the exact `restEndsAt` (`ReminderCenter.scheduleAt`), **alarm** = an AlarmKit alarm with a fixed id (`scheduleRest`/`cancelRest`), deliberately outside the reminder family (not in `AlarmIdBook`, so the reminder scheduler never touches it); if AlarmKit refuses it falls back to the notification, and a denied alarm authorization stays on vibrate with a Hungarian note. The mode is per user in `UserDefaults` `boop.restEnd.<userKey>` (`RestEndMode`), chosen in `RestEndSheet` from the bell action „Pihenő vége" in the Edzés room header; `willPresent` suppresses `boop.rest` in the foreground. **A tap goes back to the workout** (`mezo-r36n9.233`): the notification carries `RestEndSignal.route` (`boop://workout`), the Live Activity the same as its `widgetURL` (`onOpenURL` in `BoopApp`); `RitmusRouter.openWorkout` opens the Edzés room unless one is already up (`workoutRoomAppeared/Disappeared`), and the room takes the ask (`resumeAsked`) once its saved session is read and neither a shell cover (`shellCovered`) nor a page of its own is open. The "+" and account sheets close at once; anything he may be typing in waits. With nothing running the ask is dropped. The AlarmKit alarm has no tap route. **The special set is always last** (`mezo-r36n9.232`): `SessionExercise.plan(at:)` is the one place that maps a set index to its plan — an added set is a plain one before the technique/`top_pause` set, a dropped one is plain too, and once started (`specialAt`) the special set keeps its index; never index `planned` directly. Review flags: `-previewColdTap workout`, `-previewWarmTap YES`, `-previewKeepWorkout YES`.
  - **Ids and the 64-notification budget.** iOS keeps at most **64** pending local notifications per app. The budget is spent as: the reminder window (≤24 dated + repeating built-ins), at most a few snoozes, `boop.expiry`, `boop.rest`, and the older check-in/close/bedtime requests; the planner's 24-cap is what keeps the total below 64. Alarms are not notifications and do not count.
  - **Not in step 1:** widgets (Következő, Mai nap, Napközbeni kérdés, Lock Screen line), the Lock Screen workout card / Dynamic Island, no iCloud sync of reminders, no location reminders.
- **Widgetek és edzéskártya (step 2, `mezo-r36n9.172`, 2026-11-27) — the workout Live Activity.** A new widget extension target **`BoopWidgets`** (`io.mrkuhne.boop.widgets`, synchronized group `ios/BoopWidgets`, Info merged from `ios/BoopWidgets-Info.plist`, compile condition `BOOP_WIDGETS`, links `BoopDesign`, embedded in the app; free team, no App Group). A shared synchronized group **`ios/BoopLive`** is compiled into both targets: `WorkoutActivityAttributes` (ref + day name; state = phase set/rest/technique/debrief, exercise, set i/n, done/total, target kg × reps, `restEndsAt`/`restTotal`, `canLogHere`) and three `LiveActivityIntent`s — **Kész** (`LogPlannedSetIntent`, logs the planned set), **+15 mp** (`AddRestIntent`), **Tovább** (`SkipRestIntent`) — whose `perform` is compiled out of the extension (`#if !BOOP_WIDGETS`) and runs `WorkoutLiveActions` in the app. `ios/Boop/Edzes/WorkoutActivityController.swift`: `WorkoutActivityState.state(_:now:)` builds the card from the `WorkoutSession`; one serial chain applies it over ActivityKit (one card per workout ref, others ended; stale date = rest end → „Lejárt a pihenő"); `WorkoutLiveActions` acts on the live `EdzesStore` when the room exists, else on the last signed-in user's `workout.json` (a killed app is launched in the background for the intent). `EdzesStore.update`/`signalRestEnd` sync the card; `RootView` ends it on sign-out, user switch, or a missing workout file. `NSSupportsLiveActivities` is in `Boop-Info.plist`. **Card size:** the Lock Screen gives a Live Activity at most ~160 pt — the first cut (padding 16, serif 22, countdown 34, 46 pt pills) clipped the header and the buttons; sizes in `WorkoutLiveActivity.swift` are budgeted to fit. Simulator review: `-previewLiveActivity rest -preview shell`, then lock (README flag table). Tests: `BoopTests/WorkoutLiveActivityTests`.
- **Widgetek a kezdő- és a zárolt képernyőn (step 2, `mezo-r36n9.172`, 2026-11-27).** Three widgets in `ios/BoopWidgets/DayWidgets.swift`: **Következő** (`systemSmall`: the next open thing — plan row or unticked reminder — big clock, serif title, „még 1 ó 20 p”, sky of its hue), **Mai nap** (`systemMedium`: the next three plan rows left, today's reminders right with tick circles — open ones first, then done ones, three at most) and **Atlas · Következő** (`accessoryRectangular` + `accessoryInline` on the Lock Screen). **Free-team probe (on the owner's phone, 2026-11-27):** the free Apple team **refuses App Groups** (the provisioning profiles carry an empty group list), but a **shared Keychain access group `$(AppIdentifierPrefix)io.mrkuhne.boop.shared` works** — so the transport is a Keychain item, not an App Group file (spec §7.1 fallback). New package target **`BoopShared`** (pure, linked by the app, the extension and BoopCore's builder): `WidgetSnapshot` (writtenAt, owner, day, hasPlan, items with short title + hue, today's and tomorrow's reminder occurrences), `WidgetDay` (state normal / stale / empty, `upcoming`, `next` — an unticked reminder stays next for an hour past its time —, `tomorrowFirst`, the timeline: now, every time ahead today, an hour after each reminder, a ten-minute grid, midnight) and `SharedKeychain` / `WidgetSnapshotStore`. BoopCore `WidgetSnapshotBuilder` turns `DayPlan.rows(brief)` + the reminder file into a snapshot. The app's `WidgetSnapshotWriter` (`ios/Boop/Emlekeztetok`) writes it when the brief arrives, on `store.changes` and on scene phase (RootView `WidgetTriggers`), rebuilds only the reminders after every `ReminderActions.done` / untick (the plan rows last written are kept when they are today's and the same owner's), skips a write that changes nothing a widget shows, and **clears it on sign-out** (`ReminderHub.deactivate`). The owner field means another account's plan is never shown. **Ticks:** `WidgetReminderTickIntent` (`ios/BoopLive`, a `LiveActivityIntent`, `perform` compiled out of the extension) runs `ReminderActions.widgetTick` in the app process — an open occurrence goes through the alarm's „Kész” / „Bevettem” path (supplement intake included), a ticked one opens again — so no tick queue is needed. **Stale:** snapshot not today's (or no plan) → reminders only + „Nyisd meg a Boopot a mai tervhez”; **empty:** „Mára nincs több teendő” + tomorrow's first reminder. The Napközbeni kérdés widget of the spec is **deferred** to its own ticket (pain and craving questions do not fit a number grid, and the multi-step save needs a headless check-in path). Simulator review: `-preview shell -previewMaReminders YES` writes a snapshot from the sample reminders; add the widgets from the Home Screen editor (the Simulator's Lock Screen editor does not open, so the accessory line is checked on the phone). Simulator trap: the Mai nap clock column must size to its text (`fixedSize`) — a fixed 46 pt width truncated „17:…” and wrapped „21:3 / 0”. Tests: `BoopSharedTests/WidgetDayTests`, `BoopCoreTests/WidgetSnapshotBuilderTests`.

- **Nap · Mai (S3, `MaiView`)** — Boop's morning, built from the server's brief:
  - **Hero:** title row, tabs (a dot on "A napom" 05–12 h), a row of **five mini orbs** — Forma (the old "készenlét"),
    Alvás, Mozgás, Fuel, Pulzus — and one big rising orb for the selected one (score or `display`: "7ó 12p", "3 240",
    Pulzus shows bpm), name in caps, serif headline, one–two sentences in Boop's voice. A missing or learning
    score reads "–" with "még tanulom", never 0. Tapping a mini orb re-colours the whole page (sky, ground, lights);
    the selected orb is the **lens**: the white pill under the text morphs to that orb's action (Forma: check-in,
    Alvás: bedtime reminder, Mozgás: today's workout / run / walk menu, Fuel: photo + quick chips, Pulzus: one-minute
    breathing with haptics) and a small voice circle. S4 actions toast "<név> · hamarosan". When Forma's current
    check-in is already done the pill is "Boop elmondja".
  - **Boop voice:** `Boop elmondja` reads the brief aloud in Hungarian (best hu-HU voice, plays with the silent
    switch on and ducks other audio) and types it word by word; the voice circle (long press) mutes, un-mutes and
    replays ("Mondd újra"); reduced motion = the text appears at once and the orbs stay still, but Boop still speaks
    (unless muted) — reduced motion is about movement, not sound.
  - **Below the hero, per orb:** tiles (Forma, Alvás: mély, elalvás; Mozgás: steps, active kcal vs 500; Fuel: kcal,
    macros, víz "–"; Pulzus: resting HR, today min·átl·max), a short **path** of stations ("most" first, then what
    belongs to that orb: check-ins, szándék, hypnogram + bedtime, dip walk + session strip, meals, breath before the
    densest meeting block, the meeting ribbon) and, on Forma, the **Boop mondja** card whose coloured phrases open the
    sleep / pulse / day sheets. Tiles without data are dropped, not shown as 0 (no wearable day → no Mozgás tiles; a night
    logged without bedtime/wakeup keeps its length tile, the times show "–", and the path skips its night stations).
  - **Boop észrevette:** up to three observation cards (the companion's proposed patterns); swipe right = Igaz
    (`decidePattern` confirm), left = Nem rólam szól (reject), with a thank-you toast after the last.
  - **Move today's session:** the session strip shows a conflict hint when the last meeting ends too close to the
    start; "Áttolom 18:30-ra" moves the session, the conflict card disappears, a toast + an inline "Vissza 17:30-ra"
    pill undo it (`PUT`/`DELETE session-time`). Nothing in the training plan itself changes.
  - **Sheets** (medium + large): Az éjszakád (tiles, hypnogram with legend, deep sleep ×7), A pulzusod (weekly resting
    HR bars, today min·átl·max; no per-night line, no HRV), A napod (energy curve with a press-and-drag **magnifier**:
    time · energy % · what is on, soft haptic per hour, busy ribbon with the training slot, hour anchors, the
    conflict card with Áttolom / Marad így).
  - **A napom** tab: the strict chronological full day as one path; meetings are a single "Megbeszélések · n esemény"
    station.
  - **Evening** (local hour ≥ 18): the whole Nap page takes the dusk (Pulzus) sky, Forma's pill is "Esti check-in"
    (hamarosan), Alvás's is "Esti levezetés", evening breath and fuel stations replace the morning ones.
    **Kímélő mód** (the brief's `recovery`): a calm grey-blue sky, a banner "Kímélő mód · N. nap · ok" with "Kilépek"
    (hamarosan), no session, walk / water / early-bed stations. Kímélő wins over evening; one sky per mode for the
    whole page (orb taps then re-colour only orbs and lights).
  - **Bedtime reminder:** the Alvás pill (and the bedtime card's "Emlékeztess") asks notification permission on the
    first tap, then a nightly local notification at **bedtime target − 30 min** ("Emlékeztetlek HH:mm-kor"); tap
    again to cancel; a changed target moves it; denied permission stays off with a gentle line pointing at Beállítások.
  - **Place switch (HISTORICAL — removed 2026-11-28 with the barless home):** the places share **one painted landscape** (`NKBackdropPanorama`, three
    screens wide, no seams): switching pans left/right by bar order with the sky cross-fading (0.95 s), a sliding
    nav pill and a sequenced content fade (owner OK 2026-11-10).

- **The spine (B2 Gerinc, 2026-11-11, `mezo-r36n9.12`) — HISTORICAL, replaced 2026-11-28 by the barless home (see the top note and §9):** one home, four places. `ShellView` hosts a glass bar
  (`NKSpineBar`) **Ma · Terv · Napló · Boop** (the second place is **Évad** since B6 S1, 2026-11-20) with icons only (names are accessibility labels; Boop's icon is a small
  `StillOrb`) and the **"+"** as its own glass circle beside it. The shipped backdrop motion is kept: switching places slides the
  painted landscape (`NKBackdropPanorama`) toward the tapped place while the two skies blend (reduced motion = cross-fade),
  and a mini-orb tap still cross-fades the page sky. While a room is open the bar slides away.
  - **Ma** (`Nap/NapView` → `MaiView`) is **one scroll**: the S3 hero (orb, verdict, five mini orbs, lens strip) plus a
    **phase strip** Reggel · Napközben · Este that scrolls to its section; the Reggel plan card collapses once accepted (Napközben stays open). The phase follows the clock
    (`BoopCore/Morning/DayPhase`): Reggel 04:00–10:00, Napközben 10:00–18:00, Este 18:00–04:00 (wakes at 04:00, 10:00, 18:00).
    - **Reggel:** the plan card (`DayPlan`: the day's rows from the brief) with **"Elfogadom a napot"**, stored per day, and **Boop mondja**
      (tappable phrases, the meetings phrase opens the detail sheet).
    - **Napközben:** the whole day as one quiet path in clock order; proposals hang inline at **MOST** (never a pinned queue).
    - **Este:** the close-out frame; the close is live since B3 (see **The daily loop**).
  - **Proposals** (`BoopCore/Morning/Proposals`, `Boop/Nap/ProposalDesk`, kit `NKProposalCard`): B2's one live source is the brief's
    meeting conflict, which becomes a **move-session** proposal. **Elfogadom** = `moveSession` with an undo toast (the "Vissza ..." button lives on
    the Mozgás room's session card; the settled proposal row just says "Elfogadtad"); **Most nem** hides it for that day only (dismissed keys under `dismissedProposals` in UserDefaults); **miért?** opens a
    page-level sheet with the facts plus only the expert lines the brief carries — Közérzet / Szkeptikus lines arrive with B8. Cap **3 per day**.
    Nothing changes without the tap. Ma and the rooms share one desk, so accepting in a room shows on Ma.
  - **Rooms** (`Nap/MaDrill`, kit `NKDrillPage`): a tap on an orb (lens strip row, the big orb, a timeline station) pushes the orb's room
    (Forma, Alvás, Mozgás, Fuel, Pulzus) in a `NavigationStack` inside Ma. Four sections: **1 A szint** (number, caption, Alvás hypnogram,
    the orb's tiles, detail-sheet row), **2** the week (deep-sleep / resting-HR bars, Forma's energy line, else an honest "hamarosan" line),
    **3 A napok mögötte** (the days behind the week, today on top), **4 Mit tehetsz** (the orb's proposal plus the S3 orb path cards re-homed). A kept conflict ("Marad így") hides the proposal too, for the rest of the day.
    `NKDrillPage` takes an optional inner tab row (B4's Étel room uses it, as `NKCapsuleTabs`; B5 Edzés will too). Swipe-back via `Nap/RoomSwipeBack.swift`, scoped to the room: it stands in as the pop gesture's delegate only while a room is on screen and restores the original on exit.
  - **Étel · Receptek tab (B4 Task 12)** (`Etel/{EtelReceptek,RecipeDetail,RecipeImport,RecipeReviewBody,RecipeWorkshop,CookedCapture}.swift`): the new-recipe rows („Ezt főztem" first since `mezo-r36n9.63`, link/text, photo, Receptműhely) and the library, **one recipe per row** (owner, 2026-11-13: a 44 pt thumbnail, the full name with its sensitivity badge beside it, kcal / protein / servings in full underneath — never a card grid). Every route ends in the same review (`RecipeReview`, pure, tested): a doubtful row (server `needsReview` or confidence ≤ 0.6) must be confirmed or taken out before the save is enabled, an unmatched row blocks nothing but is visibly left out of the saved recipe (the server cannot save a line with no food, and it does not enforce that a doubtful row was looked at — the review is the enforcement). The review shows the owner's allergen hits per row and in a summary before the save (rows with no allergen data say "nincs adat"), and when two or more rows and a quarter of them would be left out it says so plainly and makes him confirm. A reviewed recipe goes through `FoodClient.createRecipe`; the workshop's estimate lines are left out the same way. The recipe's page (`RecipeDetailPage`, a full-screen cover since `mezo-r36n9.226`) shows the owner's own photo in its head (add/replace/delete via `/api/recipe/{id}/image`; `NKThumb`'s glyph stays the fallback), ingredients, steps, the template score, the log history and a one-tap *Megeszem 1 adagot* (a recipe `DraftItem`, idempotent per tap session). An absent allergen key reads "nincs adat", never "mentes".
  - **Étel · Kamra and Hét tabs + Szokásos (B4 Task 13)** (`Etel/{EtelKamra,PantryItemDetail,PantryAdd,EtelHet}.swift`): *Kamra* = four add routes (vonalkód via the existing scanner, link via `scrapePantryItem`, címkefotó via `photoExtractPantryItem`, kézzel) that all end in ONE confirm (`PantryConfirm`, editable per-100 g facts; a macro left empty stays unknown, a doubtful reading holds the save until "Átnéztem"; saved by `importPantryItem`, or `createPantryItem` for typed foods), the shelf with search + category chips + the catalog behind the search (`addPantryItemFromCatalog`), and an item sheet (per-100 g facts, NOVA, sensitivity lines where a missing key reads "nincs adat", provenance; *Megeszem* reuses the Task 11 serving confirmation, in grams). `IngredientResponse` gained `allergens` + `barcode` (additive) so shelf rows can be read against the owner's rules. No prices, stock or expiry. *Hét* = `getFuelWeek` ending today: kcal and protein bars against the target waterline (`WeekBars` gained `lineLabel`/`marked`), day rows (training room, skipped kcal, kímélő = marked and not judged, excluded from averages, today never joins them), per-day scores from each day's own meals, week totals, tap a day for its numbers and meals. *Szokásos* = the composer's fifth entrance over the new `GET /api/fuel/usuals` (the existing `UsualMealRanker`; each row also carries the latest occurrence's own lines, `mealId` and summed `kcal`, so a choice opens that meal as it was eaten with no model call — and a row whose lines cannot be read falls back to the name through the ordinary draft, with a visible line saying it was re-estimated, not copied). A failed day read on *Hét* is said ("a pontszám most nem jött meg"), never a silent gap in the score average.
  - **Étel · settings, skipping, kímélő mode, supplement list (B4 Task 14)** (`Etel/{SensitivitySettings,DietSettings,RhythmSettings,SkipSheet,SupplementGroups,EtelSettingsKit}.swift`; the settings block is Kamra section 3 "BEÁLLÍTÁSOK" (`EtelSettingsList`), "Kihagyom" sits on an open Ma window, "A lista szerkesztése" under the supplement groups). *Amit kerülök* = `GET/PUT /api/sensitivity`: the EU-14 chips each at allergia / intolerancia / kerülöm, free-text words (lowercased like the server keeps them), and the NOVA rule as a switch with a 1–4 threshold — where the owner records lactose intolerance (key `milk`) and "nothing above level 2"; rules that could not be read are never shown as an empty editable list (a save would overwrite the real profile), and a key that is not set reads "nincs megadva", never "free of". *Étrend-beállítások* = preset or custom split (a custom split must sum to 100,0 %), protein tier, water, fibre, with the live preview over `POST /api/diet/settings/preview` (debounced; a preview of an older draft is dimmed, never shown as current; a failed preview does not block saving); saving re-evaluates the active goal server-side. *Napi ritmus* = `fuel_settings` (3–6 occasions, default 5 = "3 étkezés + 2 nasi", owner decision 21, and the caffeine cut-off). *Kihagyom* = the web chips (Nem vagyok éhes / Nincs időm / Gyomorrontás / Beteg vagyok / Úton vagyok / Egyéb + free text) → `PUT /api/train/skips` kind MEAL, `sessionKey` `<slot>#<n>`, `plannedKcal` from the window's budget, so the kcal leave the day. *Kímélő mód* = `PUT/DELETE /api/train/recovery` (ILLNESS / STOMACH → the day has no kcal target and is not judged): on from the skip sheet or the settings list, off in one tap (a period started today is discarded, an older one ends with the BETTER check-in); an open period of another kind (e.g. injury) is never overwritten by a tap, and a GUIDANCE day offers no Kihagyom. *Kiegészítők szerkesztése* (owner decision 18) = new supplements through `createPantryItem` (kind supplement) + `POST /api/fuel/protocol/items`, re-dose through `PATCH`, remove through `DELETE`; the one-tap group tick reads the protocol fresh, so it ticks only what is left. The daypart groups now use the server's real keys (`wake|breakfast|pre_workout|lunch|post_workout|dinner|evening|bedtime`) in day order with Hungarian names (the older coarse keys still read).
  - **"+" capture sheet** (`Capture/CaptureSheet`): the food chips are real since B4 (Fotó · Szöveg · Vonalkód · Recept · Kamra — and **Ital** since 2026-11-24, `mezo-r36n9.160` — open the meal composer at the matching entrance, `CapturePick.mealStart` → `Entrance.openingStage`). **Since 2026-11-24 (`mezo-r36n9.154`, decision #98) it is the whole web quick log:** a three-column grid of nine doors — Víz · Kiegészítők · Edzés indítása · Sport · Súly · Check-in · Napló · Alvás · Kiadás (`CaptureSheet.doors`, every one real; `CapturePick.quick(QuickLog)` / `.area(.mozgas)` / `.cover(.checkin)` / `.penzExpense`). The quick log's own sheets live in `Capture/QuickSheets.swift`: **Víz** (five amounts, `FoodClient.water` straight to the server like the room), **Kiegészítők** (its own `EtelStore` light-loaded, the room's `toggle(group)`), **Sport** (since S6, `mezo-r36n9.206`: the Sport room's own `SportLogSheet` with Watch pre-fill and the „Mikor" row, presented by `ShellView` → `OutboxKind.sportSession`), **Súly** (`NKScale` 0,1 kg from the last typed weight → new `OutboxKind.weightLog` → `logWeight`), **Alvás** (two time pickers, `sleepDurationHours`, quality → new `OutboxKind.sleepLog` → `logSleep`, added to the generator filter; since 2026-12-10, `mezo-r36n9.334`, its delivery bumps `RitmusEnvironment.sleepTick` and `MorningTriggers` re-loads the brief on it — a manual night is not in Health, so Ma/Test showed „Nincs éjszaka" until the next foreground), **Napló** (a line at any hour → `OutboxKind.journal` + a pending `LedgerJournal` on the day). "Edzés indítása" asks `RitmusRouter.openRoom(.mozgas)`: the shell lands on Ma and `KezdolapView` opens the Edzés room from the ring. Each sheet hangs on the shell (`ShellView.quick`), opens after the "+" sheet has gone, and closes with its toast. The home screen carries its own **Rögzítés** button (under Boop's line, right, above the bar; `\.openCapture`) to the same sheet. **Since 2026-11-24 (`mezo-r36n9.157`, decision #100) that capsule was replaced by five quick doors (themselves removed 2026-11-28, decision #133 — the floating "+" and the full sheet are the only entrance now):** under Boop's line sat **five glass quick doors** — Étkezés · Víz · Súly · Check-in · Napló (`KezdolapView.doors`, 46 pt circles with the door's glyph and a 10 pt mono caps name, evenly spread) — each opening its sheet **at once** through the `\.openPick` environment the shell provides (`ShellView.handle(_:afterSheet:)` is the one switch both the "+" sheet and the doors go through; from a door there is no sheet to wait for). The bar's "+" keeps the full nine-door sheet.
  - **Every sheet closes with a tap (`mezo-r36n9.156`, decision #99).** `NKSheetFrame` carries a glass close circle top-right (`NKCloseButton`: a drawn hairline cross — no SF Symbol — 36 pt to the eye, 44 pt to the finger, environment `dismiss`, a11y „Bezárom"; `closable: false` opts a frame out). The drag stays. The second half of the owner's report („lehúzom és frissül") was the Étel room's `.refreshable` sitting **outside** its six `.sheet`s: the refresh action flows through the environment into every scrolling sheet below, so a pull at a sheet's top reloaded the room instead of dismissing — it now wraps the page alone (§9).
  - **The Súly room (`mezo-r36n9.158`, decisions #101–#102; spec [`2026-11-24-boop-suly-orb-gyorsajtok-design.md`](../superpowers/specs/2026-11-24-boop-suly-orb-gyorsajtok-design.md), plan [`2026-11-24-boop-suly-orb-gyorsajtok.md`](../superpowers/plans/2026-11-24-boop-suly-orb-gyorsajtok.md), spike shots `docs/superpowers/specs/assets/suly-orb-gyorsajtok/`).** The ring is **nine**: `Area.suly` between Energia and Forma in the new gold `Hue.suly` world (sky `3A2606 · C9901E · FFE9A8`); the orbs shrink with the ring's side (56 / 52 under 400 pt / 46 under 360 pt) so no name touches its neighbour. The orb's number is **`sulyPaceScore`** (`BoopCore/Suly/SulyLogic.swift`): the trend's `last4wRateKgPerWeek` ÷ the season's planned `weight.kgPerWeek` — 100 at the planned pace, 50 at half, 0 standing still or the wrong way, faster costs half; maintain = distance from the band (80–100 inside); nil → „–" without a season, a trend, or with `dataSufficiency == none`. **`SulyStore`** (`BoopCore/Suly/SulyStore.swift`) reads five things as `Task {}` handles — the season overview (`EvadClient.overview`, 404 = no season, still an answer), the trend and the weigh-ins (`SulyClient` over `RawJSONClient`: `GET /api/biometrics/weight/trend`, `GET /api/biometrics/weight`), the profile's height (`GET /api/biometrics/profile`, a failure only costs the BMI) and 90 days of `bodyFatPct` / `leanBodyMass` samples from the app's `HealthReader` — into one `SulySnapshot` cached as one (`ServerCache` "suly/snapshot", 14 d; offline shows it with its age). `SulyRoom` (`Suly/SulyRoom.swift`, tabs in `SulyTabs.swift`, faces in `SulyFaces.swift`) is `NKAreaPage(hue: .suly)` with **Ma** (the highlight: today's weigh-in and the trend; stats most (trend) · a cél · heti ütem „terv x"; „A súlyod" = the season's series + projection with the target line, else the trend's last eight weeks — `sulyCurve`; eddig lement · van még hátra · hetek; „A hét mérései" — `sulyThisWeek`; „A cél" row → Évad; the rule as an info sheet), **Test** (testzsír · izomtömeg · BMI — `sulyLatest` ≤ 30 d, `sulyBmi`; 90-day `NKCurve`s; its own drawn **`body-cream`** tab glyph, owner: „a test kapjon saját új ikont") and **Napló** (`sulyWeeks`: EZ A HÉT · MÚLT HÉT · „NOV. 9–15.", the week's average, 12 weeks). The head's words come from the season's `status` (`sulyHead`: on_course · slower · faster · in_band · out_of_band · no_data · no season → „Nincs évad", pointing at the Évad). `RitmusEnvironment.weightTick` (bumped by `captureWeight` and when a `.weightLog` item lands) re-reads the orb and the room. Route: `-previewHome suly`, `-sulyTab Test|Napló`, `-sulyState …` (`Suly/SulyPreview.swift`). Absorbs the phone half of `mezo-r36n9.28` (Testösszetétel).
  - **Account sheet** (`Shell/AccountSheet`, opened from the avatar on Ma's title row, accessibility label "Fiók"): the account card with the confirmed sign-out
    (the old Én account section, `EnAccountSection`).
  - **Placeholders:** Terv (`Terv/TervView`) was an honest frame until B6 — replaced by the Évad page on 2026-11-20 (see **Évad** below); Napló and the Boop tab became real in B3 (see **The daily loop**).
  - **Presentations stay at page level** (§9): the detail sheet and miért? hang outside the room stack, so they reach Ma and every room.
  - **DEBUG flags:** `-previewHome`, `-previewOpen`, `-previewPhase`, `-previewDrill`, `-previewWhy` — see `ios/README.md`.
  - **Known gaps:** between 00:00 and 04:00 Este still shows on the *day* sky (`isEvening` is hour ≥ 18).
  - **Hypnogram once** (owner, 2026-11-12): the Alvás room draws the night's stages only in section 1
    (`roomShowsHypnogram`); the path's night card appears only when the night has no stages, to say so.

- **The daily loop (B3 Napi ritmus, 2026-11-12, `mezo-r36n9.13`; spec [`2026-11-11-boop-b3-napi-ritmus-design.md`](../superpowers/specs/2026-11-11-boop-b3-napi-ritmus-design.md), plan [`2026-11-11-boop-b3-napi-ritmus.md`](../superpowers/plans/2026-11-11-boop-b3-napi-ritmus.md)).** The owner's reflection loop died in October because there was no internet while travelling, so **everything works offline first**: a capture is saved on the phone, shows at once, and syncs by itself later; only Boop's own sentences and answers wait for the network, with one quiet line. Four moments a day: **reggel, délben, délután** (check-ins) and **este** (the evening close, which *is* the evening check-in).
  - **Check-in** (`Ritmus/CheckinFlow`, `CheckinView`, `CheckinDone`; five core items every time + ONE question of the day from the plan engine, "Most csak ennyi" after the first answer): each item is answered by **swiping the orb up/down** (soft haptic per step, starting at the last answer of the day, so "unchanged" is one tap), then *Tovább*. The slot (reggel / délben / délután) is decided at the moment of saving. Saving freezes the **watch snapshot** (heart rate, HRV against the 14-day usual, steps, sleep) and the payoff is **a dot on the day's energy curve** next to Boop's dashed prediction, tappable for the answers and the snapshot (`EnergyCurveCard`, `CheckInDetail`); the dots also show in Ma · Napközben. After a check-in Boop adds one line (cheap tier, online only) and the owner may add a spoken or typed note.
  - **Goal of the day** (Ma · Reggel, `Nap/MaRitmus`): "Mi ma a legfontosabb?" — typed, spoken, or one tap on a suggestion (calendar-derived and earlier overdue goals, `GoalSuggestions`), one personal goal per day; Boop's own plan goals (the day's session, ...) tick **automatically from the data** (`DayPlan.goals` met → the brief's `planGoals`). A missed goal is never marked.
  - **Esti levezetés** (`Ritmus/EsteFlow`, `EsteView`): a one-minute close — the day's rating (1–5 orbs), the evening energy, *sikerült / részben / nem* for the goal, then **Mesélj**: the journal by voice (on-device Hungarian recognition when available; otherwise the recording waits in the outbox and the server transcribes it later) **or typed**. *Lezárom a napot* writes the day, then Boop answers with one sentence. A close opened before 04:00 belongs to the previous day. Re-closing a day replaces the earlier close.
  - **Boop tab** (`BoopChat/BoopTabView`, `BoopCore/Ritmus/ChatStore`) **knows today**: a "Boop látja · most" chip strip (the exact facts the model is given) and up to three ready questions ("miért vagyok fáradtabb, mint tegnap?"), then a plain chat; today's conversation is created on the first question (channel `boop`, titled with the date). Offline a question waits as a queued bubble; a refused one shows *Újra*.
  - **Napló → Nap › Napok** (`Naplo/NapokTab`, since 2026-11-28; was `NaploView`, `BoopCore/Ritmus/NaploDays`): the last **14 days** — today and the previous six always (an empty day is a row, 2026-11-24), the older ones with content — energy line with the check-in dots, the goal and its outcome, the day's close (`Ritmus/ClosedDayCard`), the journal text — a day opens in a sheet (with its PÓTLÁS block and A NAP SORAI since `mezo-r36n9.159`); a day closed on the web shows too (no rating when the web evening had none).
  - **Reminders** (`Ritmus/RitmusReminders`): local notifications at 07:30 / 12:30 / 16:00 for each moment not done yet and the close at bedtime target − 75 min (21:30 without a target), on a rolling 7-day horizon of one-shots re-planned on every save, foreground and background wake; no badge, no guilt copy. **A tap opens the flow** (`RitmusRouter` → the check-in / close cover), also from a cold launch.
  - **Offline, retry, refused:** a pending write shows a small waiting glyph; a write the server will never take (a 4xx) stays on the phone as a quiet **"nem sikerült elküldeni · Újra"** row (`Ritmus/RefusedRow`) — nothing is ever dropped. The check-in dot, the goal, the close and the journal line each have such a row.
  - **DEBUG flags:** `-previewOpen checkin|checkinDone|este|esteDone|naploDay|chatAnswer|chatAsk|chatQueued`, `-previewOffline`, `-previewNotify`, `-previewColdTap`, `-previewRefuse` — see `ios/README.md`.
  - **Gated on the paid Apple team:** the home-screen **widget** and **answering a check-in from the notification** (design only; local notifications need no paid team) — and the real-device checks (cold-launch tap, background wake); see §9.

- **The home screen (shipped 2026-11-16, `mezo-r36n9.47`; the navigation map `mezo-r36n9.51`; spec
  [`2026-11-13-boop-kezdolap-design.md`](../superpowers/specs/2026-11-13-boop-kezdolap-design.md), decisions #32–#33).**
  Opening the app now shows **the ring**, not Ma: "boop" at the top, the **eight life areas** as living orbs on a
  circle (Nap · Alvás · Étel · Edzés · Energia · Forma · Pénz · Levél, clockwise from the top), **Boop's own pale orb in
  the middle** with his line for the day under the ring, over a photographed misty ridge (`NKPhoto.hegy`) in the
  cool blue world with three bands of drifting fog (`DriftingFog`). An orb opens its area; the middle opens today's
  Nap page, which was **not replaced — it moved one level in**. (At the time Pénz and Levél were not built and sat
  faint; both are live since L5 / 2026-11-21 — Pénz as a *live* ring orb only since 2026-11-24, `mezo-r36n9.153`.) **Three orbs do not read the brief's score (2026-11-24, decisions #96–#97):** Étel shows the Étel room's own number (`etelDayPoints` of the day the home reads with `EtelStore.loadDay`), Pénz the week's remaining as a share of its budget (`penzWeekShare` of `PenzStore.allowance`), the day its fullness; and a "learning" brief blanks **Forma alone** (`visibleScore`, `mezo-r36n9.152` — before, every orb and hero went "–" whenever Forma was unknown). The home re-reads the two numbers on arrival, when the app comes back, when a room closes, and on the meal / expense ticks. **The day has its own orb at the top** (decision #41, 2026-11-16, `mezo-r36n9.55`): it carries
  no score — nothing scores a day — but fills with **how full the day is** (`dayFullness`, from the brief's
  `calendar.busySlots`) and opens **the day's page** (`KezdolapRoute.day`) — the same page the ring's centre opens,
  since the day page itself became the Élet spike's Ma screen (`mezo-r36n9.56`, below). The
  "A napod" folded row inside it stays; an orb is another way in. Eight is also the better circle: seven points never
  sit symmetrically, eight are four cardinal plus four diagonal, at the cost of 6 pt of orb (62 → 56) to keep the
  labels apart at 375 pt. **The ring is full at eight** — a ninth area needs a designed answer, not another enum
  case (candidates in the spec §3). `KezdolapView` is the Ma place's root (`Kezdolap/`), and it is where the brief is fetched and
  kept fresh (`MorningTriggers` moved here from `NapView`). Tapping "Ma" in the bar while Ma is open brings the ring
  back from anywhere (`\.kezdolapHomeReset`). **The map it settles:** the ring does the job the Terv area grid was
  invented for, so the bar keeps its four places and **Terv becomes his plan** (since B6 S1 named **Évad**), not a second area menu — this
  overturns life-dashboard decision #3.
  *Motion, each with a still branch under Reduce Motion:* the orbs **arrive out of the fog** one after the other
  (`FogArrival`); a tap **zooms the ring into that orb** and cross-fades to the area; coming back fades it out.
  Four rules were learned by feel and must not be undone: never animate a blur over the live orbs; **never scale
  the backdrop** (a blurred fog canvas at 6.5× is what stuttered); freeze the orbs for the transition
  (`NKOrbRing(live:)`, and a paused `TimelineView` holds its last frame so the freeze is seamless); and give the
  incoming page one run-loop turn before anything moves. A room opened from the ring is **the page itself, with no
  `NavigationStack` under it** (`\.closeRoom` replaces `dismiss()` for its back button), because the stack's own
  back slides the room off sideways first.

- **The day's page (shipped 2026-11-16, `mezo-r36n9.56`; plan
  [`2026-11-16-boop-nap-oldal.md`](../superpowers/plans/2026-11-16-boop-nap-oldal.md)).** The build target was a
  screen, not a spec: the Élet spike's Ma (`docs/design_2.0/prototypes/boop-ios-spike/elet-1-ma.png`), which the
  owner pointed at and called finished. Behind **both** doors of the ring — the centre and the new Nap orb — the
  day is now one scroll: a short head (the date, `boop`, the hairline over the ridge), **Mai nap** (the energy
  curve with the day's own moments pinned on it and the way into the full list), **Most** (the living wall with
  its count), the folds (*Ma történt*, the morning plan, *A reggeli összefoglaló* with Boop's voice, *A napod*),
  **Amit ma észrevettem** (the brief's observations with their igaz / nem igaz verdict) and one row into Boop's
  place, then **Este**.
  *What left, by the owner's call the same day:* the **phase tabs** (Reggel · Napközben · Este were a switch for
  something he scrolls anyway — they are headings now) and the **big rising orb with its 42 pt verdict** (the ring
  carries the orbs; Boop's morning words live in the fold). The **orb ribbon of the spike screen was not built**:
  it predates the ring, and a second menu here would be the same menu twice (#32–#33 stand). The **lens action
  row went too** — the owner saw it in the build and said it does not belong there — and with it, on his next
  word, **the read-aloud itself**: `BoopVoice` and its tests are deleted, `BoopSaysCard` is text now (all of it
  at once, no word-by-word reveal, no *Mondd újra* / *Némítás*), and `MaiContext` no longer carries a voice. The
  bedtime switch lives on Alvás's bedtime card; the one-minute breathing exercise lost its only door and gets one
  on the Energia page (`mezo-r36n9.59`).
  *The pins* come from `dayMoments` (`BoopCore/Morning/DayMoments.swift`, pure, tested): waking, the meals, the
  longest busy stretch of the calendar, today's session, the bedtime target — only what the brief already carries,
  capped at six, each one tappable for its own line. `EnergyCurveCard` grew `events:`; Napló passes none and is
  unchanged. A page that already names the block passes `title: ""`, so the card does not say it twice.

- **The living wall (shipped 2026-11-16, `mezo-r36n9.45`, slice L0/b; plan
  [`2026-11-16-boop-elo-fal.md`](../superpowers/plans/2026-11-16-boop-elo-fal.md), decisions #13, #34, #35).**
  The page behind the ring's centre is no longer the day's timeline to scroll: it is **what Boop wants to say
  now** — at most three cards, the check-in pinned above them while it is due, and one warm line when there is
  nothing ("Most nincs teendőd. Legközelebb 08:00-kor szólok.").
  **Three fixed roles, always in this order** (#34, and the reason the wall can explain itself): `.expires` what
  breaks if he doesn't do it now · `.improves` what moves today the most · `.happened` one thing he should know.
  One card per role, at most three; **an empty slot shrinks the wall rather than padding it from a lower role**;
  an expired candidate is dropped; a photo decides how the hero looks, never which card wins; ties break on the id
  so the same day renders the same way twice. A card he acts on **settles into "Ma történt"** with its own line,
  kept per day in `@AppStorage`, and never returns that day. Every card has a **"miért?"** that also says which
  slot it is standing in.
  **Only `.expires` may ring the phone, twice a day** (#35, `wallNotifications`) — never for a card already seen,
  acted on or rung; the cap is in the function, not a setting. **The ring is shipped since 2026-11-21**
  (`mezo-r36n9.39`, `WallNotifier`, see **Levél** below): until then `wallNotifications` existed but nothing called
  it, so no wall card ever rang. It is **scheduled only when the app is opened** (no background refresh, no server
  push until the paid team, `mezo-r36n9.19`), and it serves **every** `.expires` source — Étel and Edzés too.
  **The areas join by registering a `WallSource`** (`WallRegistry`): Étel hands in the closing window, the
  supplement group and the last meal (the server's „Következik: …” tip card was dropped 2026-11-21, `mezo-r36n9.135`); the brief hands in today's session and the strongest
  observation; since B6 Évad S2 (2026-11-21) the season hands in its learned-expenditure proposal and its ending
  (`WallSources.evad`, see **Évad** below); since 2026-11-21 **Levél is the first life area on the wall**
  (`WallSources.level`: the deadline or deal about to expire, and *Megjött a reggeli posta*). **Pénz never registered
  a source** — it is not on the wall. Each area adds itself with one line and no change to the engine or the
  view — there is a test that proves exactly that with a fake area.
  **What moved on the page:** the day's timeline folded into one row ("A napod · N megvolt, M hátra", open in the
  morning), the energy curve was hoisted above it so a forward-looking view stays visible, the **0–100 score left
  the home** (the hero orb keeps its fill and loses its number; the compact capsule carries the day's headline),
  and the **lens strip is gone** — the ring is the entrance, so a second door to every area here was the same menu
  twice. Engine `BoopCore/Morning/{Wall,WallSources}.swift` (pure, 25 tests), weights
  `BoopDesign/Napkelte/Wall.swift`, wiring `ios/Boop/Nap/MaWall.swift`.
  Review: `-previewWallEmpty YES` shows the quiet wall deliberately — the state that is hardest to catch by
  accident. **Known gap:** a wall card carries no photo yet; the only photo-worthy thing today is a logged meal,
  and its picture lives behind the Étel room's heavy day read, which the home should not pay for. The kit and the
  engine both carry the photo already.

- **The area-page kit (shipped 2026-11-16, `mezo-r36n9.37`, slice L0; spec
  [`2026-11-13-boop-life-dashboard-design.md`](../superpowers/specs/2026-11-13-boop-life-dashboard-design.md) §3.3).**
  One frame every area is built from, in `BoopDesign/Napkelte/{Area,AreaBlocks}.swift`: `NKAreaPage` (photo head
  under the hue's gradient, back + crumb, corner actions, the orb at the area's level with an optional number, serif
  verdict, sentence, then `NKAreaTabs` — inner tabs each with a count badge or a plain dot) and the blocks
  `NKHighlight` (with an optional photo band and up to three actions), `NKStatRow` (`NKStat` carries value/target/
  age, and a nil value reads "–" + "nincs friss adat", never a 0), `NKCurve`, `NKSteppedBars`, `NKComposition`,
  `NKRowList` (`NKAreaRow` with a photo thumbnail or a glyph medallion, a four-way `NKRowState`, chips, a level bar
  with `NKLevelTick` landmarks), `NKSearchableRowList` (owning or caller-owned query), `NKHeatStrip`,
  `NKCompareColumns`, `NKMenuGrid`, `NKAskRow`, and `NKAreaSubPage` for a page inside an area. It wears the **warm**
  treatment (decision #12; its no-card part is **retired by #119, 2026-11-27** — pages are being moved to hero + glass cards): no card around the stats, the curve, the composition or the rows — `NKBare` gives them a
  hue tick and a label, and carries that block's own loading and failed-with-"Újra" state (`NKBlockState`), because
  every section of a room loads and fails on its own. `.nkStale(NKStale(age:loud:))` marks a block drawn from older
  data. The page returns to the tab row on a tab change, and only when it is below it. **`EtelRoom` is the proof:**
  it moved onto `NKAreaPage` with every sheet, flow and section unchanged. A full-screen flow with its own chrome
  (the workout player, the check-in, the evening close) stays a page-level cover outside this system.
  **Hero + glass-card pieces (`mezo-r36n9.197.1`, 2026-11-28, decision #119; spec
  [`2026-11-27-boop-edzes-ujratervezes-design.md`](../superpowers/specs/2026-11-27-boop-edzes-ujratervezes-design.md) §5.1).**
  New kit files, additive: `NKSectionCard` (`Napkelte/NKSectionCard.swift` — the `NKBare` head on `nkGlass(24)`,
  padding 16/12, its own `NKBlockState`; trailing `NKCardTrailing` `.none | .text | .menu(AnyView) | .chevron`;
  optional `onOpen` makes the whole card a tap target via a gesture so inner buttons keep their taps), `NKMoreMenu`
  (the 44 pt „…" system menu, a11y „Továbbiak"), `View.nkInnerCard(radius: 20)` (fill white 0.06, stroke 0.08 — the
  no-glass-on-glass rule), `NKPagedHero` (`Napkelte/NKPagedHero.swift` — radius 28, 1–3 swipe pages with capsule
  dots; `showsDots(pageCount:)` is false for one page; `stacks(accessibilitySize:voiceOver:)` puts the pages under
  each other at the accessibility sizes and under VoiceOver) and `NKCardActions` (`Napkelte/NKCardActions.swift` —
  one primary capsule, white or `.hue(_)`, plus at most `maxQuiet = 2` quiet ones; a row via `ViewThatFits`, a
  column at large type where titles wrap between words). `NKBare` gained an internal `trailingView:` init for the
  menu/chevron slot. `Tokens.swift`: `Hue.mozgas.roomSky` = `[0x5C7FC0, 0xF4BC8E, 0xFFEFCB]`, `roomTop` `0x34507E`
  (the Edzés room's lighter sky; the Mozgás orb elsewhere keeps `sky`/`top`). **Étel Ma is the proof:** its private
  `card()` and hero moved onto `NKSectionCard`/`NKPagedHero` with pixel-identical simulator shots (normal, XXXL,
  kímélő day).

- **The area pages (shipped 2026-11-16, `mezo-r36n9.57`; the build target is the Élet spike's own area screens —
  `BoopSpike/EletRooms.swift` + `EletContent.swift`, run with `-elet YES`, not the older PNGs).** The owner
  rejected the first attempt against the spike (*"nem úgy néz ki, mint amit a Boop · elet szimulátorban
  csináltunk… mindegyik saját menüvel"*), and he was right: what makes an area its own app there is **its own
  menu** — not the shared frame. Rebuilt to the spike:
  - **The kit grew the three pieces the spike needs** (`BoopDesign/Napkelte/`): `NKAreaBar`, the area's own
    bottom bar in place of the spine's (icon · label · the tab's badge, plus a fixed *Boop* item); the area head
    is now the spike's — the orb over a hairline, then the eyebrow (`glyph · AREA · TAB`), the 34 pt headline and
    the sentence **left-aligned**, with search and settings top right; and the blocks the spike has and the kit
    did not: `NKList`, `NKNote`, `NKActions`, `NKInfoRow`, plus `NKNotLiveYet` for a tab whose data is not built.
  - **Every area's tab set is the spike's**: Alvás *Ma · Hét · Előzmények* · Energia *Ma · Check-inek · Minták* ·
    Edzés *Ma · Blokk · Gyakorlatok · Előzmények* (the spike says "Terv"; the owner renamed it) · Forma
    *Ma · Mi hat rá* · Étel *Ma · Receptek · Kamra · Hét* (B4's room, now in the same bar) ·
    **Pénz** *Ma · Pénzem · Költés · Gyakorlás* · **Levél** *Ma · Figyelt · Szabályok · Fiókok*.
  - **Pénz and Levél have pages before they have data** (L1/L4): `Hue` gained the two colour worlds the ring
    already painted, so each tab is there and says what will be in it. **No invented number ever reaches them** —
    the spike's figures were drawn, not measured.
  - Blocks are filled from the brief, the day ledger and the food store only. Where the spike shows something the
    app cannot know yet (the mezociklus, exercise records, the six-week sleep curve), the tab says so.
  The gaps that remain, said out loud: three areas have no mood photo (`mezo-r36n9.60`), Levél has no
  glyph of its own (a book stood in; Pénz got its coin with L5, Levél its envelope `e-level` on 2026-11-21), and
  Edzés's three deeper tabs wait for B5.
- **The Levél area (L1 + L2, `mezo-r36n9.38` + `.39`, built 2026-11-21 — one release; spec
  [`2026-11-21-boop-level-posta-design.md`](../superpowers/specs/2026-11-21-boop-level-posta-design.md), plan
  [`2026-11-21-boop-level-posta.md`](../superpowers/plans/2026-11-21-boop-level-posta.md); backend
  [`mail.md`](mail.md)); deploy and the phone install were pending at the time of writing.**
  Levél left `AreaRoom`'s planned tab for its own room `ios/Boop/Level/LevelRoom.swift`, routed from `NapView.swift:69-71`
  the way `PenzRoom` is (`AreaRoom` lost only its `.level` branches). Tabs **Ma · Figyelt · Szabályok · Fiókok**, warm
  `NKAreaPage(hue: .level)`; the area has its own envelope glyph `e-level` (a kit addition, also the ring's orb glyph)
  and the kit's `NKHighlight` gained an additive `badge` (the score chip). Every number is measured by the server.
  - **Ma** (`LevelMa.swift`): head verdict + sentence from `levelHead` (*"Két dolgot nézz meg"* — digits for arrived /
    handled, words for worth-a-minute; "ma" when the last run was at/after 15:00 Budapest, else "reggel óta"); the
    highlight (`levelHighlight`: best deal by score → earliest `validUntil` → id, or the nearest due-today/tomorrow
    deadline; flagged or unknown-screen items skipped); `NKStatRow` arrived · handled · worth a minute; the
    `NKHeatStrip` of 12 two-hour slots; people and sensitive rows first (sensitive = sender only); **Határidős** rows
    sorted by date with *lejárt / ma / holnap / weekday* marks (`levelDeadlineRows`, Budapest calendar); **Csomagok**
    (one row per parcel, state words); **Akciók és lehetőségek** as `LevelDealCard`s with the score chip, the one-line
    *miért*, **érdekel / nem érdekel** (optimistic, reverted on failure, one in flight per item) and **Megnyitás a
    Gmailben**; **A többi** as one row per category that unfolds to up to 20 lines. A rules-only day carries
    the note `levelRulesOnlyNote` ("ma már nem pontoztam tovább" for the cap); a score already given still shows on such
    a day. A flagged item shows a warning and never rings. Not connected → a plain note pointing at Fiókok.
  - **Figyelt** stays `NKNotLiveYet` with its existing line (L3).
  - **Szabályok** (`LevelSzabalyok.swift`): *Amit gép soha nem olvas* (seed + own senders, add / remove), *Amit mindig
    megmutatok*, *Amit csendben eltészek*, the proposal row (*Igen, tedd félre*), one sentence on when the phone rings.
    Edits go through `LevelRules.ownerRequest` → `store.saveRules`; removal matches case-insensitively.
  - **Fiókok** (`LevelFiokok.swift`, rewritten 2026-11-25 for Google sign-in): **not connected** → the **„Belépés Google-lel”**
    button, two lines (what Boop sees — Beérkezett + Spam, read-only — and what it never does: send, delete, mark read)
    and the optional iCloud-forwarding line; **unconfigured** (`GET` returns `googleClientId: null`) → a plain note that
    setup is pending, no button; **connected** → address, last run, count, state in words; *Frissítés most* (a 429 shows
    "Most néztem át — pár perc múlva újra próbálhatod."); **auth_failed** → „A Google visszavonta a hozzáférést — lépj be
    újra” with the button (the Levél head points there, no ring). Sign-in is `GoogleSignIn` (`ASWebAuthenticationSession`,
    PKCE from `GooglePKCE`/`GoogleAuth` in BoopCore, redirect `com.googleusercontent.apps.<id>:/oauth2redirect`, scopes
    `gmail.readonly openid email`, **no SDK, no new package**); the phone posts `{code, codeVerifier, redirectUri}` once via
    `LevelStore.connectGoogle` (outcomes connected / refused / notConfigured / offline / failed) and never stores a token.
    **Lecsatolás** (revokes at Google) sits behind a confirmation dialog presented at page level in `LevelRoom` (§9 rule: no
    dialog inside scroll content). The old six-step mirror guide (`levelGuideSteps`) is removed; the legacy `PUT` connect
    stays in the client/store, unused by the UI. Preview states: `googleNone|googleUnconfigured|connected|authFailed`.
  - **Data layer** (`BoopCore/Level/`): `LevelWire` (lenient — every enum has an `.unknown`, item arrays decode per
    element, ISO dates with or without fractions), `LevelClient` over `RawJSONClient` (not the generator),
    `LevelStore` (`@MainActor @Observable`, `ServerCache` `level/digest` per Budapest day read back today / yesterday /
    day before when offline → stale + age; `level/mailbox`; a server fault is never dressed as old data),
    `LevelLogic` (head, highlight, deadline rows, error text). The store is created per user in `RootView` with a
    preview store; preview switches `-preview shell -previewHome level -previewLevel normal|empty|loading|failed|
    rulesOnly|disconnected|connected|stalled|authFailed|offline|cooldown`, `-levelTab`.
  - **Wall source** (`levelWallCandidates`, `WallSources.swift:219`, registered in `MaWall.swift:62`): `.expires` for a
    server-`notifiable` deadline (expiry = its due time) or deal (needs `screen == clean`); `.happened`
    *Megjött a reggeli posta · N érdekes* only when worth > 0 and a run happened today; no `.improves` candidate. Card
    ids `level-expires-<itemId>`, `level-post-<yyyy-MM-dd>`; a tap opens the Levél room. A score-7 deal never gets
    `.expires`.
  - **The ring — `WallNotifier`** (`ios/Boop/Nap/WallNotifier.swift`, `WallRinger` seam over
    `UNUserNotificationCenter`, one shared notifier per user via `WallNotifier.shared(for:)`, reconciles serialised
    through a task chain, state in `UserDefaults` `wall.notifier.<userKey>`): `MaWall` reconciles on appear, on a change
    of the expiring ids and when the scene turns active. The rules, all in the code and pinned by 20+ tests:
    - **When:** `WallRingTime.fire` — now if the deadline is within 12 h, else 12 h before it, **clamped into
      08:00–21:00 local** (before 08:00 waits for 08:00; after 21:00 rings at 21:00 if that is still ahead, else the next
      08:00; nil — no ring — if it is not before the deadline).
    - **Cap 2 per fire day** (`wallNotifications`, `cap: 2`); a candidate with no allowed fire time is filtered before the
      cap so it takes no slot; a slot is freed when a pending request is cancelled.
    - **`seen` suppresses only same-day fires:** the wall marks the `.expires` cards it shows as seen on appear, so
      those are not rung for *today*; a card due tomorrow that was seen today is still scheduled for tomorrow.
    - **No double ring per deadline:** `ringed: [cardId: expiresAt]` is kept until the deadline passes.
    - Only `wall.*` pending requests are ever cancelled (vanished / acted / seen-today); other notifications are
      untouched. Denied → silent; undetermined → asked once ever per user. `ReminderPresenter` shows `wall.*` in the
      foreground. **Limits:** a tap opens the app, not the Levél room (no deep route); rings are scheduled only while the
      app is opened; the Gmail deep link (`googlegmail:///cv=<hex>`) is untested on a device.
  - **Accepted spike deviations** (ruling R12): no glyph over the head orb, a painted sky instead of a photo, a plain
    `NKNote` for the rules-only line, Figyelt's existing copy, a shorter heat-strip note.
- **The Pénz area (L5, `mezo-r36n9.103`, 2026-11-20; spec
  [`2026-11-13-boop-penz-design.md`](../superpowers/specs/2026-11-13-boop-penz-design.md) §5.1/§5.3/§5.6/§6; look = the
  approved round-11 spike, `BoopSpike/EletContent.swift` `penz` + `EletPenzKit.swift`, `penz-1-ma.png` /
  `penz-4-koltes.png`).** Pénz left `AreaRoom`'s planned tab for its own room, `ios/Boop/Penz/PenzRoom.swift`, branched
  beside `EtelRoom()` / `EdzesRoom()` in `NapView`. Head: the orb is the week's remaining / budget (clamped 0…1, never a
  number in it); headline "Ezen a héten még 34 500 Ft-od van" + the per-day and month sentence; bar
  *Ma · Pénzem · Költés · Gyakorlás* + Boop, Költés's badge = rows needing review; corner actions Keresés (soon) ·
  Frissítés.
  - **Költés** in the spike's order: the week's level card (*EZEN A HÉTEN*, days left, bar with the days-left marker,
    "Napi *X Ft*. A hét eddigi költése Y Ft volt.") → *Kiadás* · *N tétel ellenőrzése* (disabled "Nincs ellenőrizendő"
    at 0) → *HONNAN JÖN EZ A SZÁM*: the server's ten `lines[]` grouped into six rows (income = recurring + one-off ·
    fixed · aside = savings target + invested · **Gyakorlás** on its own line · **the previous month's deficit, always**,
    its sub saying why it is 0 — none, or the month still open · free, lit) with *Egy sor módosítása* (PUT settings:
    savings target + Gyakorlás monthly, every other field carried over) → stats (spent · left, lit only when ≥ 0 · tempo
    Ft/nap with the "worse" arrow only when it would overspend the month) → *MIRE MEGY EL* (day-to-day spend = expense
    not linked to a rule, by category: top 4 + "Minden más", note with the top-two share) → *A MAI TÉTELEK* (category
    glyphs, never photos; "banki üzenetből" / "készpénz, kézzel" / "rendszeres tétel"; pending cash drawn as a
    still-to-come row "küldésre vár"; the hot "N üzenet ellenőrzésre vár" row with its badge; *A hónap összes tétele ·
    N db* opens an `NKAreaSubPage` by day) → *MIRE GYŰJTÖK* (savings goals and purchases: level saved/target, "a X-ből",
    "Júniusra kell · még 7 hónap"; empty = one honest line; *Cél vagy vásárlás hozzáadása* = online POST; Boop's
    purchase advice is L7 and is not invented) → *Hónap lezárása* (the oldest open month: transferred / kept, or
    none for a deficit; server codes said in words) · *Keretek* (read-only budgets vs this month's spend) →
    `NKInfoRow` "Mi történik a hónap végén?" (he chooses; nothing happens by itself) → ask row.
  - **Ma**: the verdict highlight by a pure rule (`penzVerdict`): rows to review → that one thing
    with *Átnézem*; else the oldest open month → "Lezárhatod az októbert" with *Lezárom*; else "Ma nincs dolgod a
    pénzeddel" with a sub from the real figures. *Kiadás* · *Befektetnék* (an honest "comes later" sheet). Stats: left of
    the week (lit) · of the month, N days · **napi X Ft "ennyi jut ma egy napra"** — *deviation from the spike*: its third
    number "ennyit tudsz befektetni" is not computed by the server yet, so it is the engine's `perDay`, never an invented
    figure. `NKInfoRow` "Honnan tudom, van-e dolgod?" spells the rule out; menu *A PÉNZ TERÜLET* (Kiadás live; Nagyobb
    összeg · Havi stratégia · Kimutatás open "later" sheets); ask row. Since L6 the news digest sits between the info
    row and the menu (below). **Gyakorlás** was `NKNotLiveYet` until L7 (below).
  - **The kit, additive only:** `NKBare(_:hue:glyph:…)` carries the section glyph (spike `sectionGlyph`; no caller
    changed); `NKGlyph` draws Pénz's coin `e-penz` (the spike's), now the area's eyebrow glyph and the bar's Pénzem
    icon; `NKAreaPage` honours `-previewScroll` like the tab pages. The two-button row (`PenzActionRow`, equal widths,
    hue-filled primary) and the level card are Pénz's own faces (`Penz/PenzFaces.swift`) — the kit's `NKActions` is a
    wrapping white-pill row other areas wear. Outfit has no U+202F glyph, so figures drawn in Outfit group with a plain
    no-break space (`penzOutfit`); prose keeps the narrow one.
  - **Data** (`BoopCore/Penz/`): `PenzWire` (lenient, hand-decoded — enums are strings) + `PenzClient` over the block
    builder's `RawJSONClient` (no generator change): allowance, `transactions?month=`, categories, accounts,
    `month-closes/open`, settings, `savings-goals` (L5 server half: `{id, name, kind: goal|purchase, target, saved,
    dueDate?, note?, position, clientRef?}`); PUT settings, PUT transaction + POST `…/reviewed` (category first, then
    reviewed), POST `month-closes/{month}`, POST/PUT/DELETE goals. `PenzStore` (one per user, `RootView`, shared by the
    room and the capture; the Terv card it also fed left with B6 S1) caches the whole read in `ServerCache` (`penz/snapshot`, 14 days): offline =
    the cached answer with `NKStale` ("5 órás adat"), no cache = said; a fault is reported as itself. Money =
    `PenzMoney`, printed as whole forints of `hufMinor / 100` (`penzFt`: narrow no-break space, U+2212 minus). Pure,
    tested builders in `PenzLogic.swift`.
  - **Cash, offline-first:** `OutboxKind.penzExpense` (never rename) + `PenzExpensePayload` (`RitmusPayloads`) sent by
    `PenzOutboxSender` (`RitmusClient`'s new branch) as `POST /api/penz/transactions {clientRef: item id, accountId,
    kind: expense, amountMinor, currency, categoryId?, date, note?}` — 2xx sent · no connection offline · 401/409/429/5xx
    retry · other 4xx failed with *Újra*. Account = the HUF cash account, else the HUF default (a row's currency is its
    account's); never loaded → the sheet says it needs the net once. The capture sheet (amount on the number pad,
    expense chips, note, one button riding above the keyboard) is on Ma, Költés, the menu and the global "+" (*Kiadás*
    tile). The row shows at once and the week's remaining drops by unsent cash (`penzPendingAdjusted`; a delivered
    `clientRef` never counts twice). `PenzTriggers` (`RootView`, app-wide, page open or not) re-reads the outbox into
    the store on every capture, delivery or refusal and re-reads the server on capture and delivery, so every Pénz figure
    counts unsent cash too; a refused cash row opens *Újra küldöm* / *Törlöm a telefonról*. The store re-runs a forced
    reload that arrived mid-read, retries a first read that found no net, keeps a failed transactions read's old rows
    only when they are this month's, takes "today" from the device clock, and builds a settings save from a fresh GET
    (or sends only the two edited lines). Today's rows leave review rows to the aggregate row; the month list counts
    what it shows (no transfer legs, no empty days).
  - **Terv** carried a read-only glass card "PÉNZ · EZEN A HÉTEN · 34 500 Ft maradt · napi X Ft" until B6 S1
    (2026-11-20) replaced Terv with the Évad page; the card left with it (no Pénz card outside the area now).
  - **Review (DEBUG):** `-preview shell -previewHome penz -penzTab Ma|Pénzem|Költés|Gyakorlás`,
    `-penzState review|calm|close|empty|offline|error`, `-penzSheet capture|review|edit|close|budgets|goal|invest|month`,
    `-penzPending 1890` (+ `-previewOffline YES` keeps it waiting), `-previewOpen penzCapture` (the "+" route); invented
    figures from `Penz/PenzPreview.swift`. Checked on iPhone 17 Pro Max and SE (3rd gen, 375 pt) with reduced motion;
    320 pt was not available as a runtime.
- **Pénz L6 — Pénzem, the news digest, the analysis page (`mezo-r36n9.104`, 2026-11-20; contract
  `api/feature/penz/penz-portfolio.yml`, build notes `docs/superpowers/plans/2026-11-20-boop-penz-l6-build.md`; look =
  spike `penz-2-hirek.png` / `penz-3-hirelemzes.png` / `penz-6-penzem.png`).** Screens in `Penz/PenzPenzem.swift`,
  sheets in `Penz/PenzInvestSheets.swift`; full-screen pages ride one page-level `fullScreenCover(item: PenzPage)`
  (`month` · `news` · `sleeve`).
  - **Ma's digest** (`PenzDigestBlock`): *A MAI HÍREK · AMI TÉGED ÉRINT* (search glyph) → one `NKNewsCard` per item →
    `NKInfoRow` "Hogyan készül ez az összefoglaló?" (the spike's text). States by `penzDigestView`: pending (an honest
    "még nem készült el"), quiet (no story touched his holdings — said calmly), `newsHealthy=false` (`NKNoFreshData`),
    build failed, no holdings (one line pointing to Pénzem, tappable), read failed (`NKBare` *Újra*), cached offline
    (`NKStale`, loud). No push. Ma's third stat stays the per-day figure (build notes call 8).
  - **Asking for a fresh digest** (`PenzStore.refreshDigestRound`, started by `PenzRoom` and cancelled when he leaves
    the room): once a day, when today's digest is `pending` or `quiet` and he has holdings — and once more right after
    his first holding lands (`digestRefreshWanted`) — `POST /api/penz/digest/refresh` (202), the block says „Utánanézek a
    híreknek — pár perc.", and the digest is re-read after ~45 s and ~120 s, then the round stops (never a loop). A 429
    `PENZ_DIGEST_REFRESH_LIMITED` (mapped to `.conflict(code)` by `RawJSONClient`) keeps the current state with
    „Nemrég frissült — pár perc múlva újra."
  - **The analysis page** (`PenzNewsPage`, `NKAreaSubPage`, crumb "Pénz · Ma", title = the item's): the spike's five
    parts, none dropped — MIT JELENT NEKED (the backend's `effectHufMinor` in Outfit, warm when negative, with "Ezt a
    számot a rendszer számolta ki…"), AMIT BOOP GONDOL RÓLA (`NKHueText` for `*emphasis*`), MENNYIRE BIZTOS (dots + level
    + uncertainty), HONNAN VAN (each source opens its http(s) url in Safari; other schemes are not openable),
    `NKNothingToDo` with the per-item `noAction`; buttons *Kérdezek róla* (Boop) · *A befektetésem* (Pénzem) only.
  - **Pénzem** (`PenzPenzem`): hero `NKStatRow` (total · "a befektetések mozgása" = `priceMovePct` · "ebből az
    árfolyam" = `fxMovePct`, never `hot`; a missing pct = "–") with a loud `NKStale` ("6 napos árak · November 14.")
    when `stale`, `NKNoFreshData` when nothing is priced, a line when some holdings are at cost → *Befektetést rögzítek*
    · *Felosztást kérek* (L7 "later" sheet) → "Mikoriak ezek az árak?" (daily closes, bond accrual or cost, daily FX
    close) → *A HÁROM REKESZ* (always three; the long one's sub = coverage "N év M hónapnyi fix kiadásod", or "nincs
    rögzített fix kiadás"; tap → `PenzSleevePage`: holdings with platform, value, share of the sleeve, "vételáron"
    chip) → "Miért évek a hosszú rekesz mérőszáma?" (§10.2.2 sentence) → *MI VAN BENNE* (by product across sleeves,
    five parts or top four + "Minden más"; same product in two sleeves → the spike's note) → *AMI JÖN…* (events by kind,
    maturity ≤ 90 days badged; *Esemény hozzáadása*) → *GYAKORLÁS* (monthly cap + "még nincs kereskedés" chip until L7;
    never an invented P/L; taps to the Gyakorlás tab) → ask row. Empty portfolio = an honest highlight with the record
    button.
  - **Writes (online, never the outbox)**: `PenzRecordSheet` (an existing holding, or a new one: name, kind, optional
    symbol, platform, sleeve, currency; then Vettem/Eladtam, total amount in the holding currency, optional quantity,
    date) → `PenzStore.recordInvestment` (POST holding with its own `clientRef`, then POST invest-transaction with
    another; both refs live for the sheet so a retry never doubles); `PenzEventSheet` → POST holding-events. Pénzem is
    re-read after each. `PENZ_SYMBOL_UNKNOWN` / `PENZ_SELL_EXCEEDS_POSITION` / `PENZ_FX_UNAVAILABLE` are said in
    Hungarian (`penzErrorText`); `RawJSONClient` maps a 503 that carries a message code to `.conflict(code)`.
  - **Paid from / into a money account (`mezo-r36n9.119`, 2026-11-21)**: under the date the record sheet offers
    *MELYIK SZÁMLÁDRÓL* (a sell: *MELYIK SZÁMLÁDRA*) — *Nem adom meg* (default: no `accountId`, the L6 request
    byte-for-byte) plus his live checking and cash accounts, default first (`penzPayableAccounts`); hidden when he has
    none. An account in another currency than the holding gets one quiet line (the server converts at the day's
    official rate; no second amount field). For a buy whose account shares the holding's currency, the sheet asks
    `GET invest-transactions/sms-candidates` (debounced on account · amount · day, `penzSmsLookupAmount`) and, when
    any match, shows *EZ VOLT A BANKI TERHELÉS?* (chips "nov. 19. · Spar", *Egyik sem* default) → `linkTransactionId`,
    so the bank row becomes the buy instead of counting twice. While that lookup is pending (the 450 ms debounce or
    the request in flight, tracked per lookup key) *Rögzítem* is disabled, so a save never skips a possible bank
    match (`.119` review). `PenzInvestTxnRequest` gained `accountId` /
    `accountAmountMinor` / `linkTransactionId` (sent only when set), `PenzInvestTxn` decodes `accountId` /
    `transactionId`; a save with an account re-reads the whole snapshot (the allowance and Költés moved), not only
    Pénzem. New refusals in Hungarian: `PENZ_SMS_LINK_MISMATCH` (the sheet looks the bank rows up again) and
    `PENZ_TRANSACTION_INVEST_LINKED` (editing / deleting a money row that belongs to a recorded investment).
  - **The weekly long-horizon review (`mezo-r36n9.120`, owner decision #66, 2026-11-21; contract
    `api/feature/penz/penz-weekly.yml`, server side [`penz.md`](penz.md) §3.14)**: on Pénzem, under *A HÉT, HOSSZÚ
    TÁVON* (search glyph, the reviewed week "nov. 10–16." at the head's right) right after the three sleeves and their
    info row — built only from existing parts, no new look, **no push, no action button, Ma unchanged**. One
    `NKAreaRow` per horizon in short → mid → long order: title = the horizon label, sub = the verdict (wraps to two
    lines — the kit's new `NKAreaRow.subLines`, default 1), right side a quiet word ("számít" when `matters`, else
    "nincs teendő"; never `hot`). A tap opens `PenzWeeklyPage` (page `PenzPage.weekly`, `NKAreaSubPage`, crumb "Pénz ·
    Pénzem", title = the horizon, sentence = the verdict): *Amit Boop gondol róla* (`NKHueText` for `*emphasis*`, plus
    the long sleeve's coverage sentence when known), *Mennyire biztos* (uncertainty), *Honnan van* (story / source
    counts, then each story: headline, holding, source capsules that open their http(s) link), `NKNothingToDo` with the
    per-horizon `noAction`. Fallback and quiet copy is shown as it came. States (`penzWeeklyView`): never loaded or the
    first read failed → no block (never breaks Pénzem); `pending` → one line „Az első heti áttekintés hétfő reggel
    készül el."; `quiet` / `failed` with no sections → one honest line; `failed` with sections → the rows. Data:
    `PenzWeeklyWire.swift` (lenient), `PenzClient.weeklyReview(week:)`, `PenzStore.weekly` read with the full load
    and cached in `ServerCache` (`penz/weekly` "current"; a failure keeps the last one), pure builders in
    `PenzWeeklyLogic.swift`, tests `PenzWeeklyTests.swift`. Review: `-penzWeekly ready|pending|quiet|failed|error`,
    `-penzPage weekly|weekly-short|weekly-mid`.
  - **Data**: `PenzPortfolioWire.swift` (lenient), `PenzPortfolioClient.swift` (portfolio, digest, holdings CRUD,
    invest-transactions, `holdings/{id}/transactions`, holding-events), `PenzStore.portfolio` / `.digest` read beside the
    snapshot, each with its own problem/offline flags, cached in `ServerCache` (`penz/portfolio` "current", `penz/digest`
    keyed by today — never yesterday's). Pure builders in `PenzPortfolioLogic.swift`, tests `PenzPortfolioTests.swift`.
  - **Kit (additive)**: `Napkelte/News.swift` — `NKNewsCard`, `NKConfidenceDots`, `NKNewsEffect`, `NKNewsSection`,
    `NKNothingToDo`.
  - **Review (DEBUG)**: `-penzPortfolio full|empty|stale|unpriced|error`, `-penzDigest ready|pending|quiet|unhealthy|failed|limited|error`,
    `-penzPage news1|news2|news3|sleeve|sleeve-short|sleeve-mid`, `-penzSheet record|event|allocation`; the preview
    refuses the symbol `NOPE`, a sell above the value, and a non-forint buy dated on a Sunday (no FX rate).
- **Pénz L7 — Gyakorlás, Termékjegyzék, javaslatok, Havi stratégia (`mezo-r36n9.105`, built 2026-11-20, not yet
  deployed; contracts `api/feature/penz/penz-practice.yml` + `penz-proposals.yml`, build notes
  `docs/superpowers/plans/2026-11-20-boop-penz-l7-build.md`; look = the approved spike's Pénz → Gyakorlás tab and Ma
  menu).** The Gyakorlás tab is no longer `NKNotLiveYet`; screens in `Penz/PenzGyakorlas.swift` (tab + journal page),
  `PenzPracticeSheets.swift` (sheets), `PenzProposalViews.swift` (proposal, strategy, catalog); logic and wire in
  `BoopCore/Penz/Penz{Practice,Proposal}{Wire,Client,Logic}.swift` + `PenzStore+Practice.swift`. All figures and copy
  are the server's (the weekly review is deterministic, no model); the phone only lays them out and sends what he typed.
  - **Gyakorlás** (paper trading, never real money): highlight = the week's headline/sub (or "még nincs lezárt
    kereskedés a héten") → *Új kereskedés* · *A teljes napló* → stats (month P/L "papíron" · average R · cap used /
    cap) → the week's cumulative curve → *A HÉT KERESKEDÉSEI* (closed, open and planned) → *AMIT A HÉTEN LÁTOK* (the
    commonest mistake tag and its cost in Ft, setup table, ≤ 3 observations) → the noise line under 50 tagged closes
    → `NKInfoRow` "Mit jelent az R, és miért papíron megy?". Menu: Új terv · Címkék · A keret · Élesre fordítás (an
    honest "not built, your switch later" sheet).
  - **Plan before, one line after:** the plan sheet (`PenzTradePlanSheet`: instrument, long/short, why, stop —
    required —, quantity, optional entry/target) creates a *plan*; the trade sheet (`PenzTradeSheet`) opens it (typed
    entry price + date; the cap is checked here), records a last typed close, closes it (typed exit, ≥ 1 of the eight
    tag chips, a mistake toggle, one line ≤ 140), or cancels a plan. A closed trade cannot be deleted (409 — its result
    stays in the cap and the review); an entry date before the current month is refused. No market data: every price is typed. The journal
    page lists all trades.
  - **The cap** is `penz_settings.practice_monthly_minor` — the same figure as Költés's *Gyakorlás* line; the *A keret*
    sheet shows used/left and links to the Költés lines editor.
  - **Proposals:** *Befektetnék* (Ma), *Felosztást kérek* (Pénzem) and the menu's *Nagyobb összeg* open `PenzAmountSheet`
    → `POST /api/penz/proposals {lump_sum}` → the proposal sub-page (`NKAreaSubPage`, crumb "Pénz · Javaslat"): the
    split per horizon with its rules, two–three approved options per sleeve with the server's yearly cost (always
    labelled with the sleeve's proposed amount), ±10 000 Ft steppers / typed amounts, *Elfogadom* (sends his per-sleeve
    amounts and product choices) → the accepted plan is a checklist he ticks himself (`steps/{i}`); ticking records
    nothing in Pénzem — the real buy goes through *Befektetést rögzítek*. Open proposals sit on Pénz Ma as the **shared**
    `NKProposalCard` (Elfogadom opens the page, Most nem = dismiss) with `NKWhyBody` behind *miért?* — no second card
    component, no wall source, no push.
  - **Havi stratégia** (menu): `GET /api/penz/strategy` → the investable figure with its inputs → *Kérek javaslatot*
    (`POST /api/penz/proposals {monthly}`); asked only on demand. **Termékjegyzék** (`PenzCatalogPage`, from the proposal
    page's "Honnan vannak a termékek?" and the menu): Boop's researched suggestions grouped by horizon with one-tap
    *Jóváhagyom* / *Nem kell*, then the approved list; every fee line carries "ellenőrizve: <date>" and its source. The
    model never adds a product; only approved rows appear in a proposal.
  - **Data / cache:** new `ServerCache` keys `penz/practice`, `penz/proposals`, `penz/catalog`. All L7 writes are online
    (never the outbox). Coded rejections: `PlanTransport` now maps a **422 that names its rule** to
    `.rejected(code)` (`PENZ_PRACTICE_CAP_EXCEEDED`, `PENZ_PAPER_TRADE_INVALID_STOP`, …), a **409** to `.conflict(code)`
    (`PENZ_PAPER_TRADE_STATE`, `PENZ_PROPOSAL_STATE`, …), beside the existing 400/503/429 mappings; `penzErrorText` /
    `penzCapExceededText` / `penzProposalCreateErrorText` say them in Hungarian and what he typed is kept.
  - **Review (DEBUG)**, invented figures from `Penz/PenzPreviewL7.swift` (writes kept for the run; an entry above the cap
    answers 422): `-penzPractice full|quiet|empty|error`, `-penzProposals open|accepted|none`;
    `-penzSheet newTrade|tags|cap|live|trade|trade-plan|trade-closed|why`; `-penzPage journal|strategy|catalog|proposal|proposal-accepted`
    (with `-previewHome penz -penzTab Gyakorlás|Ma`).
- **Évad room — Most · Hét · Terv · Kísérlet (2026-11-28, `mezo-r36n9.196` step 2; decisions #132–#138; spec [`2026-11-27-boop-evad-szoba-kezdolap-design.md`](../superpowers/specs/2026-11-27-boop-evad-szoba-kezdolap-design.md)).** **Current — supersedes the single-page *Évad — the season* description that follows (kept for the cards' content, which now lives in these tabs).** The Évad orb opens `EvadRoom` (`Evad/EvadRoom.swift`; `EvadRoomTab` = Most · Hét · Terv · Kísérlet; sub-pages are `EvadRoomSub` covers: days, load, learned, map, whatIf, rules, newSeason, atrendezes, experiment, newExperiment). Every tab is a hero + one *what you see here* sentence + at most five cards (`EvadParts`):
  - **Most** (`EvadMost`): this week's adherence with seven day dots (a dot opens Nap › Napok — **known deviation:** not that specific day), what's next, the review countdown. The pure builders live in `BoopCore/Evad/EvadRoomLogic.swift` (day dots, bars, weeks, year bracket, wall targets); the orb number is the same adherence %.
  - **Hét** (`EvadHet`, `EvadHetPages`): the Sunday-review card, *Terhelés és pihenés* over the season, next week (**Átrendezés** opens the reorder page), Boop's lighter-week word, *Amit Boop tanult*.
  - **Terv** (`EvadTerv`, `EvadYearStrip`): the year strip (a tap opens the Edzés tab; Éves terv was removed on 2026-12-27; with no year plan only the season is drawn — decision #136), the season's weeks, the goal (→ Súly), *Mi mire hat* (`EvadSystemMap`), the per-room plan rows (each opens that room), *Szabályok*, *Módosítás*, *Új évad*.
  - **Kísérlet** (`EvadKiserlet`, the former Hatás tab: proposal, running, past, new; result page `EvadExperimentPage`).
  - **Weekly review „Heti átnézés"** (`Evad/Review/WeeklyReviewFlow.swift` shell, `WeeklyReviewPages.swift`, `WeeklyReviewIllustration.swift`; logic `BoopCore/Evad/EvadReview.swift`). Five pages: 1 „Hogy ment a hét?" · 2 „Mit tanult Boop?" · 3 „Milyen lesz a jövő hét?" (Boop's proposals accepted / declined one by one; none → „Jól néz ki a jövő hét") · 4 „Mit eszel jövő héten?" (one menu line, „Megnézem a menüt" opens the Étel › Hét menu page) · 5 „Kész" (one takeaway sentence: an accepted proposal first, else the plan's weekly sessions + bedtime). Window **Sunday 18:00 – Monday 23:59 phone time**; „Később" closes and changes nothing; „Kész" records the week as done **on this phone only** (per-week key, no server). Opened from the Ma wall card (the `evad` wall source), the Hét tab card and the notification. `WeeklyReviewReminder` schedules a local notification **Sunday 18:00** („Kész a heti átnézés" / „Öt rövid lépés a hetedről — két perc.") only while a season exists **and** notifications are already authorised — it never asks.
  - **Ma wall re-routing** (`EvadWall` → `BoopDestination`, §9): learned-energy correction → Évad › Terv › Módosítás · menu waiting → Étel › Hét menu page · experiment proposal → Évad › Kísérlet · experiment result → that result page · season end → Évad › Terv · review → the review flow.
  - **Étel › Hét carries the weekly menu + shopping list** (`Etel/EtelMenu.swift`, `Etel/EtelList.swift`, hosted by `EtelHet`): a menu card and a list card above the week, then the menu page, list page, past lists and staples. The menu page shows „N recept a menüben" → opens Receptek with the filter on. `EvadMenuStore` is unchanged and still lives in `BoopCore/Evad`.
  - **„Menübe jöhet" toggle** on every recipe (Receptek list row `EtelReceptek` and recipe detail `RecipeDetail`) + a filter chip „Menübe jöhet · N". Hidden without a season; a recipe outside his season rules shows the reason instead of a toggle; offline a tap says „Ehhez internet kell."; write semantics in §9.
  - **Simulator:** `-previewHome evad`, `-evadTab Most|Hét|Terv|Kísérlet`, `-evadOpen …`, `-previewOpen review` / `-reviewPage 1…5` (opens the review outside the Sunday window), `-previewHome etel -etelTab Hét|Receptek`, `-etelMenuOnly YES` — full table in `ios/README.md`.
- **Évad — the season (B6 S1, `mezo-r36n9.16`, 2026-11-20; spec
  [`2026-11-20-boop-evad-design.md`](../superpowers/specs/2026-11-20-boop-evad-design.md) §5.1, backend
  [`season.md`](season.md)).** **Terv → Évad:** the spine's second place renders the old Évad page (removed 2026-11-28; `ShellView.page(.terv)`;
  the `ShellTab` key stays `terv` so scene storage and `-previewTab terv` keep working; `NKSpineBar.labels[1]` =
  „Évad"; the place's default hue is `evadHue` = `.forma`). A spine place, not a ring-opened room: an `NKAreaPage`
  **without** its own `NKAreaBar` (two bottom bars would stack), inner tabs `NKAreaTabs` **Évad · Menü · Lista ·
  Hatás** at the top of the content, *Szabályok* as the head's corner action, sub-pages as page-level
  `fullScreenCover(item: EvadSub)` (`modositas | szabalyok | uj`, §9).
  - **Head:** orb level = week / N, eyebrow „Őszi fogyás · 12 hétből a 7." (`evadEyebrow`), serif verdict + one hue
    sentence from the overview's `head.status` (`evadVerdict`: on course / slower / faster / no data; maintain „Tartod
    a súlyod" / „Kicsit kijjebb mentél a sávból") — never free text.
  - **Évad tab** (the old overview tab, removed 2026-11-28; its cards live on in the room's Most/Hét/Terv tabs): **Mi mire hat** (`EvadSystemMap`: four orbs Edzés · Étel · Alvás · Súly, dotted
    links with a light running cause → effect, still under reduced motion; a tap lights one pillar and lists its links
    with the server's numbers — a link without a number says so, never an invented one), **Súly** (trend curve with
    the target line and the dashed plan after now; a band for a maintain season; trend, target, weekly pace +
    feasibility word), **Az évad terve** (block + sport days · training/rest-day kcal + protein · sleep need +
    bedtime · target + date), **Hogy megy** / **Amit Boop észrevett** (S2, below), **Következik** (deload weeks,
    season end), actions
    *Módosítás* (offline: „Ehhez internet kell.") · *Új évad*. *Korábbi évadok* is `mezo-r36n9.123`.
  - **Hogy megy (S2, 2026-11-21)** — `evadAdherenceFacts(adherence, needMin:)` turns the overview's last-week
    summary (server `AdherenceService`, [`season.md`](season.md) §3.7) into an `NKStatRow` of plain counts: „4 / 5
    napon belefértél a keretbe", „3 / 4 edzés megvolt", „1 / 2 sport megvolt" (training and sport apart since
    mezo-r36n9.131), „4 / 7 éjjel aludtál eleget". A fact with nothing to count is
    left out (never „0 / 0"); `evadExcusedLine` adds „N kímélő nap nem számít bele." before „Ez nem pontszám, csak
    összesítés.". A reasoned skip only takes that day's session out of the count (food and night still count). The
    block is absent when `adherence` is null, or when no fact remains and no kímélő day was left out.
  - **Amit Boop észrevett (S2)** — `NKList` of the overview's insights (≤ 3: learned expenditure, short-night
    intake, „Erre figyelek"), each present only past its server gate ([`season.md`](season.md) §3.8).
  - **Mi mire hat, Alvás → Étel (S2)** — `evadLinkText` prints the server's `sleep_food` value rounded to 10 kcal
    („rövid éjszaka után +280 kcal"); null = no computed effect = the no-number line.
  - **The Ma wall's Évad source (S2)** — `evadCandidates` (`BoopCore/Evad/EvadWall.swift`, registered in `MaWall`
    as `WallSources.evad`, hue `evadHue`): the learned-expenditure insight as `.improves` (at most once a week — the id is keyed on the ISO week; rank 0.8, „Átnézem" →
    `EvadStore.pendingSub = "modositas"` + `openPlace(.terv)`, the Évad page opens Módosítás once the overview is
    on screen) and the season ending within 7 days as `.happened` („*N nap múlva* véget ér az évad", *Megnézem*).
    `MaWall` loads the Évad overview once (`.task`, cached offline). Nothing here is `.expires`, so it never rings.
  - **Étel Hét reads the server's judgement (S2)** — see the Hét tab paragraph below.
  - **Hatás (S4):** `EvadEffectTab` over `EvadExperimentStore` (owned by `EvadStore`, ServerCache `evad/experiments`,
    every write re-reads the list, a refused or failed one too, so a card the server already finished is replaced):
    the proposal highlight, *Folyamatban* (`NKLevelBar`, `NKTag(warn:)` per overlap, a row of up to seven day chips
    `EvadDayChip` — the window's days so far, `evadMarkDates` = the last 7 of `[start, min(end, today)]`, weekday over a
    drawn `check-ink` tick, today ringed, each tap ticks/unticks that date so a missed day can be made up;
    *Leállítom* confirms first), *Korábbi kísérletek*, *Új kísérlet* (`EvadSub` page-level). **Refresh rule:** the
    store re-reads when forced, while the list is from the cache, or once the calendar day of the last server answer
    is not today; the tab forces a read on appear and on returning to the app (scenePhase active), the Ma wall's evad
    source on returning to the app. The wall's „Indulhat" settles the card only when `start` returns true. Result page
    `EvadExperimentPage` (`NKCompareColumns` Előtte | Közben, `NKList` „Mit jelent ez?"; a column is lit only under a
    „clear" verdict). Copy is pure (`EvadExperimentLogic`: labels, units, verdict sentences per signal and direction).
    DEBUG `-evadOpen kiserlet`.
  - **Módosítás** (`EvadWhatIf`, „Mi változna?"): stepper *Edzések hetente* (the kit's plus glyph and a drawn minus,
    no system symbols; picks gym days that avoid the sport days), sport-day chips, *Heti fogyás / hízás* slider (not
    for maintain). Every change re-previews (debounced, `POST /api/seasons/{id}/preview`) → **Ennyi változna**
    (`NKCompareColumns` Most | Utána: Edzésnapon, Pihenőnapon or „nincs pihenőnap", Szénhidrát edzésnapon,
    **Heti összesen** (`weekKcal`), Alvásigény, Lefekvés, then Célba érsz + A tempó, or A sáv), red guard lines
    (`EvadWarningBox`), **Ehhez ezt kell tenned** (the server's `todo[]`), *Elfogadom* / *Mégsem*. Each day's own
    target is base + that day's movement + the goal balance, so a 5th session does **not** change the training-day
    kcal — it changes *Heti összesen*, the sleep need and the bedtime. *Elfogadom* only accepts the draft the preview
    on screen was made for (`evadCanAccept`); a 409 `SEASON_PREVIEW_STALE` re-previews with „Közben változott valami,
    újraszámoltam." **A gym-day change moves the running block in the same accept** (`mezo-r36n9.122`, 2026-11-25,
    replaced S1's lock): the preview's `block` (`EvadBlockWeek`) renders as **A blokkod új hete** (`NKBare` +
    `NKList` of `evadBlockWeekRows`: „Szerda · Alsó A — Eddig kedden volt.", „Új nap: a hétfői edzés még egyszer.",
    „Kimarad · Felső B …"); refusals `SEASON_BLOCK_NEEDS_GYM_DAY` and the shared `.dayWorkoutRunning` are worded in
    `evadErrorText`. Server side: [`season.md`](season.md) §apply.
  - **Szabályok** (`EvadRules`): switches „Csak kevéssé feldolgozott ételek" (NOVA max), „Vasárnap este kérem a jövő
    heti menüt", „Könnyebb edzéshéten ne fogyjak", „A valódi égetésemmel számoljon", „Ajánljon kísérletet, ha valami
    újat kezdek" → `PUT …/rules`; read-only rows *Kiválasztott receptek*, *Blokk*, *Alvásigény* („az edzésből
    számolva"), *Súlycél*.
  - **Új évad** (`EvadNewSeason`, „Jöhet a következő évad"): five steps (A cél · Az edzés · Az étel · Az alvás ·
    Összesítve) prefilled from `GET /api/seasons/draft` and summarised by `POST /api/seasons/draft/preview`;
    *Indulhat az évad* = `EvadStore.start` (create once, then activate; a retry after a failed activate reuses the
    planned season, never a second) / *Később*.
  - **No season yet** (`EvadEmpty`, the overview's 404): „Még nincs évadod · Indítsunk egy évadot", a note that a
    draft from the current goal and block is ready, *Megnézem* → Új évad. Nothing is written before *Indulhat az évad*.
  - **The Blokk builder's gate copy:** starting a block without a season is refused (409 `SEASON_REQUIRED`) and
    `planErrorText` says „Edzésblokk csak évadhoz indulhat. Az Évad oldalon indíthatsz egyet."
  - **Data** (`BoopCore/Evad/`): `EvadWire` (lenient, hand-decoded — enums are strings; `weekKcal` and `menuDay`
    may be missing) + `EvadClient` over `RawJSONClient` (no generator change; typed `PlanFetchError`, 404 =
    `.notFound`, 409 → `.conflict(code)`, `evadErrorText` per `SEASON_*` code) + `EvadStore` (one per user in
    `RootView`): the overview cached in `ServerCache` endpoint **`evad/overview`** (max 14 days); offline = the cached
    copy with its age (`NKStale`, „5 órás adat") and every change says it needs the net; 404 = the empty state, never
    a failure; a refusal or fault reported as itself. Pure builders in `EvadLogic.swift`.
  - **Review (DEBUG, `-preview shell -previewTab terv`)** — `Evad/EvadPreview.swift` answers the season API locally
    with the spike's invented figures: `-evadState full|maintain|empty|offline|error` (default `full`; `offline`
    primes the cache five hours old), `-previewOffline YES` (= `offline`), `-evadTab Évad|Menü|Lista|Hatás`,
    `-evadOpen modositas|szabalyok|uj` (opens the sub-page after 1.2 s), `-evadLit 0…3` (lights a pillar),
    `-evadSessions N` / `-evadPace 0.6` (pre-set Módosítás), `-evadStale YES` (the first accept answers 409
    `SEASON_PREVIEW_STALE`), `-evadAutoAccept YES` (taps *Elfogadom* once the first changed preview is in),
    `-evadBottom YES` (sub-pages open scrolled to their actions). S2: the overview carries Hogy megy and three
    insights by default; `-evadQuiet YES` leaves both out (data still short, the S1 look) and nulls the `sleep_food`
    number; `-evadEndSoon YES` puts the season in its last week (the wall's season-end card); `getAdherence` answers
    the Étel preview's week (day 4 a kímélő day, today still going). The preview's learned-insight body still carries
    the spike's Monday sentence — the server no longer says it.
  - **Menü + Lista (S3, 2026-11-21).** `EvadStore.menu` is an `EvadMenuStore` (`BoopCore/Evad/EvadMenuStore.swift`, same
    client + `ServerCache`, keys `evad/menu` / `evad/list`, offline = last answer with its age). It shows next week's menu
    when it has meals, else this week's, else next week's empty state; the list is next week's, else this week's (404 =
    `listMissing`). the old menu tab (screen 05: `NKHighlight` approve, `NKCarousel` of day cards 372 pt × 0.84, a meal tap →
    `EvadSwapSheet` presented at page level, *Kérek másikat*, *Kiválasztott receptek*; seeding / none / repeated states),
    the old list tab (screen 06: `evadShelfGroups`, `EvadTick` drawn tick, „Változott", staple chips, `ShareLink` with
    `evadShareText`, *Korábbi listák*, *Szokásos tételek*); sub-pages (the recipe picker was removed — see the toggle; the past-lists and staples pages now live in Étel › Hét): `EvadPastListsPage`,
    `EvadStaplesPage` (`EvadSub` receptek / listak / tetelek). Check-off is optimistic and outbox-free: one retry, then the
    tick is put back with a line; a line with a tick still in flight ignores another tap (`inFlight`). The menu and the list
    keep their own offline state and age (`menuOffline` / `listOffline`). A past day's meal is not tappable (`evadIsPast`);
    week dates are computed on a Gregorian calendar whatever the phone's calendar setting. Tab badges: Menü dot = next week `proposed` (overview), Lista = lines still to buy.
    Wall: `evadMenuCandidate` — `.expires` from the menu day until the week starts (`expiresAt` = next Monday), *Átnézem*
    → `pendingSub = "menu"` → the Menü tab. DEBUG preview `EvadMenuPreview.swift` (`-evadMenu proposed|approved|seeding|none`,
    `-evadRepeated YES`, `-evadChanged YES`).
- **The Edzés room (B5 phase 1, `mezo-r36n9.15`)** — the same page, with its own data. Edzés left `AreaRoom`
  for `ios/Boop/Edzes/EdzesRoom.swift`, branched beside `EtelRoom()` in `NapView`, because the morning brief
  cannot carry what the training API knows. **The frame is still the kit's** (`NKAreaPage`, the area's own bar,
  the tab set and its badge are unchanged — the owner has seen that page), and every control it had is still
  there — since 2026-11-19 the room's *Beállítások* action opens *Mi van a termemben* (§ below, `mezo-r36n9.66`) instead of a „soon" toast. What is new on **Ma**:
  - the exercise rows now carry the **real warmup/working split and the weight the engine asks for**
    („2 bemelegítő · 3 sorozat · 6–10 ismétlés", „80 kg × 8"), and a row is ticked when the server has a logged
    set for it. With the hypertrophy engine **off** the server sends only counts, so the rows show counts and
    **no weight at all** — the plan's anchor weight is its reference, not a per-set target, and printing it as one
    would be a claim the server never made;
  - **„Az eligazítás"** — what the engine changed for today and why, **verbatim from the server's own
    `rationale`**. Nothing is written in the app, and with the engine off the block is simply absent;
  - **„A heted"** — Monday to Sunday, each day saying whether it has a finished session. A day still to come is
    drawn plain; nothing is claimed about it;
  - **offline is an answer, not an error**: reads go through `ServerCache`, and a cached plan is shown **with its
    age** („8 órás terv", „2 napos terv"). With no cache and no network the block says so (`NKNoFreshData`);
    a refusal or a server fault is reported as itself and never dressed as an old answer.
  **Edzés also speaks on the living wall** through one `WallSource` (`edzesWallCandidates`), the only way an area
  may say anything there: a planned session is `.improves` (rank 0.9 within two hours, ahead of the food tip's
  0.7; 0.5 beyond), a session **about to be missed** is `.expires` with the end of its grace window as
  `expiresAt` — so the wall drops it by itself, and it is the one role that may ring the phone under the
  two-a-day cap — and a finished session is `.happened`. The brief's old thin stand-in (`edzes-keszulj` inside
  `briefWallCandidates`) was **removed in the same change**: two sources offering a session card would bring back
  a card he had just dismissed, because `acted` is keyed by candidate id.
  **Round 2 (owner, 2026-11-17 — he had the live app's own screens in mind):**
  - **„A mai terhelés"** — the **real muscle map** he already has on the web, on Ma: the same MuscleMap (MIT)
    artwork from the same vendored upstream, generated into Swift by `scripts/gen-body-geometry-swift.mjs` and
    read by the kit's own SVG path reader (`NKPath`). Today's **working sets** light the muscles, read against
    the hardest-worked one — a single session has no meaning against a weekly landmark. One body normally; both
    when the session really works both sides, because hiding one would hide half of what he did. Beside it the
    three numbers he asked for: how many exercises, how many working sets, roughly how long.
  - **„Hol tartasz"** — the block as a timeline, **time across and difficulty up** (`NKBlockTimeline`): eight
    weeks, the week he is in lit and named, and the deload drawn **hollow** so a dip never reads as a week he
    missed.
  - **The exercises are a carousel** (`NKCarousel`), and **„Az eligazítás" is gone as a separate block** — it
    said the same thing twice (*„a mai edzés és az eligazítás kb ugyanaz"*). The engine's sentence now rides on
    the card of the exercise it is about. Every carousel in the app carries **dots** under it, so a row that
    continues says so.
  - **„A heted" moved to Blokk** as a day carousel (pick a day, see what it asks for), and Blokk gained **„A
    blokk terhelése"**: the timeline plus a line about the muscles, opening a page that breaks the whole block
    down muscle by muscle — the planned scaffold as a faint bar, what was actually logged on top of it, and
    **nothing at all** for a week that has not happened.
  - The area menu's **„Blokk" tile became „Egyedi edzés"**: Blokk is one tap away in the bar below, and the
    one-off custom workout had no way in at all.
  **Round 3 (owner, 2026-11-17 — he pointed at the web app's own week page,
  `/train/mesocycles/:id/week`, as the standard):** „A mai terhelés" runs the full width (the three numbers as
  the kit's own `NKStatRow`, the muscles beside the body with their set counts and bars); every exercise card
  carries a **`NKBodyMark`** — the same body with that exercise's muscle lit — as its left rail, with the muscle
  named under it, and its set plan reads in two short lines so the rep range never breaks in half.
  **„A blokk terhelése" was rebuilt on what made the web page good**, with the same maths
  (`BoopCore/Train/MuscleBands.swift` mirrors `mesoBands.ts` + `mesoWeek.ts`, so a muscle is never at its
  ceiling on one screen and short of it on the other) and deliberately **not** its vocabulary — „Hamstring",
  „Core" and „MV-n tart · nem rámpázik" are the bad translations he asked us to drop:
  - the page opens with a **verdict** („10 izomcsoportot edzel ezen a héten"), how many are still growing / at
    their ceiling / merely held, and the week-over-week delta as a sentence;
  - the week's total as **one big number**, next to a **body filled muscle by muscle** against each one's own
    ceiling;
  - the muscles **ranked by the room they still have**, each with its tier (Hangsúly · Építés · Tartás), a
    **sentence** („Még 3 szett fér bele" / „Elérte a felső értéket ebben a tervben"), a bar whose rim is **this
    plan's ceiling** with the lowest useful level marked in it, and the set count;
  - and a muscle opens **its own page**, where the weeks are finally labelled — „3. hét · építés · 8 / 12
    megvolt / terv" — which was his other complaint: the squares never said which week or how many sets. That
    page also spells the three landmarks out in words and shows where the muscle is on the body.
  **The one idea the whole thing rests on:** a muscle's ceiling is **not its MRV** — it is where *this plan*
  takes it, by the priority he set (emphasize → MRV, grow → MAV, maintain → MEV). Telling a maintained muscle it
  "has 8 sets left" would be a promise the plan never made.
- **The workout player and its closing (B5 phase 2, `mezo-r36n9.15`)** — **the owner's own Lágy player, taken
  over almost as it is** (`IRANY.md` §11b, owner 2026-11-05, and the „Mezo · Lágy irány" artifact's `jatszo()` /
  `cer()`), dressed in Napkelte. That was the easy half: the Lágy player was already dark with one vivid accent,
  so here the accent is the Mozgás hue and **gold stays for records alone**. Three screens and one rule between
  them:
  - **lifting** — the exercise, **its note visible** (not behind a button, the owner's own catch), what the plan
    asks, two big steppers, the sets so far (a done set opens for correction, − and + change how many there are),
    the reserve 0…3+, and one primary button that reads „Kész · a terv szerint" until he touches a number;
  - **rest** — the countdown as a **bar, never a ring** (`NKRestBar`; the Napkelte canon says the same from the
    other side: a circle here is a real clock), and above all **the verdict of the set just done** — record ·
    a terv fölött · pontosan a terv · a terv alatt, with the sentence behind it;
  - **the three questions** (Pumpa · érzed? / Ízületi fájdalom / Akarunk még?) — **once per exercise, after its
    last set**, never between sets. That is the rule the whole model is built around.
  Parity was the owner's catch on the first Lágy round, so it is the bar here: add and drop a set, correct one
  already logged, skip with the summary not punishing it, do it later, the note, finish early.
  `WorkoutSession` (BoopCore) is the model: **keyed by exercise id, never by position** — the web twin
  (`workoutState.ts`) assumed linear order in two places and logged sets against the wrong exercise when one was
  reordered. It is `Codable` and written to the **outbox folder** (his own unsent work, not the disposable
  cache), so a workout survives the phone locking, a crash and a relaunch. Every set, skip, debrief and finish
  goes out as an **outbox item** — a basement gym changes nothing.
  **The closing ceremony** (rebuilt in `mezo-r36n9.240`, spec
  [`2026-11-30-boop-unnepi-oldalak-design.md`](../superpowers/specs/2026-11-30-boop-unnepi-oldalak-design.md)): one
  2.7 s pass (`CeremonyPass` + `CeremonyClock`). The orb rises and fills, five gold stars light on an arc, then the
  verdict, numbers, record card and button arrive. A tap only finishes the pass. Reduce Motion and the review open
  settled. Stars, verdict and orb fill come from one value (`WorkoutResult`); the verdict **never shames**. Gold is
  only for stars and records. Points, levels and quests stay out. The painted sky scrolls away with the page.
  **Two bugs of round 4, found by the owner and fixed the same day:**
  - **A black screen after „Mentés · tovább".** The rest screen asked the **current** exercise for its last
    set — but answering the three questions moves the session to the *next* exercise while the rest runs on,
    so at that moment the current exercise had no logged set and the whole screen rendered nothing, with no
    way out of it. It now reads `WorkoutSession.lastLogged` — the most recent set **anywhere** in the session
    — and names the exercise when it is not the one in front of him. Three tests pin it.
  - **The rest clock froze at 0:00 behind the three questions**, because `remaining` read `step`, which is
    `.debrief` there. It reads the rest's own end instant now.

  **Round 4 (owner, 2026-11-17 — „hiányzik az indítás előtti rész", with the Lágy briefing beside it):**
  - **„Eligazítás" — the screen before the first set** (`Edzes/WorkoutBriefing.swift`), the Lágy briefing in
    Napkelte: the day's own title big, a sentence counting the exercises, working sets and muscles, the
    **time estimate** on a 0–90 minute axis (`NKTimeRange`, the server's own `durationEst` ±10 %, said out
    loud), three numbers, the one thing worth a warning (a kímélő-mód comeback, or an exercise the server
    marked), **„Mit vállalsz ma?"**, **„A mai sor"** with every exercise's photograph and muscle group, Boop's
    one line, and „Indulás · N küldetéssel". It is a full-screen cover outside the area-page system, like the
    player it leads into.
  - **A mission is a step the engine actually took** (`BoopCore/Train/Missions.swift`) — **not gamification**:
    the decision to hide the web app's quests stands, there are no points and no score. `trainMissions` reads
    the progression's own lever (weight up → *Túlterhelés*, reps up → *Több ismétlés*) and calls it a
    *Rekordkísérlet* when today's target would beat the exercise's record bar (the day record, else the all-time
    best: `RecordJudge`, `mezo-r36n9.235`). **A deload is never a mission** and nor is a hold, a first time on a
    day or a long-neglected day. **The card says where it stands and the
    button says what the tap does** (owner, 2026-11-17): a taken mission is lit, outlined in the hue and
    badged *✓ VÁLLALVA* with „Elengedem" under it; a released one has its photo and numbers faded and is
    badged *— ELENGEDVE*, its „Vállalom" staying at full strength because the action is live even when the
    mission is not. A filled button reading „Vállalom" had read as a command, so taking a mission on looked
    like switching it off. Two things of the Lágy version are deliberately
    missing because nothing real stands behind them: the per-mission **confidence percentage** (the engine
    computes nothing of the sort) and the quest vocabulary. **Letting a mission go** takes that exercise back to
    **last time's own numbers** (`TodayWorkout.withReleasedMissions`); with no last time it keeps the plan,
    because a lighter invented weight is exactly what this room must not print.
  - **Photographs, from the server's own catalog** (`NKRemoteThumb` / `NKRemoteBanner`, `BoopConfig.mediaURL`):
    124 of the 174 catalog rows have demo stills at `/exercises/<slug>-a.jpg` on the API's own origin. They are
    on the briefing's line-up, the mission cards, the Ma carousel, the player's head, the rest screen's
    „következik" row, the swap sheet and the technique sheet — toned like every other photo, with a gradient
    before any white type, and **every one of those views is correct with no photo at all**.
  - **Ma's session card carries the button** (`TodaySessionCard`): „Indítás" / „Folytatom", the running
    workout's progress as a bar with its percentage, and how many missions are taken. The **exercise cards were
    cut back to a photograph, the muscle group and the name** — the set plan and the engine's sentence moved to
    the briefing, where he reads them before he starts.
  - **The lifting screen's furniture is his** — the „2. szett / 6 · 1. gyakorlat / 2" counter and the
    „legutóbb…" line are **gone** (the strip above and the set list below say both), the **reserve is a third
    stepper directly under the weight and the reps**, all three a couple of points smaller, the sets are a
    **table** (`NKSetTable` + `NKSetRow`) — a header line and one row per set, each value in **its own cell**
    with the mark of how it went against the plan on the right, so the columns line up down the whole list
    (owner's second pass: *„ne csak odaírva"*). The weight is **centred** in its column, and the mark is a
    **tilted arrow**: green and up for a set that met the plan or beat it, red and down for one that fell
    short (`NK.good` / `NK.under`), with the gold medal, bigger than both, for a record. Arrows are the one
    SF family the Napkelte canon allows beside chevrons, and the rest screen's verdict card carries the same
    three marks so the card and the row agree at a glance. The row's left rail is the exercise's photograph
    and **its name alone** — the muscle group came off the top (owner: standing at the machine he knows what
    he is working) — and **everything else lives behind one „…"**: the note, the
    swap, the records, the technique, a set more or fewer, doing another exercise because the machine is
    taken, later, skip, and finishing the workout. There is exactly **one „…" on the screen**, and it sits
    **top right, level with the minimise chevron**: it lived beside the exercise for a round, which put it
    out of reach during the rest, where the exercise head is not on screen at all. `NKInlineStepper` put the
    reserve on one slim line instead of a third tall card.
    That menu also opens **„Eligazítás — a mai edzés"**: the briefing goes back over the running player so he
    can read the day again mid-workout, with its button reading „Vissza az edzéshez" and the mission toggles
    inert, because those decisions are already made.
  - **Typing, not only tapping**: weight, reps and reserve are fields (`NKStepper`'s `onSet`), because a stepper
    alone cannot enter 62,5 kg on a machine he has never used.
  - **„Foglalt a gép — mást csinálok most"** (`WorkoutSession.switchTo`) — the machine is taken, so he picks
    another exercise off today's list and carries on with it. The owner asked for exactly this instead of the
    reorder the round first shipped (*„ne is sorrend legyen, hanem simán lehessen másik gyakorlatot választani,
    ha épp foglalt a gép"*), and it is **not** a reorder: the plan's order stands, and when the chosen exercise
    is done the session returns to the first unfinished one after it. The rest is cleared on the switch —
    walking to another machine *is* the rest.
  - **The swap is live** (`TrainClient.changeExercise` → `POST /api/train/workouts/{id}/exercises`, scope
    `TODAY`). It is **the one write in the player that asks for a connection**, and it says so: the server mints
    the replacement row's id and every later set is addressed by it, so queueing it would mean queueing writes
    against an id that does not exist yet. A failure stays **in the sheet**, where he is still looking, rather
    than in a toast. The replacement keeps the old row's place and its logged sets but takes **its own** set
    plan (`WorkoutSession.swap(_:for:)`). Two bugs fell out of building it and are fixed: the app built **two
    `TrainClient`s** (one for the room, one inside `RitmusClient`), so the queue learned the server's workout id
    and the player never saw it — there is now one, passed in; and the player's own messages were raised on the
    room's toast, which lives **behind** this full-screen cover, so they were never seen.
  The area menu's **Gyakorlatok** tile took the dumbbell glyph: `ball-sun` draws as a plain filled circle on a
  dark tile, which read as a missing icon rather than an icon.
  Still a promise, and said so on the page: the custom workout, Gyakorlatok and Előzmények.
  **A review launch clears the workout in progress** (`RootView`, DEBUG preview only): it is written to the
  user's own folder, not to the preview's scratch root, so without that a workout left running sent the next
  launch straight into the player and the briefing could not be seen again. On his phone it stays on disk,
  which is the point of it.
  Simulator switches: `-previewHome edzes` (the room straight from the ring), `-previewEdzesRest YES` (a rest
  day), `-previewEdzesPlain YES` (the engine off — the state that must never print a weight), `-edzesTab <név>`.
  The preview day is five **real catalog exercises** with their real picture paths and a mix of levers, and the
  review answers `startWorkout`, the set/feedback/skip/finish writes and `changeWorkoutExercise` statefully, so
  the swap can be walked without a server.

- **Mezociklus tab, Mezociklusaim, detail pages, lifecycle (`mezo-r36n9.177`, shipped 2026-11-26).** The Edzés room's fourth tab is now **„Mezociklus"** (was „Blokk"); every visible „blokk" in the app became „mezociklus". Code: `ios/Boop/Edzes/Mezociklus/` (`MezoCurrentCard`, `MezociklusokPage`, `MezoDetailPage`, `MezoRestartSheet`, `MezoCloseSheet`, `MezoReportPage`, `MezoKit`, `Mezociklusok.swift`) over `ios/BoopKit/Sources/BoopCore/Train/Mezociklusok.swift` + `MezociklusokModel` + `MezoReportModel` and the `PlanClient` lifecycle calls (hand-decoded, like the rest of the builder). **Tab** (redesigned 2026-11-28, `mezo-r36n9.197.2` — see *Mezociklus tab redesign* below): on top the running card; the weekly-review card's duplicate „Blokk szerkesztése" button is gone; at the bottom two tiles „Mezociklusaim" and „Éves terv" (the old year-plan row is gone). **Mezociklusaim:** hero „MOST FUT" (weeks timeline with today lit, ring, body map), KÖVETKEZIK planned cards, SABLONJAIM carousel (body map, mini curve, „N×" run count), LEZÁRTAK ring cards; loading / empty („Még nincs mezociklusod — indíts egyet") / error / offline states — offline shows the cached list (`ServerCache`) with its age and disables actions with a stated reason. **Detail page** (any card): weeks curve, report teaser for closed runs, day carousel, muscle map. **Tapping never starts anything** — only the bottom bar does: Indítás (template / planned) or Újrafuttatás (closed) + Szerkesztés, with a confirm („A most futó „X" lezárul.") when a run is active; the running one is closed first with its report. **Restart sheet** „Újrakezded ma az 1. héttől?" with the toggle „A sablont is frissítem": ONE server step (`POST /api/train/mesocycles/{id}/restart`, `MesoTemplateService.restart`) — new active run today from week 1 with every phone edit, old run closed with its report, year-plan link kept; on failure nothing changes. **Close sheet** „Hogy sikerült? (nem kötelező)" → graphic **zárójelentés** (weeks plan vs actual, adherence ring, strength rows with records, own note, Boop's evaluation pending / ready / off — the AI review lands minutes later; the missed-workout count is shown only when computable from logged data). **Save-to-template** (`POST …/{id}/save-to-template`) overwrites the template with the run's current state (a legacy run without one gets one). **Template mode:** the builder opens as „SABLON SZERKESZTÉSE" and saves via `updateMesoTemplate`, never touching the running run. Server side is documented in [`train.md`](train.md) §4 (*Restart + save-to-template*). Final-review hardening: the restart sheet warns when a queued planned mezociklus falls into the new weeks and would be discarded (existing server rule); after a failed refresh the page stays in its offline state over the cache; Hungarian elative suffix (-ból/-ből) follows the title's vowel harmony (`mezoOf`). Handbook: `docs/boop-handbook/07-edzes/20-mezociklusaim.md`.
- **Ma tab redesign (`mezo-r36n9.197.3`, shipped 2026-11-28; spec [`2026-11-27-boop-edzes-ujratervezes-design.md`](../superpowers/specs/2026-11-27-boop-edzes-ujratervezes-design.md) §5.3, §6.1).** `EdzesRoom.ma`, top → bottom: **`maHero`** — an `NKPagedHero` whose page 1 (`maFront`) is the label (ma / pótlás / megvolt), FUT capsule + progress while running, the missions count, title, time line (or „keddi nap, ma pótolod"), the three stats (perc · gyakorlat · éles sorozat; stacked at accessibility sizes), one `NKCardActions` primary (Indítás / Folytatom on the hue capsule, „Megnézem a mai eredményt" white on a done day with a phone-side result) and the quiet links „Mégis a mai napot csinálom" / „Másik napot csinálok ma" (#129: inside the hero). Page 2 (`maLoadPage`) is „A mai terhelés" — body map + top-5 muscle rows (the old standalone block and its stat row are gone; the stats live on page 1). Page 1 is measured (`fixedSize` + `onGeometryChange` → `maFrontHeight`) so the pager has no empty band; with page 2 the height is `max(page 1, maLoadMinHeight 180 scaled)`. **`MaHeroKind.resolve(anotherDay:briefSession:briefDone:planWorkout:restDay:doneToday:)`** keeps the old card's order (picked other day unless done → brief session → plan workout → rest → none); `pages(hasLoad:)` — rest/none or no heat → 1. **`MaHeroPrimary.resolve(_:running:hasResult:)`** — a done day offers the result, never a start. Rest: „Pihenőnap" + `maNextSessionLine` („Következő: Alsó A · szerda", from the block's days, wrapping to next week). None: the brief's `maiCopy`, or the no-data line on a failure, or a calm loading line before the first answer. Then **`KovetkezikCard`** (moved under the hero), **„A mai gyakorlatok"** (`NKSectionCard`, `ExerciseCard` now `nkInnerCard`; offline brief-only list inside the same card), **„Hol tartasz"** (`NKSectionCard` + `onOpen` → Mezociklus tab; `shortTitle · N. hét mezoOf(weeks)` + `EdzesWeeksArc(compact: true)`), **„Az Edzés terület"** (`NKMenuGrid` in an `NKSectionCard`; its tiles already carry the inner fill), ask row. `TodaySessionCard` and the free-standing `quietLink` rows are gone. Tests: `BoopTests/EdzesMaTabTests.swift`.
- **Mezociklus tab redesign (`mezo-r36n9.197.2`, shipped 2026-11-28; spec [`2026-11-27-boop-edzes-ujratervezes-design.md`](../superpowers/specs/2026-11-27-boop-edzes-ujratervezes-design.md) §5.2, §6.1).** `EdzesRoom.blokk` renders, top → bottom: **`MezoHero`** (`Edzes/Mezociklus/MezoCurrentCard.swift`, which replaced `MezoCurrentCard` and `MezoPlannedCard`) — a `nkGlass(28)` card whose head carries the `NKMoreMenu` (Újraindítás · Lezárás (destructive) · Mentés a sablonba, #129); body per `MezoHeroState` (`.loading` · `.running(BlockPlan)` · `.none(planned:)` · `.failed(String)`), chosen by `MezoHeroState.resolve(block:firstAnswerArrived:failure:planned:)`: a block (fresh or cached) wins, then a failure, then `.none` only once `EdzesStore.blockAnswered` (set after the first `loadBlock` answer or failure) — no „Nincs futó mezociklusod" flash on a cold start. Running: title (wraps, `minimumScaleFactor(0.8)`, capped at `accessibility1` so a long word never breaks mid-word), „N. hét a M-ből · split", **`EdzesWeeksArc`** (`Edzes/EdzesWeeksArc.swift`, from `edzesTimeline(b)`; current week lit + phase name, past ticked, deload dashed; `compact: true` for the Ma tab in step 3; labels capped at `xxxLarge`), `NKCardActions` with Szerkesztés (the builder's zoom source), the offline line. None: „Nincs futó mezociklusod", the planned card's body as an `nkInnerCard`, Új mezociklus primary + Megnézem quiet. Then `WeekReviewEntrance` (unchanged), **„A heted"** (`NKSectionCard`; `DayCard` is now `nkInnerCard` with today ringed; carousel height `@ScaledMetric` 150, max 330), **„Izmok ezen a héten"** (`NKSectionCard` with `onOpen` → `BlockLoadPage`; **`EdzesMuscleBars`** (`Edzes/EdzesMuscleBars.swift`) over `muscleRows(_:top:)` — top 5 by sets + „+N további izomcsoport"; name above bar at accessibility sizes, where the week total moves from the head into the card), `MezoTiles`, ask row. The old „A MEZOCIKLUS TERHELÉSE" card is gone (its arc lives in the hero, its muscles in the new card). Kit: `NKFlowRow` gives an item wider than the row the row's width (so `NKHighlight`'s capsules wrap at XXXL instead of overflowing). Preview: `-previewEdzesState nincs|hiba|offline` in `PreviewTransport` (with `-preview shell -previewHome edzes -edzesTab Mezociklus`). Tests: `BoopTests/EdzesMezociklusTabTests.swift`.
- **Mezociklus sub-pages + sheets redesign (`mezo-r36n9.197.4`, shipped 2026-11-28; spec [`2026-11-27-boop-edzes-ujratervezes-design.md`](../superpowers/specs/2026-11-27-boop-edzes-ujratervezes-design.md) §5.4).** New shared pieces in `Edzes/Mezociklus/MezociklusokPage.swift`: **`MezoPageHero`** (a `nkGlass(28)` hero with the hue-tick head and an optional trailing `AnyView`) and **`MezoHeroTitle`** (wraps by word, `minimumScaleFactor(0.8)`, capped at `accessibility1`). **Mezociklusaim:** hero „Most fut" (title, week line, `EdzesWeeksArc`, front body map; tap → back to the tab), then `NKSectionCard`s Következik (rows with hairlines, the date tile an `nkInnerCard`), Sablonjaim (carousel, template cards `nkInnerCard`, count in the head), Lezártak (rows, newest first by `mezoCards`, count in the head); loading / failed now use the card's `NKBlockState`. **Detail:** hero „A hetek íve" with a `MezoTag` status (fut · következik · lezárt · sablon), `EdzesWeeksArc` + caption; cards Hogy sikerült (`onOpen` → report, `.chevron`), A hét napjai (day cards `nkInnerCard`), Mit kapnak az izmok; bottom bar unchanged. **Zárójelentés:** hero „Az eredmény" (ring + done/planned + records, reflowing to a column; Boop's first sentence via `mezoVerdictLine(_:limit:)`, or „Boop még írja az értékelését…" while pending), then the weeks, Erő, own note and Boop cards as `NKSectionCard`s (Boop's text no longer on a second glass). **Terhelés** (`EdzesBlokk.swift`): `BlockLoadPage` hero „Ezen a héten" (total, last week, both-sides body map, `EdzesMuscleBars` top 5; the cache age as the head's trailing), all muscle rows in one card; `MuscleWeeksPage` hero = **`MuscleWeeksChart`** (planned faint / done lit per week against `mrv`, current glowing), then A határai · Hol van · Hétről hétre (the old week rows) cards. **Sheets:** `MezoRestartSheet` stat row and template toggle, `MezoCloseSheet` note field each in an `nkInnerCard`; flows unchanged. Tests: `verdictLineIsTheFirstSentence`, `muscleWeeksChartReadsTheCurrentWeek` in `BoopTests/EdzesMezociklusTabTests.swift`.
- **Mezociklus életút (`mezo-r36n9.288.28`, shipped 2026-12-08).** The Mezociklus home replaces Mezociklusaim and the Edzés tab start page: four states (running · paused · planned-only · empty), pause with undo, resume with the new end date, delete that keeps the template and every logged workout, and the full editor (day pager with rename, per-exercise cards with reps/RIR and warnings, settings sheet, muscle cards, weeks editor). A run paused 14+ days puts one card on the Ma wall. `MezociklusokPage.swift` is gone — `MezoPageHero` / `MezoHeroTitle` now live in `Edzes/Mezociklus/MezoPageHero.swift`. Details: the dated entry at the top.
- **Workout flow rendrakás (`mezo-r36n9.197.5`, shipped 2026-11-28; spec [`2026-11-27-boop-edzes-ujratervezes-design.md`](../superpowers/specs/2026-11-27-boop-edzes-ujratervezes-design.md) §5.5).** Rule: no control moves (plan Task 5). `Edzes/WorkoutCards.swift`: `View.workoutCard(_ tone: WorkoutCardTone = .card, h:, v:, hue:)` paints a glass (`.card`), faint (`.quiet`) or hue-washed radius-28 (`.hero`) card in `.background`, `h`/`v` points past the frame — consecutive items are wrapped in a `VStack` with the parent's own spacing, so every frame stays identical; former `nkGlass` children inside a card became `nkInnerCard`. **Briefing:** hero = title + time range + stats; „A mai sor" card; warning / Boop cards aligned to the same edge. **Player:** exercise card (head, note, technique step card, top-pause line), quiet card for plan line + set table, rest: verdict card, set table quiet, Következik quiet; debrief: the three questions in one card; technique step: the head in a card. **Ceremony:** result hero (orb, verdict, counters, kcal — counters/kcal now inner), records and body-map cards. **Sheets:** note, set fix, exercise menu, pick, records, technique, briefing „miért", `RestEndSheet`, `GymSheet` (two cards) in cards; `WorkoutAsPlannedSheet` cards radius 24; `OtherDaySheet` and `SwapSheet` already card-per-row, unchanged. **Gate:** `frameProbe` on every control; 21 preview scenarios (lift, technique, rest, debrief, 7 player sheets, swap, briefing, ceremony, gym, rest-end, other-day, Megvolt) dumped before and after — diff empty.
- **Block builder alignment (`mezo-r36n9.197.6`, shipped 2026-11-28; spec [`2026-11-27-boop-edzes-ujratervezes-design.md`](../superpowers/specs/2026-11-27-boop-edzes-ujratervezes-design.md) §5.6, §5.7, §6.1).** `BuilderBlockView` (`EdzesTerv/BlockBuilderPage.swift`): „Edzésmód · az egész blokkra” (style tiles on `nkInnerCard(radius: 20)`, the chosen one hue-filled; one grid column at accessibility sizes), „Meddig tarthat egy edzés”, „Kapcsolók”, „Hétről hétre” (week bars + technique pills; trailing `N hét`) and „Izmonként” are `NKSectionCard`s — the loose mono headers and the per-block `nkGlass(26)` are gone. `BuilderMuscleCard` / `CoverageHintBox`: the hint box is `nkInnerCard(radius: 18)`, its „Hozzáadom” a quiet capsule (one white primary per card: the proposal's „Elfogadom”). Head: the block title wraps (`lineLimit(2)`) and the head is capped at `accessibility1`; the mode bar is capped at `xxxLarge` (fixed 62 pt buttons). `DayEditSettingsSheet.field` is an `NKSectionCard` with the „TE ÁLLÍTOTTAD” tag inside and a hue rim when overridden; „Kész” is white; `DayEditValueSheet`'s stepper group is `nkInnerCard`. `PlanStateView`'s title is capped at `accessibility1`. `EdzesRoom.gyakorlatok` / `.elozmenyek`: `NKNotLiveYet(glass: false)` inside `NKSectionCard("Gyakorlatok" | "Előzmények")`. Kit: `NKMono(_:wraps:)`, `NKBare` wraps its head at accessibility sizes, `NKNotLiveYet(glass:)`, `NKSheetFrame` title capped at `accessibility1`. No control, flow or order changed.
- **The block builder and the weekly review (`mezo-r36n9.83`, shipped 2026-11-19; plan
  [`2026-11-19-boop-blokk-epito.md`](../superpowers/plans/2026-11-19-boop-blokk-epito.md), look: the approved spike
  `spike/boop-blokk-epito`)** — on Edzés → **Blokk**: an entrance card (`WeekReviewEntrance`) with this week's proposal
  (*Átnézem* / *Elfogadom átnézés nélkül* = `acceptRest`; read-only "életbe lépett" once applied/auto-applied; nothing for the
  week when there is no proposal) and *Blokk szerkesztése*. Code: `ios/Boop/EdzesTerv/`, models in `BoopCore/Train/`.
  - **Builder** (`BlockBuilderPage`, full-screen cover at page level): own bar **Izmok · Napok · Blokk**, the scope in the
    head („EGY HÉT · IZMONKÉNT" / „A TELJES BLOKK · 6 HÉT"), one primary button — *Igazítsd a sávba* (every outside muscle's
    proposal) while any outside muscle has one, else *Mentés*. **Every number is the server evaluator's**: `BlockBuilderModel`
    keeps a `BlockDraft` and re-POSTs it to `evaluateMesoPlan` 300 ms after the last edit; an answer for an older draft is
    dropped, a failed one keeps the last numbers on screen ("frissül…"). Izmok: body map, a card per banded muscle (tier
    switch, half dial, spread, proposal + *Elfogadom* / *miért?*). Napok: day pills with minutes, steppers 1–8, and a technique chip that opens `TechniquePicker`. `WireCatalogItem.allowedTechniques` carries the server's reviewed palette into `DraftExercise` on load, add and swap; absent on an older server it falls back to the former stable/lengthened rule. `none` is always offered. Hammer Curl offers myo, rest-drop and drop; Hip Thrust offers the 2-second top hold; Overhead Press offers only straight sets. The quiet chip remains tappable so the dimmed choices and their reasons can be read. The day's challenge is a separate choice with its own eligibility rule (`mezo-r36n9.127`), and one challenge flag per day; a technique and challenge may coexist. The server revalidates saves. Session-cap warnings use the server's cap. Blokk: style
    four-way choice, the *Technikák* and *A heti javaslatot én hagyom jóvá* switches, week totals + per-muscle path, technique
    weeks (the planner's count when sent, else every loading week while on). **Save** writes only what changed, in order
    settings → re-read (a new style re-stamps rows) → tiers → changed days (`replaceDayExercises`, style trio carried by omission
    except `workingSets` joins `overrides` on a styled row, technique trio sent as drafted), stops at the first failure and says
    what was saved, then re-reads (a day save re-mints ids). Leaving with unsaved edits asks first.
  - **Weekly review deck** (`WeekReviewDeck`): a card per changing muscle (body order), a tile per line (kind mark, day + kind
    pills, from → to loudest, reason pills — 27 codes, unknown → no pill; unknown kind → plain from → to), per-tile accept /
    keep, card-level *Elfogadom mind* / *A többi marad*, the "nem változik" card, the summary card (ring, three tiles,
    per-muscle result, where it lands in the week). **Decisions are local until the summary** sends them once with `keepRest`
    for anything undecided; a 409 (week closed) re-reads and says so. A closed proposal opens read-only.
  - States: no running block, loading, load error with *Újra*, offline, decision expired, smallest width (SE 3rd gen), reduced
    motion (no deck/ring animation), VoiceOver labels on steppers, dial, tiles. DEBUG review without sign-in:
    `-previewBlokk YES` (+ `-previewBlokkOpen epito|het`, `-previewBlokkTab napok|blokk`, `-previewBlokkCard N`,
    `-previewBlokkState empty|loading|error|offline|applied`) over `PlanPreviewTransport` — whose evaluator is a fixture.
  - **The Napok day editor (`mezo-r36n9.116`, spec
    [`2026-11-20-boop-blokk-szerkeszto-design.md`](../superpowers/specs/2026-11-20-boop-blokk-szerkeszto-design.md) §6,
    look: the spike on `spike/boop-blokk-szerkeszto`; row layout `mezo-r36n9.138`, variant D of `spike/boop-nap-sorok`)** —
    each `BuilderDayCard` row is three lines. **Top:** ≡ handle (drag reorders through `BlockDraft.move`, no lift scale
    under reduced motion; VoiceOver *Feljebb/Lejjebb* actions), name, ⋯ menu (*Csere · Beállítások · Törlés*). **Cells:**
    three equal tiles, big numeral over the written-out word — `BuilderSetCell` *sorozat* is itself the 1–8 stepper (left
    half −, right half +, each ≥ 44 pt at 375 pt, `BlockDraft.step`; amber when the server's exercise cap warns),
    `BuilderValueCell` *ismétlés ⌄* / *tartalék ⌄* (0 amber) open the small editor `DayEditValueSheet` (sheet
    `.reps` / `.reserve`, fixed height 470 / 400): ismétlés *Legalább* / *Legfeljebb* 1–30 (min ≤ max, a min past the max
    lifts it, a max under the min lowers it) via `setRepRange`, tartalék 0–4 (*bukásig* at 0) via `setReserve`, the
    own-value line *Ezt te állítottad; az edzésmód nem írja felül.* + *Visszaállítom az edzésmódra* (`resetToStyle(day:at:key:)`,
    only that field's key; the settings sheet keeps the reset-all), *Kész*; detents `[.height(n), .large]`. The sorozat
    halves are labelled *Kevesebb / Több sorozat*, the cell adjustable only on an editable day; the name carries the
    settings as a VoiceOver action. A hue dot in a cell's corner marks the field in the row's `overrides` (`workingSets` /
    `repRange` / `targetRir`). **Pills** (`NKFlowRow`, wraps at 375 pt): the **sub-muscle** of the row's fine token
    (`DraftExercise.muscleKey` → `SubMuscles.name`, e.g. *Hát · középső*; the day's top chips stay coarse groups, volume
    still groups by `muscle`; a jump row says *ugrás · nem számít a sorozatokba* instead) and the technique chip. No
    animation on cells/editors under reduced motion. Delete leaves an undo line; a tap elsewhere on the row →
    `DayEditSettingsSheet` (rep range,
    reserve, starting weight, warm-ups, *TE ÁLLÍTOTTAD*, *Visszaállítom az edzésmódra*); ＋ → `DayEditAddSheet`
    (`mezo-r36n9.127`, reworked by `mezo-r36n9.372`): since 2026-12-10 it opens the **shared `ExerciseFinder`** (see the
    top entry; multi-select with the „{n} hozzáadása” bar, the server's `suggest(mode: "add")` feeds *Ajánlom* — nothing
    picked still means the week's under-band groups — and a pick keeps the suggested prescription); the old muscle dropdown
    (`DayEditMusclePanel`) and full list (`DayEditFullList`) are gone, the muscle chips and part pills live in the finder.
    ⋯ *Csere* → `DayEditSwapSheet`, the same finder in single-pick *replace until the end of the block* mode. The day card's top chips
    stay coarse groups with counts but are spelled by `SubMuscles.groupName` (*Mell*, *Comb*, *Combhajlító*, *Far* …) —
    as is every muscle word in the app now: the Izmok tab, the weekly review deck, cap warnings and the player (`muscleName`
    is the lower-case group name for running text; an exercise's own line in the player reads `SubMuscles.name`).
    Empty day line; the day of today's open workout
    (`BlockBuilderModel.lockedDay`, passed by `EdzesRoom`) is read-only; *Mentés* on a structurally changed day that a
    waiting weekly proposal touches (`pendingReviewDays`, from the proposals the load already read) asks *Függő heti
    javaslat* first. Indices of the evaluation (recommendations, cap warnings, proposals) are hidden while the line-up
    differs from the evaluated one (`indicesFresh`); a swapped/new row drops the weekly AI note (`aiNote(_:)`). The main
    button falls back to *Nincs változás* where *Nincs mit menteni* does not fit (`mezo-r36n9.118`). DEBUG (with
    `-previewBlokk YES -previewBlokkOpen epito -previewBlokkTab napok`): `-previewBlokkEdit
    default|menu|settings|reps|reserve|add|addEmpty|swap|undo|empty|locked|confirm` (*reps* / *reserve*: the first
    row's small ismétlés / tartalék editor; *add*: the finder with two sub-muscles picked,
    *addEmpty*: nothing picked; `addOpen` was removed with the dropdown), `-previewBlokkDay N` (day page),
    `-previewBlokkSuggest fail` (suggestions 503 → the full list with its one-line note).
  - **Coverage hints on the Izmok tab (`mezo-r36n9.114`, 2026-11-25; spec
    [`2026-11-25-boop-hianyjelzes-design.md`](../superpowers/specs/2026-11-25-boop-hianyjelzes-design.md), look: spike
    `spike/boop-hianyjelzes`, owner decision #59)** — after every successful evaluation `BlockBuilderModel` asks
    `PlanClient.coverage(blockId:days:)` (`POST /api/train/mesocycles/{id}/coverage`, `getBlockCoverage`, on the lenient
    `RawJSONClient`; `WireCoverage` drops an unreadable finding, a broken `lastTopSet` / `prescription` reads as absent) with
    each non-empty draft day as its weekday (0 = Monday), its catalogue ids lower-cased and the evaluator's
    `minutesEstimate`. The findings are keyed by group; between two answers only the **touched** groups hide (`weekday:catalogId`
    counts compared with the answer's basis — a set step or a reorder touches nothing; an added / removed / swapped row
    hides its own coarse group, a back row also the biceps, a chest / shoulder row also the triceps), the rest stay, and the
    glance keeps its room while the last answer has findings (no 176 → 200 → 176 jump); a failed read is silent (no
    findings, never an error). `coverageFinding(_:)` also hides a finding while the row taken with Hozzáadom is still on the
    draft (deleted by hand → the hint returns; stale undo entries are dropped on the next answer) and one whose proposal
    lands on the locked day; Tartás / untrained groups are the server's silence
    (not re-filtered). Screens (`BlockBuilderPage`): the glance line under the body map *„N hiányzó kiegészítő mozgás ›"*
    (steps to the next hinted card; the map shrinks to 176 pt while it shows), a hollow ring in the dot strip (amber when the
    muscle is also outside its band), and `CoverageHintBox` on `BuilderMuscleCard` after the band proposal: hairline outline,
    *KIEGÉSZÍTŐ MOZGÁS*, *miért?* (chevron toggle, the server's `whyText`), the verdict (head before „ — " white, the rest
    quieter), the proposal as `ExercisePickCard` with `footnote` *„csütörtök · 3 × 10–15"* (prescription, else
    `Prescription.fallback`), **Hozzáadom** (`acceptCoverage` → `BlockDraft.add(day:catalog:prescription:)` on the draft day of
    the proposal's weekday; the box becomes *„Hozzáadva csütörtökhöz · visszavonom"*, `undoCoverage` removes that row; a
    successful save clears the undo lines) and **Mást választok** (`DayEditSheet.add(day, muscles: finding.muscles)` on
    `coverageOtherDay` — the proposal's day, else the first open day training the group). No proposal → *„Ehhez most nem
    találtam olyan gyakorlatot, ami a termedben megvan…"* and only Mást választok. Never enables *Igazítsd a sávba*. DEBUG
    (with `-previewBlokk YES -previewBlokkOpen epito`): `-previewBlokkHiany list|why|added|none` — the fixture week's
    hamstrings hinge only (Építés) and its back rows only: Combhajlító + Hát hints, Mell silent (Tartás); *why*: the „miért?"
    open and the card scrolled to it, *added*: the leg curl taken, *none*: no hint (`PlanPreviewTransport.coverage`).
  - *(Removed from the app on 2026-12-27 with the old look, `mezo-r36n9.421.76`; the server side stays.)* **Új blokk — the
    new-block flow and the plan recommender (`mezo-r36n9.113`, S1 + S2, 2026-11-21; spec
    [`2026-11-20-boop-eves-terv-design.md`](../superpowers/specs/2026-11-20-boop-eves-terv-design.md) §5, plan
    [`2026-11-21-boop-eves-terv-s1-s2.md`](../superpowers/plans/2026-11-21-boop-eves-terv-s1-s2.md))** — the server ranks
    flawless candidates and names the fixes when nothing fits; `generate` → `createMesoTemplate` → `startMesoTemplate` starts
    the block (`SEASON_REQUIRED` without a season), and `discardMesocycle` deletes a never-trained one with its template.
    The model (`BoopCore/Train/NewBlockModel`) and some parts in `ios/Boop/EdzesTerv/UjBlokk/` still serve the Rutin wizard.
  - *(Removed from the app on 2026-12-27 with the old look, `mezo-r36n9.421.76`; the server side stays.)* **Éves terv — the year map and following it (S3+S4, `mezo-r36n9.113`, 2026-11-21; spec `2026-11-20-boop-eves-terv-design.md` §5, plan `2026-11-21-boop-eves-terv-s3-s4.md`).** The server lays out a 52-week plan of blocks (preview, create, patch, archive); a rule break is a warning, never a refusal, and the client does no date or rotation maths (`BoopCore/Train/YearPlanModel.swift`, still in the kit).
  - *(Removed from the app on 2026-12-27 with the old look, `mezo-r36n9.421.76`; the server side stays.)* **Következik + the pre-filled intake (S4).** The year plan's `next` block could be started from the Edzés room. A block started with `yearBlockId` on `startMesoTemplate` is linked to the year plan; a „Jövő hétfőn” block starts on its own day server-side (`PlannedBlockStarter`, see [`train.md`](train.md) §4 *Éves terv*), and the season then follows it ([`season.md`](season.md) §3.3).
  - **The identity-aware draft (`BlockDraft`, `BlockBuilderModel`; no wire ids in the editor).** A `DraftExercise.id` is a
    **local key** — the server's row id for a loaded row, `new-<uuid>` for one added in the draft; a swap keeps the row's key,
    technique (when the new exercise may carry it) and his picks; the ids are re-minted by every structural save, so the model
    re-reads the block after a save (`withKey`). `changes(since:)` compares the line-up **by key** (order, add, remove, swap
    and every field edit mark the day) and `carryEdits(onto:original:)` carries only his deltas onto a fresh read — a set-count
    delta is added to the server's value if the server moved too; a day whose line-up he changed keeps his line-up unless the
    fresh read already shows it (its save reached the server) — such a day is taken as the server has it; a matching line-up that only a removed-then-re-added (new) row mimics counts as taken only when every row holds his values, else his other edits on the day carry on.
    **The save-time `workingSets` rule:** on a styled block a loaded row sends `workingSets` in `overrides` only when its set
    count differs from the server's (the style stamps the rest); on an unstyled one a count he did not touch drops the key; a
    swapped or new row sends no wire id and its drafted values (`overrides`) as his; unstyled steps send no overrides.
    `BlockBuilderModel.suggest(...)` calls `getBlockExerciseSuggestions` (the model decides *add* vs *replace*, sends
    `dayCatalogIds` and the day index); a server-side 409 `TRAIN_DAY_WORKOUT_RUNNING` on a day save shows a running-day error
    and keeps the unsaved edits.
- **The technique and the challenge in the player (`mezo-r36n9.84`, 2026-11-19; spec
  [`2026-11-17-train-style-and-techniques-design.md`](../superpowers/specs/2026-11-17-train-style-and-techniques-design.md)
  §6.4/§6.6/§6.10, look: the round-7 spike on `spike/boop-blokk-epito`, owner OK 2026-11-19)** — the player reads
  T1–T3's prescription: `PrescribedSet.technique/restSec/legs/topHoldSec` and `TodayExercise.technique/challenge/challengeBest`
  (the BoopAPI contract copy was resynced; no new operation). The exercise head carries a **technique pill** (the
  builder's own `PlanMark`) and a **KIHÍVÁS** pill (`planWarn`); the planned technique set gets a line under its row.
  When the technique set is current a **step card** (`TechniqueStepCard`, lines built from the server's legs by
  `TechniqueLines`) lists the steps („Bukásig" · „30 mp pihenő" · „40 kg, ugyanannyi"). The main part opens a
  **`TechniqueRun`** in `WorkoutSession` (new steps `.techniqueRest`, `.leg`, `.partials`): the short rest counts
  down inside the card and moves on by itself, each leg is prefilled from what he **actually** lifted
  (`WorkoutSession.legDefaults`: 30 % off the real weight snapped down to 2,5 kg, „ugyanannyi" = his real reps), a myo
  mini-set below `minReps` ends the set, „Elég volt" stops early. The half reps are their own moment
  (`PartialsCounter`): a vertical wheel he drags up (`PartialsWheel`, since 2026-12-08; was a ring he tapped), the best to beat, gold when beaten; the debrief says „Új csúcs: 9 félismétlés ·
  eddig 7". **The set is queued once, when the technique is over**, with `technique` + `legs` (the parent row stays
  the main part, T2's rule); a skip / postpone / switch / finish mid-technique closes it first, and the player sends
  whatever sets are new by diffing logged ids (`sendNew`). A set added in the gym never repeats the technique. **Top hold (`top_pause`, `mezo-eiux9`)** is different: `liveTechnique` still shows its pill, but the final planned working set has no legs and `isTechnique` stays false. Before and during that set the player says "Minden ismétlés tetején tartsd meg 2 másodpercig." Logging appends one normal set with `technique=top_pause`, no `TechniqueRun` or extra timer; the completed row and reopened workout show "Fent megtartás · 2 mp". The optional `topHoldSec` decodes as nil from older caches. Extra sets do not inherit the technique. **Technique + challenge on one set** (owner 2026-11-19,
  `mezo-r36n9.98`/`.99`): the set's legs are the technique's, then a `partials` leg; `liveChallenge` = the technique
  set ends in partials; `TechniqueRun.position` lets „Elég volt" (`stopTechniqueSteps`) or a short myo mini jump over
  the remaining technique steps to the challenge. The
  rest between sets is now the plan's own `restSec` on a styled block (else 90 s). Simulator switch:
  `-previewEdzesTechnique YES` (rest drop on the first exercise, the challenge on the second, myo on the last).
  **Rest pause** (`SetTechnique.restPause`, wire `rest_pause`, `mezo-r36n9.125`, owner 2026-11-20): the owner's fixed
  20 + 4 × (10 s, 5). It rides the myo path — `mini` legs, `TechniqueLines` shares the myo branch — but its legs carry
  no `minReps`, so `WorkoutSession.logLeg` never ends it early; only „Elég volt" does. Offered wherever myo is
  (`allowedTechniques`), drawn with the myo mark. `BlockDraft.setTechnique(.restPause)` pins the row to
  `repMin = repMax = SetTechnique.restPauseReps` (20) and marks `repRange` his (the server pins it again on save);
  taking the technique off leaves the range.

- **The owner's ten findings on the player (`mezo-r36n9.147`, 2026-11-23; plan
  [`2026-11-23-boop-edzes-lejatszo-javitasok.md`](../superpowers/plans/2026-11-23-boop-edzes-lejatszo-javitasok.md),
  decisions #94–#95)** — one bundle, no visual round: **(1)** weight and reps are set on **`NKScale`**
  (`BoopDesign/Napkelte/Scale.swift`): a Canvas ruler sliding under a fixed pointer, **0,5 kg / 1 rep** steps, the
  plan's value as a dot on the ruler, a tap on the number still types, a selection haptic per step **only under the
  finger**; it replaces `NKStepper` in the lifting pads, the technique legs and the correction sheet (the reserve keeps
  `NKInlineStepper`). **(2)** `WorkoutSession.prefill(for:)` (pure, `WorkoutPrefillTests`): warm-ups and the first
  working set from the plan, every later working set from **the previous working set's real weight**, the plan's reps
  and reserve; the pad's tag says `TERV` / `ELŐZŐ`. **(3)** a persistent `TERV · 60 kg · 8 ismétlés · 2 tartalék` line
  under the pads, „ehhez még nincs ajánlott súly, az első alkalom után lesz" when the server sent none (his case: no
  identity has history yet, decision log). **(4)** a warm-up set gets a big `BEMELEGÍTŐ 1/2 · könnyű súllyal, 4
  ismétlés` line above the pads (the ladder's 4 reps read as a bug behind a 9 pt pill). **(5)** the note sheet has
  **Mentés** and a keyboard **Kész**, and the note is queued as **`.workoutNote` with `exerciseId`** when the sheet
  closes (`EdzesRoom.enqueueNote` → `TrainClient.sendNote` → `saveExerciseNote`); before this nothing ever enqueued that
  kind and the note died with the session. **(6)** the correction sheet gets the reserve. **(7)** the swap is said twice:
  `Ma mást csinálok helyette` (`.TODAY`) and `Lecserélem a blokkban is` (`.MESO`) — `PlayerSheet.swap(id, whole)`,
  `SwapSheet.wholeBlock`; the old „Végleg lecserélem" was the today swap mislabelled. **(8) A fresh plan reaches the
  running workout:** `EdzesStore.load(force:)` runs after a builder close, on „Indítás" and on `edzesTick`, and a fresh
  answer is merged into the running session by **`WorkoutSession.apply(plan:)`** (`WorkoutApplyPlanTests`: order, set
  plans, technique and the server's note follow the fresh plan; logged sets stay, even on a dropped row; a phone-typed
  note wins; the current exercise is kept once he lifted on it; another day's plan is ignored via the new
  `templateSessionId`). Server side `TrainService.replaceDayExercises` saves a **pure permutation in place**
  (`matchByIdentity`, ids kept — always, decision #94); add/remove/swap stay 409 `TRAIN_DAY_WORKOUT_RUNNING` while the
  workout runs; the builder's running day therefore keeps the handle, the cells and the settings and hides only add,
  Csere and Törlés (`BlockBuilderPage`, `lockLine` reworded). **(9)** the Ma card's done state is
  **`EdzesStore.doneToday`** (server `completed` dated today, `weekDoneDates`, or `finishedToday`) OR the brief's
  `done`; `finishWorkout` queues the finish and calls `RitmusEnvironment.sendNow()` **in one task** (no race with the
  enqueue), then reloads today + the brief; `onSent` bumps `edzesTick` on `.workoutStart`/`.workoutFinish`;
  `endWorkout` keeps the session as `workout-finished.json` so **„Megnézem a mai eredményt"** reopens
  `WorkoutCeremony(review: true)` with `finished.finishedAt` (settled, no note row); the wall's `edzes-megvolt` card carries
  `Megnézem` → the room, `PathBuilder` passes `s.done`, `SessionMove` says „Megvolt", the room's menu says „Megvolt ·
  A mai eredmény", and „Indítás" on a done day is refused on the phone before the server's 409. **(10)** progression:
  no change — the engine already references the heaviest set (train.md §Set recommendation engine).
- **(Superseded 2026-12-10 by the shared `ExerciseFinder`, `mezo-r36n9.372`: the list below — *Minden gyakorlat* search, `ExercisePickRow` — is gone; the chips, undo, reasons and gym link live on in the finder.)** **The reasoned swap sheet (`mezo-r36n9.66`, 2026-11-19; spec
  [`2026-11-17-boop-gyakorlatvalasztas-design.md`](../superpowers/specs/2026-11-17-boop-gyakorlatvalasztas-design.md)
  §6.2, look: the approved spike `spike/boop-gyakorlatcsere`)** — *Végleg lecserélem másikra* opens `Edzes/SwapSheet.swift`
  (full height): the chips *ehhez nincs eszközöm* / *nem esik jól*, a note line with *visszavonom*, **AJÁNLOM** with up to
  five server-ranked cards (`getExerciseSubstitutes`: name, `izom · típus`, the server's reason sentence, *Legutóbb: …* in the
  hue — a bodyweight top set reads „N ismétlés", never „0 kg" — or *Ezt még nem csináltad*; the first card lit), *Minden
  gyakorlat* expanding to a search field over the cached catalogue (same muscle first, accent- and case-blind) where a
  filtered-out row is dimmed with *nincs hozzá eszközöd* / *legutóbb fájt* and stays pickable, the footer line and *Mi van a
  termemben ›* (`WorkoutPlayer.onGym`; nil until the gym page lands → a „hamarosan" toast). The outgoing exercise's catalogue
  row is found **by name** (`catalogRow(named:in:)`, as the technique sheet does); without one both chips are hidden. The
  equipment chip runs `missingEdit(for:)`: a machine / Smith / specialty row marks that exercise missing, one portable kind is
  switched off, several ask which one (bench last); un-tapping a lit chip undoes every edit blocking it
  (`GymProfile.edits(blocking:)`). `EdzesStore.saveGym` (behind `markMissing/undoMissing` and the gym page) **re-reads the
  profile from the server before every write** and applies the edit to that (an edit from another device or run is never
  written over; a profile it cannot read is never written — the PUT replaces it whole), runs one write at a time, and on a
  refusal leaves the profile as the server last said it; both return the sentence to show. `setDiscomfort` records / clears
  the swap-time discomfort and keeps the flag on the session's exercise (`SessionExercise.discomfort`, saved with the
  session file), so the chip tells the truth after a relaunch. Each chip re-fetches the suggestions; chips and
  *visszavonom* ignore a second tap while one is in flight, and when the suggestions cannot be fetched both chips are
  disabled and dimmed (a change would show no effect). Today's exercises are left
  out of suggestions and list **by name** — the old filter compared catalogue ids with the workout's row ids and so never
  excluded anything on a real server. Loading says *Keresem…*; a failed fetch says *„Most nem érem el az ajánlásokat — a
  teljes listából választhatsz.”* over the plain list. The swap itself is unchanged (online, *Cserélem…*, rows disabled,
  „… — lecserélve"). Pure parts in `BoopCore/Train/SwapList.swift`. Simulator: `-previewEdzesSwap YES`
  (+ `-previewEdzesSwapAt N`, `-previewEdzesSwapFail YES`); the preview catalogue now carries the real catalogue's `gear` and
  type, and `PreviewTransport` answers suggestions with a toy ranker over it, keeping the gym profile and discomforts in memory.
- **„Mi van a termemben" (`mezo-r36n9.66`, 2026-11-19)** — `Edzes/GymSettings.swift`: the intro sentence, nine switches
  (the §6.1 labels, `EquipmentKind.label`) and *AMI KONKRÉTAN HIÁNYZIK* with a *mégis van* per marked exercise (names from the
  cached catalogue; one it no longer has reads „Törölt gyakorlat" but can still be undone). Opens from the room's
  *Beállítások* action and from the swap sheet's *Mi van a termemben ›* link — the latter **inside the player**
  (`WorkoutPlayer.gymSheet`, a `PlayerSheet.gym`), because the room cannot present while the player's cover is up. One
  source of truth: `EdzesStore.gym`. `GymEditor` shows a copy, sends every change through `EdzesStore.saveGym` (profile
  read from the server first, whole PUT, taken back by the store on a refusal) and re-reads the store's profile; each
  switch saves at once, a failed save puts the switch back and shows *„Nem sikerült elmenteni · Újra”*, and a profile that
  could not be read shows no switches at all (*„Most nem érem el a termed beállításait · Újra”*). Simulator:
  `-previewEdzesGym YES` (+ `-previewEdzesGymSeed YES` two kinds off and one exercise missing, `-previewEdzesGymFail YES`
  every save refused). `-previewEdzesSwapFail YES` makes the suggestion fetch fail (the plain-list fallback).
  Opening the swap sheet may **start the workout on the server** (the discomfort and suggestion calls address the workout
  by its server id, asked for idempotently like the swap itself — `serverWorkoutId`), and opening *Mi van a termemben* from
  the sheet **replaces the swap sheet** (one sheet at a time inside the player). The after-exercise three questions now go
  to the server exactly as tapped (`mezo-r36n9.67`, the server stores them 1-based).

- **A set correction reaches the server (`mezo-r36n9.96`, 2026-11-19)** — the correction sheet used to change the
  phone's session only (no `workoutSetEdit` item was ever queued, though the sheet said otherwise). Now the player
  collects the corrected sets while the sheet is open and, when it closes, the room queues one `workoutSetEdit` per
  set, naming it by **exercise + position** (`WorkoutSetEditPayload.exerciseId/setIndex`; `setId` stays optional for
  items queued by an older build). The item waits behind the set it corrects in the same outbox group, and
  `TrainClient` resolves the server's set id at send time: from the `logWorkoutSet` answer remembered in this run, or
  after a relaunch from `getWorkoutDetail`. Not found (for example a set logged before a swap, which the server keeps
  on the old row) → the item fails visibly with `TRAIN_SET_NOT_FOUND`. Legs are never sent with a correction, so a
  technique set's steps stay as logged.

- **The Étel room (B4 Étel, shipped 2026-11-13, `mezo-r36n9.14`; spec [`2026-11-13-boop-b4-etel-design.md`](../superpowers/specs/2026-11-13-boop-b4-etel-design.md) — owner decisions 8–21, plan [`2026-11-13-boop-b4-etel.md`](../superpowers/plans/2026-11-13-boop-b4-etel.md)).** The Fuel orb on Ma opens `EtelRoom` (`Etel/EtelRoom.swift`, kit `NKDrillPage` in the fuel hue with a food photo head `NKPhoto.konyha`, four capsule tabs **Ma · Receptek · Kamra · Hét**, last tab kept in `@SceneStorage`). One `EtelStore` (`Etel/EtelRoom.swift`, logic in pure `EtelLogic.swift`) loads day / plan / coach / photos / supplement stash independently, so one failing read never blanks the room. All server calls go through `FoodClient` (`BoopCore/Etel/`); the model types in `FoodModels.swift`. The server owns the rules (day plan, scoring, sensitivities); the phone shows them and never recomputes a verdict.
  - **The logged meal's page (`mezo-r36n9.227`, decisions #156 #165 #175 #177; `Etel/{MealDetailPage,MealScoreLogic,ScoreBlocks,ScoreDimensionDetail,GlucoseViews}.swift`, `BoopCore/Etel/GlucoseResponse.swift`).** A row on the Ma tab opens it as a full-screen cover on `NKAreaSubPage`. Napló and Hét do not open meals.
    - **Top to bottom:** the head (the meal's photo if it has one; eyebrow „Étkezés” / „Ital”; title) → pills (slot, time, „N tétel”, hidden at 0) and „EZ AZ ÉTKEZÉS” / „EZ AZ ITAL” with `EtelMacroTiles` → **BOOP ÉRTÉKELÉSE** „erre az étkezésre” → **MIBŐL ÁLL ÖSSZE**, always eight tiles → **VÉRCUKOR-VÁLASZ** → **MIBŐL ÁLLT** (recipe parts under „<recept> receptből”, then the other foods; no item count; at accessibility sizes the amount and kcal stand under the name). There is no spacer for the action bar, because the shared frame already ends in padding and landscape. The last two points, the stacked amounts and the shorter end differ from the spike and are accepted (#177).
    - **Words** (`MealScoreLogic`): headline = coach tagline → envelope tagline → „Erős étkezés.” (≥ 80) / „Jó alap.” (≥ 60) / „Van rajta mit javítani.”; with no score or tagline, „Ehhez az étkezéshez még nincs pontszám.”. Summary = coach → envelope → hidden. Tile and drawer names come from the app, so stored English labels never show. A missing or degraded dimension reads „—” („nincs adat” in VoiceOver), is never the weakest or strongest, and its drawer still opens.
    - **Drawers** (`MealDrawer`): a tile opens `ScoreDimensionDetail(subject: .meal)`, the whole blood-sugar card opens `GlucoseDetail`. Each is a real `.sheet(item:)` with one 0.85 detent, and the page blurs behind it (not animated with reduced motion). **At accessibility text sizes only the meal's dimension drawer stacks** its header, numbers and contributor rows (`ScoreSubject.stacks`; the name stops growing at accessibility 2). The owner chose „Csak az étkezésnél”, so the recipe keeps its layout.
    - **Blood-sugar response** (`glucoseResponse`): the retired web rule ported to Swift. There are three bands („alacsony” / „közepes” / „magas”) and never a glucose number or value axis; „magas” is lilac, never an error colour. No items → no card; a real 0 g of carbs → „alacsony”. Unknown sugar counts as 30 % of the carbs, and the drawer says so. Unknown fibre reads „nincs adat”, while a known 0 reads „0 g” (the calculation uses 0 for both). The drawer shows the curve, facts, MIT ÉRZEL MAJD, MOST and, except on the low band, LEGKÖZELEBB ÍGY LESZ LAPOSABB. `glucoseNext` picks its tips: the coach's tips, or the two best computed swaps when the coach sent none (`nil`); an empty coach list hides the section. **Low band (#165):** „Szép egyensúly” only with known fibre ≥ 4 g **and** known protein ≥ 15 g, otherwise „Enyhe válasz” / „Ez az étel várhatóan csak kicsit emeli meg a vércukrodat.”
    - **Javítás / Törlés:** Javítás opens the composer pre-filled and saves over the same meal; the page then shows its own toast and re-reads the meal by id. Törlés closes the page, and the room starts the deferred delete with „Visszavonás”. **Offline** both are disabled and dimmed under „Javítani és törölni net kell — most nincs.”, and an opaque `NK.ground` background with a soft top edge covers the page behind the line and the buttons, down to the bottom of the screen; it takes no touches (#175). Online that layer is not drawn.
  - **The Étel look (`mezo-r36n9.229`, 2026-12-02, decisions #187–#195; `Etel/{EtelLook,EtelMarks,EtelArt}.swift` + the page files, kit `BoopDesign/Napkelte/RoomLook.swift`).** The calm strength („Nyugodt", #189) in the two accepted spike rounds (#192, #193), carried to every Étel page. The first value of each spike `pick` is the shipped value; a value moved only for a measured contrast failure (meal picture 60 pt, not 68). **Colour roles:** a *meal tone* is a card surface (`EtelTone`: breakfast honey, morning snack peach, lunch green, afternoon snack coral, dinner rose, drinks mint; a „tízórai" snack is the morning one, any other snack hour before 12 too; skipped or still-ahead meals are *quiet*, the current one *lit*); a *macro colour* is only a data mark (`EtelPalette.dayMacro`: kcal green, protein coral, carbs honey, fat mint), always beside its word. Cards are opaque gradients with a matching edge, no blur or material. **Drawings:** 21 SVG food drawings (`EtelArt.xcassets`, generated by `ios/tools/genfood.py`) on a tone-coloured tile, shown where there is no photo; `EtelGroup.of` gives each of the 17 pantry groups its drawing, colour and card paint. **The score icon** is the orb with a spark, filled to the score („Szikrás gömb", #191; `EtelMarks`), always with the number beside it. **Ma:** the meal card's head carries the name, time, tone and the one-line kcal with its budget (beside the name where it fits, else under it; at accessibility sizes it may part); under it only the score, large (icon 30 pt, number 23 pt, growing with the text); macros in equal columns; each meal's kcal also small beside its time only in a card with several meals (`maRowShowsKcal`, #190); open and skipped windows show a drawing; the hero and drink/water cards have their own tone. **Receptek:** slot mix in meal tones, carousel cards in their recipe's tone with a 164 pt photo (large picture) or its drawing, library rows with an 84 pt picture and the score beside the name, names never broken inside a word. **Kamra:** group colour and drawing on rows, filter chips and the drawer's top card (the group's `deep` colour 25 % mixed with the ground); NOVA has its own blue-violet scale (`EtelMarks`, #E3F5FF → #C4E4FB → #93C0F7 → #B09DF8) and always its words or „NOVA n" (`theNovaMixKeepsItsWords`); add buttons tinted, 2 × 2 from xxLarge. **Hét:** bars start at zero and split protein · carbs · fat from the bottom by kcal share (4 · 4 · 9) with a legend (`HetBarStyle`: `.empty` dashed stub, `.gentle` outline, `.plain` green when the API sends 0 / 0 / 0, `.split`; today in a white frame); the target number only in the line above the chart; a day still ahead takes no tap and has no button trait; each bar's VoiceOver label adds its macro shares. The weekly menu and the shopping list wear meal tones, the menu's meals the recipe's photo or a drawing. **The pages the spike did not show** (recipe, meal, composer, capture, review, workshop, pantry add, skip, supplements, the three settings pages) get the same cards, macro colours and page end; the recipe evaluation keeps its graphics and layout; settings stay calm. **Drawers** (score, dimension, blood sugar, day drawer, swap, pantry): a sheet is its own presentation, so the room look is *handed to it* (`.environment(\.nkRoomLook, EtelLook.room)` on the content, and `EtelGround` as its ground), otherwise it falls back to the dark ground. **Readable small text:** secondary text is white at `EtelLook.soft` (90 %, full white with Increase Contrast; `.etelSoft`). White 70 % is the lowest that holds 4.5:1 on every Étel card, white below 70 % fails on them (50–65 % measured 3.3–4.4), so no small text on an Étel card goes below it; input placeholders are the one place kept lighter than typed text (70 %, 90 % on the pantry form's lighter field). Order, taps, labels, hints and traits of every page are unchanged from `main` except the plan's changes (the day-ahead rule and spoken bar labels above).
  - **Meal and recipe pictures (`mezo-r36n9.229`; `BoopCore/Etel/FoodPhotoStore.swift`, `EtelStore` in `Etel/EtelRoom.swift`).** **Store:** `FoodPhotoStore` (actor) keeps one folder per signed-in account, one file per picture with its bytes and ETag, at most 60 MB, oldest files first; a signed-out account's folder stays on disk for that account only; a late answer after a replace, delete, delete-all or account change is never stored. `FoodPhotoMiddleware` (the outermost client middleware, so the account folder is read before the token) sends `If-None-Match` and turns a 304 into the stored bytes; a 404 removes the stored picture; offline keeps it; a picture without an ETag is asked for in full. The generated client cannot express 304, so this is a `ClientMiddleware`; the contract is unchanged. **Downsampling** is off the main actor (`foodThumbnail`, ImageIO): row pictures at most 420 px, page-size ones 1400 px; at most four decode at once; the six newest large pictures stay in memory, a memory warning drops them. **Order:** a row (Ma, Receptek, menu) shows the meal's **own photo → its one recipe's photo → a drawing**; a meal that has its own photo never borrows one, not even while its own loads or fails; a meal is „one recipe" when every line is that recipe's „1 adag" line or one of its ingredients; display only, nothing is stored on the meal. The **meal page's head** shows the large picture of the own photo, else the one recipe's (`largeKey`), the row picture while it loads, and the painted sky when there is neither; the recipe page head and Receptek's carousel cards use the large picture, and only pictures that exist are asked for. Ma asks for one more existing request (the recipe list) and only the recipe photos its meals need, after the day is visible; the light reads (Hét, menu without photos) load none. Stored pictures show at once, also offline; saved *lists* (day, shelf, recipes) are still not kept (`mezo-r36n9.61`).
  - **Ma tab — redesigned 2026-11-27 (`mezo-r36n9.184`):** three tiers — a hero glass card (kcal ring + macro bars, paging to the day curve), one glass card per plan window (rows open `MealDetailPage`; Javítás = `FoodClient.updateMeal`, Törlés = deferred `FoodClient.deleteMeal` behind a 6 s „Visszavonás” toast), then Víz · Kiegészítők · Italok · ask row; see the milestone entry at the top. The two paragraphs below describe the earlier layout (kept for the budget, dimension and kímélő details that still hold). **Earlier layout** (`EtelMa`, `MealCard`, `DimensionSheet`): five numbered sections — **1** the day's budget (kcal headline + three macro bars; a kímélő GUIDANCE day shows "ma nincs kalóriakeret" and a "Kikapcsolom" button instead), **2** the day's plan (logged meals as photo cards with score and macros; the open windows from `GET /api/fuel/plan/{date}` with the MOST badge, the suggested recipe or ingredient tip, *Megeszem* / *Kihagyom* / camera), **3** ~~the next-meal tip~~ (removed 2026-11-21, `mezo-r36n9.135`), **4** víz (+250 / +500 ml, idempotent writes), **5** kiegészítők (one-tap group tick). A meal card opens the eight-dimension sheet (macro, micro, who, fat quality, NOVA, plant diversity, **energy density**, context — "Adag" is a recipe-only dimension; each shows what it measures, the server's own detail and the coach note). The processed-food line appears only as the coach's one quiet sentence when NOVA 3–4 carry more than half the meal's kcal; the phone adds no NOVA badge of its own. The headline wraps to two lines on long numbers (kit 38 pt); under 230 pt content width the dimension grid goes to two columns.
  - **Capture is offline-first** (`Etel/Composer.swift`, `PendingMeals.swift`, `PhotoCapture.swift`; `BoopCore/Etel/{MealDraft,FoodOutbox}.swift`). Five entrances — **Fotó · Szöveg · Vonalkód · Recept · Kamra** (plus **Szokásos**, below) — end in ONE editable draft (name, amount, delete per line; totals; sensitivity and "nincs adat" notes) and **nothing is saved without the owner's tap on *Mentem***. The draft is computed by the model through `draftMealFromAi` (a barcode-only capture never calls the model — the scanned product becomes the line). With no network the capture is parked in the **same `Outbox` as B3** (new `OutboxKind.mealDraft`; one queue, one backoff / age / failed machinery, flushed on foreground, net back and background; each meal is its own order group): the photo is stored as `meal-<uuid>.jpg` beside `queue.json` (the payload carries only the id), and when the net returns the draft is computed and parked as a **confirmation card** ("Jóváhagyásra vár" with *Mentem · Átnézem · Elvetem*) — the sender never saves a meal on its own. The capture keeps its own `capturedAt`, sent with the **phone's UTC offset, never `Z`** (`FlexibleISO8601Transcoder` writes the offset for every generated-client date; the server dates the meal by that offset, so a 00:30 Budapest meal sent as `Z` would land on the previous day) and a stable `clientRef`, so a retry after a lost answer creates no duplicate (§4, [`fuel.md`](fuel.md)). A capture older than 7 days is shown as failed with its values and photo kept (**Újra**), a refused save (400) says which shelf/recipe-tied lines may have been deleted and stays editable; a failed photo upload never fails or discards the meal (`hasPhoto` tells). The draft's lookup state is spoken honestly (`draftNotice`): lookup failed ≠ "unknown code" ≠ "no food found". Photos are JPEG downscaled to 1600 px (ImageIO); the camera needs `NSCameraUsageDescription` (`INFOPLIST_KEY_` in the app target, the only `project.pbxproj` change of the slice) and falls back to the photo library when it is absent or the device has no camera.
  - **Barcode** (`Etel/BarcodeScanner.swift`, `ServingConfirm.swift`): VisionKit `DataScannerViewController` (EAN-13 / EAN-8 / UPC-E, first code only, guarded `isSupported && isAvailable`) with a typed-code field that is always visible. The lookup (`lookupPantryItem`, response-level `source` OFF / CATALOG / NONE) shows the product with the owner's sensitivity line (no allergen data reads "nincs allergén-adat", never "free of"); a miss offers a label photo or words and the code rides along. The **serving confirmation is always shown** — 100 g / 1 adag / free grams (grams by default when the serving is missing, a CATALOG hit has no serving) — and scales the per-100 g facts; kcal absent ⇒ the line is marked needs-review, never a fabricated zero. **The live scan, the permission prompt and Fotó opening the camera were verified only in the simulator's typed-code path — they need a hands-on check on the phone** (§9).
  - **Sensitivities everywhere a food appears** (`BoopCore/Etel/SensitivityRules.swift`, mirror of the server's rules): the badge on a draft line, a shelf row, a recipe row or a suggestion is "Tej · Intolerancia: tartalmazza" style; an absent allergen key is **"nincs adat"**, an ALLERGY-level key with traces/unknown is warned, nothing ever reads "mentes". The profile is read once into the store; saving it in *Amit kerülök* reloads the room, so the tip cannot keep suggesting something just excluded.
  - **Photos** (`NKThumb`, `NKCardPhoto`): meal photos live on the server (`PUT/GET/DELETE /api/meal/{id}/photo`, `POST…`; recipe photos on `/api/recipe/{id}/image`), are fetched with revalidation (`ETag`, `no-cache`) and show on the Ma meal card, in the recipe row/detail and in Napló; the stored bytes are deleted with the meal / on replace (see [`fuel.md`](fuel.md), [`recipe.md`](recipe.md)).
  - **Cross-surface** (B4 Task 15, additive): Ma's timeline merges **food rows** in clock order after the B3 rows (`MaPhases.etelStations`: the next open window with a "kb. N kcal" budget sub line, or the first untaken supplement group, or one "Mind bevéve" row; a tap opens the room), `MaBelow` holds its own `EtelStore` loaded with the *light* read (`load(food:now:extras:false)` — day, plan, protocol; no coach, no photos) and re-reads the taken-supplement set from `UserDefaults` on every load so the two stores never disagree. The supplement clock is a daypart guess, shown hedged as "kb. 8:00" in the sub line (the 42 pt time column stays empty for it). **Napló** day detail gets "A NAP ÉTELEI": only meals with `hasPhoto`, photos fetched for those, one quiet line when a photo could not load (said only after the downloads finish), the section absent for a day with no photo meals. DEBUG launch flags for the room: `-etelTab`, `-etelSheet` (`kamra-item|kamra-estimated|kamra-catalog|add-link|add-label|add-manual|add-barcode|usuals|het-day|detail|import|text|workshop|cooked|cooked-filled|cooked-review`), `-etelReview other|added|facts` (with `cooked-review`), `-etelImportRun`, `-etelWorkshopAsk`, `-previewOpen barcode`, `-previewCode`, `-previewServing`, `previewFoodOffline` (see `ios/README.md`).
  - **The Étel room on the warm blocks (`mezo-r36n9.101`, 2026-11-19).** **Head:** no photo (owner, 2026-11-19 — the painted sky only, also on `DimensionSheet`); the orb's number is the mean score of today's meals (`etelDayPoints`); each tab speaks for itself (`etelTabVerdict`: Ma/Hét the day, Receptek the library, Kamra the shelf); corner actions *Étkezés rögzítése* + *Frissítés*; the area bar's Boop item. **Ma** (`EtelMa`): `NKHighlight` only for the kímélő card (the server's „Következik: …” tip is no longer shown here or on the Ma wall — owner, 2026-11-21, `mezo-r36n9.135`) → three capture tiles (Fotó · Leírom · Szokásos; the barcode stays in the composer and on Kamra) → `NKStatRow` *MA EDDIG* (`etelStats`) → *A NAP MENETE* (`etelDayCurve`: hourly 06–22, eaten up to "now", the open windows' budgets after it, drawn dashed via `NKCurve(planAfterNow:)` with a three-entry legend) → macro rows with "még N g" → the day's meals as rows (a logged one opened its details in place, today `MealDetailPage`; the window that is open now shows its suggestion + Megeszem/Kihagyom, a later one is one quiet line until tapped) → water → supplements → `NKAskRow`. **Receptek** (`EtelReceptek`): entrance tiles, the library numbers (`recipeStats`; a hero card since `.207`, below), search + slot chips, rows with pills (`EtelPill`) and the recipe's fit as `EtelScoreRing`; the sensitivity flags sit on their own line, so a long name never collides with them. **RecipeDetail**: pills, `EtelMacroTiles` per serving, *BOOP ÉRTÉKELÉSE* (since 2026-11-28 `RecipeScoreCard`: rosette, day block, 2×4 tiles → `ScoreDimensionDetail`, rank, tips, vote — see the milestone entry at the top; a cancelled load no longer leaves "unavailable", plus an *Újra*; since `mezo-r36n9.219` the server answers a never-evaluated recipe at once with `RecipeBreakdown.prosePending` — the card shows with the local `recipeVerdict` fallback and the quiet line „Boop most írja a részletes magyarázatot…", and `RecipeDetailSheet.pollProse` (a `.task(id: proseWriting)`, so closing the sheet cancels it) re-fetches every 8 s for at most 5.5 min by `RecipeProsePoll` (BoopTests `prosePollRunsOnlyWhileTheServerWritesAndNoSummaryArrived`); the vote is read before the written card is swapped in), *AMIRE FIGYELSZ* (`EtelAllergenRows`), numbered steps. **Kamra** (`EtelKamra`) and **PantryItemDetail**: category glyphs (`etelCategoryGlyph`), pills, the food's own score ring + breakdown, `EtelNovaScale`. The shared faces live in `Etel/EtelFaces.swift`. **The meal composer** (`Composer.swift`): one page carries time + photo + words at once (`MealTimeRow`: Most / fél órája / 1 / 2 órája / any moment of the last 6 days; the draft's day and window follow it — `MealComposerModel.setTime`); a photo with words goes up as one draft request; the working face is `MealScanView` (scan line + corner marks over the photo, the orb without one, stepped phrases, held ≥ 2.6 s by `minWorking`); the draft is a plate card (photo, time, `EtelMacroTiles`), the recipe and shelf pick lists carry the same `EtelSearchField` + `EtelFilterChips` as the Receptek / Kamra tabs (`filterRecipes`/`recipeSlots`, `filterShelf`/`shelfCategories`; cleared when the list changes — `mezo-r36n9.135`); one tile per line (glyph + name + source pill + kcal / a stepper for the amount / macro chips + *Leveszem*; a doubtful line has the amber border) and *HOZZÁTESZEK MÉG* — photo, recipe, shelf food, barcode or more words join the **same** draft (`addMore`, `addFromBoop`, `adding`). Review hooks: `-etelSheet compose`, `-etelCompose photo|scan|draft`.
  - **The Hét tab reads the server's day judgement (B6 Évad S2, 2026-11-21).** `EtelStore.loadWeek(food:evad:now:)`
    fetches `GET /api/seasons/adherence` for the same seven days beside `getFuelWeek` (`EvadClient.adherence`), and
    `hetWeek(…, adherence:)` takes each answered day's **judged** flag and **kímélő** excuse from the server — the one
    judgement the Évad tab and Boop's AI also use ([`season.md`](season.md) §3.7). A day the server did not answer
    (offline, refused, an older server) keeps the local rule (`!isToday && fuelMode == nil && consumed.kcal > 0` —
    identical by contract), so the tab never goes blank. The amber kcal pill still means „over 110 %"; the server's
    ±10 % band is the Évad summary's notion.
  - **The Hét tab in tiers on the calendar week (`mezo-r36n9.200`, 2026-11-27, decisions #130/#131).** `EtelStore.weekOffset` (0 = this week, never > 0, ≥ −52) + `stepWeek(_:food:evad:now:)`; `loadWeek` reads `getFuelWeek` from `etelWeekMonday(of:offset:)` (Monday 00:00 in the phone's zone) and asks the adherence judgement only up to `min(Sunday, now)`; another week's scores are cleared before the new week's are read. `hetWeek` marks days after `today` as `future` (no kcal, never judged, note „még előtted” — never „nincs rögzítés”), and carries `carbsG`/`fatG`/`trainingDay`; `HetWeek` adds the carb/fat means and targets, `containsToday`, `elapsedDays`, `loggedDays`, `trainingDays`, `closestDay` (≥ 2 judged days) and `rangeLabel` (`hetRangeLabel`: „november 23–29." / „november 30. – december 6."); `hetWeekAgo` names the offset. The tab: week stepper (SF chevrons, 44 pt) → hero glass card (`NKStatRow` over a paged kcal / protein `WeekBars`, dots; stacked at accessibility sizes and under VoiceOver) → `NKHighlight` → **A NAPOK** as a free-standing `NKCarousel` of glass day cards (no card around the row, #131; opens on today via the carousel's new `initial:`; future cards faint and disabled) → **A HÉT RÉSZLETEI** glass card (seven logged-day dots, three macro mean bars, edzésnap / kihagyott / kímélő / legközelebb a célhoz rows, the score-gap pill, the footnote). `WeekBars` gained `lit:` (the lit bar; a past week passes `.some(nil)`). The day sheet is unchanged.
  - **The Receptek and Kamra tabs in tiers (`mezo-r36n9.207`, 2026-11-28, decisions #119/#120/#131).** Both tabs drop the bare `NKBare` blocks for the Ma/Hét tiers: a private `card()` helper (`NKBare` + `.padding(16/12).nkGlass(24)`) per section and a hero glass card (`.nkGlass(28)`) on top. **Receptek** (`EtelReceptek`): hero *A RECEPTKÖNYVED* = `recipeStats` over `EtelMixBar(recipeSlotMix)` (the slot mix, lit from the first slot down) — shown only for a loaded, non-empty library; *ÚJ RECEPT* card (the four `recipeEntrances` tiles); *A LEGJOBBAK NEKED* = a free-standing `NKCarousel` (never inside a card, #131) of `recipeTopPicks` (scored recipes, best first, at most five; none below three scored), each a glass card with the photo (`NKCardPhoto`, glyph fallback), the score ring, slot · kcal · protein, one VoiceOver label, tap = `onOpen`; *A KÖNYVTÁRAD* card (search, slot chips, rows unchanged; trailing count). **Kamra** (`EtelKamra`): hero *A POLCOD* = `shelfStats` over `EtelMixBar(shelfNovaMix)` (NOVA 1–2 / 3 / 4 / unknown, empty groups left out, unknown drawn quiet white); *FELVESZEK EGYET* card (the four add chips, a 2 × 2 `Grid` at accessibility sizes); *A KAMRÁD* card (search, category chips, „Még N tétel", catalog; trailing count); *BEÁLLÍTÁSOK* card. At the accessibility text sizes the heroes stack their numbers one per line (`EtelHeroStats`, in place of `NKStatRow`'s three columns) and the *ÚJ RECEPT* tiles go one column with free height. `EtelMixBar`/`EtelMixPart`/`EtelHeroStats` live in `EtelReceptek.swift`; tests in `RecipeImportReviewTests` (`theTopPicks…`, `theSlotMix…`) and `EtelKamraTests` (`theProcessingMix…`).
  - **The Hét tab on the warm blocks (`mezo-r36n9.109`, 2026-11-19).** Head: `hetVerdict` (the week's mean kcal and whether it closed under or over the target, judged days only). Blocks: `NKHighlight` *A HÉT EGY MONDATBAN* from `hetObservation` (rule-based, judged days only, nothing under two: the protein gap when it hits at least half the days, else days >110 % of target, else ≥2 skipped days, else "rendben"); `NKStatRow` (`hetStats`); kcal + protein `WeekBars` with legend pills; day rows (weekday disc, pills — kcal/target amber when >110 %, protein lit when ≥90 % of target, még tart, kímélő, kihagyva — and the day's `EtelScoreRing`); details as pills. `HetDaySheet`: pills, four `NKLevelBar` macro rows against the target, meal rows with pills and score rings, the eyebrow as `hetDateLabel` ("november 18.").
  - **„Ezt főztem" + the shared review's three faces (`mezo-r36n9.63`, iOS half built 2026-11-19; spec [`2026-11-17-boop-ezt-foztem-design.md`](../superpowers/specs/2026-11-17-boop-ezt-foztem-design.md), plan [`2026-11-17-boop-ezt-foztem.md`](../superpowers/plans/2026-11-17-boop-ezt-foztem.md); screenshots `docs/superpowers/specs/assets/ezt-foztem/built/`).** Receptek's „ÚJ RECEPT" opens with the lit **„Ezt főztem"** tile (`recipeEntrances`, always shown). The capture sheet (`Etel/CookedCapture.swift`, state in `BoopCore/Etel/CookedCaptureModel.swift`): a text field, a mic row and a photo strip of up to six (camera or a multi-select library picker capped at the free slots, `PhotoCapture.photoLibrary(limit:)`; every photo re-encoded to JPEG), then **Elemzés** → `FoodClient.cooked(text:photos:)` (`POST /api/recipe/cooked`; the photo parts are sent as raw multipart parts with `Content-Type: image/jpeg` — the generated part type would say `application/octet-stream`, which the server refuses). Working face = `MealScanView` (first photo → scan line, text only → orb; still when motion is reduced) with its own phrases; `result: null` → „Ebből nem tudtam hozzávalókat kiolvasni."; failures keep the text and photos (offline: „Nincs net. A szöveged megmarad, próbáld újra."). **Dictation** (`BoopCore/Etel/Dictation.swift`, `VoiceDictation`) reuses `VoiceJournal`'s recorder + on-device recogniser but never uploads: a recording the phone could not write down is deleted; the transcript is appended to the field after stop; mic/speech denied or no on-device Hungarian → the row says so and the field still works (the microphone and speech `INFOPLIST_KEY_*` strings already existed — no project edit). The draft lands in the **same review every route ends in** (`ReviewBody`, now `Etel/RecipeReviewBody.swift`; logic `RecipeReview`/`reviewRowFace` in `RecipeImport.swift`, tested in `BoopTests/RecipeReviewTests.swift`): one tile per ingredient — state dot (tick / amber „?" / dashed „+"), name, the said phrase in quotes, facts as pills (`felveszem a kamrádba`, `ez az?`, `mennyiség?`, `írd be a mennyiséget`, `nincs a kamrádban`, `becsült`, `saját adat`), a stepper whose unit is the food's own basis unit as a fixed label once the row has a food, and the actions **Ez az · Másik · Kiveszem** (confirm) / **+ Kamrába · Másik · Kiveszem** (missing); a waiting row has the amber border and holds both save buttons. **Mind rendben** confirms every waiting row except one with no amount (an unstated amount arrives as 0 and must be typed — the server refuses 0). **Másik** (`ReviewOtherPicker`) lists the server's runners-up, then searches the shelf (his own unreviewed foods included) and the shared catalog; a pick rebinds the row and converts the amount with `reviewAmount` (the phone's mirror of the server's `PantryUnits`: same family exact, g↔ml or a piece = doubtful). **+ Kamrába** → `quickAddPantry(name:)` (spinner „Felveszem…", a second tap ignored, 409 opens `PantryAddSheet(.manual)` prefilled with the name over the review, other failures say so with „Újra"); the row then shows only `becsült` and a quiet **„Tápérték megadása"** link — no numbers on the row — which opens kcal / fehérje / szénh. / zsír per 100 g/ml prefilled; **Kész** saves only a change through `setFacts` (`PUT /api/pantry/{id}` without a source → the server stops calling it an estimate; tag → `saját adat`), **Minden adat a kamrában** opens the full pantry form in replacing mode. Exits **Mentem a receptjeim közé** and **Mentem, és rögzítem mára** (save, then `EtelStore.logRecipe` for one serving, one toast). Every save of one review carries one `NewRecipe.clientRef` (sent as `RecipeRequest.clientRef`), and a saved review never saves again. The link/text/photo import and the workshop get the same faces (the workshop row's state is phone-derived: shelf id → matched, none → missing).
  - **Kamra: the food score, `becsült` and „Pontosítom" (`mezo-r36n9.63` / `.101`).** Shelf and catalog rows carry the server's own `score` (`IngredientResponse.score` / `PantryCatalogEntry.score`, ring via `etelPoints`; nil = „–", never 0) and `estimated`; the item page's breakdown comes from `FoodClient.pantryBreakdown` (`getPantryItemBreakdown` by shelf id, `getPantryCatalogBreakdown` by catalog id; five dimensions, no prose). The DEBUG stand-in scores are gone. An estimated food wears an `EtelPill("becsült", .warn)` on its row and page, and the page has a **PONTOSÍTOM** card (Vonalkód / Címkefotó / Kézzel) that opens `PantryAddSheet(route:, replacing:)` — `PantryAddModel.Mode.replacing` saves through `FoodClient.replaceFood` (`PUT /api/pantry/{id}` with the reader's `source` and barcode), never a second food; a reader that brings no name keeps the food's own.
  - **Not in B4 (honest list):** the scanned barcode is not saved on the meal, so a code photographed once is a miss again next time (follow-up bd issue); no thumbnail on Ma's timeline meal rows; the shelf is read-only apart from add (no edit/delete of a food); Hét cannot name *which* meal was skipped (the week rollup carries only skipped kcal); `recipe.timesLogged` is always 0 so iOS does not show it; ~~no link-an-unmatched-ingredient-to-a-food step in the import review~~ (built by „Ezt főztem": „Másik" and „+ Kamrába").

- **Sign-in** (`SignInView`): e-mail + password; Hungarian problems under each field, cleared on edit;
  server errors in a peach card (wrong password, offline after 20 s, server error). "Van meghívókódom"
  → **Register** (`RegisterView`): invite code, name, e-mail, password (8–72); used invite and taken
  e-mail show under their own field.
- **Onboarding** (`OnboardingFlow`): Pár adat rólad (sex, height ruler, birth date wheel) → Mennyi ma?
  (weight ruler, 0,1 kg) → "Szia, Boop vagyok" → shell. Resumes at the right step after an interruption.
- **Shell** (`ShellView`): superseded by B2 — see **The spine (B2 Gerinc)** above.
- **Connect Health + calendar** (`ConnectFlow`, S2): after the first weigh-in, and from Nap's
  "Kössük össze az Egészséget és a naptárat" row. *Kössük össze* lists Apple Egészség and Naptár, hints to
  pick the full data range on the iPhone's Health sheet (iOS 26 offers "last 30 days" vs "all"), then asks
  Health (read: sleep, steps, active energy, heart rate, resting HR, workouts) and calendar (full access,
  read-only). *Behúzom az elmúlt 60 napot* fills Boop's orb with the progress and the live counts, then says
  "Megvan: *58 éjszaka*, 60 nap mozgás és 21 edzés." No Health data → a peach card with where to switch
  it on (Egészség app › Megosztás › Appok › Atlas); calendar refused → a line with Beállítások › Atlas ›
  Naptárak; the other source still syncs; "Most kihagyom" always leaves.
- **Nap card** once connected: "Beérkezett adatok" with the counts chip — everything synced so far
  (`HealthSync.totals`: distinct night dates / day dates / workout ids kept per user, so re-sent records
  count once; a phone synced before totals existed re-reads the 60 days once, `mezo-r36n9.5`) — and one status chip
  (frissítem… · nem sikerült frissíteni · naptár: nincs engedély · frissítve HH:mm); tapping refreshes.
- **Refresh on open**: every return to the foreground re-syncs (10-minute debounce); a calendar change
  re-sends yesterday … today + 8 (B7 K1). **B1:** the code also wakes on new Health data in the background (`HKObserverQuery` +
  background delivery) — present but **unverified on a device** (the free team accepts the entitlement; verification is the paid-team follow-up `mezo-r36n9.19`).

### Action cards (`mezo-r36n9.407`, 2026-12-12)

- **Data:** `BoopCore/Chat/ChatAction.swift` (lenient: an unknown type is not drawn, an unknown state cannot be tapped),
  `ChatActionText.swift` (every word and number of a card, plus the edit helpers), `ChatStore2.confirm / undo / dismiss /
  reopen`. Nothing is optimistic: a card turns *Kész* when the server says so.
- **View:** `BoopChat/ChatActionCard.swift` under the answer in `ChatAnswerView`. Two or more untapped cards of one answer
  are one card with one tap (each row can be opened and left out); closed ones are rows of their own. Guessed amounts are
  coloured and start with „kb.”; an amount he sets is no longer a guess.
- **Refresh:** `RitmusEnvironment.cardWritten` raises the area's existing tick (food, weight, workouts, the day), so the
  screens re-read as after a delivery from the phone's own queue.
- **Open a screen:** `VilagosShell.openScreen`, a closed list: ma, naplo, edzes, test, etel, alvas, suly, testadatok, a_heted.
- **Edits live above the cards** (`ChatActionCards.edited`, by card id), so they survive when one of several cards closes
  and the rest redraws as a single card. `ChatActionText.writable` turns the button off when an edit leaves nothing to
  write (emptied text, unchanged start); a 400 asks him to look at the value, not to try again.
- **Offline:** the card shows, its button does not work. Cards never enter the outbox.
- **Plan cards (`mezo-r36n9.414`):** `BoopChat/ChatPlanCards.swift`. Each is a card of its own (never in the shared one);
  a recipe and a week open on a page (`ChatPlanPage`, servings and amounts can be changed there); what moved since the
  previous card carries „változott”. A menu day is named by its date: a day without meals is missing from the list. „Kérek másikat” sends a message in his name.
- **Rutin hand-over:** „Átnézem a végigvezetőben” never calls the server. `ChatAction.rutinDraft` → `RutinDraft(chat:)` →
  `RutinHub.chatLaunch` saves it as the half-done draft and opens the wizard on the summary; a half-done one asks first
  („Lecseréled a félbehagyott Rutinodat?”), a Rutin changed since gets a toast. The talk picks no programme, so a new one
  cannot be approved until he does (`RutinDraft.needsProgramme` → the muscle step).
- **A goal or pace picked in the wizard drops the draft's target weight** (`RTModel.goal / pace`); it used to win silently.
- **Everyday cards (`mezo-r36n9.417`):** `BoopChat/ChatDailyCards.swift` for the ones that stand alone (tick, supplement,
  food settings, fix, remove); sport, event and pantry share the daily card. A tick row switches off with a tap
  (`ChatActionText.toggling`). A deletion's button is red; easing a sensitivity asks once more in an alert.
  A supplement moved onto a taken daypart keeps its card and says so (`ChatActionProblem.refused`).
- **Weekly menu:** `KVWeekCard` on `KajaPage` opens the menu and the list (`HiddenAreas` no longer hides `.menu`); a menu card
  that is done has „Megnyitom a listát”.
- **Plan refresh:** `RitmusEnvironment.planCardTick` → `PlanCardTriggers` in `RootView` (habits, experiments, menu and list).
- **Simulator:** `-preview shell -previewLayer chat -previewOpen chatCards -chatCard move|meal|multi|more|skips|states|habit|habit2|experiment|recipe|menu|rutin|plans|tick|sport|event|shelf|supplement|settings|weaken|fix|remove|dailydone` (the Rutin hand-over needs `-evadState empty`),
  `-chatCardEdit YES`, `-chatCardFail YES`, `-previewOffline YES`.

### Szokások — the two habit chains (`mezo-r36n9.380`, S1–S3 2026-12-11, `SzokasokFeature` on by default; `-szokasokEnabled NO` hides it)

The **Reggeli lánc** and the **Esti lánc** (habit stacking: each habit „miután" the one before). **Ma** shows a card
under „A mai napod” (`MaSection.szokasok`, today only; order since mezo-r36n9.400): the two chains side by side, each with a filling ring
(one segment per habit) and its forgiving streak („N nap" or „Kezdjük újra", this week's seven dots, a hollow dot = the
forgiven miss), and below them the habit that comes next in the leading chain — the morning until 18:00 (or until the
Esti reminder when that is earlier), then the evening. A manual habit gets **„Megvan"** (ticks at once, offline into the outbox as
`OutboxKind.habitTick`), a derived one **„Rögzítem"** (opens the room that records it: Súly, Étel, Mozgás, Alvás), and an
end-of-day or next-morning one no button („este dől el", „holnap reggel az alvásodból derül ki"). After a tick a habit
anchored to it comes next. A complete chain shows „Tökéletes reggel/este" with his celebration line and a success haptic.
No chains yet → „Építsd fel a reggeli láncod", which opens the **wizard**. The card opens the **Szokások
room**: a hero with both rings and best streaks, then each chain as a rope of its habits (tick circle — manual ones tap to
tick or undo — „adatból" badge, what it follows, strength %), „Tegnap is megvolt?" on yesterday's manual habits, and a
note when a chain holds more than five. A habit opens its **page**: the recipe sentence, „Mennyire megy már magától"
(four stages from `getHabitFormation`; „Még gyűlik az adat: N ismétlés a becslésig" under the minimum; „még 3–6 hét";
„Beérett: magától megy. Láncolj rá újat."), the last 8 weeks and what helps it (same time of day, the anchor,
regularity). State: `HabitStore` (`BoopCore/Szokasok/`, cache `szokasok/day`, cache first, fresh behind; a refused tick
rolls back with a quiet line; after midnight the next tick refreshes the new day first). Code `ios/Boop/Szokasok/`.
DEBUG: `-preview shell -szokasokEnabled YES [-szokasokPreview empty|complete]`.

**S2 — build, edit, remind, suggest.** The **wizard** (`SzokasVarazslo` + `SzokasWizardParts`, look = the approved spike
round 3) runs seven steps — lánc · horgony · pici tett · nehézség · pipálás · ünneplés · vállalom — over a `HabitDraft`
(`BoopCore/Szokasok/HabitDraft.swift`) saved to `szokas-draft.json` in the account folder after every change, so closing
it („Félbehagyom") keeps what he chose and the next open resumes. The recipe sentence fills live; every choice has a
„miért?" line with reserved height (nothing jumps); the effort step's gauge floats above „Tovább" and shrinks while the
page scrolls; a full chain (5) makes him pick which habit rests (`updateDef(isActive:false)` after the create, 2026-12-22).
„Vállalom" → `HabitStore.save` (park → create or patch → clear the draft → refresh) and a success haptic. Opens from
Ma's empty card, the room's „Új szokás" tile and „Új szokás ebbe a láncba". **Editing** a habit is the same wizard in
edit mode (opens at the last step, back walks every field, „Mentem"; the habit keeps its place, streak and ticks). The
**chain editor** (`LancSzerkeszto`, the „Lánc szerkesztése" button at the bottom of each chain in the room): rename, pause (a paused chain is out of the day
and does not break the streak), reorder with up/down buttons — `ChainEdit.move` re-hangs every habit that followed its
old predecessor (and the old head) on its new one, so the „Miután …" lines stay true — and delete with two taps.
**Resting one habit** (`mezo-r36n9.421.51`, 2026-12-23): „Pihenjen" takes a habit out of the day at once, its past
kept; the chain's `SzChainView.resting` are listed under „Most pihen" with „Visszakapcsolom", which brings it back to its old
place. A full chain (five) wakes nothing and says to rest another first. The server wants every living id in a reorder, so
the resting ones go along; it cuts the links to a resting habit, so `ChainEdit.linksResting` / `linksWaking` hang the next one
on the right one. Links (`SzLink`) go only to habits with the „FOGG" recipe: the server refuses them on built-in ones
(`mezo-r36n9.421.57`). A failure is said at the habit he tapped, and the page then reads what the server has.
Review: `-szokasokPreview resting`, `-pSzOpen lanc|lancEste`.
**Reminders** (`SzokasReminders`, `HabitReminders`): „Indul a reggeli láncod" at the Rutin wake + 10 min and „Jön az
esti láncod" at bed − 60 min (06:30 / 22:30 without a Rutin), each switchable and with his own time in the room's
Emlékeztetők group (`szokas-emlekezteto.json`). They are their own one-time notification family (`boop.szokas.*`,
seven days ahead, rebuilt after every tick, on app open and in the background), like the check-in nudges — not the
hidden Emlékeztetők family; today's is left out once the chain has nothing left to do now; a tap opens the room.
**„Boop javasol"** (`BoopJavasolSheet`, the room's second tile): a few AI ideas per chain (`suggestHabits`); a tap opens
the wizard filled in at step 2; no answer → „Most nem érek rá javasolni".

**S3 — the Rutin and the Szakértők build chains too.** The Rutin wizard has a 22nd numbered step **„A láncaid”**
(`RutinStep.lancaid`, after `.alvas`; `RutinLancaid.swift`): `LancaidProposal.make(goal:existing:)` (BoopCore) keeps his
habits first and adds only the missing core ones — morning `weight_logged_today`, `breakfast_protein`; evening
`no_stim_after`, `last_meal_before` (not for lean bulk / bulk); waking and bedtime are not proposed (owner 2026-12-11) — never
past five; „Így jó” · „Átírom” (tap a new bead to leave it out) · „Most kihagyom” land in `RutinDraft.lancaid`
(`LancaidChoice`; draft **version 3**: a v2 draft past the old „Alvás” page moves one step on, a v1 draft takes both
shifts). With the feature off, `next`/`back` step over it. The approve page gets a „Szokásláncok: N új szokás” row; after
a successful approve `HabitStore.applyLancaid(LancaidPlan)` creates a missing Reggeli/Esti chain and each new habit
behind the ones already there (idempotent: a habit whose reading is already in the chain is skipped). They go in like the
built-in habits, with **no recipe** (no `framework`, link or celebration): the server refuses a FOGG recipe without an
anchor and a celebration, and he wrote neither; the „miután: …” line comes from the place in the chain
(`mezo-r36n9.421.52`; until 2026-12-23 every one was refused). A chain he filled to five meanwhile takes
no more (the rest of the plan is let go), and nothing is sent when the read before the run failed. A failure
leaves the plan in `szokas-lancaid.json` and Ma's Szokások card shows „Fejezd be a láncaid” with „Befejezem”. The
**Rutin page** gets a Szokások tile (two small rings + streaks) that pushes the room. The **Szakértők „Megtartom”**
opens the wizard pre-filled (`HabitDraft.kept(title:hints:chains:)`: evening chain when the experiment's title, metric
label or body names the night — bed, screen, phone, caffeine, dinner, reading, „este” — else morning; anchored after the
chain's last habit; opens on „Vállalom”); the card then says „Rögzítve · beépült a láncodba” if it was saved, else
„Rögzítve”. `HabitStore.save` now creates a missing MORNING/EVENING chain before the habit (a first habit or a never-built
evening chain used to fail with a wrong „no connection” line).
Both `applyLancaid` and `save` read the server first when the chain is not loaded — the server always seeds `MORNING`/
`EVENING` chains, so building on an empty `chains` would duplicate them — and `applyLancaid` runs one at a time
(`lancaidRunning`; Ma hides „Befejezem" meanwhile). Paused habits' readings (`HabitStore.restingMetrics`) are never
proposed again; changing a running Rutin (`RutinDraft(modifying:)`) sets `lancaid = .skip`, so it leaves his chains alone.
A „Megtartom" wizard opened while he has a half-done habit draft never saves over or clears it (`keepsDraft`,
`save(_:clearingDraft:)`). Pausing a chain keeps its streak since `mezo-r36n9.397` (server pause periods, `habit.md`).
**Minors (`mezo-r36n9.398`):** a kept habit starts with `HabitDraft.defaultCelebration` (the kept wizard opens past the
celebration step); kept-and-built experiments persist (`HabitStore.builtInExperiments` / `markBuiltIn`,
`szokas-beepult.json`), so the card still reads „beépült a láncodba” after a relaunch; Ma's „N szokás még nem került be”
counts only what is still missing (`HabitStore.lancaidRemaining`: a reading already in a chain or resting is not counted);
a Rutin draft saved on the Láncaid step reopens past it when the feature is off (`RutinStep.resume(index:lancaidOn:)`);
the chain reminders' permission is also asked after the first saved habit and after the Láncaid chains are created, not
only from the room's toggle.

## 3. Architecture & data flow

- **Room look — a room may wear its own paint (`mezo-r36n9.229`, 2026-12-02; `BoopDesign/Napkelte/RoomLook.swift`).** `NKRoomLook` is an environment value (`\.nkRoomLook`); **every field defaults to today's look**, so a room that sets nothing is pixel-identical (`RoomLookTests.defaultsAreTodaysLook`; the Pénz, Energia, Alvás and Nap rooms were compared against a plain `main` build: 0 pixels differ by more than 3/255). Fields: `card` (`NKCardPaint`: an opaque gradient and edge; nil = white 7 % glass; read by `nkGlass`), `ground` (nil = the sky's deep ground), `accent` (the section head's tick and glyph) and `hot` (a lit number), `soft` (secondary text opacity: never below the element's own, full with Increase Contrast; `softNeverGoesBelowTheElementsOwn`), `naturalPhotos` (photos untoned; head photos stay toned), `landOpacity` and `landFades` (the mirrored land, faded at its lower edge so the page does not end in a line), `headInk` and `headShade` (the area head's name and icons on the light top of the sky, a soft shade behind its words and a dark patch behind the orb's number), `proseScales` (`NKHueText` grows with the text size). It reaches `NKGlass`, `NKBare`/`NKSectionCard` heads, `NKArea` heads, `Frames` and `Landscape`. Only Étel sets it (`EtelLook.room`, on `EtelRoom`, the weekly menu wherever it opens, the composer wherever it opens, and every drawer that is its own sheet). A sheet is a separate presentation: the look has to be handed to it.

- **B1 · Adatalap (shipped 2026-11-11 on the FREE Apple team, `mezo-r36n9.11`; plan [`2026-11-11-boop-b1-adatalap.md`](../superpowers/plans/2026-11-11-boop-b1-adatalap.md))** — the data foundation:
  - **Hybrid storage.** `daily_metric` is widened for day rollups (distance, basal kcal, exercise min, HRV, respiratory rate, SpO2, wrist temperature, VO2max, walking HR, mindful min, daylight min) and the new per-sample table `health_sample` holds discrete samples (metric code, start/end, value, unit, source name/bundle, device, user-entered). **Heart rate is stored as 5-minute buckets** (avg/min/max in one row, key `hr-<bucket start epoch>`; HR backfill 14 days, everything else 60).
  - **23 HealthKit read types** (`HealthKitReader`), read with **anchored queries** (`HealthReader` + `HealthChange`); an anchor is saved only **after the server acknowledged** the batch, so an interrupted run re-sends and never loses. Cumulative day rollups use HealthKit statistics (Apple de-duplicates by the user's source order).
  - **Background delivery** (`HealthBackground`, `BoopAppDelegate`, `BackgroundSyncHost`): one `HKObserverQuery` + `enableBackgroundDelivery` per observed type from `didFinishLaunching`; each wake runs one coalesced incremental sync and always calls the completion handler. Code is in and the free team accepts the entitlement, but **delivery is unverified on a device** (→ `mezo-r36n9.19`).
  - **Nights.** Source priority per night: Apple Watch → ring apps (Oura/Ultrahuman/RingConn) → Sleep Cycle → any other app → (tie-break) the session with the most staged minutes. The phone computes **sleeping HR** over the winning session's asleep intervals and sends `sourceApp`. **One live night per date** (`uq_sleep_log_owner_date_live`, partial unique): the Health writer and the web/manual writer both go through `SleepNightMerge` — sensor fields (times, duration, stages, hypnogram, in-bed, sleeping HR, source app) come from Health, subjective ones (quality, awakenings, notes) are kept from the manual row; an insert race retries the merge once. A night the user **deleted stays deleted** (a re-send does not revive it). When the phone sends `windowFrom/windowTo`, Health nights inside the window that are missing from the payload are soft-deleted (this is how a deleted Health sleep propagates).
  - **Deletions.** Deleted workout/sample uuids from the anchored queries go to `POST /api/wearable/deletions` (soft delete, `WearableDeletionService`).
  - **Weight from Health.** `bodyMass` upserts into `weight_log` (`source` manual|apple_health, `external_id`) through a dedicated path — **one** goal recompute and **one** companion event per batch, only for a new weigh-in from today/yesterday (a 60-day backfill never floods).
  - **Workout reconciliation** (read-time, `WorkoutReconciler` in `wearable`; logged sessions via `LoggedSessionReadPort`, implemented in `train`): a Health workout matching a logged gym session or sport session (overlap ≥ 50 % of the shorter one) is counted once. `BoopDayAssembler`'s *yesterday load* now counts logged gym/sport sessions (matched Health workouts dropped, lending kcal/min) so Forma reflects real training even without Health.
  - **Calendar history.** `calendar_event.external_id` (EventKit external id + occurrence), unique per `(created_by, external_id, date)`; for each sent day, live rows missing from the payload are soft-deleted (cancelled event); the phone's first sync after B7 K1 backfills 60 past days (key `boop.calendar.backfilled.v2.<user>`; the old key re-runs it once so old events gain the new fields), then sends yesterday … today + 8; the server upserts by `external_id` (soft delete for cancelled events, cap 31 days per request) and finders exclude deleted rows. A replace publishes `CalendarDaysReplacedEvent`, which makes the capacity feature score the coming days in the background ([`capacity.md`](capacity.md)).
  - **APNs registration.** `PushRegistrar` (BoopCore) registers the device token with `PUT /api/devices/apns` (`apns_device`, `notification` feature; a token registered by another account is moved). The environment is **hard-coded to sandbox**; the backend does **not send** pushes yet.
  - **Account merge.** `scripts/ops/boop-b1-merge-accounts.sql` (+ rollback, [README](../../scripts/ops/README-boop-b1-merge.md)) moves the Boop account's Health data into the original account; dry-run unless `-v apply`, rehearsed in `BoopB1MergeScriptIT`. **Run in production on 2026-11-11 with the owner's OK** (12 nights merged, 23 moved, 61 days, 16 workouts, 9 events, 1 brief, 1 weight; backups `b1_backup_*` kept until the owner confirms). The phone now signs in with the original account; the old Boop account stays (it received one post-install sync at 11:04 before the switch — orphaned, harmless).

- **S3 — the morning brief, end to end** (backend feature `boop`, `io.mrkuhne.mezo.feature.boop`, a leaf: nothing imports it back):
  1. The phone sends **its local date** (`GET /api/boop/brief?date=YYYY-MM-DD`); the server never calls `LocalDate.now()` for the day.
  2. `BoopDayAssembler.assemble(user, date)` — read-only (no `@Transactional`; never `WorkoutService.getToday`, which writes) —
     gathers last night + 60-night window, 7-day deep-sleep / resting-HR series, 14-day baselines, today's wearable day, planned
     session (override time else gym-schedule time), yesterday's wearable workout minutes, meals + targets, check-in plan and
     answers, intention, up to 3 proposed patterns (observations), calendar → 72 busy slots, sleep-goal bedtime, recovery, weight.
  3. `BoopScores.compute` → five scores + state; `EnergyCurveModel.hourly` → 19 values (06:00…24:00).
  4. `BoopVerdictWriter.ask` — one cheap-tier LLM call (`LlmCallContext("boop_brief", "verdicts")`) turns the computed numbers into
     Hungarian headline + sentence per metric, the spoken brief (segments with links `sleep|heart|day`), tonight and next-meal tips.
     The model never scores and never decides the session conflict (rule-detected in `RuleVerdicts`). Any failure — no LLM bean, a
     thrown call, a call slower than `mezo.boop.llm-timeout` (8 s; run on `applicationTaskExecutor` with the llm-log context and
     actor re-bound inside the task), no JSON, a missing field — falls back **per field** to `RuleVerdicts`, same schema; the brief
     never fails on the LLM. The calendar block of the prompt is count, time spans and busy minutes only; since `mezo-r36n9.585` the day's facts next to it name the events (decision #69), with closed words left out.
     Since `mezo-r36n9.573` the input states the conclusions instead of leaving them to the model: the overall verdict in words
     (`[Összkép a mérésekből]`), last night against the goal and the recent average, and which day each step and workout figure is from. The sleep goal comes in exact minutes (`SleepTargetPort.targetMinutes`).
     Since `mezo-r36n9.585` `BoopPrompts.context` holds **the worked-out lines only** (scores, comparisons, totals against targets,
     the meals still ahead, Ütközés, Kapacitás, bedtime); everything he logged or planned and what is valid now (season, creed,
     kímélő mód) is the common source's text for the profile `AiFeature.BRIEF` ([`lifelog.md`](lifelog.md)): two days back in
     headlines, today in full, tomorrow's plans. A new kind of log reaches the brief without a change here.
  5. `BoopBriefService` caches one `boop_brief` row per user + local day: an **input hash** (`v2|`: night id + content, calendar
     events, meal and logged-meal count, weight, session title + time, recovery, the sorted pending observation ids, each check-in's
     slot + done flag, the intention creed + foci, the movements of today and yesterday, and a **time-of-day bucket** of the owner zone — reggel < 12:00, délután 12–18,
     este ≥ 18, a past day always este) equal to the stored one returns the stored payload with no scoring and no LLM call. So a
     decided pattern, a check-in done on the web or a changed intention regenerates on the next GET, and time-dependent sentences
     ("a nap nagy része még előtted") refresh at most three times a day. Steps, HR and the exact clock are not hashed. A changed
     hash regenerates. **Everything else he logs** (`mezo-r36n9.585`: water, a supplement, a journal line, an edited note …) is
     watched through the common source's fingerprint, the second half of the same column (`BriefKey`: 31 characters of the page's
     hash, `:`, 32 of the facts'): the stored words come back at once and new ones are written behind them, at the earliest
     10 minutes after the last words, one at a time, and only onto the row they were asked for (`BoopBriefStore.rewrite`). A past
     day follows its page only, and a row from before this has no second half, so the deploy itself rewrites nothing. iOS keeps an observation it judged out of the brief locally until a brief arrives without it, so a stale
     brief can never bring it back to be decided twice. `POST …/regenerate` always
     regenerates, at most 3 per day (`regen_count`, atomic capped UPDATE; the 4th is 409 `BOOP_REGENERATE_LIMIT_REACHED`, refused before the LLM).
     Generation runs outside any transaction; only `BoopBriefStore.upsert` is transactional. Two racing first requests both
     generate, the loser's INSERT hits `uq_boop_brief_user_date`, re-reads and returns the winner's brief (never a 500).
     **Late model words (`mezo-r36n9.24`, 2026-11-12):** in production the model never once answered inside the 8 s wait, so every
     brief shipped the rule text and the old `cancel(true)` threw each answer away (no `boop_brief` llm-log row ever existed). Now
     `BoopVerdictWriter.ask` returns a `CompletableFuture` that is never cancelled; the request waits `llm-timeout`, answers with
     the rule words (`boop_brief.ai_words = false`) and the late answer is written by `BoopBriefStore.fillWords` — a conditional
     UPDATE onto the row only while its `input_hash` is unchanged and `ai_words` is still false — so the next open shows Boop's
     words. A rule-only row older than 10 min (`RULE_RETRY`, its call failed) is regenerated on the next open. The Postgres
     `23505` line in the logs during a backfill is Hibernate logging the handled race, not a 500. Test: `BoopBriefLateWordsIT`.
  6. A past date is judged as of 23:59 of that day; a date after today in the owner zone is a **400**.
  7. iOS: `MorningClient`/`MorningStore` (`BoopCore/Morning`) loads the brief, with a generation guard so an older load never
     overwrites a newer one; on a 400 for a future date (phone day ahead of the owner zone) it falls back to yesterday. Pure
     builders `PathBuilder.steps(for:…)` and `Lens.action(for:…)` (BoopCore, keyed by `MetricKey`) make stations and the pill;
     the app maps them to the kit's `PathStation` / `Hue` and `MaiView`/`MaiBelow` render. **Reload triggers:** every return to the
     foreground, a change of day, and right after a Health sync finishes (so the brief refreshes by itself after the morning sync).
     Move/undo of the session refetch the brief after success.

- `ios/Boop.xcodeproj` — app target `Boop` (bundle `io.mrkuhne.boop`, iOS 26) + `BoopTests`; screens
  under `ios/Boop/{Auth,Onboarding,Shell}`; `RootView` switches on `Session.State`
  (`loading · signedOut · offline · needsOnboarding · ready`).
- `ios/BoopKit` (local Swift package):
  - `BoopAPI` — client generated by swift-openapi-generator from `openapi.yaml`, a copy of
    `api/openapi.yml` made by `ios/scripts/sync-openapi.sh` (it rewrites the 3.1-style numeric
    `exclusiveMinimum` the generator rejects); operations filtered in `openapi-generator-config.yaml`.
  - `BoopCore` — `Session` (token + state), `KeychainTokenStore`, `makeClient`/`makeTransport`
    (Bearer middleware, ephemeral URLSession, 20 s request limit), `AuthError` + Hungarian texts,
    `OnboardingModel`, `localDay`; S2: `Health/` (`HealthReader` protocol + `HealthKitReader`,
    `buildNights` — sessions split at > 90 min gaps, 14–18 h wake = nap dropped, per wake day the
    session with most staged minutes wins, a moment covered by two versions of the same night counts once
    (Oura writes a night again before it takes the first back, mezo-r36n9.574), 5-min hypnogram letters D/R/L/A ≤ 200 — `mapDays`,
    `mapWorkout`, `HealthSync`) and `Calendar/` (`CalendarReader` + `CalendarKitReader`,
    `buildCalendarDays` → yesterday … today + 8, each event with attendee count + names, organizer-is-me, location, recurring, availability and notes (≤ 2000), mezo-r36n9.17); S3: `Morning/` (`Brief`, `MorningClient` + `MorningStore`, `PathBuilder`, `Lens`, `BoopVoice`).
  - `HealthSync` (`@MainActor @Observable`): window = 60 days on first run, afterwards from the
    synced-through day − 2; sends nights (30/batch) → days (60) → workouts (100) → calendar; the
    synced-through mark (`boop.health.syncedThrough.<userId>`) moves only after a fully successful run, so
    an interrupted backfill re-reads the window (the server upserts are idempotent). 401 → sign-out.
    Sleep is read from 18 h before the window and nights waking before it are not re-sent (otherwise
    the window's first night would be overwritten by its after-midnight half). A run that read nothing
    does not move the mark (the 60-day backfill stays available once Health is switched on). The
    calendar is its own step: its failure sets `calendarFailed` and never undoes the Health upload;
    titles are sent as 1…200 UTF-16 units, blank → "(cím nélkül)".
  - `BoopDesign/Napkelte/` (S2.5) — the live kit: `Tokens` (`NK`, `Hue` ×5: sky, orb, glow), `Landscape`
    (`PaintedLandscape`, `MirroredLand`), `Orbs` (`orbPalette`, `heroOrbCenterY` — one horizon spot for every metric since 2026-11-12, `OrbMotion`, `LivingOrb`, `StillOrb`,
    `RisingOrb`, `MiniOrbRow`), `Glass` (`nkGlass`, `NKPill`, `NKMono`, `Trend`, `NKGlyph`, `nkToast`, `NKBoopCard`,
    `NKField`, `NKSkyScreen`, `NKTag`, `NKRow`), `Frames` (`NKTitleRow`, `NKTabStrip`, `NKTabPage`, `NKFlowFrame`,
    `NKSheetFrame`, `FloatingLights`, `NKGround`), `Charts`, `Tiles`, `DayPath`.
  - S3 additions to the kit: `NKSky` (`.hue` or `.calm`), `NKBackdropPanorama` (the shared landscape and the domain-switch pan), `nkToast(_:action:onAction:)`,
    `WeekBars` with optional days, `RisingOrb(orbScale:)`.
  - `BoopDesign` (legacy) — what is left of the Lágy kit: tokens, Outfit + Manrope (bundled), glyph assets
    (generated by `ios/tools/genglyphs.mjs` from the Lágy prototype's `G()` table), photos, components,
    page frames (`LagyTabPage`, `LagyFlowFrame`), `BoopFigure` (the Metal orb).

- **B3 · Napi ritmus (shipped 2026-11-12, `mezo-r36n9.13`)** — the offline-first daily loop. Pure logic lives in `BoopKit/Sources/BoopCore/Ritmus/` (testable without a simulator); screens and glue in `ios/Boop/Ritmus/`; the kit in `BoopDesign/Napkelte/Ritmus.swift`.
  - **Write path:** screen → **ledger first** (`DayLedger` per day, pending) → **`Outbox`** (persisted JSON queue, item id = the `clientRef` the server keys idempotency on, `capturedAt` = the phone's capture instant) → flush → `RitmusClient` (the real `OutboxSender`: each `OutboxKind` — `checkIn`, `checkInNote`, `goal`, `goalRemove`, `journal`, `voice`, `dayClose`, `chatQuestion` — goes to its generated operation). On `sent` the environment clears the ledger's pending flag. `LedgerStore` keeps per-day files (and merges a server fetch without wiping unsent or newer local rows); **ledger, outbox, goal history and chat map live in the signed-in user's own folder** (`RitmusEnvironment`, one per user).
  - **Verdicts of a send:** `offline` (only genuine no-connection `URLError`s — not an attempt, the drain stops and waits for the next trigger: foreground, back online, background wake); `retryLater` (5xx, 409, 429, a 401 so the item survives a re-login, a timeout; backoff, capped at **8 attempts**, then it becomes a failed row that the net coming back resets); `refused` = `failed` (any other 4xx, and the focus-cap 409 `INTENTION_FOCUS_CAP`) — kept with its values and shown as the **Újra** row; *Újra* re-queues it. Only items of the same date that depend on order wait behind a backed-off one.
  - **Sync order per day: close → journal → relink.** The close (`putDayClose`) goes first; the typed or transcribed journal line (`createJournalEntry` with its own `clientRef`) second; then the close is sent **again carrying `journalClientRef`** (the *relink*), because the server only resolves a ref whose entry has arrived. A re-close rewrites the relinks still queued, so a stale relink never undoes it; a refused row keeps its journal link until the server has the text.
  - **`SnapshotBuilder`** reads HealthKit at the moment of saving (HR = mean of the last 15 min else the latest within 60 min; HRV = the latest within 8 h + the 14-day median; steps = today up to now, `stepsIsDayTotal` false; sleep = the night that ended today). Nothing readable → the check-in goes without one and the server fills it from Health data it already has (`computedBy` server).
  - **`VoiceJournal`** records an m4a into the outbox folder; on-device Hungarian recognition writes the transcript and deletes the audio, otherwise a `voice` item uploads to `POST /api/companion/transcribe` when there is net (the audio goes nowhere else), and the sender then posts the transcript as the journal entry (or as the check-in note). `NSMicrophoneUsageDescription` / `NSSpeechRecognitionUsageDescription` are build settings in the project.
  - **`ChatStore`** finds today's `boop` conversation by when it started in the phone's day (or its date title), keeps day → conversation id per user, sends the non-stream answer, queues a question as `chatQuestion` when offline (before resending a retried one it skips a question the server already has as the last owner turn — `sendMessage` has no `clientRef`).
  - **`RitmusRouter`** (shared `@Observable`, no URL scheme is registered — `boop://checkin|este` is only the route name in a notification's userInfo) holds the cover the shell presents at page level; the notification delegate (`ReminderPresenter`, `BoopApp.init`) sets it.
  - **Backend:** the new `dayclose` feature ([`dayclose.md`](dayclose.md)), the check-in snapshot / window / merge, `clientRef` on goals and journal entries, the `boop` conversation channel with the pushed day block ([`companion.md`](companion.md)); see §4.


- **B4 · Étel (shipped 2026-11-13, `mezo-r36n9.14`)** — the food room. Pure logic in `BoopKit/Sources/BoopCore/Etel/` (`FoodClient`, `FoodModels`, `MealDraft`, `FoodOutbox`, `SensitivityRules`), screens in `ios/Boop/Etel/`, kit additions in `BoopDesign/Napkelte/Etel.swift` (`NKPhoto.konyha`, `NKPhotoSky`, `NKOrbScrim`, `NKCardPhoto`, `NKThumb`, `NKCapsuleTabs`, `nkPhotoTone()`; `NKDrillPage` gained `headPhoto:`).
  - **Read path:** `EtelStore` → `FoodClient` (the generated client over the operations listed in §4) → each read lands independently; the store never derives plan, score or verdict.
  - **Write path (meals):** composer → `MealCapture` → online: `draftMealFromAi` → editable draft → *Mentem* → `createMeal` carrying `clientRef` + `capturedAt`; offline: `FoodOutbox` over the shared B3 `Outbox` (`mealDraft` kind; `ready-<id>.json` written before the send answers `.sent`, so a crash cannot lose a computed draft) → confirmation card → *Mentem*. Water and supplement ticks carry their own `clientRef` (the tick derives per-item refs as SHA-256 of ref + item id, stable on replay). The photo uploads after `createMeal`; its failure leaves the meal saved.
  - **Backend this slice added** (details in the feature docs): sensitivity profile + allergen states ([`pantry.md`](pantry.md)), OFF allergens + barcode-keyed catalog ([`pantry.md`](pantry.md)), the server day plan and usuals ([`fuel.md`](fuel.md)), stored meal and recipe photos ([`fuel.md`](fuel.md), [`recipe.md`](recipe.md)), recipe import ([`recipe.md`](recipe.md)), `clientRef` / `capturedAt` on meal, water and intake writes ([`_platform-api-backend.md`](_platform-api-backend.md)), the softened coach prompt ([`_platform-language.md`](_platform-language.md), [`character.md`](character.md)).

### A page and its day — `DayChanges` (`mezo-r36n9.585`, 2027-01-01)

`BoopCore/Ritmus/DayChanges.swift`, one instance in `RitmusEnvironment.days`. Before it every page listened to its own
ticks, and a log made from another route (a chat card, an edit, a delete, the Health sync) left open pages old.

- **What reports.** The outbox says what it delivered (`changed(day, kinds)`; `OutboxKind.dayKinds` and
  `ChatAction.Kind.dayKinds` are exhaustive `switch`es without `default`, so a new kind does not compile until it says
  what it touches). Every other write that goes through the session's transport only says that something was written
  (`WriteWatch` → `wroteElsewhere()`); the Health sync says it through `HealthSync.onUploaded`, because an engine a
  background wake built uploads with its own client. Coming to the front and the net coming back ask too (`look()`).
- **What is asked.** `GET /api/lifelog/versions` for 44 days back and 17 ahead, compared with the answer before. Reports
  are gathered for half a second, so ten sets are one reload. What the queue delivered is not told twice; what the server
  added to it (a meal's drink, a rewritten text) is.
- **What a page does.** `.onDayChange(day, ignoring: […])`, `.onDayChange(day, only: […])` or, for a week, a list or a
  curve, `.onAnyDayChange([…])` (`ios/Boop/Ritmus/OnDayChange.swift`). Prefer `ignoring`: a kind nobody thought of then
  reloads the page instead of leaving it old. A page that reads its day again after its own write passes `readAt`.
- **While it loads** the page keeps what it shows; a store that is asked with `force` during a read reads once more after
  it (`reloadAgain`).
- `waiting(kinds)` moves for what is still only on the phone. Money is not part of the life log: it moves with the queue.

## 4. Data model & API

> **2026-11-28 — the Évad room, the weekly review, the Étel menu move and the „Menübe jöhet" toggle add no backend change and no new API operation** (`mezo-r36n9.196`): everything reads and writes through the existing `/api/seasons/**` calls (`EvadClient`, `EvadMenuStore`); the review's done mark is phone-local.

**S2 — feature `wearable`** (contract tag `Wearable`, `api/feature/wearable/wearable.yml`):

| Operation | Endpoint | Stores |
|---|---|---|
| `ingestSleepNights` | `POST /api/wearable/sleep-nights` → `IngestResult{inserted,updated}` | `sleep_log` upsert by `(created_by, external_id)`, `source = 'apple_health'`, stages + hypnogram |
| `replaceDaytimeSleeps` | `PUT /api/wearable/daytime-sleeps` `{from, to, sleeps[]}` → 204 | `daytime_sleep` (`mezo-r36n9.618`): the sent sleeps become all there is between the two days (≤ the sleep window's limit). The ones he typed in himself stay unless a sent one overlaps them. A Health night of those days with daytime hours is soft-deleted, rated or not: left as a manual row it would still count as a night. An empty Health read is not sent, and a server that answers 404 is asked again at the next sync. The same rule catches a daytime „night” an older app still sends to `sleep-nights` |
| `ingestDailyMetrics` | `POST /api/wearable/daily-metrics` | `daily_metric` upsert by `(created_by, date)` — steps, active kcal, resting/avg/min/max HR |
| `ingestWorkouts` | `POST /api/wearable/workouts` | `wearable_workout` upsert by `(created_by, external_id)`; date = local start day (Europe/Budapest) |
| `replaceCalendarDays` | `PUT /api/wearable/calendar-days` → 204 | `calendar_event`: upsert by `external_id`, live rows of a sent day missing from the payload soft-deleted (B7 K1; was hard-delete + replace); carries attendee/location/recurrence/availability/notes fields |

**B1 additions** (same tag, plus `Device`): `ingestHealthSamples` `POST /api/wearable/samples` (upsert into `health_sample` by `(created_by, external_id)`), `deleteHealthRecords` `POST /api/wearable/deletions` (soft delete workouts/samples/weights by external id), `SleepNightBatchRequest.windowFrom/windowTo` (window deletion above), widened `DailyMetricIn`/`WorkoutIn` (distance, max HR, source bundle) and `SleepNightIn` (`sourceApp`, `sleepingHr`), calendar days carry an `externalId` per event, `registerApnsDevice` `PUT /api/devices/apns` → 204 and `unregisterApnsDevice` `DELETE /api/devices/apns/{deviceId}` → 204 (contract `api/feature/device/device.yml`).

Caps (`mezo.wearable`): 100 nights, 120 days, 300 workouts, 31 calendar days × 150 events per request →
`WEARABLE_BATCH_TOO_LARGE`. Sleep: one `SleepLogSavedEvent` per batch at most — only for the newest night,
only when newly inserted and dated today or yesterday (a 60-night backfill never floods Boop's messages).
Wearable workouts are display + AI context only (no calorie-target effect). Changesets
`202611092300_mezo-r36n9.2_sleep_log_apple_health.sql`, `202611092310_mezo-r36n9.2_wearable_tables.sql`.

**S3 — feature `boop`** (contract tag `Boop`, `api/feature/boop/boop.yml`; the web app gets no new feed kind):

| Operation | Endpoint | Notes |
|---|---|---|
| `getBoopBrief` | `GET /api/boop/brief?date=YYYY-MM-DD` → `BoopBrief` | cached per user + local day in `boop_brief`; 400 on an impossible or future date |
| `getBoopNight` | `GET /api/boop/night?date=YYYY-MM-DD` → `BoopNight` | the sleep page: the nights of the 30 days ending on the day, and the evaluation of the last one. `reviewState` `ready` / `writing` (rule words now, the longer words are being written; ask again) / `none` (no night, or a past day that never got one); 400 on a future date. `before` (nullable) = the evening before that night: `says`, `items[]` (`kind` is an open string, `time`, `title`, `text`, `notable`), `notSeen` (one sentence, nullable) |
| `regenerateBoopBrief` | `POST /api/boop/brief/regenerate?date=` → `BoopBrief` | 409 `BOOP_REGENERATE_LIMIT_REACHED` after 3 per day |
| `setSessionTime` | `PUT /api/boop/session-time` `{date, time HH:mm}` → `SessionTime{date,time,plannedTime}` | upsert into `workout_time_override`, last write wins; 404 `BOOP_NO_PLANNED_SESSION`; 400 on a bad time |
| `clearSessionTime` | `DELETE /api/boop/session-time?date=` → 204 | soft-deletes the override; the planned time is back |

**The capacity ledger in the brief (B7 K3, `mezo-r36n9.17`).** The brief's day follows what the owner accepted:
- The session is the one moved onto the day, never the one moved away from it (train's ledger-aware resolution).
- Its planned time comes from the plan day's gym slot.
- An accepted time shift wins over a `workout_time_override` for the same day. Both are read, with no migration.
- Sets and minutes follow an accepted lighten or shorten.
- `day.bedtimeTarget` is the night's accepted bedtime (`BoopDayAdjustmentPort`), else the sleep goal's.
- These session reads all go through train's `EffectivePlanService.plannedSession`, the same helper the chat context uses.

Details: [`capacity.md`](capacity.md) §4.

iOS also uses the existing `decidePattern` for the observation swipes. `BoopBrief` carries `date`, `generatedAt`, `state`
(`good|okay|tired|learning`), `nightsKnown`, `metrics[5]` (`forma|alvas|mozgas|fuel|pulzus`: nullable `score`, `display`, `caption`,
`headline`, `sentence`, `trendUp`), `brief[]` (text + link), `energy{hourly[19], dipHour}`, `tonightTip`, `nextMealTip`, `conflict`,
`regeneracio{state,usedSignals,possibleSignals,warning,sleepWeekAvgMin,sleepTargetMin,contributors[{key,label,points,detail,status}]}` (optional, `mezo-r36n9.288.21`; keys alvas · pulzus · terheles · checkin · kimelo, open for more), `terheles{score,targetMin,targetMax,state,personal,week{percent,state}}` (optional, S2 `mezo-r36n9.288.2`, `.288.20`, see §Formulas), and `day` (sleep + hypnogram stages 0 awake · 1 REM · 2 light · 3 deep, week series, `hrToday{min,avg,max}`, steps, session, meals,
check-ins, intention, observations, calendar `busySlots[72]` = 06:00–24:00 in 15-minute slots, weight, recovery). Nullable by design:
session minutes/time/plannedTime, sleep stage minutes, sleep `bedtime`/`wakeup` (a night may be logged without times) and `day.steps` /
`day.activeKcal` (null without a wearable day, never a fake 0).
**B7 K1:** the brief also carries a nullable `capacity` block (verdict `laza|rendben|szoros|tulSok`, reason line, ratio, `tanulo`, demand items, capacity factors) and `energy.hourly` is bent by the day's demand; null when `mezo.capacity.enabled=false` or the capacity read fails. **K2 Task 9** draws it: `Brief.capacity` (nil = Ma unchanged), the verdict row in Ma's plan card, the day page blocks (`Nap/DayCapacity.swift`) and the event label through `KapacitasClient` (lenient `RawJSONClient`, `putCapacityEventFeedback`; env `\.kapacitasClient`). Final fix: the row's „te: …" and the sheet's pre-selection come from the item's server `effect` (survives a relaunch); a run of labels reloads the brief once (`KapacitasReloadGate`); the Évad chart draws a lone lived week's recovery as a tick and its footnote uses `evadLoadFootnote` / `hungarianArticle`. See [`capacity.md`](capacity.md) §2, §4.

**B1 tables** (changesets `202611111000…202611111130_mezo-r36n9.11_*.sql` in `1.1.0/script/`): `health_sample` (`created_by`, `external_id`, `metric`, start/end, value, unit, source name/bundle, device, user-entered; unique `(created_by, external_id)`, index `(created_by, metric, start_at)`); `daily_metric`, `wearable_workout` widened; `sleep_log` + `source_app`, `sleeping_hr`, `source` now `varchar(16)` (`manual|screenshot|apple_health`), generic dedup then `uq_sleep_log_owner_date_live`; `calendar_event` + `external_id`; `weight_log` + `source`, `external_id`; `apns_device` (device id, token, environment `sandbox|production`, bundle id, app version, last seen, invalidated at).

Sleep evaluation (`mezo-r36n9.595`, changeset `202612301300_mezo-r36n9.595_boop_night_review.sql`): `BoopNightService` keeps one
`boop_night_review` row per user and day, keyed by the night's own figures and tonight's bedtime (`night_key`), so a corrected
night or a moved bedtime gets new words and nothing else does. `NightFacts` picks what is worth saying (length against the
target and the usual, stages against the month, bed and wake times, short nights in a row, yesterday's and today's training);
`NightReviewWriter` (`BOOP_NIGHT_V1`) turns the facts into a headline, three paragraphs and a „ma este” part, asks once more when a figure does not hold, and falls back to
the rule words. A request never waits for the model; `NightReviewListener` starts the writing 75 seconds after the night arrives or is
corrected, because one sync of the phone sends the night first and the workouts and the pulse after it. It asks only for an
active user whose background AI is allowed (`AiCreditGate`), and `BoopNightService` tries at most 6 times a day per user. It looks for a
stored evaluation again after taking the in-flight slot, so two requests that meet pay for one write (`mezo-r36n9.626`).
**While new words are written, the model's own stay** (`mezo-r36n9.634`): `night_part` (changeset
`202701021440_mezo-r36n9.634_boop_night_review_night_part.sql`) is the hash of the night's figures and tonight's bedtime,
without the evening. When only the evening moved, `get` answers with the stored words (`reviewState = writing` while the
model may be asked, else `ready`), and the sentence on the evening is the rule's, which names what is new at once. A
corrected night, a moved bedtime, a row from before the column, or stored rule words give the rule words as before. A
rewrite that gives nothing usable does not replace kept words: they stay and the model is asked again after
`RULE_RETRY`. `NightReviewListener` is also a `FactChangeListener` ([`lifelog.md`](lifelog.md) §3): a daytime sleep, meal,
water, workout, daily metric, day marker, check-in or day adjustment of yesterday or today starts the same delayed write,
so the page seldom has to start it (a late pulse has no fact kind and still waits for the page). On the phone
`NightReview.aiWords` tells the two apart: rule words that are still being replaced, and the brief's sentence while the
first answer is on its way, are not shown, `PCWriting` stands in their place (`PAlvasEjszakaPage.evaluation`,
`NightStore.beingWritten` / `firstAnswerComing`); kept words show with a one-line `PCWriting` above them; when the asking
ends or fails, what there is stays. VoiceOver is told when the words arrive. Stills: `-previewNight writing|rewriting`.

What happened before the night (`mezo-r36n9.595`): `NightEveningReader` collects the evening (sport, gym and wearable
workouts, meals, water, day markers, the check-in's tension, the day's load, heart-rate buckets) and `NightEvening`, pure
rules, decides what is worth a row and what may have counted. **Flagged:** hard exercise that ended less than 4 hours
before bed (moderate less than 2, light never), three or more portions of caffeine, any alcohol, a last meal less than 2
hours before bed (3 for one of 600 kcal or more), a very hard day, evening tension of 7 or more out of 10, a bedtime more
than 60 minutes after his own usual, and 15 minutes or more of pulse at least 20 beats above his usual evening with no
workout behind it (a session logged that day without a clock time makes the pulse row a plain one). Only a meal within 8
hours of the bedtime is „the last meal”: with breakfast alone, the evening meal is named as not logged. What he did not
log is named in `notSeen`, never read as „did not happen”. The rows are made on every GET; only `says` is stored, and the
evening's facts are part of `night_key`, so an evening that arrives later gets new words.

Daytime sleeps and the hour of writing (`mezo-r36n9.618`): the evening's window runs up to the real bedtime, which is on the
day of waking when `bedtime < wakeup` (it used to be the day before for every bedtime after noon). A daytime sleep of the day
is a row of its own (kind `nap`, „Nappali alvás”, from 18:00 „Esti alvás”). `NightFacts` knows when it is
written: a plan whose time has passed is not told as coming. `BoopNight.daytime` carries the daytime
sleeps of the days the chart's nights come from (30); the card cuts it to 14.

Tables (changeset `202611101300_mezo-r36n9.7_boop_brief.sql`, both soft-delete, partial unique indexes `where is_deleted = false`):

| Table | Columns | Unique |
|---|---|---|
| `boop_brief` | `created_by`, `date`, `payload jsonb` (the `BoopBrief` as JSON), `input_hash varchar(64)`, `regen_count int ≥ 0` (`ck_boop_brief_regen_count`), `generated_at` | `uq_boop_brief_user_date (created_by, date)` |
| `workout_time_override` | `created_by`, `date`, `time` | `uq_workout_time_override_user_date (created_by, date)` |

Tunables (`mezo.boop`, `BoopProperties`): `steps-goal` 9000, `regen-per-day` 3, `llm-timeout` 8s.

### Sport S1 — gym and sport as two layers on the brief (`mezo-r36n9.201`, 2026-11-27, backend only)
`BoopDay` (the brief's day sheet) gains **`sport[]`** (`BoopSport {sport, time, minutes, done, doneMinutes, avgHr}`)
next to the gym `session`; it comes from `WorkoutWindowQueryService.windowsFor` (slots + events − skips). Done is
matched **by kind** (`BoopDayAssembler.training`, pure `BoopWorkoutKinds`): a finished gym instance or a strength
Health workout ticks the gym; a sport log (the resolver pairs it with the nearest plan) or that sport's own Health
workout (`volleyball`, `running`, `cycling` for bike, `hiit` for cross/TRX, …) ticks the sport; Health `other` ticks
neither. Before S1 any logged sport or any ≥ 20 min workout near the gym window ticked the gym. The brief fingerprint
adds a `|sport:` part only when the day has sport (sport-less days keep their hash). The Sport area (S3, `mezo-r36n9.203`)
reads the S2 overview (`GET /api/train/sport/overview`) instead; the Edzés room can read `sportToday[]` on the today workout read (`train.md` §4).

### Sport S2 — the Sport read models (`mezo-r36n9.202`, 2026-11-28, backend only)
Five GETs under `/api/train/sport/` — `overview` (the week's two lanes, totals, week count, tonight incl. the
unmatched Watch workout for pre-fill, hints), `load` (6 weeks, session-RPE × minutes), `body` (muscle heat gym /
sport / together), `shoulder`, `gaps`. Rules and shapes: [`train.md`](train.md) §4 *Sport / volleyball · cross ·
TRX*. Not yet in the app's generator filter — S3 (`mezo-r36n9.203`) adds them and builds the Sport area.

### Szokások calls (`mezo-r36n9.380`, 2026-12-11, hand-decoded by `HabitClient` over `RawJSONClient`)

`getHabitDay`, `getHabitCatalog`, `getHabitStreaks`, `checkHabit` / `uncheckHabit` (also for yesterday — the server's
backfill window), `getHabitFormation`, and for S2 the chain/def editors (`createHabitChain`, `updateHabitChain`,
`reorderHabitChain`, `createHabitDef`, `updateHabitDef`, `deleteHabitDef`) and `suggestHabits`. Wire shapes in
`BoopCore/Szokasok/HabitWire.swift`, read leniently (an unknown status is `pending`, a row without a key is dropped).

### Szakértők calls (`mezo-r36n9.362`, 2026-12-11, in the generator filter; hand-decoded by `SzakertokClient`)

`getSzakertokToday`, `getSzakertokPage`, `submitCharacterClaimFeedback`, `tickSzakertokExperiment` (PUT day), `decideSzakertokExperiment` (POST decision) (kinds TALAL / NEM_IGAZ / NEM_TUDOM).

### B3 API operations (the generator filter, `ios/BoopKit/Sources/BoopAPI/openapi-generator-config.yaml`)

Added to the `filter.operations` list in B3: `listCheckInsForDay`, `saveCheckIn`, `getCheckInPlan`, `getIntentionDay`, `addFocus`, `removeFocus`, `createJournalEntry`, `transcribeVoiceNote`, `putDayClose`, `getDayClose`, `listDayCloses`, `generateDayCloseLine`, `generateCheckInLine`, `listConversations`, `createConversation`, `listMessages`, `sendMessage`, `getDayContext`. Contract changes behind them (`api/feature/{biometrics,intention,journal,dayclose,companion,boop}`): `CheckInSnapshot`, `capturedAt` on check-ins, `clientRef` on goals and journal entries, the whole `DayClose` tag, conversation `channel`, `GET /api/companion/day-context`, and `BoopSession.done` / `planGoals` on the brief. Write ordering and idempotency are described in §3.

### „Ezt főztem" API operations (`mezo-r36n9.63`, backend half — added to the same generator filter 2026-11-19)

`cookedRecipe` (`POST /api/recipe/cooked`, multipart `text?` + `photos[]?`), `quickAddPantryItem` (`POST /api/pantry/items/quick-add`), `updatePantryItem` (`PUT /api/pantry/{id}` — „Pontosítom" and the facts form), `getPantryItemBreakdown` and `getPantryCatalogBreakdown` (a food's own score). `openapi.yaml` is re-synced; the generated types now carry `RecipeImportMatch.{state,onShelf,basisUnit,amountDoubt,alternatives}`, `RecipeRequest.clientRef`, `PantryItemRequest.barcode`, `estimated` / `score` on the pantry rows and `PantrySource.ai_estimate`. The iOS half (2026-11-19) uses all five through `FoodClient.{cooked,quickAddPantry,setFacts,replaceFood,pantryBreakdown}` and sends `RecipeRequest.clientRef` from `createRecipe` (§2 *„Ezt főztem"*); `PreviewTransport` answers each of them. Server behaviour: [`recipe.md`](recipe.md) §9 *„Ezt főztem"* / *The review row*, [`pantry.md`](pantry.md) §4.

### B4 API operations (added to the same generator filter)

`getFuelDay`, `getFuelWeek`, `getFuelPlan`, `getUsualMeals`, `draftMealFromAi`, `createMeal`, `logWater`, `getMealCoachForDay`, `upsertPlannedSkip`, `listPlannedSkips`, `undoPlannedSkip`, `listRecipes`, `getRecipe`, `createRecipe`, `recipeLogs`, `getRecipeBreakdown`, `workshopTurn`, `importRecipeFromUrl|Text|Photo`, `getRecipeImage` / `putRecipeImage` / `deleteRecipeImage`, `getPantry`, `searchPantryCatalog`, `lookupPantryItem`, `importPantryItem`, `scrapePantryItem`, `photoExtractPantryItem`, `createPantryItem`, `addPantryItemFromCatalog`, `getSensitivityProfile` / `setSensitivityProfile`, `getDietSettings` / `setDietSettings` / `previewDietSettings`, `getFuelSettings` / `setFuelSettings`, `getProtocol`, `addProtocolItem` / `patchProtocolItem` / `deleteProtocolItem`, `logIntake` / `deleteIntake`, `getMealPhoto` / `putMealPhoto` / `deleteMealPhoto` / `deleteAllMealPhotos`, `getRecovery` / `upsertRecovery` / `deleteRecovery` / `recoveryCheckIn` — the filter file is the truth (an operation not in it is not generated). Preview mode (`PreviewTransport`, DEBUG) answers every one of them statefully.

### Backdated capture + drinks + the gym catch-up (added to the same generator filter, 2026-11-24)

`completeWorkoutAsPlanned` (`POST /api/train/workouts/as-planned`, `mezo-r36n9.161`) and `listJournalEntries` (the Napló day sheet's A NAP SORAI, `mezo-r36n9.159`); the drink slot widened `MealRequest.slot`, the usuals query and `UsualMeal.slot` (`mezo-r36n9.160`). 232 operations in the phone's copy after the sync.

### B5 API operations (added to the same generator filter) — Edzés, stage 1

34 train operations (29 + the five of `mezo-r36n9.66`, listed last; the block builder's own `getBlockExerciseSuggestions` is hand-decoded — see below, not in the generator filter): `getTodayWorkout`, `startWorkout`, `logWorkoutSet`, `updateWorkoutSet`, `deleteWorkoutSet`, `saveWorkoutFeedback`, `skipWorkoutExercise`, `changeWorkoutExercise`, `addPlanWorkingSets`, `saveExerciseNote`, `saveWorkoutNote`, `finishWorkout`, `listWorkouts`, `getWorkoutDetail`, `getExerciseCatalog`, `getExerciseRecords`, `listMesocycles`, `getMesocycleReport`, `getMesocycleVolumeArc`, `generateMesoPlan`, `createMesoTemplate`, `startMesoTemplate`, `listMesoTemplates`, `getGymSchedule`, `getTodayReadiness`, `chooseTodayReadiness`, `listSportSessions`, `logSportSession`, `getSportSchedule`, `getGymProfile`, `putGymProfile`, `markExerciseDiscomfort`, `clearExerciseDiscomfort`, `getExerciseSubstitutes`. **No contract change and no Liquibase** — the training API already existed for the web app.

`TrainClient` (`BoopCore/Train/`) wraps them behind plain value types (`TrainModels.swift`), with two rules the room's honesty rests on: **an absent server value stays `nil`, never `0`** (with the hypertrophy engine off the server sends only warmup/working *counts*, so the set rows carry no weight rather than printing the plan's anchor weight as a per-set target), and **wire enums read leniently**, so a value the server adds later degrades instead of emptying the room. `blockPlan()` returns an optional — no running block is a state the Blokk tab shows, not an error — and merges two reads (the block's MEV/MAV/MRV landmarks and days, plus the volume arc's per-week planned/actual sets).

**The write side is the outbox's** (`TrainClient: OutboxSender`, eight appended `OutboxKind` cases: `workoutStart`, `workoutSet`, `workoutSetEdit`, `workoutSkipExercise`, `workoutFeedback`, `workoutNote`, `workoutFinish`, `sportSession`; `RitmusClient.send` routes them). Three things make resending safe:

- **A set and a sport session carry the outbox item's id as `clientRef`** (`mezo-r36n9.248`, `.216`), the same on every try and after a relaunch, so a save whose answer was lost is not stored twice (rule and limits: [`train.md`](train.md) §9 *Resent set or sport session*). Equal sets are separate items and are all kept. Nothing new is stored in the queue, so items from an older app still open and send, but one the older app already sent without a ref cannot be recognised. As-planned bookings send their item id the same way. Tests: `TrainClientRefTests`.
- **The server's start is idempotent on the template day** — `POST /api/train/workouts` answers *201 with the open instance* when one exists, so a replayed start never creates a second workout. The two 409s (`TRAIN_WORKOUT_OPEN_ELSEWHERE`, `TRAIN_DAY_DONE_THIS_WEEK`) are refusals with a meaning, not retries: the item fails with the server's own code and the room says what happened.
- **A queued write names a local `workoutRef`, never a server id**, because the workout may not exist yet when a set is logged without signal. `OutboxItem.groupRef` (appended, optional) carries it and is the item's **order group** — one workout is one chain, and a second session is a separate group, so one stuck session never holds another back. This is the first group keyed by something other than the date. The id is resolved at send time (what the run learned → today's open workout → today's completed workout) and **no queued payload is ever rewritten**.

### Éves terv calls (`mezo-r36n9.113` S3+S4, same hand-decoded rule — `BoopCore/Train/YearPlanWire.swift`, `PlanClient`)
*(Removed from the app on 2026-12-27 with the old look, `mezo-r36n9.421.76`; the server side stays.)*
`yearPlanPreview` (`POST /api/train/year-plans/preview` → `WireYearPlan`), `createYearPlan` (`POST /api/train/year-plans`; 409 `TRAIN_YEAR_PLAN_ACTIVE_EXISTS` without `replaceActive`), `activeYearPlan` (`GET /api/train/year-plans/active`; 404 `TRAIN_YEAR_PLAN_NONE` → `nil`, the empty state), `patchYearBlock` (`PATCH …/blocks/{id}` with `WireYearBlockPatch` — focus, weeks, ordinal, shiftWeeks, skip, linkRunning; 409 `TRAIN_YEAR_BLOCK_LOCKED`), `archiveYearPlan` (`POST …/{id}/archive`). `WireYearPlan` decodes the required numbers/statuses **strictly** (a miss is an error, never an invented value) and the optional lists leniently; unknown note/next codes pass as plain strings. The new-block calls gain `consolidation` (candidates, generate) and `startMesoTemplate` an optional `yearBlockId`. Cache: `ServerCache` endpoint `train/year-plan` (14 days); `YearPlanModel` keeps a cached plan's age and never offers the Következik card from it.

### Block builder + weekly review — the hand-decoded calls (`mezo-r36n9.83`, 2026-11-19)

The builder and the review **do not use the generated client**. The generated code decodes every enum strictly, and the
technique planner (T3) adds proposal line kinds (`technique`, `rep_range`), reason codes and evaluation fields while these
screens are live — one unknown value would fail the whole response. So `RawJSONClient` (`BoopCore/Train/PlanTransport.swift`)
sends JSON over the **same** `ClientTransport`, base URL and bearer token as the generated client (`Session.raw`), and
`PlanWire.swift` declares hand-written `Decodable` shapes whose enums are plain `String`s. `PlanClient` wraps 15 operations (the first nine below, then the six of the new-block flow):
`listMesocycles`, `getExerciseCatalog`, `evaluateMesoPlan`, `listWeekProposals`, `decideWeekProposal`, `replaceDayExercises`,
`updateMesocycleMusclePriorities`, **`blockSuggestions`** (`mezo-r36n9.116`: `POST /api/train/mesocycles/{id}/exercise-suggestions`
→ `PlanWire.BlockSuggestions*`, each suggestion with an optional style `prescription`; `scripts/check-ios-contract.mjs` now also
covers these raw-client operations), and **`updateMesocycleSettings`** (`PUT /api/train/mesocycles/{id}/settings`
`{trainingStyle?, techniquesEnabled?, weeklyReviewMode?}`, absent = keep; the run's own review mode overrides
`mezo.volume.weekly-review.mode`; `MesocycleResponse.weeklyReviewMode` is the effective mode — `docs/features/train.md` §4).
**New-block calls (`mezo-r36n9.113`, same hand-decoded rule — enums are plain strings, so a new fix or reason code never fails the response):** **`candidates`** (`POST /api/train/meso-plans/candidates` → `PlanWire.WireCandidates {candidates[], nothingFits, fixes[]}` with `lead`, each candidate its `splitKey`, `splitLabel`, `template`, `evaluation`, `recommended`, `reasons`), **`generate`** (`POST /api/train/meso-plans/generate` with `split` = the candidate's key → `WireGenerateResponse`), **`createTemplate`** (`createMesoTemplate`, returns the template id), **`startTemplate`** (`startMesoTemplate` `{startDate, status}` → the block) **`closeBlock`** (`closeMesocycle`) and **`discardBlock`** (`discardMesocycle`, the *Mégsem, eldobom* path; 409 `TRAIN_MESO_DISCARD_HAS_LOGS` when a workout is already logged). `WireCandidates` also carries `intakeBudget` (`WireIntakeBudget {usedSets, capacitySets?, emphasizeCount, emphasizeMax, raiseAllowed}`), `WireFix` an optional `muscle`, `WireGenerateRequest` optional `sessionMinutesTarget` + `sportGroups`. The builder's evaluate request always carries each row's `restSec` (minutes model v2 prices every set with its rest). `evaluate` and the builder's `WireEvaluation` carry the new `budget`, `basis` and `consecutiveHeavy` fields. **The BoopAPI generator filter is untouched.** Typed failures: `PlanFetchError` (`offline`, `unauthorized`, `notFound`,
`rejected(code)` for 400, `conflict(code)` for 409, `server`).

`ServerCache` (`BoopCore/ServerCache.swift`, `mezo-vxjj9`) is the read side's last-known-good cache: one JSON file per endpoint-and-day wrapping the payload and the instant it was fetched, so a screen can say how old what it shows is. It is read-only toward the server — no sender, no retry, no link to the outbox — and past `maxAge` a hit is not a hit (`get` returns nil and the caller says „nincs friss adat"). A corrupt entry is removed and reads as absent, unlike the outbox, which sets bad elements *aside* because those are the owner's unsent words. Its folder is `cache`, a third per-user folder beside `ledger` and `outbox`.

### Aznapi mozgás calls (`mezo-r36n9.326`, 2026-12-09, in the generator filter)

`getDayMovement` (`GET /api/train/movement/{date}`) and `listMovementDays` (`GET /api/train/movement?from&to`); `finishWorkout` now takes `WorkoutFinishRequest {note?, stars?, verdict?}`.

### Mezociklus life-cycle calls (`mezo-r36n9.288.28`, 2026-12-08, hand-decoded in `PlanClient`)

`pauseMesocycle` / `resumeMesocycle` (POST, → the block), `deleteMesocycle` (DELETE, 204), `updateMesocycleWeeks` (PUT `{weeks, lightWeek?}`), `renameMesocycleDay` (PATCH `{type}`), plus `deleteMesoTemplate`. 409 with a code → `PlanFetchError.conflict(code)` (`TRAIN_DAY_WORKOUT_RUNNING` → `.dayWorkoutRunning`), 422 → `.rejected(code)`; `MezociklusokModel.message` turns each into his words. `WireBlock` gains `pausedOn` / `pausedWeek`; status `paused` maps to `MezoCard.Kind.paused`, which `MezoGroups.running` also holds.


### Formulas (S3 — product calls; the code is the truth: `BoopScores`, `EnergyCurveModel`)

All scores are integers 0–100 (`clamp(round(x))`), computed from the assembled `BoopDay` and the owner-local "now".

- **alvás** = `round(100 × (0.7 × min(1, totalMin / targetMin) + 0.3 × clamp01((quality − 1) / 9)))`; with no quality, `min(1, totalMin / targetMin)` alone.
  Mirrors the sleep dimension of `DayEvaluationEngine` (private there, so duplicated). `null` without a night or with a non-positive target.
- **pulzus** = the Regeneráció pulse sub-score `clamp(round(70 + 18·z))`, `z = (mean − today) / max(2, SD)` over the resting readings of the 60 days
  before the date; under 7 of them `baselineRestingHr` and the score are null. Display = today's bpm.
- **mozgás** = `clamp(round(steps × 100 / stepsGoal))`; **steps null → mozgás null** (never a fake 0); non-positive goal → null.
- **fuel** = `clamp(round(kcalSoFar / (kcalTarget × share) × 100))` with `share = min(1, minutesSince07:00 / 840)` (linear 07:00 → 21:00). **null while
  `share < 0.05`** (before about 07:42, otherwise any breakfast reads 100 %), when `now` is not after 07:00, or the kcal target is not positive.
- **forma** = Regeneráció v2 (`mezo-r36n9.288.21`, pure `BoopRegeneracio`, spec
  [`2026-12-12-boop-regeneracio-design.md`](../superpowers/specs/2026-12-12-boop-regeneracio-design.md) §6). Inputs in `BoopDay.regen`.
  `base` = weighted mean of the PRESENT signals: `alvas` 45 (night `100 − 150·(1 − min(1, min/target))`, 70 % last night + 30 % the known nights
  of the 6 days before; without last night at least 2 of those), `pulzus` 35 (above), `terheles` 20 (`100 − 0.6 × yesterday's %` on the personal
  scale, `BoopTerheles.yesterdayPercent`, capped at 100). Null without both `alvas` and `pulzus`. **Short-night ceiling** on the base: 49 at ≤ 50 % of
  the target, linear to 100 at 75 %, charged to `alvas`. Then the morning slot's check-in ±10 (rested ×2, energy, −soreness, −stress, −pain), then
  the kímélő cap (ILLNESS/STOMACH 45, other 65; `fuelDays`, so a released day counts), then 0–100. **`70 + Σ points = forma` always**; the remainder
  goes to the largest base signal. State `ok | estimate | nodata`; warning when `z ≤ −1.5` and (check-in ≤ −5 or last night < 70 % of target).
- **Freshness of forma** — today's read lays `state`, the forma / pulzus metrics, `regeneracio`, `terheles` and `day.restingHrWeek` over the stored
  brief (`BoopBriefMapper.overlay`); the hash carries only the state word, ok / estimate / nodata, warning y/n, pulse known / learning / none and
  the check-in's direction (up / flat / down / none), and the prompt's `[Regeneráció]`
  line never has the number. A past day keeps its stored forma, state, caption and breakdown even when its words
  are generated anew (`closedDay`; a day stored without a score may get one), and its Terhelés band comes from that. The app re-reads the brief when
  a check-in reaches the server (`RitmusEnvironment.checkInTick` → `MorningTriggers`), and the check-in summary follows it (`briefChanged`).
- **state** (the **forma thresholds**): `≥ 70` good · `50–69` okay · `< 50` tired · forma null → `learning` on the wire (kept for older apps); the app says „Nincs mai adat”.
- **terheles** (S2 `mezo-r36n9.288.2`, personal since 2026-12-12 `mezo-r36n9.288.20`; `BoopTerheles` + train's pure `SessionLoad`, spec
  [`2026-12-12-boop-terheles-szemelyes-design.md`](../superpowers/specs/2026-12-12-boop-terheles-szemelyes-design.md)) — load units TE of
  a day = Σ sessions (each once, the dedupe of `BoopDayAssembler.dayLoads`) + movement. **Gym log:** working sets × 4 min × RPE
  (`10 − mean RIR`, 5–10, default 7), no set → clock minutes. **Sport log:** minutes × own RPE (default 6). **Unlogged Health
  strength:** minutes × 0.8 × `clamp(kcal/min, 6, 9)`. **Other unlogged Health workout:** minutes × `clamp(kcal/min, 3, 9)`, 5 without
  kcal. **Movement:** `steps/1000 × 20` (no steps: an unlogged `walking` workout, else without a session `activeKcal × 0.6`), capped so that alone it reads ≤ 25 %.
  `score = round(100 × ln(1 + TE/300) / ln(1 + full/300))`, never capped. **`full` (100 %)** = the owner's hard day over the 28 days
  before: `max(p90, 1.75 × median)` of the training days' session units, clamped 600–2400; under 6 training days the common
  `mezo.boop.terheles-full-units` (1200), `personal` = false. **`week`** = the last 7 days' TE (today included) ÷ the average week of the
  28 days before them: `< 0.8` less · usual · `> 1.3` more; null under 6 training days there or without data in its first week; informative only. History arrives as
  `BoopDay.loadHistory` (34 days, three range reads). `yesterdayPercent(BoopDay)` feeds Regeneráció (`mezo-r36n9.288.21`).
  Nothing known about the day → `score` null. Band from forma:
  85+ → 60–90, 70–84 → 45–75, 50–69 → 30–55, 35–49 → 15–35, < 35 → 0–20, forma null → no band; kímélő mód caps at 0–20.
  `state` = `nodata | learning | under | in | over`. **Overlaid fresh on every brief read** (the stored payload only refreshes on an
  input-hash change); the hash carries only the state and the week's word, so Boop's words (the prompt's `[Terhelés]` line) refresh when the day crosses
  the band. The prompt line gives a word level (könnyű / közepes / erős / kemény napnál is több) and the band, never the exact % (the
  words stay cached while the ring grows). Past days keep their plain hash (no word regeneration of history). A log without a clock
  time takes the same-kind unmatched Health workout of that day as its own (no double count; also tightens `yesterdayLoad`).
- **Energy curve** — 19 hourly points, index 0 = 06:00 … 18 = 24:00. Template by linear interpolation between anchors
  (06: 0.35, 10: 0.82, 11: 0.82, 14: 0.38, 15: 0.38, 17: 0.66, 18: 0.66, 24: 0.20), × `scale = 0.6 + 0.4 × forma / 100` (0.8 when forma is null).
  Then: first logged meal between 11:00 and 15:00 later than 13:30 → −0.05 at 14:00 and 15:00; a session at hour *h* → +0.06 at *h*, −0.08 at *h*+1 and *h*+2.
  A model, not a measurement. The mapper clamps each value to 0..1 (3 decimals); `dipHour` = the lowest point between 12:00 and 18:00 inclusive.
- **Session conflict** (rule only, `RuleVerdicts.conflict`): the latest-ending timed meeting that started before the session; if it ends less than 45 min
  before the session start (or is still running) → suggest meeting end + 60 min rounded up to :00/:30; past 24:00, all-day or overnight → no conflict.

S1 operations used: `login`, `register`, `me`, `completeOnboarding`,
`getBiometricProfile` (always 200; all-null fields = no profile), `upsertBiometricProfile`,
`listWeightLogs`, `logWeight` (201), `getWeightTrend`. JWT lasts 30 days, no refresh: a 401 signs out.

## 5. Integrations

Production API `https://46.225.112.172.sslip.io/api`. Body data, the weight goal and the sleep anchor are set up in
the app (Test → Testadatok és célok, since 2026-12-08); training plans in Edzés; the web app is retired (#52).

## 6. How to use it (consume)

Build/test commands and launch arguments: [`ios/README.md`](../../ios/README.md). Weekly install on the
owner's phone: `ios/scripts/install-on-phone.sh` (team id from `$BOOP_TEAM` or `~/.config/boop/team`;
exit 2 no team, 3 no phone, 4 build, 5 install). Until the paid Apple team is active (~2026-11-25) it signs with the **free
Personal Team** (weekly reinstall, `Boop.entitlements`: HealthKit + background-delivery, no push). When the paid team is active, `touch ~/.config/boop/paid`: the script then builds with
`CODE_SIGN_ENTITLEMENTS=Boop-Paid.entitlements` (adds `aps-environment`; the free team refuses the Push capability). Moving to the paid team is `mezo-r36n9.19` (label `paid-team`): subscribe, re-register the bundle id once, then verify background delivery, APNs and HealthKit deletions on the device.

## 7. How to extend it

New API call: add the operationId to the generator config, run `sync-openapi.sh`, wrap it in a
`BoopCore` model with a stub-transport test (`StubTransport` in `BoopCoreTests`). New screen: reuse
`LagyTabPage` / `LagyFlowFrame` and the kit; copy look and copy from the spike's `Lagy*.swift`.

## 8. Testing

- **Backdated capture, catch-ups and drinks (2026-11-24, `mezo-r36n9.159`–`.161`):** BoopKit `WhenTests` (window, clamp, labels, toast, sleep note), `NaploWeekEntriesTests`, `NaploCatchUpsTests` (today's passed moments at the 10:00 / 14:30 edges, a past day's three doors, nothing outside the week), `CheckInCatchUpTests` (the moment's own time, the eyebrow, 21:00), `RitmusClientTests` (+ journal lines), `MealCaptureKindTests` + `FoodOutboxTests` (an offline drink stays a drink), `AsPlannedTests`, `TrainAsPlannedClientTests` (clientRef = item id, a 409 is final), `OutboxTests` (+ the booking's group) — native on this Mac; app `QuickSheetsWhenTests`, `NaploCatchUpModelTests`, `CheckinFlowTests`/`EsteFlowTests` (+1 each), `MealComposerTests` (+1), `MealComposerDrinkTests`, `EtelDrinkRowsTests`, `WorkoutAsPlannedModelTests`, `NapkelteTokensTests` (+ `cup-cream`) under `xcodebuild test` on the Xcode Mac; backend `MealSlotsTest`, `UsualMealRankerTest` (+1), `MealDrinkApiIT`, `WorkoutAsPlannedIT` (8).
- **Sheet close + quick doors + the Súly area (2026-11-24, `mezo-r36n9.156`–`.158`):** Merged in `a32ba6cdc` after a fresh-context review whose four important findings were fixed with failing tests first (the scale's weigh-in re-read on scene active / room open, the trend's own direction words, the close button honouring the saving guards, a fault after offline keeping the age); the full native BoopCore suite then stood at 995 tests in 97 suites. BoopKit `SulyLogicTests` + `SulyHeadTests` (the pace score's bands, the head's words), `SulyClientTests` (trend, logs, profile, typed faults), `SulyStoreTests` (score from trend + season, no season, insufficient data, offline cache with age, body samples from a stub `HealthReader`, the BMI), `SulyRowsTests` (weeks, curve, BMI, latest sample) — 41 tests, run natively; `NapkelteTokensTests` (the gold world, the body glyph, the tab marks); app `KezdolapRingTests` (nine areas, the Súly orb's number and dash), `CaptureSheetTests` (the five doors and their picks), `MaiCopyTests` (hue count + 3), `RitmusTickTests` (the weight tick) — compile for the Boop test bundle, run on the Xcode-ready Mac (`mezo-r36n9.150`). Flags: `-previewHome suly -sulyTab …`, `-sulyState …`.
- **Home ring numbers + quick log (2026-11-24, `mezo-r36n9.151`–`.154`):** BoopKit `FoodPhotoPartTests` (the photo parts say `image/jpeg`), `OrbScoreTests`, `PenzWeekShareTests`, `QuickLogTests` (night length, sports), `QuickLogSenderTests` (weight / sleep senders, refusal, queue groups) — the **whole BoopCore suite, 951 tests in 92 suites, ran natively on macOS** with no skips once `PenzStore.read` stopped using `async let` (§9; the new Mac has no Developer Mode for the simulator runner); app `KezdolapRingTests`, `CaptureSheetTests`, `MaiCopyTests.learningKeepsTheOtherFourScores` compile in the Boop test bundle and run on the Xcode-ready Mac (`mezo-r36n9.150`). Flags: `-previewOpen water|supplements|sport|weight|sleep|journal`, `-previewLearning YES`.

- **Levél (2026-11-21):** BoopKit `LevelLogicTests`, `LevelClientTests`, `LevelWallTests` (793 BoopKit tests at the last run); app `LevelRoomTests` (23) and `WallNotifierTests` (20+: ring time clamp, cap per fire day, seen-today, per-user isolation, overlapping reconciles, markSeen during a reconcile); the Boop scheme ran 480 tests. Pre-existing flakes, not Levél: `EdzesSwapTests.overlappingSavesLeaveTheStoreAsTheServerHasIt`, `MorningClientTests.movingIsTrueOnlyWhileAMoveIsInFlight`.

- S2.5 kit tests: `NapkelteTokensTests`, `NapkelteRenderTests` (landscape per hue, glass, pills and tabs at
  accessibility sizes, frames, nav labels), `NapkelteOrbTests` (palette padding, rise clamp, learning state,
  reduced motion), `NapkelteChartTests`, `NapkeltePathTests`; core `NapEmptyStateTests`; app `ShellTests`,
  `AuthCopyTests`, `NapCopyTests`.

- `BoopKit-Package` (simulator): generated-client decoding, session states (no token, 401, offline,
  sign-in), error mapping + copy, onboarding order/resume/local day, design kit (fonts, glyph catalog,
  photos, tokens, `hu1`).
- `Boop` app tests: `AuthForm` rules, greeting by time of day, connect copy (`summaryLine`, `countsChip`).
- S2 kit tests: `HealthBuildersTests` (nights across midnight, naps, two sources, hypnogram, workouts, days),
  `CalendarSnapshotTests`, `HealthSyncTests` (60-day first window, 2-day overlap, batching + progress,
  interrupted backfill, idempotent re-send, calendar denied/granted, 401 stops).
- **B1:** backend `HealthSchemaIT`, `HealthSampleServiceIT`, `SleepLogDedupMigrationIT`, `SleepNightMergeTest`, `WorkoutReconcilerTest`, `ApnsDeviceContractIT`, `BoopB1MergeScriptIT`; BoopKit `HealthSyncTests` (anchors, deletions), `HealthBackgroundTests`, `PushRegistrarTests`, `HealthBuildersTests`.
- Backend: `WearableSleepServiceIT`, `WearableServiceIT`, `WearableContractIT` (+ existing sleep ITs).
- **S3 backend** (`-Dmezo.test.use-testcontainers=true`, brief ITs need `@ActiveProfiles("companion-fake")`):
  `BoopRepositoriesIT`, `BoopDayAssemblerIT` (owner scoping, 00:30 local picks the new day under a UTC server), `BoopScoresTest` + `EnergyCurveModelTest`
  (plain unit, value-pinning), `BoopVerdictWriterIT` (valid JSON used, junk falls back, learning headline), `BoopBriefServiceIT`, `BoopBriefConcurrencyIT`,
  `BoopContractIT`, `SessionTimeIT`, plus `ArchitectureTest`. Run e.g.
  `./mvnw test -Dtest='Boop*,SessionTimeIT,EnergyCurveModelTest,ArchitectureTest' -Dmezo.test.use-testcontainers=true`; the full suite
  (7314 green before the last fix rounds) with `./mvnw clean test -Dmezo.test.use-testcontainers=true`.
- **S3 BoopKit** (`BoopKit-Package`): `MorningClientTests` (local date on the wire, gregorian dates on any device calendar, 409 → limit, move/undo,
  unauthorized sign-out, future-date fallback, load guard), `PathBuilderTests` (ordered id/title/time sequences per orb, after-midnight, 24:00),
  `PathFixtures`, `LensTests`, `BoopVoiceTests`; kit `NapkelteChartTests` (week bars with missing days).
- **S3 app** (`Boop` scheme): `MaiCopyTests`, `MaiBelowTests` (tile mapper, swipe mapping, -ra/-re suffix), `SheetsTests` (routing, magnifier index, weeks),
  `MaiModeTests` (evening, kímélő, sky choice, reminder target), `BedtimeReminderTests` (trigger = target − 30 min, crosses midnight).
  Last recorded counts: app 73, BoopKit 106 + 48. Commands: [`ios/README.md`](../../ios/README.md).
- **B3 BoopKit** (`BoopKit-Package`): `OutboxTests` (persistence, order, backoff vs order groups, attempt cap, offline not counted, refusal and *Újra*, relaunch), `RitmusClientTests` (status mapping per kind, idempotent resend, the 401/409/timeout rulings, voice upload), `DayLedgerTests`, `SnapshotBuilderTests`, `VoiceJournalTests`, `ChatStoreTests`, `CheckInQuestionsTests`, `CheckInSlotTests`, `GoalSuggestionsTests`, `NaploDaysTests`, `DayPlanGoalsTests`; kit `EnergyCurveGeometryTests`.
- **B3 app** (`Boop` scheme): `CheckinFlowTests`, `EsteFlowTests`, `MaRitmusTests`, `RitmusRemindersTests` (rolling horizon, done moments left out, tap routing), `RitmusSyncTests` (end-to-end sync order, refused rows, re-close, relink, sign-out), `BoopChatTests`; DEBUG flags in `ios/README.md` for simulator review of every route.
- **B3 backend** (`-Dmezo.test.use-testcontainers=true`): `DayCloseServiceIT`, `DayCloseApiIT`, `CheckInBoopIT`, `WearableCheckInBiomarkerSourceIT`, `IntentionFocusClientRefIT`, `JournalClientRefIT`, `ChatDayIT`, `ChatDayParityIT`, `BoopChannelChatIT`, `BoopSessionDoneIT`, `BoopPromptsTest`, `BiometricsContractIT`, `ArchitectureTest`.
- **B4 backend** (`-Dmezo.test.use-testcontainers=true`): `SensitivityServiceTest`, `RecipeAllergenRollupTest`, `OffClientTest`, `PantryImportBarcodeIT`, `PantryCatalogServiceIT` (barcode race), `MealCoachPolicyTest` / `MealCoachPromptTest`, the day-plan units (`WindowPlacerTest`, `BudgetSplitterTest`, `SuggestionPickerTest`, `UsualMealRankerTest`, values copied from the web planner's own pinned cases) + `FuelPlanIT`, `UsualMealsIT`, `ImageStoreTest` + `MealPhotoIT`, `RecipeImportIT` (+ SSRF / switch-off / LLM-unavailable variants) + `RecipeJsonLdParserTest`, `RecipeImageIT`, `ClientRefIdempotencyIT` (a real two-thread race), `PurgeRestartScriptIT`, `ArchitectureTest`. The full suite was 7575 tests.
- **B4 BoopKit / app** (`BoopKit-Package`, `Boop` scheme; run on a simulator): `FoodClientTests`, `FoodRecipeClientTests`, `SensitivityRulesTests`, `FoodOutboxTests` (offline capture keeps its own date after midnight, photo beside the queue, confirmation card not a saved meal, 7-day failed with values kept), app `EtelMaTests`, `EtelStoreTests`, `MealComposerTests`, `DraftNoticeTests`, `ServingConfirmTests`, `RecipeImportReviewTests`, `EtelKamraTests`, `EtelHetTests`, the settings/skip/supplement tests and `MaFoodRowsTests`. Last recorded: app 359, BoopKit 385 + 67. Two B3 tests (`MorningClientTests.olderLoadNeverOverwritesNewer`, `VoiceJournalTests.slowOnDeviceRecognitionTimesOutToTheUpload`) flake under machine load and pass idle. `swift test` on macOS fails (CMMotionManager) — use `xcodebuild` on the package scheme.
- **B6 Évad S1** (`BoopKit-Package`): `EvadClientTests`, `EvadStoreTests`, `EvadLogicTests` (see [`season.md`](season.md) §8); app `ShellTabTests` and kit `NapkelteSpineTests` pin the „Évad" label.
- **B6 Évad S2**: kit `EvadWallTests` (no season → no candidates, season end `.happened`, learned insight `.improves`), `EvadLogicTests` (Hogy megy facts, excused line, `sleep_food` line), `EvadClientTests` (adherence path); app `EtelHetTests` (server days = local rule, the server's kímélő day and judged flag win, an unanswered day keeps the local rule).
- **The logged meal's page (`mezo-r36n9.227`, `.245`)**: kit `GlucoseResponseTests` (the web rule's cases, the low-band limits, unknown against known-0 fibre); app `MealScoreLogicTests`, `ScoreBlocksTests`, `GlucoseDrawerTests`, `MealDetailPageTests` (a drawer closes without closing the page), `DrawerBlurHostTests`, `MealOfflineBarTests` (the bar covers the page only offline). Preview flags: `ios/README.md` (`-etelDay photo`, `-etelSheet meal`, `-mealCase`, `-mealDim`).
- **Étel colour and pictures (`mezo-r36n9.229`)**: kit `FoodPhotoStoreTests` (a second read sends the ETag and a 304 serves the stored bytes, a replaced / deleted / delete-all picture is never brought back by a late answer, another account never sees a photo, a late answer after sign-out is not saved, the oldest files go first over the limit, a broken file counts as missing, a thumbnail keeps its orientation and is never enlarged) and `RoomLookTests` (`defaultsAreTodaysLook`, `softNeverGoesBelowTheElementsOwn`); app `EtelLookTests` (tones, the food groups, the soft-white rule), `EtelPictureTests` (own photo wins, one recipe's photo, two recipes or an extra food get none, `theMealHeadAsksForTheRightLargePicture`, Ma loads only the recipe photos it needs and none without a one-recipe meal, a recipe without a photo costs no request, only the newest six large pictures stay and a memory warning drops them, a gone photo disappears, a stored photo shows before the server answers and offline), `EtelMaTests.maRowShowsKcal_onlyWhenTheCardHoldsSeveralMeals`, `EtelReceptekTests.slotLabelsMapToTheirMealTone`, `EtelKamraTests.theNovaMixKeepsItsWords`, `EtelHetTests.hetBarStyle_followsWhatTheDayHas`, `EtelMenuTests.aSnackLabelledTizoraiWearsTheMorningTone`. Counts on the merged code: BoopKit 1415 + 93 + 9; Boop 847 with one known failure, `MealDetailPageTests.testGlucoseDrawer_closesWithoutClosingTheMeal` (`mezo-r36n9.271`, also fails on plain `main`). Check-round evidence (contrast on ~60 real screenshots, Increase Contrast, colour-blind filters, other-rooms pixel comparison): [`epites-ellenorzes.md`](../superpowers/specs/assets/etel-szin/epites-ellenorzes.md). Not checked: a spoken VoiceOver walk, Reduce Motion, Reduce Transparency, Instruments with 30 large photos, a real network cut.
- Not in CI (`ci.yml` does not build `ios/`); run locally.

## 9. Decisions, gotchas & deferred

- **Chat small fixes (2026-12-11, `mezo-r36n9.347`, `.316`, `.361`, `.355`).** A failed photo/file question shows „Elvetem” next to *Újra*: `ChatStore2.drop` removes it locally and from the outbox and deletes its server uploads (best effort). A 400 on a photo/file send (the thread changed under a retried question) re-uploads once from the `photos`/`files` cache into the current thread. `ChatPickedFile.load` reads through `NSFileCoordinator` off the main actor; the preview temp folders are removed on dismiss and swept on the next preview; the `chat-files` cache is capped at 100 MB at store init (oldest first). Offline questions typed into one new draft thread now share the thread the first delivery created (`adoptDraft` rewrites the queued siblings) — in memory only, so an app relaunch in between falls back to one thread each. A retried answer reads back a delivery that arrived meanwhile (`settle`). `ChatDrawer` builds its `ChatSearchModel` on the first typed letter; `AHetedStore.loading` is a counter of loads in flight.
- **Étel look: traps and choices (`mezo-r36n9.229`, 2026-12-02).** (1) **A drawer presented as its own sheet does not inherit the room look** — the score, dimension and blood-sugar drawers of the meal and recipe pages stayed on the dark ground until the content got `.environment(\.nkRoomLook, EtelLook.room)` (seen dark, then green). Hand the look to every new Étel sheet. (2) **Small text below white 70 % fails 4.5:1 on Étel cards**; use `.etelSoft` (90 %). The word-contrast tool reads about 12 % low (validated on a known image). (3) **Simulator screenshots:** `simctl launch` needs `--terminate-running-process`, otherwise `-previewHome` is ignored and the old screen is shot. (4) **The meal page's window tests fault on `main` too** (`mezo-r36n9.271`; the three suites that set and remove the app-wide `etelDay` key are the likely cause, not proven): `testGlucoseDrawer_closesWithoutClosingTheMeal` and sometimes `MealOfflineBarTests`. Not ours; do not chase it here. (5) **Decision #140 (green + honey + coral) now holds for every Étel page**, not only the recipe evaluation; the macro colours (`EtelPalette.dayMacro`) and the meal tones never mix (tone = surface, macro = data mark). (6) **The API sends 0, not „unknown", for a missing macro**, so only 0 / 0 / 0 can mean „no macro data" on a Hét bar; a partly filled day is split by what it has. (7) Known exceptions, not fixed here: the shared tab bar's unselected labels (about 2.4–4.5:1) and cut labels at AX5, and the shared day curve's hour labels at AX5 (2.9:1) — both belong to shared kit pieces that every room uses. Filed apart: the three „empty" titles after a failed first load and the over-budget wording (`mezo-r36n9.237`), the tab bar (`mezo-r36n9.238`). Deferred: saved copies of the day, shelf and recipe lists (`mezo-r36n9.61`).
- **`.geometryGroup()` before `.blur` on the meal and recipe pages — do not remove it (`mezo-r36n9.245`, 2026-11-30).** If the page is scrolled while its drawer is closing, removing the blur moves the scroll view into another container, and the tiles' tap areas end up 62 pt away from where they are drawn. A tap low on a tile then opens the one below. `geometryGroup()` keeps one container. `DrawerBlurHostTests` checks on both pages that the scroll view keeps its containers when a drawer closes. Any page that blurs itself behind a sheet can have the same fault. The owner accepted the fix's look changes that cannot be seen („Ami nem látszik, maradhat”).
- **Tests that steer the preview through `UserDefaults` go under `EtelPreviewDefaultsSuite` (`mezo-r36n9.273`, 2026-12-03).** `PreviewTransport` and the Étel pages read process-wide keys (`etelDay`, `mealDim`, `receptDim`, `mealCase`), and Swift Testing runs separate suites in parallel, so a suite that sets or removes one changes another suite's day or drawer mid-test. `MealDetailPageTests`, `MealOfflineBarTests`, `DrawerBlurHostTests`, `RecipeDetailPageTests` and `FoodPreviewTests` are nested in that one `.serialized` parent (`ios/BoopTests/EtelPreviewDefaultsSuite.swift`): together they failed 5 runs out of 5 before, and passed 5 of 5 after. A new suite that touches these keys belongs there too. Run them with `-only-testing:BoopTests/EtelPreviewDefaultsSuite`.
- **Recipe toggle = full-set write (2026-11-28, `mezo-r36n9.196`, decision #137).** The server takes the **whole allowed-recipe set** (`EvadClient.putRecipes`), so every „Menübe jöhet" tap in `EvadMenuStore.setAllowed` is a read-modify-write. Two quick taps must keep **both**: the store keeps the unconfirmed taps in `desired`, `allowedIds` applies them on top of the last server answer, and taps made while a write is under way ride the next loop iteration. Never build the set from the server answer alone, and never queue a toggle offline — it refuses with „Ehhez internet kell." and leaves the set as it was. A recipe that does not fit his rules (`usable == false`) cannot be switched on.
- **One destination type, no spine (2026-11-28, `mezo-r36n9.196`).** Every cross-page jump goes through `openDestination` → `RitmusRouter.go` → `KezdolapView`, which closes an open route and then opens the new one after 0.5 s (a room cannot be swapped in place; opening both at once drops the second). `BoopDestination` is the only vocabulary (`.nap(tab)`, `.chat`, `.room(RoomEntry)`, …); `RitmusRouter.destination` holds the pending one and `takeDestination()` consumes it exactly once. Never reintroduce a place/tab enum or a per-screen `openPlace`; a new "go to X" link adds a `BoopDestination` case. `homeDestination(restored:)` maps the old persisted place once on launch (Napló → Nap › Napok, Boop → chat, Évad → Évad room, else the ring). The floating "+" is hidden on the chat and lifted above a room's bar — a new room bar must raise it too.
- **Mezociklus management ships as one server step per lifecycle action (2026-11-26, `mezo-r36n9.177`).** Restart, run-again and close are single endpoints, not phone-side chains, so a failure leaves nothing half-done; a tap on a card only navigates (starting is the bottom bar's job, behind a confirm when a run is active). The missed-workout count is shown only when computed from logged data; Boop's evaluation arrives minutes after the close. The template is only overwritten on „A sablont is frissítem" / „Mentés a sablonba".
- **A photo draft needs a funded vision provider (2026-11-24, `mezo-h38eq`).** After the JPEG multipart fix, two live meal-photo analyses still failed before the draft: Gemini returned `402 prepayment credits are depleted`. The server's common vision route now uses OpenAI `gpt-5.6-luna` in production ([ADR 0059](../decisions/0059-route-vision-to-openai.md)); the installed Boop app needs no update for this server-side change. The sound-transcription route remains on Gemini.
- **A contract edit is not live until the fragments are merged (2026-11-24).** `api/openapi.yml` is the bundle the backend's generator and `sync-openapi.sh` read; editing `api/feature/*.yml` alone changes nothing — run `cd api/generate && npm run generate:api` first (the worktree needs that folder's `node_modules`). Two test runs were lost to this in `mezo-r36n9.160`.
- **The design kit has no BoopCore dependency (2026-11-24, `mezo-r36n9.159`).** `NKWhenRow` therefore takes primitives (the resolved label, which chip is on, the picker binding and range, callbacks); the app's `WhenRow` binds `WhenChoice` to it. Keep kit views free of core types.
- **A catch-up is stamped at the moment's own time, never „now" (2026-11-24, `mezo-r36n9.159`).** The server keeps one instant per check-in (`savedAt`) and the phone draws the energy dot and reads the Health snapshot around it; a dél caught up at 21:40 would otherwise land at 21:40 with today's pulse. The same for the close (21:00). The „utólag" marker was dropped for that reason (no second instant to derive it from).
- **A drink captured offline must carry its kind (2026-11-24, `mezo-r36n9.160`).** `MealDraftSender` computes the draft later with the drafter's slot; `MealCapture.kind` pins `drink` on it. An older queue without the field decodes as a meal.
- **A booked workout's 409 is final (2026-11-24, `mezo-r36n9.161`).** `TrainClient.map` retries most 409s; the as-planned sender returns `.failed` with the server's words instead, so the Napló's row says „Ezen a héten már megvolt." rather than waiting.
- **The gym door reads the week and the queue (2026-11-24, `mezo-r36n9.161`).** `gymDone` (BoopCore `AsPlanned.swift`) counts a template day done when the server's history has it completed on any day of the date's Mon–Sun week (D5) or a `workoutAsPlanned` booking for it still waits in the outbox (`asPlannedBookings`); a live session on the phone (`EdzesStore.sessionFile`) hides the door. Found by the final review: the door reappeared after an offline Megvolt and offered days the server would refuse. A drink card from the queue carries `PendingDraft.kind`, so the composer reopens it in drink mode (`MealStart.kind`); the Recept/Kamra doors in drink mode go through the kind-aware `slot(at:)` too.
- **Covers over a sheet (2026-11-24).** The Napló day sheet presents its own `fullScreenCover`s (check-in, close) and `sheet` (Megvolt) from inside the sheet — the one exception to „presentations at page level", because the sheet is the day's page.
- **A generated multipart binary part has no content type (2026-11-24, `mezo-r36n9.151`).** The contract declares `photo: {type: string, format: binary}` without an `encoding` block, so swift-openapi-runtime writes `content-type: application/octet-stream` for `.photo(...)` — and the server's meal AI draft refuses any photo part whose type is not `image/jpeg|png|webp` (400 `VALIDATION_INVALID_VALUE photo`), the image store likewise. The owner saw „Most nem sikerült kiszámolnom…" on every photo capture, and no saved meal ever got its photo. `FoodClient.jpegPart` sends both parts as raw `.undocumented` parts naming `image/jpeg` (the „Ezt főztem" pattern); `FoodPhotoPartTests` pins it. Any new binary upload must do the same (or the contract must grow an `encoding` block and the generated part must be checked).
- **`.refreshable` leaks into every sheet below it (2026-11-24, `mezo-r36n9.156`).** The refresh action is an environment value: a `.refreshable` applied *outside* a view's `.sheet` modifiers reaches the sheets' content, and every `ScrollView` in them grows pull-to-refresh — a pull at a sheet's top then runs the page's reload instead of the drag-to-dismiss (the owner's „lehúzom és frissül"). Apply `.refreshable` to the page view itself, before the `.sheet` chain; `EnvironmentValues.refresh` is read-only, so it cannot be cleared inside the sheet.
- **Ten `async let`s abort the app (2026-11-24, `mezo-r36n9.153`).** `PenzStore.read` fired its ten reads as `async let`s awaited in two tuples; built with Xcode 26.3 (Swift 6.2, iOS 26.3) that aborts the process — `swift_task_dealloc` fatal error in `asyncLet_finish_after_task_completion` — the moment the store loads: in the simulator (the Pénz room, the "+" Kiadás sheet, and now the home ring) and natively (every Pénz client suite exited with signal 6). Rewritten as ten unstructured `Task`s awaited by `.value`: the 11 Pénz suites (114 tests) pass natively, the app launches. `LevelStore` (two async lets) and `BlockBuilderModel` do not trip it; prefer `Task {}` handles or a task group over long `async let` fan-outs.
- **"learning" is about Forma alone (2026-11-24, `mezo-r36n9.152`).** `BoopScores.stateOf` says `learning` whenever Forma is null (no known night and no comparable pulse); the app used to nil every metric's score in that state, so the whole ring and every hero read "–" while Alvás, Étel, Edzés and Energia had numbers. `visibleScore` keeps the four.

- **Capacity reason guard moved (B7 K3).** `BoopVerdictWriter.acceptReason` now delegates to the shared `techcore/text/DigitGuard` (same rule: the model's capacity reason is kept only if it brings no new digit run); the proposal wording in capacity uses the same guard. Behaviour unchanged (`BoopCapacityReasonTest`).
- **Contract copy re-synced after the web-only areas left (2026-11-19, `mezo-r36n9.97.4`).** `openapi.yaml` lost the tutorial, telemetry and admin hub operations (none in the filter); `node scripts/check-ios-contract.mjs` (in the cheap gates) proves all 121 filter operations are still in `api/openapi.yml`.
- **Contract copy re-synced after the XP world left (2026-11-19, `mezo-r36n9.97.5`).** `openapi.yaml` lost the gamification, quest, progression and activity operations (none in the filter) and their schemas; the optional `levelUp`/`medals` on `WorkoutInstanceResponse` stay (the app never reads them, and the server no longer fills `levelUp`). `check-ios-contract.mjs` still finds all 121 filter operations.
- **Contract copy re-synced after browser web push left (2026-11-19, `mezo-r36n9.97.7`).** `openapi.yaml` lost the web push subscription/test/pref/schedule operations and schemas (none in the filter); `registerApnsDevice`/`unregisterApnsDevice` and the server's `apns_device` registration are unchanged (`DeviceRegistrationStillWorksIT`). `check-ios-contract.mjs` still finds all 121 filter operations.
- **Web-app links removed (2026-11-19, `mezo-r36n9.97.2`, decision #52).** `BoopConfig.webAppURL` is gone: the Terv and Nap "a webes appban" cards and the account sheet's "Webes app" row no longer exist, with no replacement card. Web-only settings are changed by a session on the owner's request until a later slice adds screens. Terv with no weight and no session shows an `NKNotLiveYet` card ("A terveid ide költöznek", 2026-11-19).

- **Block builder traps (2026-11-19, `mezo-r36n9.83`).** (1) An overload trap cost a 51 GB runaway test: inside
  `RawJSONClient`, a generic `send<B: Encodable, T: Decodable>(…, body: B)` calling a raw `send(…, body: Data)` resolved to
  **itself** (`Data` is `Encodable` and `Decodable`) and recursed, re-encoding an ever-growing body. The raw one is now
  `sendRaw`. Run kit/app tests with `-test-timeouts-enabled YES -maximum-test-execution-time-allowance 60`. (2) The app has
  its own `ReviewLine` type; the deck spells `BoopCore.ReviewLine`. (3) The evaluator's `dayIndex`/`exerciseIndex` index the
  **request's** order — the draft sends days and exercises in block order, so proposals apply by index; never sort the
  draft. (4) `replaceDayExercises` keeps exercise ids when the list is the same exercises in the same order (updated in place, so a pending manual proposal's lines survive a builder save) and re-mints them otherwise: always re-read the block after a save before the next edit. (8) Technique + challenge together and the recommendation (`mezo-r36n9.98`, decisions #54/#55): `setTechnique`/`setChallenge` no longer clear each other (pill „Pihenős drop + kihívás”); the picker opens with a *Boop ajánlása* card from `MesoPlanEvaluation.recommendations` (server `TechniqueRecommender` = the planner's `defaultTechnique`; reason codes `stable_machine`, `isolation_pump`, `lengthened_safe`, `all_out`, `no_safe_technique` → `techniqueReasonText`; only for a block with a style and techniques on) plus the weekly AI's `note` for that exercise (`BlockBuilderModel.aiNotes`, from this week's proposal lines). **The challenge rule (decision #72, `mezo-r36n9.127`):** `DraftExercise.canTakeChallenge = challengeAllowed && judged`; `challengeAllowed` is the catalogue item's server-computed `challengeAllowed` (every exercise but a free-weight compound), falling back to the same kit rule from `gear` and, against a server without either, the old stable + lengthened-friendly rule (`DraftExercise.challengeAllowed(item:type:gear:)`); the refusal reads „Szabadsúlyos alapgyakorlaton nincs kihívás.” („Saját gyakorlaton nincs kihívás.” without a catalogue row). (7) Technique picker (`mezo-r36n9.94`, 2026-11-19): on Napok each judged exercise has **one** pill (+ technika vagy kihívás / the technique / Kihívás a végén) so the row never changes height; tapping it opens `TechniquePicker` (sheet at page level, full height): all techniques including `top_pause` (unavailable ones dimmed with `DraftExercise.unavailableReason`), the day's challenge as its own row (`setChallenge`, one a day, compatible with a technique), an *i* button revealing `SetTechnique.about` under each; a planner/AI pick (`techniqueSource` planner/ai, untouched) wears a **Boop** tag (`pickedByBoop`). The review tile shows T4's `WeekProposalLine.note`. DEBUG `-previewBlokkPicker N`, `-previewBlokkPickerInfo YES`. (6) Owner round after the first install (2026-11-19): the muscle card shows the band and the days as pills plus an always-visible *Miért ez a sáv* box (tier + numbers, sport note); the room **preloads** the builder (block, catalog, first evaluation) so it opens without a spinner, and a mid-preload open joins the in-flight load; the builder and the deck **zoom out of the tapped button / card** (`matchedTransitionSource` + `.navigationTransition(.zoom)`, `PlanZoom`) instead of sliding up — a swipe down zooms back. (5) Review fixes (2026-11-19): Save always wins over *Igazítsd a sávba* when there are edits; edits are carried onto a fresh read as deltas when the server changed the value too; a partial save failure keeps the unsaved edits; proposals apply only against a fresh evaluation.
- **Dates with fractional seconds (2026-11-11, `mezo-r36n9.25`).** Java `Instant`s reach the app with microseconds (the brief's `generatedAt`). The generated client is built with `FlexibleISO8601Transcoder` (`BoopCore/APIClient.swift`) that reads both forms; the runtime default rejected fractions and every live brief failed ("akadt el"). Test fixtures must include a fractional stamp (`MorningClientTests.loadReadsFractionalSecondTimestamps`).
- **Napkelte traps (S2.5):** the orb shader needs exactly four colours (`orbPalette` pads — three crashed it);
  a `LivingOrb` inside a tap target swallows the tap (`allowsHitTesting(false)` on the orb, tap on the column);
  four Lágy glyphs (check, clock, camera, book) blob when tinted white, so `NKGlyph` draws them as outlines;
  the simulator's network is blocked by the Mac's firewall, so DEBUG `-previewStep profile|weight|hello|connect`
  shows onboarding steps without the server.

- Free Personal Team: 7-day profiles, ≤ 3 sideloaded apps, ≤ 10 App IDs per week — never rename the
  bundle id; the team id is never committed.
- The Debug configuration must carry `SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG` (hand-written
  project); the `-preview onboarding|shell` launch switch is DEBUG-only.
- On the owner's Mac the **LuLu** firewall blocks network calls from the ad-hoc-signed simulator app
  (Safari in the simulator and host processes are fine); allow "Boop" in LuLu to test live calls.
- `confirmationDialog` attached inside scroll content did not present — attach it at page level.
- **Multipart photo parts need an image content type** (`mezo-r36n9.63`): the generated multipart part for a
  `format: binary` array item is sent as `application/octet-stream`, and the server checks each part's own type
  against JPEG/PNG/WebP. `FoodClient.cooked` therefore sends the photos as `.undocumented(MultipartRawPart)` with
  `Content-Type: image/jpeg` (pinned by `testCooked_sendsMultipartWithTextAndEveryPhoto`). The older single-photo
  routes still use the generated type — the live import-photo route is worth a look on the phone.
- **DEBUG review hooks must not persist**: a hook that writes `UserDefaults` survives every later launch (the
  `-etelReview` state stuck once and `defaults delete` via `simctl spawn` cannot reach the app container). Read
  hooks from the launch arguments only.
- Presentations: attach sheets/covers/dialogs at page level and let the page read the flag in its body
  (`NapEmptyView` + `connectCover`); reading `scenePhase` on `RootView` itself stopped every presentation,
  so the foreground/calendar triggers live in the invisible `SyncTriggers` view (S2).
- HealthKit: the simulator has no Health data, so the walk-through ends on the no-data card; the
  `-preview` switch uses a DEBUG-only `PreviewTransport` that answers the Wearable endpoints locally.

- **S3 rulings** (ledger `.superpowers/sdd/2026-11-10-boop-s3-reggel/progress.md`):
  - P1: `day.hrToday {min, avg, max}` added to the contract and assembler — the pulse sheet shows daily min/avg/max (spec §9.3).
  - P2: `day.observations` are the patterns awaiting the owner's decision (what `decidePattern` accepts); swipe right = confirm, left = reject.
  - Error code is `BOOP_REGENERATE_LIMIT_REACHED` (UPPER_SNAKE like the other message codes), not `boop.brief.regenLimit`.
  - Hypnogram stage order 0 awake, 1 REM, 2 light, 3 deep, matching the shipped kit colours.
  - `busySlots` = 72 slots, 06:00–24:00, 15 min each; session minutes/time/plannedTime and sleep stage minutes are nullable (real data has nulls).
  - Observations = proposed patterns, newest 3; lead = title, bold/tail empty; strength from belief → confidence → |r| scaled 0..5.
  - Missing resting HR → forma uses a neutral pulzus 70; sleep score mirrors `DayEvaluationEngine` (no companion refactor), duration only without quality.
  - Conflict "last meeting" = latest-ending timed event that started before the session; a meeting running at the start counts; past 24:00 → none.
  - "≤ 2 sentences per metric" is a prompt instruction, not truncation (cutting Hungarian mid-thought reads worse).
  - Input hash uses night content + weight values (no updated/log id on `BoopDay`); steps, HR and the exact clock excluded — the movement score in a cached brief
    lags until a hashed input changes, the time-of-day bucket turns, or the owner regenerates. The intention is hashed by content (creed + foci), not an id.
  - `BoopCore` cannot import `BoopDesign`: `MetricKey` (string enum) is bridged to `Hue` in the app; `PathBuilder`/`Lens` take `MetricKey` and return BoopCore value types
    (`PathStep`, `LensAction` with a glyph name), mapped to `PathStation` in the app.
  - `Lens.action` is nil when Forma's current check-in is done (app shows "Boop elmondja"); weigh-in is not a station; the session is never marked done
    (the brief has no done flag); recovery adds walk / water / early bed.
  - Audio follows the approved spike (`.playback` + `.spokenAudio` + `.duckOthers`, deactivated with `.notifyOthersOnDeactivation`), not `.ambient`; there is an in-app mute.
  - With a brief loaded Mai stays through sync states; long-press menus use `Menu(primaryAction:)` (`contextMenu` does not open on glass).
  - Tiles without v1 data were adapted: Elalvás = bedtime, Feszültség → Pulzus ma min·átl·max, Víz "–" + hamarosan, kcal bar vs 500, glyphs instead of photos.
  - Pulzus breath targets the next upcoming densest block (an in-progress one loses).
  - A napom = strict chronological full day, meetings as one station (spec §5.2); curve anchors added per spec §10.3.
  - Evening (dusk = Pulzus sky) and kímélő (calm sky) keep one sky for the whole Nap page; orb taps re-colour orbs and lights only.
  - The bedtime reminder repeats nightly at target − 30 and follows a changed target.
  - Implementers run strictly sequentially on one branch (parallel commits mixed files in Task 8/9).
  - Owner OK 2026-11-10 on the domain-switch transition ("Jó, mehet tovább").
- **S3 traps:**
  - Brief ITs need `@ActiveProfiles("companion-fake")` so the LLM is the canned `FakeCompanionLlm` (marker `BOOP_BRIEF_V1`).
  - A future date is a **400**; a phone whose day is ahead of the owner zone falls back to yesterday (`MorningStore`).
  - `NKBackdropPanorama` conforms with `@preconcurrency Animatable` (a plain `Animatable` conformance clashes with the main-actor `View` under strict concurrency); keep the attribute when touching it.
  - DEBUG preview flags (simulator network is blocked): `-preview shell`, `-previewOrb`, `-previewTab ma|terv|naplo|boop` (B2), `-previewSheet sleep|heart|day`, `-previewDetent large`,
    `-previewScrub 15.5`, `-previewEvening` (clock 21:10), `-previewRecovery`, `-previewKept`, `-previewScroll`, `-previewSwitch`; `PreviewTransport` answers every Boop op coherently
    (moved session remembered, judged observations remembered).
  - `PathBuilder` lives in `BoopCore` and speaks `MetricKey`, never `Hue`.
  - A SwiftUI `DragGesture` on the observation card swallowed vertical page scrolls — the stack uses a `UIGestureRecognizerRepresentable` horizontal pan.
  - Reading and writing the observable `brief` in one statement is a Swift "Fatal access conflict" — use locals.
  - Native upsert of the session override relies on column defaults (`id`, `created_at`, `is_deleted`); a `PUT` with no body at all is a 500 from the platform handler (not Boop-specific).
  - Soft delete: derived finders on `daily_metric`/`wearable_workout` ignore `is_deleted` (parked minor, S2 tables); `calendar_event` finders exclude deleted rows since B7 K1.
- **B1 known limits / traps:**
  - Free team: no push (the entitlement is only in `Boop-Paid.entitlements`; putting `aps-environment` in `Boop.entitlements` breaks free-team signing). Background delivery is coded but unverified on a device.
  - An **empty sleep window** (the user deleted every night in the 60 days) cannot be sent (contract `minItems 1`), so that deletion is lost.
  - **HR bucket deletions are not propagated** (a deleted Health HR sample leaves its 5-minute bucket).
  - A **user-deleted night blocks its external id** permanently (a revived Health night with the same id stays deleted).
  - A cross-midnight logged session vs a Health workout dated on the other day can **double count** in the day load.
  - APNs environment is hard-coded to sandbox (a TestFlight/production build needs it switched); the register call goes out twice per launch; a keychain write failure mints a new device id.
  - `daily_metric` upsert overwrites every column, so the phone must send the full day; a Sleep Cycle rewrite re-builds the 60-day window (budget).
  - Deleting a Health weight does not recompute the goal; body-mass bounds are unvalidated (500 not 400).
  - The merge script is a production write — dry run first, owner OK with counts + rollback; never commit the user ids.
- **B3 known limits and deferred (2026-11-12).**
  - **Paid-team gated (`mezo-r36n9.19` family):** the in-place widget and answering a check-in straight from the notification — designed, not built; a notification tap from a cold launch, a sheet-up tap and the cold Health wake (which does not flush; the next foreground does) are only logic-verified, not proven on a device.
  - **`mezo-r36n9.26`** — migrate the evening readers (ritual, intention, check-in consumers) to `day_close` and retire the legacy dual-writes (see [`dayclose.md`](dayclose.md)).
  - **`mezo-r36n9.30`** — flaky `DayCloseApiIT.checkInLineIsCachedAndRejectsAnEmptySlot`: the shared fake model's `lastUserMessage` races an asynchronous prompt.
  - **`mezo-r36n9.31`** — a recorded check-in note still in flight while the owner redoes the same slot reaches the earlier check-in and the redo overwrites it on the server (the phone keeps the note).
  - **Accepted:** the voice target is `checkInNote(CheckInPayload)` (the sender re-upserts the whole check-in); a timeout counts as `retryLater`, not offline, so a slow-but-reachable server never freezes the queue invisibly (a long upload on a weak link may end as an *Újra* row after 8 tries); an unsent chat question identical to the server's last owner turn is not resent; the day context is not cached offline on a fresh launch (chips hidden).
  - **Dates:** the phone's local calendar day is the day; the server accepts today − 7 … today + 1 in the owner zone (a phone east of Budapest dates ahead), a capture moment more than 5 minutes in the future is a 400.
- **Parked minors (bd under `mezo-r36n9`):** payload versioning, `trendUp` on equal values, reload supersedes an in-flight regenerate, swallowed `setActive(false)`, real synthesizer adapter only verified on a device.
- **B4 known limits and deferred (2026-11-13).**
  - **Needs the phone (never driven on hardware):** the live barcode scan, the camera permission prompt, *Fotó* opening the camera (`PhotoCapture.cameraAvailable` is false in the simulator), a UPC-E payload through the server lookup; and the simulator never covered 320 pt width or reduced motion for the room.
  - **Visual polish owed:** a large near-black area under the last card on Ma and Kamra (the kit's `MirroredLand` renders dark), the hero orb reads almost black at low levels (the spike's was lit), tiny dimension-tile labels (9.5 pt).
  - **Ma debt:** the phone-only *taken* state of a supplement lives in `UserDefaults` (a reinstall or second device shows "Bevettem" again — there is no un-take/read-back op beyond the protocol), a failed stash read hides the supplement groups, a failed refresh is invisible, "Most nem" resets on reload, the screen does not re-key its day after midnight on a long-lived screen (a tap between midnight and the next load writes yesterday's key).
  - **Capture limits:** an in-flight draft reviewed online whose *Mentem* fails stays only on screen (retry is idempotent by `clientRef`); a stranded photo cannot be exported and a permanently refused upload loops on *Újra*; the label-photo re-lookup can skip the serving confirmation; a usual's pantry/recipe lines re-resolve at save (the wording says so).
  - **Traps found:** (1) Swift `Optional<LookupSource>`: `x == .none` means *nil*, not the enum case — a test passed vacuously for it, grep before comparing; (2) the old supplement groups used daypart keys the server rejects — the real keys are `wake|breakfast|pre_workout|lunch|post_workout|dinner|evening|bedtime`; (3) a cancelled composer list load must not be reported as a failure.
  - **Follow-ups filed in bd:** persist the scanned barcode on the meal, link an unmatched imported ingredient to a food, `createRecipe` `clientRef`, `recipe.timesLogged` always 0, windows collapse when the bed time is after midnight (the midnight axis is not ported), four pre-existing frontend Fuel tests fail on unmodified main.
- **Emlékeztetők és ébresztők — traps found (2026-11-25, `mezo-r36n9.172`).**
  - **Only `signedOut` may clear the alarms.** The first hub switched off on `offline` too, so an offline launch cancelled every alarm; the rule is now tested (`ReminderHubTests`). A user switch must queue the new refresh behind the old clear.
  - **AlarmKit runs the stop action on every dismissal** (button, swipe, side button), so stop can never mean "done" — that is D8: stop = silence, the secondary button is the only tick.
  - **A snooze must carry the originating key.** Deriving the key from "now" ticked the next day's occurrence after midnight; the key rides in the snooze's route query instead, and the planner's refresh keeps pending snoozes.
  - **Bedtime on/off had two states** (the Ma toggle and the settings default). With a store `bedtimeEnabled` is the single source of truth and defaults to off; the legacy `UserDefaults` flag is migrated once.
  - **Permission prompts belong to edits only.** Asking on every refresh pops the system sheet at launch; `ReminderTriggers` asks only when the list changed.
  - **A page/fold tick must go through `ReminderActions.toggleTick`**, not the store: otherwise a linked reminder ticks without taking the supplement and a pending snooze fires after the tick.
  - **A static hub is not observed.** Views read `ReminderHub.store/scheduler` once; set the hub before the shell is built. Binding the global hub in a unit test broke `BedtimeReminderTests` in a full run (their default seams read it).
  - **Headless intents only write `queue.json`.** A live process holding an `Outbox` does not see an entry the headless path appended until relaunch; the headless path runs only when there is no environment.
  - **Notification "Kész" is the label for supplement-linked reminders too** (the alarm says „Bevettem"); accepted.
  - **The 10th "+" door** broke the 3×3 grid and the 650 pt detent: the sheet scrolls now and a lone tile is centred.
  - **On-phone probe (2026-11-26, free team, no extension):** the AlarmKit full-screen alarm rings on a locked, silenced phone; slide-to-stop works; the `.custom` secondary button's intent runs in the background and records, **but leaves the alert on screen** — fixed by stopping the alarm inside the intent (above). The probe (`AlarmProbe.swift`, `-probeAlarm YES`) is removed. Still to see on the device: `boop.rest` at the exact second on a locked phone.
- Deferred: Beszélgetés and Rutin tabs; widgets and the Lock Screen workout card are step 2 of *Emlékeztetők és ébresztők* (`mezo-r36n9.172`, see §2 below and the spec `docs/superpowers/specs/2026-11-25-boop-ebreszto-widget-design.md`). B4 delivered meal capture, the quick food log, the food chips of the "+" sheet and the food settings.

- **The edge swipe back (2026-12-28, `mezo-r36n9.567`):** our pages hide the system bar, so `VKSwipeBackGuard` (and `RoomSwipeBack`) stands in as the pop gesture's delegate. Replacing that delegate also drops the system's rule that a scroll view waits for the edge swipe, so the guard answers `shouldBeRequiredToFailBy` itself; without it a sideways row running to the screen edge (filter chips, card rows) swallows the way back. When checking swipe-back, start the swipe on such a row too.
- **Colour traps (always dark since 2026-12-28, `mezo-r36n9.548`):** `Color.vk(dark, light:)` answers with its dark half everywhere; the light halves still in the tokens are never shown. Ink on a saturated hue fill (badges, live set numbers, glow capsules) is **`VK.onHue`**; type over a photo is `.white` on a fixed `.black.opacity(x)` veil. `EnvironmentValues()` in tests defaults to a light `colorScheme`: set it to dark.

### Atlas · Porcelán, the app's only look (`mezo-r36n9.421`; the switch: 2026-12-18 to 2026-12-27)

- **No switch.** The „Új kinézet" switch (#264) was locked on and removed with the old screens in the Zárás (owner, 2026-12-27,
  #328, `mezo-r36n9.421.76`). `RootView` → `ShellView` → `PorcelanShell` (`ios/Boop/Porcelan/PorcelanShell.swift`, five tabs);
  pages live in `ios/Boop/Porcelan/<Area>/`. The last state with the old look is the tag `atlas-regi-kinezet-utolso`.
- **Old names that still mean something.** The stores, models and rules stayed in their area folders. Some old views stayed as the
  *door* that holds the state and shows the new page (`NapView`, `EdzesRoom`, `KajaRoot`, `BlockBuilderPage`, `HetiTanulasPage`…),
  and some are now an `enum` that only holds shared words and rules (`KeretemPage`, `NaploPage`, `ChatAnswerView`, `RutinPage`…).
  What is left of the old kits is listed in `BoopDesign/Napkelte/LEGACY.md` and `BoopDesign/Vilagos/LEGACY.md`.
- **Gone with the old look** (same decision): Éves terv, Új blokk, the restart and close sheets of a mezociklus, the old goal,
  sleep-time and wizard sheets of Testadatok, `RutinFeature` (the Rutin is always on). The server's year-plan and new-block
  endpoints are untouched. Passages below that describe an old screen are history.
- **No old-look state is on the new path** (Z1–Z5): a room a page asks for goes through `PorcelanRoomRoute` (training → the Edzés
  tab, plain food → the Étel tab); rooms wait in `Porcelan/Keret/PRoomWaiting.swift` (with `PConnectRow`, `PRoomNote`); launch and
  no-server are `Porcelan/Indulas/PSplash.swift` (`PSplash`, `POffline`); the Health connect steps are
  `Porcelan/Indulas/PConnect.swift` behind `ConnectFlow`; toasts are `BoopDesign/Porcelan/PCToast.swift`.
- **Cards run the full width of the screen** (owner, 2026-12-23, #311; `BoopDesign/Porcelan/PCWide.swift`, `kanon.md` §4). A
  page keeps its 20 pt side margin (`PCPage`, or its own stack); a card that is offered the whole column runs out to both screen
  edges and its content stays on the margin. `PCWideCard` is a two-child `Layout` (surface, content) under every kit card
  (`PCTile`, `PCWell`, `PCTray`, `PCSceneCard`, `PCAtlasNote`, `PCFieldTray`) and under `.pcCard(padding:) { surface }` for a
  hand-made one: when the width it is offered leaves a side margin of 1–26 pt against the environment's `pcWideWidth`, and the
  content takes that width, it places both further out and still answers with the offered width, so the stack around it is
  unchanged. Two tiles side by side, a card in a carousel and a card inside a card are offered less and keep their frame.
  `pcWideWidth` is the screen's width under `.pcWidePage()` (each tab's stack in `PorcelanShell`, and the roots of the covers
  that are pages: the briefing, the workout's closing, Tudás) and 0 everywhere else: inside every card, in `PCCarousel`, and
  under `.pcNarrow()` (`pcSheetStyle`, `PCSheetPage`, `PCStepPage`, `PCShowPage`, the chat, the workout player, the block builder, the weekly review
  deck, meal logging, the exercise finder, catch-up covers, search fields). `VKZoomSource` runs full width with its card
  (`.pcWide()`), because a zoom source clips to its own frame.
  Tests: `BoopDesignTests/PCWideTests`. `-pcWide NO` (DEBUG) turns the rule off.
- **The glass** (owner, 2026-12-28, #333; `BoopDesign/Porcelan/PCGlass.swift`, `kanon.md` §1a). Two materials. `PCGlassFloat` is the
  system's `glassEffect`, only for what content scrolls under (`PCRaised(floating: true)` or under the environment value
  `pcGlassFloat`: header buttons, bottom bar, toasts, the chat's head). `PCGlassPane` / `PCGlassWell` are drawn (gradients and a 0.6 pt
  masked edge, no blur) and sit behind every card and pressed-in reading; `PCGlassLights` in `PCGround` gives them colour to show.
  `PCHeaderShelf`, the chat's head and `PCFootFloor` (under a sheet's pinned buttons) are frosted strips. With Reduce Transparency each of
  these falls back to the solid porcelain surface or ground. `ink2` / `ink3` are lighter than before and a tinted pane carries more
  smoke, so small text keeps its contrast. **Always dark:** `UIUserInterfaceStyle` = Dark in `Boop-Info.plist`, `vkAppearanceRoot()` at the
  root, and `Color.vk` always answers its dark half, because the widgets run outside the app and follow the phone (`PWAlwaysDark`, the
  live card's `colorScheme`). Tests: `VKAppearanceTests`. Trap: a hand-made fill in `PC.tile` or `PC.ground` on a card reads as a
  solid patch; use the kit's surfaces or `PCGlass.chip`.
- **The relief (now the Reduce Transparency fallback and the round icon seats) is at half strength** (owner, 2026-12-23, #312; `BoopDesign/Porcelan/PCRelief.swift`, `kanon.md` §2): `PCRelief.k` (0.5) scales the light and shade of `PCRaised`, `PCPressed` and `PCSeatDisc`; `PCRelief.reach` brings them a little closer to the surface. A debug build compares strengths with `-pcRelief 1` (the first relief).
- **A day is chosen in the calendar, not on a week strip** (owner, 2026-12-18, #267). The five Porcelán pages have no strip
  under the header; the header's calendar button opens `PCCalendarSheet` (`BoopDesign/Porcelan/PCCalendar.swift`, frame
  `pcSheetStyle`): the chosen day pressed into the ground in the page's hue (`PCPressed`), today a thin ring, the page's marks as
  dots (Napló's entries, Edzés's workout days, Test's weigh-ins), days after `latest` closed (Edzés: open to the block's end),
  a sideways drag or the chevrons move the month, „Ma" jumps back. The sheet opens from `KajaPage`, `EdzesRoom`,
  `TestPage`, `PMaPage` and `PNaploPage`. Pure parts tested in `BoopDesignTests/PCCalendarTests`.
- **The kit carries the pictures**, so a screen needs no branch of its own: `PCIconSet.name` (clay icons), the
  character, and the `scene:` of `VKSheetFrame`, `VKPageHead`, `NKSheetFrame`, `NKAreaSubPage`.
- **Round icon seats have a fine bevelled edge** (owner, 2026-12-22, #301, `mezo-r36n9.421.46`): `PCSeatDisc`
  (`BoopDesign/Porcelan/PCRim.swift`) is the disc under `PCGlyphSeat`, `PSzkIcon`, `PIPaceSeat`, the door arrows (Ma, Rutin, Szakértők,
  `PCAtlasNote`), Edzés's plus, Napló's averages and Ma's timeline. Plain gradient fills, no blur. The environment value `pcSeatLift`
  says whether it casts a shadow: `PCWell` and Napló's read-only shelf set it to false, `PCTile` and `PCTray` back to true; a
  hand-made `PCPressed` background sets it next to itself, a choice row with `!picked`. Tested in `BoopDesignTests/PCRimTests`.
- **The rebuild** goes area by area with the `/atepites` skill (`.claude/skills/atepites/`: `kanon.md` the look, `terkep.md` what is
  done). Until an area's run, its page is the prototype's (`előzetes`); the bell, the credit counter and Ma's weekly lead came
  with A2 (below).
- **The header's doors (A2, `mezo-r36n9.421.4`, shipped 2026-12-19, decision #271).** `PCHeader` draws the bell (`PCBellButton`, clay bell, the to-do
  count in a capsule in the page's hue) and the credit counter (`PCCreditCounter`, rolls up on a gain like `VKCreditCounter`) from
  two environment values the shell sets on each page's stack: `pcBell` on all five, `pcCredit` on Ma and Napló (only once the
  balance is known). No page passes them. Order: wordmark · („Ma") · calendar · page control · credit · bell · settings; a third
  `ViewThatFits` row with the compact wordmark keeps the row on the smallest phone. `PorcelanShell` owns the bell's sheet
  (`PCsengoSheet`, its refresh key and loaders), Keretem, and `openBell` for a page's own bell inside it; its
  chat router has `edzes_indit:<id>` and `sajat_edzes` (`mezo-r36n9.449`). Ma's Szakértők card leads with the Monday weekly
  prediction (`PSzWeeklyBlock`, `Porcelan/Ma/PMaWeekly.swift`: last week's verdict and „Hasznos / Nem hasznos" as `PCChip`s,
  this week's threshold big in a well, „+N heti jóslat a Szakértőknél" to the page; feedback via `SzakertokStore.rate`).
- **Étel (A3, `mezo-r36n9.421.5`, shipped 2026-12-19, decision #269 „Mehet, pontokkal”) is in sync** with the food page: `KajaRoot` is the one door (tab, Ma
  tile, router, pushed room with menu / list) and opens `PEtelPage`. What the prototype lacked is built: the calendar marks
  the days with a food score (`KajaCalendarMarks`: one `kajaDay` read per Monday-to-Sunday week of the month the calendar
  opens on, past weeks once, the shown week from the store; tests `BoopTests/KajaCalendarMarksTests`); the hour grid's meal
  cards show protein / carbohydrate / fat by their icons (under the kcal on the smallest iPhone; spoken in full); the ready
  drawer is `PEtelReadyDrawer`, signed by Atlas. Review stills: `-previewRoom etel -previewEtelSub calendar|ready`. The bell
  comes with A2's header.
- **Napló (A4, `mezo-r36n9.421.8`, shipped 2026-12-19, decision #273):** `PNaploPage` (`Porcelan/Naplo/`) carries all
  33 rows of its parity list (plan `2026-12-19-atepites-a4-naplo`); the bell and the credit counter come from the shell's header
  (`pcBell` / `pcCredit`). Review fixes: the journal sheet's close button, the Edzés value dimmed without a
  finished workout, each average card's place spoken. Its calendar dots are `NaploPage.entryMarks` (the phone's diary, last 90 days), so every month
  shows them. Removed on purpose and kept out: the week strip (#267), the count, the past-day Atlas review (Ma shows
  yesterday's), the section titles. Review stills: `-ptab naplo [-pcDay yyyy-MM-dd] [-naploCalendar YES] [-naploJournal YES]
  [-previewAHeted naplo] [-pcScrollY 0…1]`.
- **Test (A6, `mezo-r36n9.421.7`, shipped 2026-12-19, decision #272 „Mehet”):** `TestTab` is the one door (tab, other
  pages' `onTab`, chat card „test", deep links) and opens `PTestPage`. The Alvás / Súly / Testadatok tiles are zoom
  sources (`ShellPage.room(RoomEntry(.alvas|.suly))`, `.testadatok(.page)`, the ids the shell pushes), the Alvás
  label says „nincs éjszaka", the goal flag and offline mark go through `PCSymbol`. The calendar gets every weigh-in
  (`SulyClient.logs` returns all), so its marks show in any month. Review hook (DEBUG): `-testOpen
  sleep|weight|testadatok|sleepLog|weightLog|connect|wizard` calls the page's doors. The Súly door opens
  `PTestWeightPage` (teal, row 24), the Alvás door `PAlvasPage` (row 24b).
- **Keret (row 1, `mezo-r36n9.421.10`, shipped 2026-12-19, decision #274 „Mehet, semleges”).** The shell's shared doors open
  the Porcelán sheets: the „+" overlay is `PCapturePanel`, the
  quick sheets `PWaterSheet` / `PWeightSheet` / `PSleepSheet` / `PSupplementsSheet` (`Porcelan/Keret/PQuickSheets.swift`; the
  journal is `PNaploJournalSheet`), the account sheet `PAccountSheet`; `PorcelanShell`'s bell
  opens `PCsengoSheet`. They wear no area hue
  (#274, `kanon.md` §9). Kit: `PCSheet.swift` (`PCSheetPage`, `PCSheetHead`, `PCSheetFoot`, `PCWhenPicker`, `PCStepper`,
  `PCSwitchRow`, `PCChoiceTiles`), `PCScale.swift` (the number stops growing at xxxLarge; a typed value counts while
  typing), `PCSecondaryButton(destructive:)`, `PC.worseText`; sheets close with „Bezárom" like `VKCloseButton`. The shared
  `PNaploJournalSheet` uses `PWhenPicker` („Melyik nap", „Ma") and its hint. Tests
  `BoopTests/KeretPorcelanTests`. Review stills: `-preview shell -previewOpen
  capture|water|weight|sleep|supplements|journal|account [-previewDetent large] [-previewBell YES -previewCsengo all]`.

### Porcelán Edzés page synced with today's tab (A5, `mezo-r36n9.421.3`, 2026-12-18)

- `ios/Boop/Porcelan/Edzes/` (`PEdzesView`, `PEdzesParts`) draws the shared `EdzesFulModel` / `EdzesFulActions` that
  `EdzesRoom` builds; the words the face derives live in the pure `PEdzesText` (tests:
  `PEdzesTextTests`). Parity list and entries: plan [`2026-12-18-atepites-a5`](../superpowers/plans/2026-12-18-atepites-a5.md).
- **The day card's one line** (`PEdzesText.line`): Atlas's own workout says what it does to the plan („Atlas rakta össze,
  a(z) … helyett / mellé"); a picked past or coming day says „Kimaradt" or the planned time; a rest day the next session;
  a line that only repeats „Pihenőnap" is cut. A planned, caught-up or done workout has none (its facts are spoken).
  The title and every spoken string pass `PEdzesText.atlas` (the chat's texts still say „Boop").
- The back button uses the model's `takeTodayLabel` („Inkább a tervezettet csinálom" for Atlas's workout); the
  other-session button is the swap arrows (the header's calendar picks the day to look at).
- **The Sport page's door** is the round whistle (`sportscourt`) beside „A heti terv" (the owner removed
  „A heted"'s sport slide). The week list marks today („Ma · 10.").
- VoiceOver: each muscle row's value gives the gym and sport parts; the no-block card's hint keeps today's sentence.
- The bell and the chat's „Indítom" / „Saját edzés" routes come from the shell (A2); `EdzesRoom` reacts to
  `router.ownWorkoutStart` / `ownWorkoutAsked`. Review: `-vtab edzes -edzesFul atlas|past|rest …`,
  `-pcWeekOpen YES` opens „A heti terv".

### Porcelán Ma: the layout of 2026-12-27 (`mezo-r36n9.532`, decision #327)

Ma (`ios/Boop/Porcelan/Ma/PMaPage.swift`) reads top to bottom; what a section shows is still decided
by `maSections`, the order is the page's own.

- **Lead** (`PMaAtlasCard.swift`, no pane of its own, words left and figure right on the landscape since 2026-12-31): Atlas's headline and one sentence, or his newest message of the day with the
  „Új üzenet” / „Atlas üzenete” line (§ *Atlas's messages of the day*). Under the sentence **the text itself begins and fades out**
  after about five lines (`maReadable`: the message, before the first one that day's brief); a tap on the card, the text or the
  button („Elolvasom” while new, „Tovább olvasom” once read) **opens the whole of it in place**, another tap closes it
  (owner, 2027-01-02, `mezo-r36n9.648`); the tap that opens or closes it is felt. Open, it has two quiet buttons: „Beszéljük meg” (the chat) and „Többi üzenet” (the
  sheet: the day's other messages, the earlier days). A text that fits is shown whole. Opening today's newest message marks it
  read; one that fits is read after two seconds on the screen (`PMaReadWhole`: tab picked, nothing pushed over it, app active).
  What leads is the pure `maLead`: the open text is held (`PMaPage.reading`), so neither a newer message, a rewritten one nor the
  day's review takes its place under his eyes; a newer one turns the „Többi üzenet” button into „Új üzenet” (the button is left out when
  the sheet has nothing else). Closing it from further down brings the page back to the card; another day lets it go, leaving the
  app only when something newer waits. A finished day's review opens in the sheet only. VoiceOver: the card is the door and
  says whether it is open; the open text is read by paragraph. The „Következik” row that stood there is gone (owner, 2027-01-02, `mezo-r36n9.642`): the day's things are in
  „A nap menete” below, the check-in behind the „+”, the day's close in Napló and behind the bell. Without a brief the lead is
  the skeleton, the problem line with „Újra”, or the empty tile.
- **Readings**: the three dials (Terhelés, Regeneráció, Alvás) on one card, each opening its score page.
- **First steps / weekly cards** (`PMaFirstSteps.swift`, `PMaWeekCards.swift`) when they apply; a weekly card is
  the shared head with a quiet x to dismiss it.
- **Doors** (`PMaBParts.swift`), roomy full-width cards on one skeleton (`PMaDoorTile`: the shared
  head `PCCardHead` with the small clay icon, the name and a coloured state; under it an optional ring and one line): **Egészség** (`PMaEgeszsegTile`: ring `normal/checked` from `maHealthSummary`, the line
  names the off values or says none is; loading / unavailable / no measurement / learning states with the shared
  waiting line; opens the Test tab) and the **habits card** (`PMaSzokasokTile`): the streak card of the chain
  `HabitChains.active` picks for the time of day (morning until `HabitStore.eveningLead`, then evening): ring
  `done/total`, flame with the days in a row, the week's beads, and a quiet „Most jön” button with a round (a habit he
  ticks) or a plus (a recorded one); with nothing to tap the state says „Mostanra kész” or „Később dől el” and VoiceOver says why; the other chain is in the Szokások room. **No Étel and no Mozgás tile**: both have
  their own tabs (owner, 2026-12-27).
- **Reminders card** (`PMaEmlekeztetokCard`, only when something rings today), **Rutin**, **Szakértők**.
- **„A nap menete”** (`PMaTimeline` in `PMaParts.swift`): the whole day inline at the bottom. A planned check-in shows
  a pencil (the tick is for a done one); the sleep row shows the night's length (the Alvás score is on its ring); at
  accessibility sizes each row stacks and the name takes the full width.
- **Stills**: `-previewEaten YES` (a day with food logged), `-pMaNapszak este` (the habits card in the evening),
  `-pMaOpen rutin|szokasok|uzenet`.
- **Tests**: `ios/BoopTests/{PMaAtlasCardTests,PMaLeadChainTests}.swift`.
- **Scoring sheet**: the layout was scored against `.claude/skills/design-taste/SKILL.md` (the owner's six layout
  rules with hard checks); use it for the next screen's first version.

### Porcelán Ma: Atlas's messages of the day (`mezo-r36n9.574`, decision #340, 2026-12-28)

- **What it is:** three messages the server writes (morning, midday, evening; [`proactive.md`](proactive.md) top entry). The
  newest one of the day leads Ma: its title, its one sentence (`lead`, missing → the title alone) and a coloured line with the
  speech bubble, **„Új üzenet”** until it is opened, then **„Atlas üzenete”**. No message yet → the card shows the brief as before.
  A message leads even when the brief is loading or could not be read. The Atlas mark is not on the card (owner).
- **Sheet** (`PMaUzenet.swift`, `PMaUzenetSheet`): the day changer on top (back to every earlier day with a message), the
  title beside Atlas's figure of that part of the day, one tray with Reggel · Délben · Este when there is more than one,
  the text, and the round chat button. Yesterday's page opens on „Az egész nap értékelése” (the day review, from
  `PNapErtekeles.swift`) next to that day's messages; there is no „Tegnap” button on Ma any more (owner: the day changer does it).
- **States:** loading, „Az üzeneteimet most nem érem el.” with „Újra”, „Még gyűjtöm a mai képet.”, „Erre a napra nem írtam
  üzenetet.”; without a message the brief's sentences stay readable.
- **Data:** `BoopCore/Napertekeles/DayMessageStore.swift` (environment, one per signed-in user) reads
  `GET /api/proactive/daily-messages`, shows the stored copy first (`ServerCache`, 30 days), asks again for today after 45 s and
  for a past day after an hour; Ma asks every minute for ten minutes while it is open on today. What he has read is kept
  with the account. `DayMessages` is the pure model.
- **Review:** `-previewUzenet nincs|reggel|del|este|hiba|lassu`, `-pMaOpen uzenet`, `-pMaUzenetPart morning|midday|evening`,
  `-pMaUzenetNap tegnap`. **Tests:** `BoopCoreTests/{DayMessageStoreTests,DayMessagesTests}`.

### Porcelán Ma: the noticed movement (`mezo-r36n9.547`, decision #329, 2026-12-27; pulse alone since `mezo-r36n9.587`)

- **The rule** is pure (`BoopCore/Mozgas/MovementDetector.swift`) and runs on the phone. A question comes from (1) a Health
  workout of ≥ 10 min no logged session explains (a walk or one without a sport's name only with an average pulse at that
  same bar, because a ring files every calm stroll as a workout; `isStroll`), or (2) ≥ 10 min with the pulse at or above `rest + 40 % × (220 − age −
  rest)` (`raisedPercent`) **and** ≥ 40 steps a minute; gaps up to 3 min are bridged, one pulse reading holds 5 min to each
  side (a ring reads rarely). ≥ 140 steps a minute guesses „Futás”, else „Séta”. Only today and yesterday, only 20 min
  after the end, never over a workout, a logged / queued / running session, sleep or an earlier answer. No
  age or resting pulse → only source 1. A logged session with no clock time silences its whole day.
- **(3) Raised pulse without steps** (skiing, a bike, rowing; `raisedPulse`, 2026-12-30): five-minute averages at or above the
  same 40 % bar, gaps up to 10 min bridged, ≥ 20 min in all, at least three of them and half of it raised; guess „Egyéb”. It is
  over when a reading exists 15 min after its end, or after 2 h of silence (`pulseWait`: a ring hands its pulse over in
  batches). **A short known time does not silence a long stretch** (the walk to the lift, `share`): logged, busy, slept and
  imported time inside it counts from a quarter of it on (counted once), a ring's own calm stroll or an unlogged walk
  from half. **One question per time:** until the stretch is over the walk's or the workout's stays; after that the long one
  takes its place, with the name of a sport the ring named inside it, or „Séta” / „Futás” when half of it was steps.
- **`MovementStore`** (environment, one per signed-in user) reads `HealthReader.movementMinutes` (three one-minute statistics
  collections, no new Health permission) and the server's `GET /api/train/movement/{date}` for both days; a server day that
  cannot be read changes nothing. `MovementAnswers` keeps answers and dismissals 14 days in UserDefaults
  (`mozgas.answers.<user>`); an overlap of half of the shorter one that is also a quarter of the movement counts as answered (`explains`). A generation counter drops a refresh
  that an answer overtook.
- **When it looks:** `PMaPage.movementKey` — the brief, a finished sync, a return to the app, the switch, `RitmusEnvironment
  .sportTick` (any sport log) and `edzesTick`. Never at launch before the page, during a sync, in kímélő mód or with the
  switch off (Fiók sheet, `mozgas.eszleles`).
- **Several in a day:** `MovementStore.waiting` holds them all, the earliest first; the card shows one (VoiceOver
  says how many more follow), and the next one stands there right after an answer. „Visszavonom” brings the last one back to its place.
- **Skiing** arrives as `skiing` / `snowboarding` (`HealthKitReader`, `WorkoutMapper`; the server takes any name), so it is a
  named sport: `skiing` is `SportKind.skiing` („Síelés”, `mezo-r36n9.571`), snowboarding stays „Egyéb”. Skiing has no picture of its
  own yet and shows the general sport figure.
- **Card** (`PMaMozgasCard`, under the lead card; owner, 2026-12-28, `mezo-r36n9.571`, #339): the day and clock times in one coloured line
  („Tegnap, december 27. · 9:10–10:05”), the day as one thin line (`PMaMozgasDayLine`, whole hours at its ends; this
  movement bright, the others still waiting that day dim), then energy · length · pulse bare in one row, in this order, and one
  quiet full-width button „Logolom a mozgást”. The corner's x is „Nem mozgás volt” (VoiceOver says it so) and leaves a „Visszavonom”
  toast. At accessibility sizes the facts stand under each other. VoiceOver says the times in words; the line and the facts are in that label.
- **Sheet:** `SportLogSheet(detected:)` with the kind preselected, start, length, effort. It sends its own date and time
  through the outbox; the measured kcal is scaled to the length and stays within 1–5000, the length within 600 min (the
  contract's limits: a refused answer would be lost).
- **Tuning:** DEBUG `-mozgasSzamlalo YES` prints how many times the rule would have asked in 14 days at 30 / 40 / 50 / 60 %, as `imported+detected`.
  Counts only, on the console. **Stills:** `-pMaMozgas detected|imported|tegnap|sieles` (five in a day), `-pMaOpen mozgas`.
- **Tests:** `BoopCoreTests/MovementDetectorTests.swift` (rule, store), `HealthBuildersTests`, `SportTests`.

### The movement notification (`mezo-r36n9.587`, 2026-12-30)

- **The way there:** `HealthObservedKind.heartRate` (hourly at most, iOS decides) wakes `BoopAppDelegate` → sync →
  `MovementNotifier.checkInBackground()` (`ios/Boop/Mozgas/MovementNotifier.swift`), only when the app is not active and
  someone is signed in; with the app on screen a pulse wake does not sync either (`HealthBackground.onScreen`: a workout
  writes one every few seconds). iOS may freeze the check for hours, so all of this is asked again right before it speaks. Best effort by nature: Health cannot be read while the phone is locked, and iOS does not
  wake an app the user has swiped away, so it can come hours later or not at all; the card on Ma is there either way.
- **What it needs** is saved by Ma: `MovementBasis` (age, resting or night pulse, kímélő mód; UserDefaults
  `mozgas.alap.<user>`, good for 14 days; an age that could not be read keeps the last one). The background never asks for the brief, which would cost a model call.
- **The rule** is pure (`BoopCore/Mozgas/MovementNotice.swift`): 8:00–21:00 only (found later → told in the morning), once per
  movement also when its ends move (`MovementAnswers(kind: .told)`), one notification for all that wait, nothing in kímélő
  mód or with the switch off (Fiók sheet, the same switch as the card). The text says when, never a pulse or a calorie.
- **Taken away** when the card stood in front of him (`PMaMozgasSeen`: today's Ma is the picked tab, nothing pushed over it,
  `\.pcInView`; Ma stays mounted behind the others), nothing waits any more, or he signs out. A failed Health or server
  read is no answer and leaves it. A tap opens Ma on today (`boop://mozgas-eszleles`). It never asks for permission.
- **Tests:** `BoopCoreTests/MovementNoticeTests`, `BoopTests/MovementNotifierTests`.

### A ring's night pulse on Test (`mezo-r36n9.529`, 2026-12-30)

- A ring writes no resting pulse to Health. When some night's day has none, `VitalsStore` reads the average pulse of the
  parts slept (the same formula as `HealthSync`) and `vitalReadings(nightPulses:)` follows the server's `PulseBasis`: one
  kind per series, never mixed, so its usual band is the night pulse's own and needs 7 nights („még tanulom”).
- **Its name goes with the number:** `VitalReading.name` / `BodyFlag.name` say „Éjszakai pulzus” or „Nyugalmi pulzus” on
  the health tiles, the three score pages and in VoiceOver; the hero's visible label stays „Pulzus”.
- **Stills:** `-previewVitals ring` (a month of ring nights) / `ringnew` (five nights).

### Porcelán Ma sub-pages: score pages, explainer, yesterday's review (row 8, `mezo-r36n9.421.12`, 2026-12-19)

- **Score page** (`ios/Boop/Porcelan/Ma/PScoreDetailPage.swift`, pushed by `PorcelanShell` `.score(k)` from the Ma
  tiles, live day only) draws the shared `ScoreDetailContent` on `PCPage`, so the pinned back · wordmark · „i” row gets
  the header shelf. It wears the score's own hue (`ring.pcHue`, owner #275); the reading's title passes
  `PScoreText.readingTitle` (no „Boop olvasata”). Review flags: `-preview shell -previewScore
  regeneracio|terheles|alvas`, `-pScoreInfo YES`, `-previewNoBrief YES` (the brief fails: the no-data state).
- **Explainer** — `PScoreInfoSheet` (glyph in the score's
  hue, the same words from `ScoreInfoSheet.text(_:)` split into paragraphs by `PScoreInfoSheet.paragraphs`, the
  disclaimer on its own). It also serves the „i” of `PAlvasPage`.
- **Yesterday's review** — the first page of yesterday in the message sheet (`PNapErtekeles.swift`, `mezo-r36n9.574`): scene card „Így telt a napod”, the chips as `PCStatusPill`s, the good text,
  „Ma erre figyelj” (an older day: „Másnap erre figyelj”) well, „Beszéljük meg” → chat. Words: pure `PNapErtekelesText`. `-pMaOpen uzenet -pMaUzenetNap tegnap` opens it.
  Every earlier day's stored review is reachable the same way; the server writes none for a day older than its nightly
  catch-up (3 days), and a paragraph that counts points (the oldest texts) is left out. Tests:
  `PMaAloldalakTextTests`.

### Porcelán Étel sub-pages and the shortened Étel page (row 12, `mezo-r36n9.421.17`, 2026-12-19)

- **The door** is `KajaRoot` (`ios/Boop/Kaja/KajaPage.swift`): every sub-page opens only from its
  `navigationDestination`s (`.search` → `PEtelSearchPage`,
  `.goals` → `PEtelGoalsPage`, both factor routes → `factorPage(_:)` → `PEtelFactorPage`; score, quality,
  glucose and the factor list were switched in A3). DEBUG
  `-previewEtelSub score|quality|glucose|factors|goals|search|factor` opens one, once per launch.
- **Score, quality, glucose** — `PEtelReadingPage` (`ios/Boop/Porcelan/Etel/PEtelReadingPage.swift`): the Ma score
  frame (`PScoreDetailPage`) in the Étel skin; „Hogyan számolunk?" is `PEtelInfoSheet` behind the „i" button
  (DEBUG `-pEtelInfo YES`). `PEtelScorePage` and the two pages of `PEtelWhyPages.swift` hand it a `PEtelReading`.
- **One factor** — `PEtelFactorPage`: `PEtelFactorPicker` (the siblings), `PEtelFactorStrip` (a bar a day, a tap
  moves the page to that day, older days load in steps of 14 up to 63), the day's points, the meals behind it, tips,
  what it measures. The chart maths: `KVFactorWeek` (`ios/Boop/Kaja/KVFactorWeek.swift`).
- **Search** — `PEtelSearchPage`: field, kinds and filters as one pinned header of a `LazyVStack`, results in trays of
  12. The filtering, order, row texts and the loading of the three lists are `KajaSearch`
  (`ios/Boop/Kaja/KajaSearch.swift`).
- **Goals** — `PEtelGoalsPage`: three groups in read-only wells, with one line saying the goals are changed in the Rutin.
  `PEtelGoalEditor` (a `PCScale`, „Vissza az automatikusra") is reachable only through the DEBUG `-pEtelGoalEdit <key>`.
  `PEtelGoalScale` gives the step, range and typed-number parsing.
- **The Étel page, shortened** (owner, 2026-12-19; `PEtelPage`): energy · macros · job cards · the three readings ·
  search · goals · factors · meals · weekly menu. Goals and factors show only what matters (`KajaFocus`,
  `ios/Boop/Kaja/KajaFocus.swift`: a limit he ran past or a target under three quarters of the day's share, never
  before 10:30, three rows and a counting line; the two factors that gave and the two that took the most). The meals
  are `PEtelMealShelf` (`PEtelMealShelf.swift`): `PEtelScoreSeal` in front, the name, protein · carbohydrate · fat ·
  energy as `PEtelMacroValue`s, no time, one „+" in the head; the hour grid (`PEtelDayGrid`) is gone. The glucose curve shows only on the glucose page. `PEtelMacroIcon` draws `pc-ico-protein|carbs|fat|flame`.
- **Large text and narrow phones:** the meal row's four values drop the energy under the macros when one line does
  not fit, and at accessibility sizes read as one wrapping line in words; the search kinds stand two by two; the factor
  strip's head stacks. The goal editor's „Mentem" is off until the number differs from the goal.
- **Tests:** `KVFactorWeekTests`, `PEtelGoalScaleTests`, `KajaSearchTests` (`ios/BoopTests/KVFactorWeekTests.swift`),
  `KajaFocusTests` (the focus rules, „a/az" before the count, the „+" hour).

### Porcelán Napló sub-pages: a past day's evening, no Edzés line, the calendar when-picker (row 11, `mezo-r36n9.421.11`, 2026-12-19)

- **No day list, no day sheet.** `NapokTab` and `NaploDayDetail` (`ios/Boop/Naplo/NapokTab.swift`, `NaploCatchUp.swift`) are
  unreachable since „Korábbi napok” was dropped (2026-12-07, `mezo-r36n9.288.9`): only the DEBUG `-previewOpen naploDay`
  builds `NaploDayDetail`. The Napló page with the header calendar is a day's
  details.
- **A closed past day's evening** — `PNaploEveningSummary` (`ios/Boop/Porcelan/Naplo/PNaploPastDay.swift`) under the
  journal well of `PNaploPage` on a past day with `ledger.close`: `EsteFlow.summaryRows` with a clay icon each (pure
  `PNaploEvening.rows`, „Boop céljai” → „Atlas céljai”) and the evening line (`EsteFlow.quote`) unless a journal line
  already shows the same words (`PNaploEvening.quote`). Tests: `PNaploEveningTests`.
- **No Edzés line** on the Porcelán Napló (owner #276). Backdated gym booking
  (`WorkoutAsPlannedSheet`, #104) has no door on the Napló; it goes to the Edzés page (`mezo-r36n9.509`).
- **When-picker** — the shared `PCWhenPicker` (`BoopDesign/Porcelan/PCSheet.swift`, every Porcelán quick logger and the
  journal sheet): „Ma · Tegnap” chips and a calendar `PCRoundButton` („Más nap”, filled while another day is chosen)
  that drops a graphical month open in a `PCWell`; a picked day closes it, closing it untouched puts „Ma” back, and
  VoiceOver hears the button as selected while another day is chosen; Reduce Motion skips the slide. A time choice
  (`withTime`) keeps „Más időpont” and the compact picker. DEBUG `-pcWhenCalendar YES` opens it.
- Review: `-preview shell -ptab naplo -pcDay 2026-12-18` (a closed sample day), `-naploJournal YES -pcWhenCalendar YES`.

### Porcelán chat frame, door closed until the answers (row 2, `mezo-r36n9.421.15`, 2026-12-19)

- **One door.** Every chat entry lands on `BoopTabView` (`PorcelanShell.shellPage(.chat)`, the bar's „Kérdezz
  Atlastól", `onChat` / `onAsk`, `openDestination(.chat)`, bell and notification links). It keeps every
  state, action and presentation and draws the parts in `ios/Boop/Porcelan/Chat/`: `PChatTopBar`
  (mark that breathes while Atlas thinks; the date only in the VoiceOver label), `PChatPauseStrip`, `PChatEmpty`
  (`beszelget` scene, ready questions on one tray), `PChatMine` (his words pressed in on the right), `PChatFailed`,
  `PChatLookingUp`, `PChatOfflineLine`, `PChatComposer` (the bar's Atlas row grown into a floating tray; controls stop
  growing at xxLarge), `PChatModeMenu`, `PChatDrawer` + `PChatSearchResults` (a floating rounded panel almost the
  screen's width, owner 2026-12-19), `PChatAttachSheet` (four doors, clay `gallery` / `file` icons), `PChatFileCard`,
  `PChatPhotoStrip`, `PChatPhotoGrid`, `PChatSettingsSheet`. Neutral, no area hue (#274).
- **Helpers:** `ChatDrawer.filtered` / `ChatDrawer.groups` (the list's filter and groups),
  `ChatBubblePhotos` (the photo loader and grid). The page says Atlas (`Personality.porcelainTitle`).
- On a short phone (SE) the empty page's figure shrinks (`PChatEmpty.figureHeight`), since the page opens scrolled to its end.
- Review: `-preview shell -pcChat YES -previewLayer chat -previewOpen chatEmpty|chatAnswer|chatDrawer|
  chatSettings|chatMode|chatBroken [-previewDetail chatAttach|chatPhotoPick|chatFileSent] [-previewSearch <text>]`.
  Tests: `BoopTests/PChatVazTests`. Plan and parity list (63 rows):
  [`2026-12-19-atepites-2-chat-vaz`](../superpowers/plans/2026-12-19-atepites-2-chat-vaz.md).


### Porcelán chat answers, the door open (row 3a, `mezo-r36n9.421.19`, 2026-12-19)

- **The seam.** `BoopTabView.conversation()` draws `PChatAnswer` / `PChatRichText` (streaming). `PChatActionCards.init(_:)`
  takes the very `ChatActionCards` value `BoopTabView.cards(_:_:)` builds, so the confirm / undo / dismiss / reopen /
  open / say / edit closures are one.
- **Atlas's answer** (`PChatAnswer.swift`): the words flat, Outfit headings; raised mark pills (`magnifyingglass`,
  `brain.head.profile`, `book.pages.fill`, `person.2.fill` + count; pressed in while the counts are pending); three
  drawn reactions, the picked one pressed in; „Mélyebben · n" as a raised secondary; what Atlas learned
  (`PChatTurnMemory`) in a well with the Atlas mark and round Igen / Ne / Visszavonom.
- **Proposal cards** (`PChatCards.swift`, `PChatPlanCards.swift`, `PChatDailyCards.swift`): `PChatCardFrame` = one white
  raised tray, the clay icon on a seat in the **written area's hue** (`PChatLook.symbol` / `.hue`: water and journal
  blue, weight and experiment violet, check-in, habit and Rutin teal, food honey, workouts and sport rose; ticks,
  fixes and removals neutral), title, round close; the card's picture; the problem line, the round pencil and the one
  filled action (`PCSecondaryButton(destructive:)` for a removal). Read-only facts sit in one well with hairlines; a
  closed card sinks into a well with its round undo; „Megnyitom neked" is a raised `PCShelfRow`.
- **Row 3b** rebuilt the „miért / források" sheet and the recipe / week page (section below).
- Fresh review round: the supplement's dose is one line (`PChatField(single:)`, VoiceOver „Adag”), a plan card with
  no rows draws no empty well (`PPlanRows`), the answer's mark pills take a 44-pt tap.
- Review: `-preview shell -previewLayer chat -previewOpen chatAnswer|chatBroken|chatCards
  -chatCard move|meal|multi|habit|recipe|rutin|workoutq|workout|plans|states|tick [-chatCardEdit YES] [-previewOffline YES]`.
  Tests: `BoopTests/PChatVazTests` (`everyCardKindHasAMark`). Plan and parity (85 rows):
  [`2026-12-19-atepites-3-chat-valaszok`](../superpowers/plans/2026-12-19-atepites-3-chat-valaszok.md).
### Porcelán Keretem és kredit (row 7, `mezo-r36n9.421.24`, 2026-12-19)

- **Doors** (`ios/Boop/Kredit/KreditDoors.swift`): `KeretemSheet(store:)` draws `PKeretemPage` + `pcSheetStyle`; the shell's
  `keretemOpen` presents it. `CreditUnlockDoor` does the same for the unlock sheet (`PCreditUnlockSheet`; the chat's
  „Mélyebben” denial in `BoopTabView`, and Keretem's own +1 extra on a 402).
- **One set of rules** (`ios/Boop/Kredit/KeretemRules.swift`, `@MainActor`): title with the monthly price, the meters'
  filter, units, background values, extra and pack prices, the 80 % note, product ids, App Store or forint tier price,
  the renewal text (non-breaking Plus price) and the pack price. Tests: `BoopTests/KeretemRulesTests`.
- **Screens** (`ios/Boop/Porcelan/Kredit/`): `PKeretemPage` (status pill, balance `PCDial` with the next grant as its
  band, the amount, renew or Free line, stale line; the 80 % Atlas note; `PKeretemNap` — today's earnable credit rows
  and the week's dots; „Ami még maradt” meters with `PCBar` and the „+1 … ma” extras; „Mit ér egy kredit”; „Szint
  váltása” and the pack button), `PSzintValaszto` (the tiers as `PCChoiceTiles`, the chosen tier's detail in a well,
  its one action, the legal lines and restore), `PCreditPackSheet` and `PCreditUnlockSheet` (now and after,
  `PKreditBeforeAfter`). Neutral (#274), scenes `tervez` and `cel`, feature icons via `PKredit.symbol` (clay set).
- Review: `-preview shell -previewKeretem YES [-previewCredit pro|plus|plus80|free|offline]
  [-previewCreditStore YES] [-previewKredit szint|pack|unlock|unlockUsed] [-previewKreditScroll day|meters|prices|actions]`.
  Plan and parity (60 rows): [`2026-12-19-atepites-7-kredit`](../superpowers/plans/2026-12-19-atepites-7-kredit.md).
### Porcelán A heted (row 5, `mezo-r36n9.421.23`, 2026-12-19)

- **Door:** `PorcelanShell` route `.aHeted` draws `PAHetedPage(store:onClose:onHeti:)`; the Ma card, the Napló door
  (`PNaploHetedDoor`, `.sky`), the bell and the chat card all open it.
- **One store:** `AHetedStore` (answer, undo, flush, closeWeek, morePatterns, markHetiReviewed, load) is shared; the day
  marks of Heti tanulás are `aHetedDayMarks(monday:days:)` (`AHeted/AHetedParts.swift`).
- **Screens** (`ios/Boop/Porcelan/AHeted/`): `PAHetedPage` (week pager, `PCSceneCard` lead `naptar`, numbers well — one
  column at accessibility sizes, month and story as `PCAtlasNote`, lessons, the decks `PAHetedDeck` with the answer
  `PAHetedStamp`, more patterns, kept / watched, the Heti tanulás tile with one short VoiceOver label, the floating
  `PAHetedDock` that stacks when narrow), `PAHetedObservationPage` („Mire alapozom", pushed) and `PAHetedRefineSheet` (`beszelget`),
  `PAHetedRewardPage` (`siker`, three `PCDial`s, no confetti). Hue `PAHeted.hue` = `.sky`, skin `.naplo` (#281).
- **„Mire alapozom"** (`PAHetedObservationPage`, `mezo-r36n9.599`): the lead dial counts days (supporting / counted, or
  recorded / needed while collecting, and „Megvan elég nap, de még túl egyformák" when a side never changed) with the stage word Sejtés · Alakul · Megbízható; under it the day grid, the two
  kinds of day side by side, example days, and three rows (Az érveim, left out when it only repeats the card's own sentence; Hogyan számolok; Hiányzó napok). Every number
  comes from the one day list in `AHetedObservation`; „Megbízható" needs the server's own `strong`. Data:
  `AHetedStore.observation(_:)` → `GET /api/companion/pattern/{id}/observation`
  ([companion.md](companion.md) §4), `cachedObservation(_:)` first (`ServerCache` `aheted-observation`, one entry per
  pattern), read again on return to the app and when `RitmusEnvironment.online` turns true. No network (or an answer that could not get through) closes the answers
  and offers „Újra"; a slow or failed observation read never does.
  An answer goes back to the card and the deck steps 1.4 s later, unless he took the answer back meanwhile.
  Icon kinds map in `aHetedObsSymbol`, an unknown one gets a plain mark. The three answers stay pinned up to `xLarge`,
  then they close the page. Samples: `AHetedObservationPreview` (p1 reliable … p6 loading).
- Review: `-preview shell -previewAHeted page|reward|empty|offline|naplo|ma [-hetedAnswered N]
  [-hetedHetiDone YES] [-hetedScroll numbers|month|story|lessons|patterns|facts|kept|watched|heti] [-pAHetedSheet <askId>]`
  (`p…` ids open the pattern's page, others the refine sheet). Tests: `BoopTests/PAHetedTests`. Plan and parity (54
  rows): [`2026-12-19-atepites-5-a-heted`](../superpowers/plans/2026-12-19-atepites-5-a-heted.md).
### Porcelán Szokások (row 29, `mezo-r36n9.421.25`, 2026-12-19)

- **One door.** `SzokasokDoor.room(store:onOpenLog:)` (`ios/Boop/Porcelan/Szokasok/PSzokasokParts.swift`) opens
  `PSzokasokPage`; `PMaPage` (the card and the `RitmusRouter.szokasokChain` notification route) and `PRutinPage` both use
  it.
- **Screens** (on `HabitStore`): `PSzokasokPage` (a teal well with a dial
  per chain, streak and week beads; each chain a tray of rows with the round tick — raised for manual, pressed in for
  derived or paused — and the rope between them; reminders with their time pickers; „Atlas javasol" with Atlas's mark;
  „Új szokás"), `PSzokasHabitPage` (automaticity dial, stage, estimate, recipe, the 8-week days grid, signals),
  `PLancSzerkesztoPage` (name, pause switch, order with up / down, edit, rest and two-step delete, „Most pihen"), `PAtlasJavasolSheet`.
  Hue: Ma's teal (`PSz.lead`, owner #282); chains morning `.load` rose, evening `.lavender` violet, as on Ma's card.
- **Shared hand-over:** `SzWizardLaunch.suggestion(_:pickedChain:chains:)` (`Szokasok/SzokasokFeature.swift`) builds
  the wizard draft from an idea for both javasol sheets; tests `BoopTests/SzWizardLaunchSuggestionTests`.
- **The wizard** behind „Új szokás", „Szerkesztem" and javasol: row 29b, below.
- Review: `-preview shell -previewSzokasok YES [-pSzOpen habit|lanc|javasol]
  [-pSzState failed|offline|loading|empty]`.
  Plan and parity (64 rows): [`2026-12-19-atepites-29-szokasok`](../superpowers/plans/2026-12-19-atepites-29-szokasok.md).
### Porcelán chat answer sheets (row 3b, `mezo-r36n9.421.20`, 2026-12-19)

- **Doors:** `PChatAnswer`'s marks open `PChatDetailSheet(detail:message:onHide:onClose:)` as a `.sheet` with
  `pcSheetStyle([.large])`; `PChatPlanCard`'s „Megnézem"
  opens `PChatPlanPage` over the card's `ChatActionPayload` binding and confirm closure.
- **The sheet** (`PChatDetailSheet.swift`, `PChatDetailParts.swift`, `PChatDetailLook.swift`): `PCSheetPage` with one
  scene (sources `tervez`, memories `iras`, facts `profil`, experts none), neutral; a source's or topic's hue only on its
  seat (`PChatDetailLook.domainHue` / `topicHue`: sleep and body violet, food honey, training rose, calendar teal,
  memory sky; health violet). Sources: `PChatLookupPath` („Így néztem utána", numbered seats), then each source in its
  shape (`PChatDetailLook.shape`: memory hits as `PChatMemoryGist` dialogue, a long look-up as a raised tile „Mind a
  N sor" → the inner page, one line, sections). Memories: `PChatMemoryTimeline` (what the answer was built on, match bar,
  „Nem ide illik" / „Visszahozom") and `PChatMemoryGroups` (families folded on one tray). Facts: `PChatRing` + legend,
  topics in wells, „Mind a N tény" → a numbered inner page. Experts: faces, quotes in wells.
- **Inner page** `PChatDetailPageView`: round back (VoiceOver escape goes back too), hero seat, numbered rows or a
  `PCCarousel` of week days (`PChatDetailLook.swipes`: three or more titled parts of at most 8 lines) or stacked wells.
- **Recipe / week** (`PChatPlanPage.swift`): kcal + `PChatMacros` in a well, `PCStepper` „Adag" (1–12, amounts scale
  through the shared `ChatPlanPage.scaled`), ingredients as `PChatAmountRow` (− below one step removes it), steps
  numbered; the week as day groups with flame kcal and meal rows with „változott"; `PCSheetFoot` confirm, off when offline.
- **3a leftovers:** `PChatChip` (the chat's chips, 44-pt tap; the kit's `PCChip` fix is its own issue) and
  `PChatLook.symbol` „allergens" for a food-settings card that loosens a rule.
- Review: `-preview shell -previewLayer chat -previewOpen chatAnswer -previewDetail
  chatSources|chatMemories|chatFacts|chatCouncil [-pcDetailPage YES]`, `-previewOpen chatCards -chatCard recipe|menu
  -chatCardEdit YES [-previewOffline YES]`. Tests: `BoopTests/PChatLapokTests`. Plan and parity (42 rows):
  [`2026-12-19-atepites-3b-chat-lapok`](../superpowers/plans/2026-12-19-atepites-3b-chat-lapok.md).
### Porcelán Sport (row 23, `mezo-r36n9.421.21`, 2026-12-19)

- **Door:** `NapView`'s room drill shows `PSportPage` for `.sport`, so a `.room(RoomEntry(.sport))` request lands there (the
  Edzés sport card and its buttons; a `sub: "log"` entry opens the log sheet). `SportLogSheet`, `SportSkipSheet`,
  `SportSlotSheet`, `SportEventSheet` and `SportWhySheet` show their `porcelain` body
  (`ios/Boop/Porcelan/Sport/PSportSheets.swift`), so the „+" panel's Sport, the Napló Sport row and the Edzés „Egyedi
  sport" tile get the same sheet.
- **Page** (`ios/Boop/Porcelan/Sport/`, Edzés rose skin): head (back · „Sport" · round „Sport rögzítése" · Atlas mark
  → chat); one raised tray of the four inner pages (Ma · Hét · Napló · Test; 2×2 at accessibility sizes). **Ma:** one
  `PCSceneCard` (the day's sport scene, headline + line, the week dial in sport blue; the foot holds the figures,
  chips, note and the actions), Atlas's sentence, „A napod" timeline, the week's day cards, „Amire figyelek".
  **Hét:** lead well (headline, figures, two lanes), Atlas's sentence, the 6-week load chart, the weekly rhythm
  (slots, events, kinds). **Napló:** Atlas's sentence, the 4-week lead with the effort spark, one tray of waiting and
  logged sessions (tap → edit). **Test:** Atlas's sentence, the body map (`NKBodyMap` drawing) with wrapping mode
  chips, the shoulder chart, rest between the two, the hints with „miért?".
- **Logic:** `SportStore`; derived values in `PSportText`
  (scene order, object, lead figures without the dial's count, `leadLine`/`leadSpoken` that name the next sport when
  there is none today, `atlas()` for the one shared „Boop …" sentence). Tests `BoopTests/PSportTextTests.swift` (9).
- 146 / 146 parity rows (plan [`2026-12-19-atepites-23-sport`](../superpowers/plans/2026-12-19-atepites-23-sport.md));
  no new picture (0 USD).

### Porcelán Heti tanulás (row 26, `mezo-r36n9.421.34`, 2026-12-21)

- **Door:** `HetiTanulasPage` (`Testadatok/HetiTanulasPage.swift`) shows `PHetiTanulasPage`. Every entry goes through it: the `.testadatok(.het)` route (Ma card, A heted) and `PTestadatokRoot`.
- **One store:** `TestadatokStore` (history, card, explanation, days, mark, usableLast28) and `SulyStore` weigh-ins; the day tiles are `tdDayTiles`, the gauge `tdGauge`, the words `tdStatusWord` and friends; the only new builder is `PHTWhy` (the Miért rows).
- **Screens** (`ios/Boop/Porcelan/HetiTanulas/`): `PHetiTanulasPage` (head back · history · „i"; title, week and the base before → after with the kcal flame beside `merleg`, the older-week note, `PHTDayStrip`, the Miért `PCAtlasNote` + rows), `PHTHistoryPage` (Korábbi hetek, `naptar`: `PHTWeeksStrip`, legend, one row a week; a pick opens the week), `PHTDaySheet` (`iras`; two raised answers, clear, result with before → after), `PHTInfoSheet` („Hogyan számolok?", `tervez`). Hue Test violet (`PHT.tab = .test`, #288); owner round 2 (#290) removed „Mennyi kell a tanuláshoz" and the status pill.
- Review: `-preview shell -previewTestadatok het [-tdWeek N] [-tdDay N] [-tdExplainer YES] [-tdHistory YES] [-previewOffline YES]`. Tests: `BoopTests/PHetiTanulasTests`. Plan and parity: [`2026-12-20-atepites-26-heti-tanulas`](../superpowers/plans/2026-12-20-atepites-26-heti-tanulas.md).

### Porcelán Súly and Alvás (rows 24 + 24b, `mezo-r36n9.421.16`, 2026-12-20)

- **Doors:** `SulyRoom`, `AlvasRoom` and `SleepSheet` show `PTestWeightPage`, `PAlvasPage` and `PAlvasNightSheet`; the
  shell's `roomPage(.suly)` shows `PTestWeightPage`. So the Test page's two cards, the chat links, the bell's Súly to-do
  and its notification, the habits and every page that drills into the rooms land on these pages.
- **Súly** (`ios/Boop/Porcelan/Test/`, teal): head back · „i" (pace explainer) · bell · settings. `PSulyTop`: three
  stat cards (today's weight → the week page, weekly pace → 12 weeks, fat % → body) beside the `merleg` figure
  (hidden at accessibility sizes). `PSulyStatus`: one card with the verdict, Atlas's sentence, the weeks to the goal
  as one bar (`PSulyGoalTime`, the Rutin's date while ahead, else the pace) and the no-net line; a tap opens the chat.
  No pace dial and no log button on the page (the „+" logs). **A hét** (`PSulyHetPage`): week pager by the arrows
  (12 weeks), the week's average, step and energy averages, the days as a `PCCarousel` of day cards. **12 hét**
  (`PSulyCurveSheet`): the 12 weeks' numbers, the trend's change week by week (`PSulyWeekSteps`, plan as a dashed
  line), the Rutin's road with its door, the weeks' averages as cards.
  **Testösszetétel** (`PSulyBodySheet`): fat % · lean · BMI, each 90-day series as then-and-now.
- **Alvás** (violet): the same shape — three stat cards (the night → `PAlvasNightSheet`, deep sleep → the deep
  drawer, weekly average → `PAlvasHistoryPage`) beside `ebredes`; the score card (dial, headline, Atlas's sentence,
  opens the chat); resting pulse (hidden area); „Mit tehetsz" stays a list with the bedtime reminder. The
  deep drawer's bars carry their minutes; „Ami hatott rá" and the history's nights are card carousels.
- **Accessibility sizes:** number rows stack (`PStatRow`, `AnyLayout` switches), carousels become stacks (the kit),
  chart labels stay at the standard size (`pChartTextCap`), every card has one spoken sentence.
- **Logic is shared** (`SulyStore`, `NapBrief`, `VitalsStore`, the energy sources); the pure builders
  (`PSulyWeekBuild`, `PSulyCurveBuild`, `PSulyGoalTime`, `PSulyText`, `PAlvasHistoryBuild`, `PAlvasPage`'s numbers)
  are tested in `BoopTests/PSulyAlvasTests.swift` (17). Kit: `PCSubpage.swift` (`PCPlanCurve`, `PCHypnogram`,
  `PCStageLegend`, `PCWeekBars` with optional bar numbers).
- **Review round:** a week's energy read that is left early or fails (no net) is read again when the week is shown
  (`PSulyEnergyLoader` marks a week done only after every source answered); „Mai súly" is the day's latest weigh-in
  (as `sulyToday`); the week builders parse dates without a `DateFormatter`; the nights page counts from the brief's
  day; `PWeekPager` clamps its index; while the trend stands or goes the other way the status card states the goal
  („A cél 82,0 kg · január 30.").
- 83 / 83 parity rows (plan [`2026-12-19-atepites-24-suly-alvas`](../superpowers/plans/2026-12-19-atepites-24-suly-alvas.md));
  no new picture (0 USD). Preview flags: `-ptab test -testOpen weight|sleep`,
  `-sulyOpen het|gorbe|test`, `-alvasOpen mely|elozmenyek`, `-sulyState offline|noseason`.

### Porcelán Bejelentkezés — the daily check-in (row 9, `mezo-r36n9.421.22`, 2026-12-19)

- **One door.** `CheckinView` (`ios/Boop/Ritmus/CheckinView.swift`) shows `PCheckinFace`; every entry constructs it (the
  router's `.checkin` cover in `ShellView` — the „+" panel, the `boop://checkin` notification, Ma's and Szakértők' cards,
  the Napló „now" and „+" —, and `PNaploPage`'s catch-up cover). The evening close (`EsteView`) is row 10.
- **Screens** over the same `CheckinFlow` and `CheckinSummaryModel` (same writes: ledger → outbox → flush):
  `PCheckinQuestion` (round back / close, `PCheckinSteps`, „Most csak ennyi", the question, `PCCheckinFigure` with the
  drawn figure as fallback, `PCheckinDial`, the pain gate as two tiles, `PCChip` regions and kinds, „Kihagyom" /
  „Tovább"; the figure and dial shrink below ~700 pt and at large type), `PCheckinDone` (the mood on one
  `PCSceneCard`, `PCAtlasNote`, `PCheckinCharts`, the picked check-in's `PCCheckInDetail` with its retry,
  `PCheckinInfo`, `PCVoiceRow`, „Kész"). Hue: Ma's teal; another area's computed row keeps its own hue.
- **Shared, not forked:** the note row's recording logic is `CheckinNoteModel` (`Ritmus/Checkin/`), used by both
  payoffs; leaving mid-recording stops and discards it and stops the timer. Kit parts `PCCheckInDetail` and
  `PCVoiceRow` (`BoopDesign/Porcelan/PCRitmus.swift`) are ready for row 10.
- Tests `BoopTests/PCheckinTests` (the dial's tap, the steps' spoken words, the note row). Review:
  `-preview shell -previewOpen checkin|checkinDone [-previewCatchup YES] [-previewOffline YES]
  [-pCheckinItem pain|painYes|craving|<key>]`. Plan and parity (50 rows):
  [`2026-12-19-atepites-9-bejelentkezes`](../superpowers/plans/2026-12-19-atepites-9-bejelentkezes.md).

### Porcelán Esti zárás — the evening close as a wizard (row 10, `mezo-r36n9.421.33`, 2026-12-21)

- **One door.** `EsteView` (`ios/Boop/Ritmus/EsteView.swift`) shows `PEsteFace`; every entry constructs it (the router's
  `.este` cover in `ShellView` — Ma's first steps, `boop://este` —, and `PNaploPage`'s catch-up cover). The recording logic,
  the refresh, the brief follow-up and the leave-cleanup stay in `EsteView`.
- **Screens** over the same `EsteFlow` (same writes: ledger → outbox → flush), a wizard whose page is view state only:
  `PCheckinQuestion` (row 9) over `flow.run` → `PEsteGoalPage` (only when Ma has a goal; `cel` scene, `PEsteOutcomes`
  tall, „Tovább”) → `PEsteRatePage` (the day's check-in scene following the rating, `PEsteRating` 1–5, `PCVoiceRow`,
  „Lezárom a napot” once rated) → `PEsteSummary` (`PCSceneCard` sleeper, `PCAtlasNote`, `PEsteClosedDay` with row 11's
  rows, `PEsteAtlasGoals`, the bedtime row, Módosítom / Kész). Frame: `PEsteWizardPage` (kanon §10). Hue: Ma's teal.
- **Rating 1–5 over the stored 1–10:** `PEsteText.balance(forRating:)` stores ×2, `rating(forBalance:)` shows
  (b + 1) / 2 (the `dayRating` rule); `PNaploEvening.rows` shows the balance as „n / 5” too.
- Tests `BoopTests/PEsteTests` (pages, overlines, the rating mapping, the summary rows). Review:
  `-preview shell -previewOpen este|esteDone [-pEste goal|rate|picked|closed] [-pEsteScroll YES]
  [-previewOffline YES]`. Plan and parity (57 rows):
  [`2026-12-20-atepites-10-esti-zaras`](../superpowers/plans/2026-12-20-atepites-10-esti-zaras.md).

### Porcelán Belépés és indulás — the new first run (row 30, `mezo-r36n9.421.18`, 2026-12-19)

Not a re-skin: the first run was redesigned after research on how leading apps onboard (spec
[`2026-12-19-atlas-indulas-design.md`](../superpowers/specs/2026-12-19-atlas-indulas-design.md), plan
[`2026-12-19-atlas-indulas.md`](../superpowers/plans/2026-12-19-atlas-indulas.md), research
`docs/superpowers/research/atlas-onboarding/`). `AuthFlow` shows `PAuthFlow` and `OnboardingFlow` shows `PIndulasDoor`.

- **Pages** (`ios/Boop/Porcelan/Indulas/`): sign-in / welcome / registration (`PIndulasAuth.swift`, same session
  calls and `AuthForm` rules; a device that signed in before opens on sign-in), then four chapters on `PCStepPage`
  with a chapter bar: *Rólad* (sex, birth, height, weight, „+385 kcal" informative page), *A célod* (goal, tempo,
  lifestyle, sleep anchor, the plan page, „Egyben látja a napod"), *Az adataid* (Health, import, „Ezt látom" findings,
  calendar, „Emlékszik rád"), *Atlas* (notifications + meeting Atlas, „Beszélgetésből épít", the Rutin offer). The
  four „Mit tud Atlas" pages are full-screen drawn scenes on `PCShowPage` (kit, `PCStep.swift`).
- **Model and drivers:** `IndulasModel` (pages, answers, moves, problem line; a failed write keeps the page and the
  answers; the weight is logged once; the server's „onboarded" mark only after the last page, `onDone` once) talks to
  `IndulasDriver`. `IndulasLive` writes through existing paths: profile as `OnboardingModel.saveProfile`, the weigh-in
  as `logWeight`, lifestyle and goal through `TestadatokStore` (`saveProfile`, `tempoPreviews`, `applyGoal` with one
  automatic retry on a stale preview), Health and the calendar at two moments (`HealthLink.requestHealth()` /
  `requestCalendar()`; `requestPermissions()` calls both, unchanged), notifications via `SystemReminderCenter`, the
  mark via `completeOnboarding`. `IndulasSample` is the invented-data driver (replay, stills, tests; DEBUG switches
  `-indulasPage`, `-indulasGoal`, `-indulasNoWeight`, `-indulasFail plan|importEmpty|importFailed|importRunning|few|finish`,
  `-indulasDoor loading|failed`, `-indulasAuth welcome|register|signin`).
- **Findings** (`BoopCore/Indulas/IndulasInsights.swift`, pure): 60 days of Health nights and day rows → at most
  three findings (weekday vs weekend sleep, short nights vs next-day steps, sleep after training days, bedtime spread
  on a circular clock, resting pulse trend, most active weekday; cross-area first; averages only as fallback; nothing
  under 7 nights or 7 step days). Sentences and drawings in `IndulasInsightText.swift`. Read-denied Health looks like
  no data: the import ends „empty" and the findings page is skipped.
- **Resume** (`IndulasMemory.swift`): per user id in UserDefaults (`atlas.indulas.<id>.…`): the page and answers, the
  waiting plan (goal chosen without a weigh-in), the end time, the skipped weigh-in, the first steps seen done.
  `PIndulasDoor` reads profile, weigh-ins and the season (`EvadClient.overview`, 404 = no goal) and opens at
  `indulasStart(...)`, which clamps the memory to what the server confirms; loading and „Most nem érem el az
  adataidat" + „Újra próbálom" states.
- **Rutin:** the last page opens `RutinWizardCover` pre-filled by `indulasRutinDraft(...)` when the goal questions
  were asked in this run (otherwise the wizard's own draft); leaving or finishing it ends the first run, and from then
  on the main button („Kész") retries the end if the server mark failed.
- **Gotchas (final review):** reopening on a loading page loads it (`IndulasModel.opened()`: offers, plan, import);
  reopening on the findings goes back to the import (`indulasStart`); „Most kihagyom" on a failed import goes to the
  calendar page; the live driver's previews are keyed by trajectory, target and the saved lifestyle; the import page
  counts `HealthSync.totals`, not the last run's changes; without a device memory the door seeds sex, height, birth and
  the latest weigh-in from the server.
- **Replay:** „Indulás megnézése" in `PAccountSheet` opens `PIndulasReplay`: the welcome, then the
  whole flow on `IndulasSample`, nothing saved, no system dialog; a round „Bezárom" on every step page through the
  kit's `PCStepClose` environment value.
- **First days on Ma** (`PElsoLepesek.swift`, `PMaPage`): „Az első lépéseid" card for three calendar days after the
  run (first meal, first check-in, evening close; the weigh-in first for someone who skipped it), from today's meals,
  the day ledger and the weigh-ins; done steps stay ticked; the waiting plan is applied once after the first weigh-in
  (`applyWaitingPlan`). The learning indicator (`PMaTanulas`, „n / 14 éjszaka") in the empty card.
- **Tests:** `IndulasInsightsTests` (kit), `IndulasInsightTextTests`, `IndulasModelTests`, `IndulasLiveTests`
  (+ `IndulasErrorPathTests`), `IndulasMemoryTests`, `IndulasRutinTests`, `IndulasReplayTests`, `ElsoLepesekTests`.
- **Left out** (issues): sign-in comfort `mezo-r36n9.512`, account deletion `.513`, an Atlas-written finding `.514`,
  a first-week programme `.515`, the „A Boop…" permission texts `.421.28`, the preview user's name `.516`, the chat's
  first-days empty page `.421.29`.

### Porcelán Rutin oldala — the page and its parts (row 27, `mezo-r36n9.421.32`, 2026-12-21)

- **Door:** `RutinDoor.page(hub:)` (`ios/Boop/Porcelan/Rutin/PRutinParts.swift`) opens `PRutinPage`; `PMaPage` (the Ma card
  and the running Rutin's scene) uses it.
- **Page (`PRutinPage.swift`):** the same `EvadStore` / `SulyStore` / `HabitStore` / `planClient`; lead `PCSceneCard`
  (scene `cel`, Ma's teal) with the name, the dates and „N. hét" over `PRutinWeekRoad`; four `PRutinPartTile`s
  (Edzés · Étel · Alvás · Súly) showing `overview.adherence` (the seven days ending yesterday) through
  `PRutinLines.count`; the Szokások tile opens `SzokasokDoor.room`; „Rutin módosítása" / „Rutin lezárása" and the
  close / stop-block dialogs keep their words; loading bones, an error card with „Újra", the empty
  state with „Építsük fel" and the running-block stop. Insights with an unknown key stay on the page.
- **Part pages (`PRutinDetail.swift`, `PRutinPartPage`, pushed with `.vkPage()`):** the part's tinted lead card, „Az
  elmúlt 7 nap" (count and day marks from one `EvadClient.adherence(from:to:)` response; training marks from gym and
  run sessions, as `trainingDone/Planned`), then Edzés: block, week plan, sport slots, the Rutin's weeks and
  `upcoming`; Étel: the kcal frame, protein, allowed foods, recipes, NOVA; Alvás: need, base, anchor, bedtime,
  average; Súly: trend and last weigh-in, the pace pill, `PRutinWeightChart` on dates (measured, plan, target / band),
  target, band, date, change, pace verdict. `PRutinPart.of(insight:)` places `guard` / `learned_expenditure` /
  `short_night_intake`.
- **Tests:** `ios/BoopTests/PRutinLinesTests.swift`. DEBUG stills: `-pMaOpen rutin`, `-pRutinPart <part>`,
  `-pRutinBottom YES`, `-pRutinState loading|empty|offline|failed|block`.

### Porcelán Szakértők — a hub with three pages (row 4, `mezo-r36n9.421.30`, 2026-12-21)

- **Door:** `SzakertokDoor.page` (`ios/Boop/Porcelan/Szakertok/PSzkParts.swift`) opens `PSzakertokPage`; Ma's
  `PMaSzakertokRow` goes through it. The store is `SzakertokStore`.
- **Ma card** (`PMaSzakertokCard`, `ios/Boop/Porcelan/Ma/PMaLegacyCards.swift`): one raised door, the area's clay icon
  (`pc-ico-szakertok`), „Szakértők", one line from `PSzkPageModel.maLine` (a tick stays open while its measurement is due).
- **Page** (`PSzakertokPage`): back · title · „i" (`PSzkInfoSheet`: the seven and what each watches, the server's life
  areas). The hero `PSzkTodayHero` is today's cards as the swipe deck in the page's teal card, drawn from `store.today`
  alone (answerable while the page data loads, fails or is offline), stepping on after an answer (tick, 1–10 / hours, offer, result + the „Megtartom" habit wizard, confirm, weekly feedback,
  check-in door). Then three `PSzkDoorCard`s to `PSzkExperimentsPage`, `PSzkPredictionsPage`, `PSzkOpinionsPage`
  (`PSzkSubpages.swift`), each with its own scene (`kiserlet`, `joslat`, `velemeny`).
- **One card structure** (`PSzkCard`): face + eyebrow, one sentence, one status line (`PSzkProgress`), answers or stamp.
  Server texts go through `PSzk.voice` (old „Boop" → Atlas; server rename `mezo-r36n9.421.36`).
- **Removed on the owner's word (#294):** the Ma card's inline answers, beads, „+N" and Monday block (all in the hero),
  the predictions' big threshold and weekly baseline, the page summary line.
- **Tests:** `PSzkTests` (voice, comparison, Ma line, door lines, day line and article, council order).
- **DEBUG:** `-szakertokPage YES`, `-szakertokSub kiserletek|joslatok|velemenyek`, `-szakertokInfo YES`,
  `-pSzkState loading|failed|offline`.

### Porcelán Testadatok — the page and the body-value sheets (row 25, `mezo-r36n9.421.31`, 2026-12-21)

- **Door:** `PorcelanShell` routes `.testadatok(.page)` to `PTestadatokRoot` (`ios/Boop/Porcelan/Testadatok/PTestadatokPage.swift`);
  the Test page's Testadatok card and round arrow (`PTestPage`) and the chat's `openScreen("testadatok")` push it. `.het`
  opens the Heti tanulás page alone, `.wizard` the Rutin cover. It reads `TestadatokStore` and the food client.
- **Page:** lead `PCTile(tint: .lavender, lead: true)` hero (base kcal, learned/formula mark, `PTDBuildBar` with movement, goal
  cut and today's budget; empty: one sentence from `ptdMissingSentence` + „Beállítom”), goal card (clay target seat,
  „N kg célsúly”, `PTDCourse` bar, `ptdGoalSentence`; maintain line; owner button opens the Rutin),
  learned-base card (value beside its seat, `PCSpark`, round button → Heti tanulás; collecting: ten dots), body
  tray (Nem, Születési dátum, Magasság, Súly with „+” → quick weigh-in, Testzsír, Életmód), sleep card (need, bed, wake,
  night strip; Rutin door), food tray (diet sheet; caffeine stop). Loading bones (`ReviewSwitch.holdLoading`), problem
  card with retry, offline line. Sorting per #292 in
  the plan; removed texts are spoken.
- **Sheets (`PTestadatokSheets.swift`, `PTDEditSheet`):** `PCSheetPage` + `PCSheetFoot("Mentem")`; Nem two figure tiles,
  Születési dátum wheel ≤ today with the age, Magasság `PCScale` 120…230 step 1, Testzsír switch + `PCScale` 4…50 step 0.1
  with the Health value to adopt, Életmód three tiles with level bars. Start and payload come from `TDEditDraft`
  (`ios/Boop/Testadatok/TDEditDraft.swift`). The food and caffeine sheets are `PDietSheet` and `PRhythmSheet` since row 16.
- **Tests:** `ios/BoopTests/TDEditDraftTests.swift` (`TDEditDraftTests`, `PTDMissingSentenceTests`, `PTDGoalSentenceTests`).
  DEBUG stills: `-ptab test -testOpen testadatok`, `-tdSheet sex|birth|height|bodyFat|activity|diet|rhythm`,
  `-previewTestadatok empty -evadState empty`, `-previewOffline YES`, `-holdLoading YES`.

### Porcelán „Mit tud rólam Atlas” (row 6, `mezo-r36n9.421.35`, 2026-12-21)

- **Door:** `TudasScreen.body` (`ios/Boop/Tudas/TudasPage.swift`) shows `PTudasScreen`; the
  account sheet, the chat settings and `-previewTudas` all open `TudasScreen`. The stores (`TudasStore`,
  `LearningPauseStore`) do the writes: forget/undo/commit, confirm, edit (person facts too), mute and pause.
- **Screens** (`ios/Boop/Porcelan/Tudas/`): `PTudasPage` (lead „Így ismerlek” + `PCAtlasNote` portrait + topic count chips,
  pause strip, „Igaz még?” row, `PCCarousel` shelves fresh / most-used / resting, topic trays, people tray, `PTudasPauseRow`;
  empty, failed, offline, loading), `PTudasFactPage` (`PTudasDeck` paged pages: overline, fact as header, seat, origin
  chips, muted well, certainty tile, use tile, „Honnan tudom”, three round actions), `PTudasSheets` (edit sheet, evidence,
  pause row, sheet and strip), `PTudasReview` (the A heted deck `PAHetedDeck`: „Igaz” / „Már nem igaz” buttons, the answer
  sinks in as a stamp, auto-advance, the Javítom / Felejtsd el dialog, „Köszönöm!” summary). Rules in `PTudasLook`
  (hues: neutral page, topic hue per `PChatDetailLook`; art key → clay icon; counts; feet; summary; „-szor/-szer/-ször”;
  spoken labels). Tests: `PTudasLookTests`.
- **Deviations from the old screen (decision #291):** the review answers by buttons (a swipe pages the deck); the
  eyebrow and the „ÚJ”/„PIHEN” labels only in VoiceOver; the use count's ending agrees with the number; the page is hidden
  from VoiceOver under an open deck.

### Porcelán Edzés közben — the running-workout player (row 18, `mezo-r36n9.421.40`, 2026-12-21)

- **Door:** `WorkoutPlayer.body` (`ios/Boop/Edzes/WorkoutPlayer.swift`) shows `porcelainFace`. The player is only made in
  `EdzesRoom`'s full-screen cover, so every entry (Edzés hero and menu, the Ma card, the rest-end notification / Live
  Activity route, the chat start, a resumed `workout.json`) lands there.
- **The face** is an extension of `WorkoutPlayer` (`ios/Boop/Porcelan/EdzesKozben/PWorkoutPlayerFace.swift`,
  `PWorkoutPlayerSheets.swift`): the same `@State`, `session`, tick, `loadCurrent`, `logSet` / `logLeg` / `correct` /
  `sendNew`, toasts and callbacks; `WorkoutPlayer.swift` only lost its `private` keywords. `VKScale`'s `snap` /
  `neighbours` / `neighbourCount` became public. `WorkoutSession`, `EdzesStore`, the outbox, `WorkoutActivityController`,
  progression, timers and haptics are untouched.
- **Screens:** lift (lead rose card: picture, name, small doors `PKozbenQuickButton` — records with the medal and best,
  note when none is shown, technique when the picture does not open the video —, the note; `PKozbenScale` ×3 weight · reps
  · reserve in one row, one neighbour, stacked at accessibility sizes; `PKozbenSetTable`; the teal action), rest
  (`PKozbenRestBar` beside the bench scene `szunet`, the verdict as an arrow or medal and one sentence from
  `PKozben.verdictSentence`, the table, next up, +30 mp / Tovább), technique steps (`PKozbenStepCard`), half reps
  (`PKozbenPartials`), the three questions, „nothing left". Sheets: note (`iras`), set correction, the
  „…" menu (briefing, `PKozbenSwapRow` asking „Csak ma / A mezociklusban is", „Most mást csinálok, ezt később", skip, a
  sets `PCStepper`, finish; note / records / technique rows only where the head is not on screen), „Mit csinálsz
  helyette?" (`terem`; „A sor végére teszem" first, then the other exercises). Swap, records, technique video and gym
  open in row 17's faces, briefing and closing in row 19's.
- **Dropped on the owner's word (#296):** the „A terv erre a szettre" card and the verdict's eyebrow and second line; VoiceOver
  still reads the set, the „terv / előző" source and a record's old best. Tests: `PEdzesKozbenTests`.

### Porcelán Rutin varázsló — the Rutin builder, all chapters (rows 28 and 28b, `mezo-r36n9.421.44`, `mezo-r36n9.421.47`, 2026-12-23)

- **Door:** `RutinWizardCover` (`ios/Boop/Rutin/RutinHub.swift`) opens `PRVWizard`. Its callers: the Ma card, the Rutin
  page (new and modify), the end of the Indulás, the chat plan card, the Edzés room, Mezociklus home, Testadatok, the Test
  page and the diet settings. `RTWizard` is built only by the DEBUG `RutinMotion` preview.
- **Moves:** `RTWizardFlow` (`ios/Boop/Rutin/RutinWizardFlow.swift`) holds every move: index and
  saved step, the life-style save on leaving step 3, the stale-programme bounce to Hangsúly, the new-block intake sync,
  the programme template, the one approve (`RTModel.approve()` → `POST /api/seasons/rutin`) with the loader and the
  finale, the Láncaid skip. `RTModel.blocked(on:)` and `netStatus` moved out of the old frame verbatim.
- **Screens** (`ios/Boop/Porcelan/RutinVarazslo/`, `PRV…`): the step page (`PRVStep`: chapter bar `PCStepMark` from
  `PRVLines.mark`, coloured overline `PRVHead`, one why line, `PRVFoot` with the server state, „Újra" and the step's
  problem), close with „Félbehagyod?" (direct close on the intro). Intro and „Már ismerlek" are `PCShowPage`s with their
  own scenes (`pc-ind-rutin`, `pc-ind-ismer`); Rólad edits through the Testadatok sheets; Cél (before → after well,
  four goals, `PRVPacePicker`, length stepper with the start day); Életmód (rest-day energy with „Hogyan számoltam?"
  sheet, work kinds, steps); Edzés, Sport, Hét (day keys and slots, „Nem tudom még, javasolj", the week's warnings);
  Hangsúly (`PRVBudget` heti keret, `PRVTierRow`/`PRVTierSwitch`, „Mit jelentenek?" sheet) and Program
  (`PRVCandidate` with `PRVDayBars`, failure with „Újra") on the shared `NewBlockModel`; Jóváhagyás (`PRVRutinLead`
  with the week marks, one row per part that opens its step, the approve); building and finale. Steps 9–11 embed
  the block builder (`PBlokkPage` since row 21).
- **Étel, Alvás, Láncaid (steps 12–21, row 28b):** `PRVEtel.swift` (Arány: the day's four values live over six styles
  with their split drawn, own ratio with `PCScale`; Hatás: the week as columns; the Étel show page `pc-ind-konyha`;
  Étkezés: the verdict on his day, 3–6 keys), `PRVCelok.swift` (goals, the „Napi célok és korlátok" sheet,
  sensitivities, supplements with their dose split and evidence sheet, own supplement form), `PRVReceptek.swift` (the
  picked recipes, the fill card whose „Átnézem" is `PRVFillReview` = row 14b's `PRecipeReview` + `PRecipeReviewFoot`
  without the log-today way, the workshop sheet, Kamra), `PRVMenu.swift` (day keys, the day against its target, swap =
  preview only, as before), `PRVAlvas.swift` (the show page `hajnal`, the night plate, fixed end, „Egy napod" built from
  `RTModel.meals(on:)`, Láncaid as beads). Pure parts and what a tap writes (`stepProtein`, `typeFat`, `stepSleep`,
  `stepWake`, `switchSupplement`, `stepDose`) live in `PRVFoodLines.swift`.
- **States of the kitchen reads:** `recipesLoading` · `recipesUnreached` (a failed read is not „0 recept") · empty; a
  weekly menu is made after the approve only when recipes are picked, and the texts say so. DEBUG launches for the
  states: `-previewFail op1,op2`, `-previewPantry empty` (`PreviewTransport`).
- **Tests:** `BoopTests/PRVWizardTests.swift` (chapters, bar marks, Láncaid, range, start line, approve titles, energy
  line, pace, loader and finale lines; the shared moves: Láncaid skip both ways, review without a programme, review
  rows, stale-programme bounce, back keeps answers; the food, sleep and chain lines); `BoopTests/PRVApproveTests.swift`
  (the approve request equals today's for a new and a changed Rutin, a failed or offline approve keeps the answers, a
  half-done Rutin resumes on its food step).

### Porcelán Étkezés és recept oldala — one meal's page and the recipe page (row 14, `mezo-r36n9.421.45`, 2026-12-22)

- **Door:** `MealDetailPage.body` and `RecipeDetailPage.body` (`ios/Boop/Etel/`) show `porcelain`, so every host lands
  there: the Étel page's meal rows, the day score and factor pages, search, and the moment sheet's „Részletek" cover
  (`MealMomentDetail`, which has its own `NavigationStack`). The Receptek list and the import came with row 14b.
- **The faces** are extensions (`ios/Boop/Porcelan/EtelOldalak/PMealPage.swift`, `PRecipePage.swift`) over the
  same stores, `MealUndo`, `loadExtras` / `pollProse`, vote, photo and one-tap log. The recipe's open inner page
  (`recipeDoor`) and its load and prose tasks live on `RecipeDetailPage`: a push fires the covered page's `onDisappear`
  and ends its `.task`s, so they are cancelled, and a waiting delete is sent, only when the recipe itself is closed.
- **Screens:** `PEOPage` + `PEOLead` (photo full width behind the status bar, or the honey light alone; seal, name, word,
  sentence; `PCPage(shelfAfter:)` holds the header's shelf back until the photo is gone), `PEOMacroTiles`, `PEOScoreTiles`
  (tap → `PEODimensionSheet`: points, weight and coverage, numbers, source, how to improve), `PEODoor` (name only, the
  state is its VoiceOver value). Meal: „Miből állt", „Vércukorhatás" (`PEOGlucoseSheet`), edit, delete with undo.
  Recipe: „Megeszem 1 adagot", the attention marks, Hozzávalók (allergen facts, processing level), Elkészítés,
  „Illik a napodba?" (`PRecipeScoreExtras`: good for, the day with one serving, rank, tips, vote), „Mikor etted" behind the
  clock, the photo menu behind the camera, „Menübe jöhet".
- **Dropped on the owner's word (#298):** the slot and time pills, the item count, repeated headings and labels, the rosette,
  the rank dot strip. **Tests:** `BoopTests/PEtelOldalakTests.swift` (`PEO` line builders, a clay picture per dimension).
  **Stills:** `-preview shell -ptab etel -previewEtelSub meal|recipe`, with `-mealCase`, `-mealDim`,
  `-receptState`, `-peoDoor`, `-peoLog`.

### Porcelán Étel · többi — the food-setting sheets and the wizard's ratio step (row 16, `mezo-r36n9.421.62`, 2026-12-23)

- **Door:** `PTestadatokPage.sheetView` (`.diet` → `PDietSheet`, `.rhythm` → `PRhythmSheet`, folder
  `ios/Boop/Porcelan/EtelTobbi/`).
- **Models:** `PDietSheet` runs on `DietSettingsModel` (draft, 350 ms preview, save), `PRhythmSheet` on the same food client;
  pure words are in `PEtelTobbiText.swift`. Water is shown in litres and stored in ml, 100 ml a step.
- **Sheets:** the split (and the protein, when the Rutin holds g/kg) is one card that opens `RutinWizardCover` at the ratio
  step and reloads after it; the caffeine sheet has only the time.
- **Ratio step:** the styles start under the title; `PRVMacroRing` stands over
  „Tovább” with kcal and the three macros; the cards keep only the coloured bar, the grams stay in their spoken label.
- **Not rebuilt, no door since 2026-12-07:** `SensitivitySheet`, `SupplementEditSheet`, `SkipSheet`,
  `EtelSettingsList`; the chat cards change these (`propose_food_settings`, `propose_supplement`, `propose_skip_meal`,
  `propose_recovery`).
- **Tests:** `BoopTests/PEtelTobbiTests.swift`. **Stills:** `-previewTestadatok page -tdSheet diet|rhythm
  [-previewFoodSettings loadfail|savefail|previewfail|nogoal|rutin] [-rutinEnabled NO]`, `-previewRutin pwizard -rutinStep 13`.
- **Dropped on the owner's word (#308):** listed in [`2026-12-23-atepites-16-etel-tobbi`](../superpowers/plans/2026-12-23-atepites-16-etel-tobbi.md).

### Porcelán Widgetek és élő kijelző — the three widgets and the workout card (row 31, `mezo-r36n9.421.77`, 2026-12-25)

- **Door:** per surface, inside the widget extension. `DayProvider` makes the `DayEntry`
  and the three widgets draw `PNextFace` / `PDayFace` / `PLockWidgetFace`. `WorkoutLiveActivity` draws `PWorkoutCard`
  (Lock Screen and the island's expanded region), `PWorkoutCompactTrailing` and the clay dumbbell.
- **How the character gets there.** Since 2027-01-02 (`mezo-r36n9.611`) the figure is Atlas for everyone, so the
  widgets need nothing from the profile: `PWFigure(kind:)` draws `pc-fig-<scene>` from the extension's own catalog.
  The old `widget.look` Keychain item (the profile's sex, written by `WidgetLookWriter`) is gone; `RootView` removes a
  leftover one at launch (`WidgetLookStore.removeLeftover()`).
- **Shared:** `WidgetSnapshot` / `WidgetDay` (what is next, the states, the timeline), the three intents and the workout
  state builder. The words and the card's logic are in `ios/BoopLive/WidgetCopy.swift` (`WidgetCopy`, and
  `ContentState.subline/target/buttons/progressSpoken`).
- **The faces** (`ios/BoopLive/Porcelan/`, compiled into the app too, so the gallery can draw them): `PWKind` turns a
  thing into its area hue, clay icon and scene (meal and supplement honey, gym rose, bed violet, the day's own things
  and reminders teal). **Következő:** a card in the next thing's hue, its icon on a seat, „még …” in a pill, the time
  big, the name under it. **Mai nap:** the next three things with their icons on the left, reminders with round ticks
  on the right (`ToggleReminderIntent`, as before); with no reminder the character stands there. **Lock line:** drawn by
  the system in one colour, header „ATLAS”. **Workout card:** dumbbell, day name, one bar beside „7 / 16”, the target in
  a pill, the rest with a clock icon, the timer and its bar, „+15 mp” raised and the main action filled.
- **Pictures:** the extension's own catalog `ios/BoopWidgets/Assets.xcassets` holds downscaled copies (8 icons at
  132 px, 12 figures at 420 px, 1.8 MB): a widget draws nothing when a picture is too large for its memory budget.
  Both folders are file-system-synchronised groups, so the project file is untouched. On a tinted or clear Home Screen
  the seats and raised parts are not drawn and the pictures are desaturated (`widgetAccentedRenderingMode`).
- **Tests:** `BoopTests/PWidgetTests.swift`; `WorkoutLiveActivityTests`
  unchanged. **Stills:** `-previewWidgets home|states|live|lock`
  (`PWidgetGallery`, DEBUG; every face and state at its real size with invented content).
- **Dropped on the owner's word (#323):** nine labels, listed in [`2026-12-25-atepites-31-widgetek`](../superpowers/plans/2026-12-25-atepites-31-widgetek.md).

### Porcelán Aznapi mozgás and Egyedi edzés (row 17b, `mezo-r36n9.421.75`, 2026-12-23)

- **Door:** `NapiMozgasPage.body` shows `PNapiMozgasPage` and `EdzesFulCustomLayer.body` shows `porcelainFace`
  (= `PEgyediPage`), so every caller lands there: the Edzés page's „Aznapi mozgás" button and „Egyedi edzés" door
  (`EdzesRoom.fulLayer`), the chat's `sajat_edzes` button. Folder `ios/Boop/Porcelan/EdzesTobbi/`.
- **Logic:** `NapiMozgasStore`, `DayMovement`, `MovementCopy`, `EdzesFulBuild` and the layer's own `load()`, editor
  cover and start path; the texts come from the pure builder `PTobbiText`.
- **Aznapi mozgás:** the lead card (date, time moved, energy, workouts; the two loads in its foot), one card per workout
  (mark, name, stars for a gym workout, three values), the worked muscles, the two cross effects as icon sentences.
  A card opens `PNapiMozgasBlockPage`: the closing page's parts (`PZaras…`, row 19) with the numbers, records, the last
  time, effort, exercises and heart. „i" opens the formula, the calendar button another day (`onPick`, the room's day
  change). A day that is already fresh is not read again on the way back from a workout's page.
- **Egyedi edzés:** the lead card, one card per workout (the card opens the `BlockBuilderPage` editor, the round button
  starts through the room → Eligazítás), „Új saját edzés" pinned at the bottom; empty, loading and problem states.
- **Tests:** `BoopTests/PTobbiTextTests.swift`. **Stills:** `-previewTobbi
  mozgas|mozgas-tolt|mozgas-offline|mozgas-hiba|mozgas-regi|lista|lista-sok|lista-ures|lista-tolt|lista-hiba
  [-pnmDay futas|ures] [-pnmOpen 0|1|info|naptar]`.
- **Dropped on the owner's word (#317):** listed in [`2026-12-23-atepites-17b-edzes-tobbi`](../superpowers/plans/2026-12-23-atepites-17b-edzes-tobbi.md).

### Porcelán Blokképítő — Izmok, Napok, Mezociklus, Egyedi edzés (row 21, `mezo-r36n9.421.63`, 2026-12-23)

- **Door:** `BlockBuilderPage.body` shows `PBlokkPage`, so every caller lands there: `EdzesRoom`, `MezoHomePage`,
  `MezoDetailPage`, `EdzesFulLayers` (Egyedi edzés), `BoopTabView` and the Rutin wizard (steps 9–11). Folder
  `ios/Boop/Porcelan/Blokkepito/`.
- **Logic:** `BlockBuilderModel`, `BlockDraft`, `EditorRules`, `PlanBudget`, `DayEditUI`.
- **Izmok:** the lead card (how many muscles are out, the first week's sets against what fits), what „Igazítsd a sávba" would
  change, one tile per muscle. A muscle's sheet holds the level, the band, its exercises by day (edit, swap, delete, add),
  the missing movement and the weeks.
- **Napok:** the week strip, the day's card, exercise cards with three read-only numbers (sets, reps, reserve). A tap opens
  the drawer: steppers, live effects and advice from `BoopCore/Train/PlanAdvisor.swift` (rules on the phone, no AI, no
  request; sets follow the server's own proposal), start weight, video, reset to the style.
- **Mezociklus:** weeks as columns (tap one to make it the light week), style, minutes, techniques, weekly review.
- **Tests:** `BoopTests/BlokkepitoPorcelanTests.swift`, `BoopCoreTests/PlanAdvisorTests.swift`. **Stills:** `-previewBlokk YES -previewBlokkOpen epito [-previewBlokkTab napok|mezociklus] [-previewBlokkMinutes 60]
  [-previewBlokkEdit …] [-previewBlokkState offline|error|saveFail|…]`, `-previewEgyedi YES|uj`.
- **Dropped on the owner's word (#309):** listed in [`2026-12-23-atepites-21-blokkepito`](../superpowers/plans/2026-12-23-atepites-21-blokkepito.md).

### Porcelán Mezociklusok — home, details, report, library, weekly review (row 20, `mezo-r36n9.421.60`, 2026-12-23)

- **Door:** `MezoHomePage`, `MezoDetailPage`, `MezoReportPage`, `MezoLibrarySheet` + `MezoPickSheet`, `MezoStatSheet`, `WeekReviewDeck` and
  `WeekReviewEntrance` show their `porcelainFace` (in `ios/Boop/Porcelan/Mezociklusok/`, prefix `PMc`), so
  the Edzés tab's card, the library and the details' report row all land on it.
- **Logic:** the faces read their views' state, `MezociklusokModel`, `MezoReportModel` and `WeekReviewModel`. Pure words and rules are in `PMcWords` (standing, week title and line, result, `reviewKey`, `now`).
- **Weekly proposal on the home:** `loadWeekReview` runs at every arrival and whenever `PMcWords.reviewKey` changes (nil while
  paused, because a paused and a running block share an id). A fresh answer never replaces a model that is sending, was answered
  or is open meanwhile. `PMcReviewPlace` keeps the rows from moving: a bone for 1.5 s, then a late card goes under them.
- **Pages over a pushed page open by item:** `reviewRoute` and `MezoReportRoute` with `navigationDestination(item:)`, never
  `isPresented:`: on a page that was itself pushed, that form froze the first opening for seconds on a busy machine (about 18 of 22
  openings under load, 1 of 20 by item). Other uses in the app: `mezo-r36n9.521`.
- **The bar:** `pcOwnFoot()` (`PCOwnFoot.swift`) adds the page to `PCChromeState.footed`; `PorcelanShell` hides the bar while it is
  not empty. Needed on pages pushed **inside** a tab, which are not `ShellPage`s; the home and the details put it on
  `BlockBuilderPage` too.
- **Not rebuilt:** `BlockLoadPage` („Izmok ezen a héten”), with no door (`mezo-r36n9.421.69`).
- **Dropped on the owner's word (#306):** the list of 7 is in
  [`2026-12-23-atepites-20-mezociklusok`](../superpowers/plans/2026-12-23-atepites-20-mezociklusok.md).
- **Tests:** `BoopTests/MezociklusokPorcelanTests.swift`. **Stills:** `-previewMezo
  list|detail|detailClosed|report|paused|pausedLong|plannedOnly|empty|offline`, `-previewBlokk YES -previewBlokkOpen het`.

### Porcelán Kamra, menü, lista — pantry, a food's page, adding, weekly menu, shopping list (row 15, `mezo-r36n9.421.64`, 2026-12-23)

Code `ios/Boop/Porcelan/KamraMenu/`: `PKamraPage` (shelf, search, catalog hits, overview sheet), `PKMItemPage` (a food,
its label and allergen sheets), `PKMAdd` (`PKMAddFlow`: barcode, label photo, link, by hand, reading, review),
`PHetiMenuPage` (week, day keys, meals, swap sheet), `PBevasarlasPage` (list, earlier lists, staples) and `PKMParts`
(pure builders, tested in `BoopTests/KamraMenuPorcelanTests.swift`).

- **Doors.** `PantryAddSheet`, `PantryItemDetailSheet`, `EtelMenuPage` and `EtelListPage` show their Porcelán pages in their
  own `body`, so the Étel page, its search, the bell, the notification, the wall card, the chat's „Megnyitom a listát" and
  the recipe review all land on them. The pantry page is `KajaPage`'s `.pantry` destination, opened by „Kamra" beside
  „Receptek" on `PEtelPage`.
- **Logic:** `EtelStore`'s shelf, `PantryAddModel`, `BarcodeScanModel`, `EvadMenuStore`.
- **Traps.** `EtelStore.shelfAdded` marks the shelf as loaded with that one food in it, so `PKamraPage` reads the whole
  shelf every time it opens, in its own task (leaving the page must not cut the profile's read off). The pantry shows
  its own toast; `KajaPage`'s must stay off while it is open, or it takes the line away at once.
- **Allergens:** `pkmShelfWord` and `pkmAllergenWord` separate no rules, nothing watched and no data; the page never says
  that nothing conflicts.
- With no net the menu and the list show the server-error sentence: `mezo-r36n9.517`.

### Porcelán Receptek — the recipe list and the ways a recipe comes in (row 14b, `mezo-r36n9.421.61`, 2026-12-23)

- **Doors:** `KajaRoot.Sub.recipes` (`ios/Boop/Kaja/KajaPage.swift`) shows `PRecipesPage`. It opens from „Receptek" under
  the search on the Étel page (`PEtelPage.onRecipes`; `onPantry` is row 15's, then the two stand side by side) and from
  the menu page's recipe link, filtered to the menu's recipes only when the week is ready and something is allowed.
  The shared sheets show their Porcelán body, so every caller lands there, the Rutin wizard's
  workshop door too: `RecipeImportSheet`, `CookedCaptureSheet`, `RecipeWorkshopSheet` (`ios/Boop/Etel/`).
- **Logic:** `RecipeImportModel`, `CookedCaptureModel`, the workshop model and `FoodClient`.
- **Screens** (`ios/Boop/Porcelan/Receptek/`): `PRecipesPage` (search, meal and menu filters, `PRecipeWays`, long press
  for the menu switch), `PRecipeImport`, `PCookedCapture`, `PRecipeWorkshop`, `PRecipeReview` + `PRecipeReviewFoot`
  (what needs him first, amounts in place, „Részletek" for the rest; reusable with any `RecipeImportModel`),
  `PRecipeDoors` (`PRecipeDoor`, the sheets' host `PRecipeSheets`), `PRecipeParts` (camera refusal note, the leave
  guard „Még nem mentetted el a receptet").
- **Dropped on the owner's word (#305):** eight texts listed in the plan. **Tests:** `BoopTests/PReceptekTests.swift`.
  **Stills:** `-preview shell -previewRoom etel -previewEtelSub recipes`, with `-previewRecipeSheet
  link|text|photo|workshop|cooked|cooked-filled|cooked-review`, `-pRecipeState failed|working|empty|stopped`,
  `-pRecipeCamera refused|ready`, `-previewRecipes empty`, `-previewOffline YES`, `-holdLoading YES`.

### Porcelán Étkezés rögzítése — the meal capture and the meal moment (row 13, `mezo-r36n9.421.41`, 2026-12-23)

- **Doors:** `MealComposerSheet.body` (`ios/Boop/Etel/Composer.swift`), the one view every composer host presents (the
  shell's „+" panel, `KajaPage`, the meal page's „Javítás"), shows `PMealComposer`; `MealMomentPresenter`
  (`ios/Boop/Etel/MealMoment.swift`) shows `PMealMomentSheet`.
- **Models:** it runs on `MealComposerModel`, `BarcodeScanModel` and `ServingConfirmation`; the sheet's setup and first
  move are `MealComposerModel.sheet(start:food:ritmus:)` and `.begin(_:)`. `isNow` says whether the stamp is now:
  false for a capture taken over from a card (`keepsCardMoment`) or redone after a failure (`redoesOldCapture`), so
  the „Mikor" row shows its own time. `MealResult.word` is the word under the points.
- **Screens** (`ios/Boop/Porcelan/EtelRogzites/`): `PMealComposer` (first page, drink, reading, kept on the phone),
  `PMealLists` (recipes, pantry, usual meals as `PMealFoodCard`s), `PMealBarcode` (scan or typed code, the product with
  its allergen line, `PMealServingPage`), `PMealDraft` (the confirmation card: `PMealPlateHero`, „Mikor etted" folded,
  one card per line with name, tiles and amount, „Hozzáteszek", „Melyik volt?"), `PMealMoment`, `PMealParts`
  (`PMealStepPage`, `PMealMacroTiles`, the door cards). Values everywhere: kcal · carbohydrate · protein · fat.
- **Dropped on the owner's word (#303):** the step title of the confirmation card (spoken only) and ten texts listed in the
  plan. **Tests:** `BoopTests/EtelRogzitesPorcelanTests.swift`.
  **Stills:** `-preview shell -previewOpen meal|drink|barcode|mealText|capture`, with `-etelCompose
  photo|scan|draft|card|working|failed`, `-pMealStage recipes|pantry|usuals|queued`, `-previewCode`,
  `-previewServing YES`, `-previewMealMoment ot|ketto|foto`, `-pMealWhen YES`.

### Porcelán Szokás varázsló — the seven-step habit wizard (row 29b, `mezo-r36n9.421.27`, 2026-12-22)

- **Door:** `SzokasVarazslo.body` (`ios/Boop/Szokasok/SzokasVarazslo.swift`) shows `PSzokasVarazslo`. Every caller builds
  that type, so all entries land there: Ma's empty Szokások card, „Új szokás", the chain editor (new and edit), a habit's
  pencil, „Atlas javasol" and a kept experiment („Megtartom").
- **Rules:** the decisions live in `SzWizardRules` (`ios/Boop/Szokasok/SzWizardRules.swift`): when a step may go on,
  the anchors, the full chain's resting habit, effort, the sentence and `commit` (save, first reminders, failure keeps the draft).
- **Screens** (`ios/Boop/Porcelan/SzokasVarazslo/`): seven full pages on `PCStepPage` — chain, anchor, act, effort, tick, celebration,
  the chain as it will be. One question, one figure, clay choices (`PIChoiceRow`, `PCChoiceTiles`), one Atlas note a page; the action is pinned, the failure line sits above it.
  Closing keeps the answers and the open step. Editing says „Szokás szerkesztése" and „Mentem", and the chain cannot change.
- **Dropped on the owner's word (#299):** the step's floating icon, the grey line under each question, the „láncból" and
  „minden reggel" tags, the microphone tip, two small headings, the burst at the vow; the habit's sentence shows on the last page only. Parity (48 rows):
  [`2026-12-21-atepites-29b-szokas-varazslo`](../superpowers/plans/2026-12-21-atepites-29b-szokas-varazslo.md).
- **Saving (`mezo-r36n9.421.50`, `.49`, 2026-12-22):** `SzWizardSave` holds one „Vállalom": it stays taken until the
  wizard is gone, so a second tap makes no second habit; closing after the save keeps nothing half-done, and a save that lands
  after he closed shuts no other wizard. `HabitStore.save` runs one at a time, and the same draft vowed again after it went in
  is already done. The phone keeps one half-done habit, always a new one (`HabitDraftStore`): an edit neither replaces nor
  clears it, a late save clears only its own. On a full chain it creates first and rests after (tried twice): a failed create
  rests nothing, a failed rest is said in `errorLine` (Szakértők shows it too, after a kept experiment's wizard). The wizard
  opens without a line another action left, and a failed save is said right above the button. A chain he does not have yet is named by its daypart (`EVENING`) and gets its words.
  To match the server's rules: positions start at 1, a habit needs an anchor, and an edit that adds a celebration sends
  `framework: FOGG` (built-in habits have none).
- **Tests:** `BoopTests/SzWizardRulesTests.swift`. **Stills:** `-preview shell -pMaOpen szokasok -pSzOpen wizard|edit|javasol
  [-pSzStep N -pSzSample YES -pSzVow YES]`; the sample app has no server, so „Vállalom" always shows the failure line there.

### Porcelán Edzés eleje és vége — the briefing, the closing, the note (row 19, `mezo-r36n9.421.42`, 2026-12-22)

- **Door:** `WorkoutBriefing`, `WorkoutCeremony` and `ClosingNoteSheet` (`ios/Boop/Edzes/`) show the Porcelán face. Only
  `EdzesRoom`'s covers build them, so every entry (Edzés page, menu, player's „Eligazítás", a finished workout's „Megnézem
  a mai eredményt") lands there.
- **The faces** are extensions (`ios/Boop/Porcelan/EdzesEleje/`) over those views' state; `WorkoutCeremonyFacts`,
  `CeremonyPass`, `EdzesStore.energy` and the note's save queue are shared. `PZarasFacts` only arranges the facts.
- **Briefing** (`PElejeBriefing`): the rose head card, the time as a well, mission cards with a taken check and no
  numbers, the day's row, Atlas's line, the start pinned. `PElejeWhySheet` shows last time and today in one frame and
  the reason in sentences: `PElejeWhy` reads the engine's rule from its text and takes the numbers from the plan; an
  unknown wording falls back to what changes. **A new wording of the engine needs a case there.**
- **Closing** (`PZarasPage`): one page of `PZarasSection`s for the fresh closing and the later result. A tap ends the pass; the way out is deaf for 600 ms after it. Muscles and loads use the server's day
  only when its block is this workout's.
- **Dropped on the owner's word (#300):** the list and the parity table (82 rows) are in
  [`2026-12-21-atepites-19-edzes-eleje-vege`](../superpowers/plans/2026-12-21-atepites-19-edzes-eleje-vege.md).
- **Tests:** `BoopTests/PElejeWhyTests.swift`, `PZarasFactsTests.swift`. **Stills:** `-preview shell -ptab edzes`
  with `-previewEdzesBriefing YES [-previewEdzesPlain YES | -previewEdzesComeback YES]` or `-previewEdzesCeremony
  estimate|watch|none -previewCeremonyState eros|kihagyott|visszanezes [-previewRekord zaras -pzarasDay YES -pzarasNote YES]`.

### Porcelán Edzés aloldalai — finder, swap, records, gym, rest end, technique, other day (row 17, `mezo-r36n9.421.43`, 2026-12-22)

- **Door:** `ExerciseFinder`, `RecordsSheet`, `GymSheet`, `RestEndSheet`, `OtherDaySheet` and `TechniqueSheet` show the
  Porcelán face in their own `body`, `SwapSheet` through the finder it wraps, so every caller lands on it: the player, the
  Edzés page, the day editor's add and swap, the custom workout's add, the exercise settings' technique.
  `edzesSheetStyle(_:)` (`PAloldalParts.swift`) gives the sheet its ground and the Edzés skin; the faces carry their own
  ground and skin too.
- **The faces** (`ios/Boop/Porcelan/EdzesAloldalak/`) read those views' state, stores and `finderSections`.
- **Finder** (`PExerciseFinder`): the filters come as the face's **own** `@Binding`; read through the stored `finder` they are
  the value of its last update and the list ignores typing. Heads and trays are direct children of one `LazyVStack`: a tray's id
  names its shelf, because a repeated id is not drawn. `PFinderDetail` is the pushed exercise page.
- **Gym:** „Pihenő vége" opens from the bottom of the gym sheet too. **Technique:** the YouTube player keeps its square corners.
- **Dropped on the owner's word (#302):** the list of 12 is in
  [`2026-12-21-atepites-17-edzes-aloldalak`](../superpowers/plans/2026-12-21-atepites-17-edzes-aloldalak.md).
- **Tests:** `BoopTests/EdzesAloldalakTests.swift`. **Stills:** `-preview shell -ptab edzes` with `-previewKereso
  kijelolve|nap|csere|adatlap|ures|rejtett|hibas`, or `-previewHome edzes` with `-previewEdzesGym YES`, `-previewEdzesRestEnd YES`,
  `-previewOtherDay sheet`, or `-previewEdzesPlayer YES -previewEdzesSheet records|technique|swapBlock` /
  `-previewEdzesSwap YES`.

### The character pictures and the icon set (`mezo-r36n9.495`, 2026-12-17; on main with the switch since 2026-12-18)

- **Pictures** `ios/Boop/Assets.xcassets/Porcelan/pc-fig-<scene>` and the full-screen `pc-ind-<scene>`: **Atlas, the
  small robot, in all 102 scenes, one picture for everyone** (`mezo-r36n9.611`, 2027-01-02, decision #360; until then a
  man and a woman, `-m` / `-f`). What he does in each scene: `docs/superpowers/research/atlas-porcelan/08-atlas-robot-jelenetek.md`;
  where each scene shows: `…/07-karakterkepek.md` §2; how they were made: `…/assets/MANIFEST.md` (round a1).
- **Who:** nobody chooses. `PCFigure.name(scene)` returns `pc-fig-<scene>` when the catalog has it; the profile's `sex`
  feeds the calorie need only. A scene without a picture keeps the caller's own drawing or object.
- **Motion:** `PCFigureImage` (`BoopDesign/Porcelan/PCScene.swift`) draws every figure and full-screen picture. Where the
  catalog has `<name>-pislog` it lays that still (only the visor, eyes closed) over the picture for 130 ms every
  2.6–5.5 s, one time in five twice; where it has `<name>-ragyog` (the chest ring lit, with a halo in its own four colours:
  a whitish halo was invisible on the cream chest, `mezo-r36n9.630`) it fades that in and out every 5–8 s: up in 1.1 s to three quarters of the still's strength, a short hold, out in 1.6 s (`PCGlow`, `mezo-r36n9.641`, `.646`). The glow exists for the scenes where Atlas speaks to the user (main pages, chat, celebrations, the
  openers); scenes with smiling-arc eyes have no blink. No motion under Reduce Motion, in Low Power Mode, on widgets,
  or with `-pcStill YES` (review stills). `PCPictureTests` checks that a motion still has its picture's exact size and that a glow still is coloured.
- **Which:** `BoopCore/Train/TrainScene` (muscles weighted by sets → the day's name → `suly`; sport kind → `sport`) and
  `BoopDesign/Porcelan/PCCheckinScene` (the answer's third: 0–3, 4–7, 8–10).
- **Where:** `PCHeadFigure` (heads; hidden at accessibility sizes), `PCBeside` (next to a dial), `PCPageLead` (Porcelán sub-page title),
  `PCCheckinFigure` (free-standing, with a fallback view), and the `scene:` parameter of `VKSheetFrame`, `NKSheetFrame`,
  `VKPageHead`, `NKAreaSubPage`. All are hidden from VoiceOver and take no touches.
- Review launches: `-pcStill YES` stops the figure's motion, `-previewSzokasok YES` opens Szokások from Ma.
- **Icon set (2026-12-18):** 48 sculpted icons `pc-ico-<key>` in the characters' clay. `PCSymbol(symbol)`
  (`BoopDesign/Porcelan/PCIcons.swift`) stands where `Image(systemName:)` would: it shows the picture when `PCIconSet.keys` maps the
  system symbol and the picture exists, else the system symbol; without `size` it follows the surrounding font. Below a 16.5 pt box
  the drawn symbol stays. Controls (arrows, ticks, plus, close) are not in the table. Every symbol drawn from a variable and every
  literal one in the table goes through it (app and `BoopDesign`; not widgets, not `Label(systemImage:)`). DEBUG `-pcIcons NO`
  turns the pictures off. New icon: add it to `prompts/icons.json`, generate, cut, copy the symbols into `PCIconSet.keys`.
- **Test-health round (2026-12-27, `mezo-zlo4j`): six behaviour fixes found by bug hunts, each pinned by a test that was red before the fix.**
  - **`Outbox.flush` waits for a running flush** (`BoopCore/Ritmus/Outbox.swift`). Before, a caller that met a running flush got
    `flushAgain = true` and returned at once, so `deliver()` could answer "not delivered" although the phone was online (the evening
    close and the check-in note briefly said offline; `EsteFlowTests` failed ~4 in 10 and crashed the test host on `sent[0]`). Now the
    newcomer asks for another pass and waits on a continuation until the drain loop ends. A flush asked from inside a drain (task-local
    mark) still returns at once; `ignoringBackoff` of the newcomer clears the backoff of the item on the wire; a cancelled waiter leaves
    alone. Consequence: deliver, "Újra" and a redo take as long as what is already being sent. Two callers must not wait and ask
    first: `CheckinFlow.addNote` delivers in the background when a flush is already running (`Outbox.isFlushing`; with nothing
    running it starts the flush itself and waits for the whole drain, as before), and `EtelRoom`'s `reload()` goes
    through `FoodOutbox.flushUnlessBusy()`, so the room never sits behind a photo analysis or a voice upload. A new caller that
    awaits `flush`/`deliver` on a path the user is looking at needs the same check. The re-entrancy mark is one task-local, not
    a stack: fine with the single shared outbox, a second outbox calling back into the first would need one.
  - **Yesterday's habit rows are bound to their day** (`BoopCore/Szokasok/HabitStore.swift`, `yesterdayDay`): rows read for another day
    are dropped (also the answer of a read that was in flight across midnight), and a tap after midnight only reloads the new
    yesterday and writes nothing.
  - **A restored workout keeps a skipped exercise skipped** (`BoopCore/Train/WorkoutSession.swift`): the server's skip marker row is no
    longer appended as a logged set with 0 reps.
  - **A queued workout write never lands on a later workout** (`BoopCore/Train/TrainClient.swift`, `workoutId(for:writtenOn:)`): after a
    relaunch the ref-to-id memo is empty, and the fallback no longer accepts a workout dated after the queued write (yesterday's finish
    cannot close today's workout). The write's day is `writeDay`: the later of its stamp (the brief's day, which can be empty or
    still yesterday's) and the day of `capturedAt`, so a write of today is never refused. Open gap: the refused old writes wait and
    end as "Újra" rows; delivering them needs the memo on disk.
  - **The bell re-reads the weigh-ins when one is logged elsewhere** (`Boop/Csengo/CsengoModel.swift`; `ritmus.weightTick` is part of
    `bellKey` in both shells).
  - **A heted recovers after a decision found no net** (`BoopCore/AHeted/AHetedStore.swift`): the offline branch clears `askedAt[week]`,
    so reopening with the net back reads again at once.
- **Timing tests wait on a gate, not on the clock (2026-12-27, `mezo-zlo4j`).** `StubTransport.Reply.gatedJson` + `StubGate`
  (`Tests/BoopCoreTests/StubTransport.swift`): `gate.reached()` returns once the request is parked, `gate.open()` releases it. Use it
  for every "while the call is in flight" assertion; never `Task.sleep`, a single `Task.yield()` or `.slowJson` as a timing device.
  `LearningPauseStore` takes `clock` and `sleep` from outside (defaults: the real ones) for the same reason. Still sleep-based and
  flaky under full-suite load: VoiceJournal, BlockBuilderBudget, PlanClient, `KapacitasStoreTests.visszaWhileSendingWaits`, and the
  dormant `ios/Rpg*` copies of the fixed tests.

## 10. Key files

2026-12-11 (Szakértők S1, `mezo-r36n9.362`): `ios/BoopKit/Sources/BoopCore/Szakertok/*` · `ios/Boop/Szakertok/{SzakertokExperts,SzakertokCards,SzakertokRow,SzakertokPage,SzakertokText,SzakertokPreview}.swift` · `ios/Boop/Ma/{MaSections,MaPage}.swift` · `ios/BoopKit/Sources/BoopCore/Ritmus/Outbox.swift` (`szakertokAnswer`).

2026-12-09 (Aznapi mozgás, `mezo-r36n9.326`): `ios/BoopKit/Sources/BoopCore/Train/{DayMovement,DayMovement+Session}.swift` · `ios/Boop/Edzes/WorkoutCeremonyDetails.swift` · `ios/Boop/Edzes/NapiMozgas/{NapiMozgasStore,NapiMozgasPage,NapiMozgasBlocks,NapiMozgasHeart,NapiMozgasFixtures}.swift` · `ios/Boop/EdzesFul/{EdzesFulModel,EdzesFulBuilder,EdzesFulView,EdzesFulLayers}.swift` · `ios/Boop/Edzes/EdzesRoom.swift`

2026-12-02 (Étel colour and pictures, `mezo-r36n9.229`): `ios/Boop/Etel/{EtelLook,EtelMarks,EtelArt}.swift` · `ios/Boop/Etel/EtelArt.xcassets` (21 drawings; generator `ios/tools/genfood.py`) · the restyled `ios/Boop/Etel/*` pages (`EtelMa`, `EtelReceptek`, `EtelKamra`, `EtelHet`, `EtelMenu`, `EtelList`, `EtelRoom`, `EtelFaces`, `PantryItemDetail`, `RecipeDetail`, `MealDetailPage`, …) · `ios/BoopKit/Sources/BoopDesign/Napkelte/RoomLook.swift` · `ios/BoopKit/Sources/BoopCore/Etel/FoodPhotoStore.swift` (+ `FoodClient`, `APIClient`, `Session`, `RootView` plumbing) · `ios/BoopTests/{EtelLook,EtelPicture,EtelReceptek}Tests.swift` · `ios/BoopKit/Tests/BoopCoreTests/FoodPhotoStoreTests.swift` · `ios/BoopKit/Tests/BoopDesignTests/RoomLookTests.swift`

2026-12-01 (logged meal's page, `mezo-r36n9.227`): `ios/Boop/Etel/{MealDetailPage,MealScoreLogic,ScoreBlocks,ScoreDimensionDetail,GlucoseViews}.swift` · `ios/BoopKit/Sources/BoopCore/Etel/GlucoseResponse.swift` · `ios/BoopTests/{MealDetailPage,MealScoreLogic,ScoreBlocks,GlucoseDrawer,DrawerBlurHost,MealOfflineBar}Tests.swift` · `ios/BoopKit/Tests/BoopCoreTests/GlucoseResponseTests.swift`

2026-11-28 (barless home, `mezo-r36n9.196`): `ios/Boop/Shell/{BoopDestination,ShellView}.swift` · `ios/Boop/Ritmus/RitmusRouter.swift` (`destination`/`go`/`takeDestination`) · `ios/Boop/Kezdolap/KezdolapView.swift` (`KezdolapRoute` `.nap`/`.room`/`.chat`) · `ios/Boop/Nap/NapRoom.swift` · `ios/Boop/Naplo/NapokTab.swift` · `ios/BoopKit/Sources/BoopDesign/Napkelte/FloatingPlus.swift` (`NKFloatingPlus`). **Removed:** `Naplo/NaploView`, `Shell/PlacePage`, BoopKit `Napkelte/SpineBar` (`NKSpineBar`), `ShellTab`, the panorama place switch — the older B2/B3 lists below still name them.


2026-11-25 (Emlékeztetők és ébresztők): `ios/BoopKit/Sources/BoopCore/Reminders/{Reminder,ReminderPlanner,ReminderStore,BoopReminderSettings}.swift` · `ios/BoopKit/Sources/BoopCore/Etel/SupplementTick.swift` · `ios/Boop/Emlekeztetok/{ReminderHub,ReminderScheduler,AlarmScheduling,ReminderIntents,ReminderActions,HeadlessContext,InstallExpiry,EmlekeztetokPage,ReminderEditSheet,ReminderRows,MaReminders,ReminderPresentation}.swift` · `ios/Boop/Edzes/{RestEndSignal,RestEndSheet}.swift` · 2026-11-27 (step 2): `ios/BoopLive/{WorkoutActivity,WidgetIntents}.swift` · `ios/BoopKit/Sources/BoopCore/Morning/WidgetSnapshotBuilder.swift` · `ios/BoopWidgets/{BoopWidgetsBundle,WorkoutLiveActivity}.swift` · `ios/Boop/Edzes/WorkoutActivityController.swift` · `ios/BoopKit/Sources/BoopShared/{WidgetSnapshot,SharedKeychain}.swift` · `ios/BoopWidgets/DayWidgets.swift` · `ios/Boop/Emlekeztetok/WidgetSnapshotWriter.swift`

2026-11-24: `ios/BoopKit/Sources/BoopCore/When/When.swift` · `ios/BoopKit/Sources/BoopDesign/Napkelte/When.swift` · `ios/Boop/Capture/WhenRow.swift` · `ios/Boop/Capture/QuickSheets.swift` · `ios/BoopKit/Sources/BoopCore/Ritmus/{NaploDays,NaploCatchUps,CheckInSlot}.swift` · `ios/Boop/Naplo/{NaploView,NaploCatchUp}.swift` · `ios/Boop/Ritmus/{CheckinFlow,CheckinView,EsteFlow,EsteView}.swift` · `ios/BoopKit/Sources/BoopCore/Etel/{MealDraft,FoodClient,FoodOutbox}.swift` · `ios/Boop/Etel/{Composer,EtelMa,EtelLogic,EtelHet,EtelRoom}.swift` · `ios/BoopKit/Sources/BoopCore/Train/{AsPlanned,TrainClient}.swift` · `ios/Boop/Edzes/WorkoutAsPlanned.swift` · `backend/…/feature/train/service/WorkoutService.java` (`completeAsPlanned`) · `backend/…/feature/nutrition/service/dayplan/{SlotKey,MealSlots}.java` ·

`ios/Boop/RootView.swift` · `ios/Boop/Auth/AuthFlow.swift` · `ios/Boop/Onboarding/OnboardingFlow.swift` ·
`ios/Boop/Shell/ShellView.swift` · `ios/BoopKit/Sources/BoopCore/Session.swift` ·
`ios/BoopKit/Sources/BoopCore/OnboardingModel.swift` · `ios/BoopKit/Sources/BoopDesign/Pages.swift` ·
`ios/scripts/install-on-phone.sh` · `ios/scripts/sync-openapi.sh` · S2: `ios/Boop/Connect/*` ·
`ios/BoopKit/Sources/BoopCore/Health/HealthSync.swift` · `…/Health/SleepNightBuilder.swift` ·
`…/Calendar/CalendarSnapshotBuilder.swift` · `backend/…/feature/wearable/service/WearableSleepService.java` ·
`backend/…/feature/wearable/controller/WearableController.java` ·
S3: `api/feature/boop/boop.yml` · `backend/…/feature/boop/service/{BoopDayAssembler,BoopScores,EnergyCurveModel,BoopVerdictWriter,RuleVerdicts,BoopPrompts,BoopBriefService,BoopBriefStore,SessionTimeService}.java` ·
`…/feature/boop/controller/BoopController.java` · `…/feature/boop/config/BoopProperties.java` · `backend/src/main/resources/db/changelog/1.1.0/script/202611101300_mezo-r36n9.7_boop_brief.sql` ·
`ios/BoopKit/Sources/BoopCore/Morning/{Brief,MorningClient,PathBuilder,Lens,BoopVoice}.swift` · `ios/Boop/Nap/{MaiView,MaiTiles,MaiPath,LensActionRow,ObservationStack,SessionMove,MaiMode,BedtimeReminder,DetailSheet,SleepSheet,PulseSheet,DaySheet,ANapomView,NapView}.swift` ·
`ios/Boop/Shell/ShellView.swift` · `ios/BoopKit/Sources/BoopDesign/Napkelte/Frames.swift` (`NKBackdropPanorama`) ·
B2: `ios/Boop/Shell/{ShellView,PlacePage,AccountSheet}.swift` · `ios/Boop/Capture/{CaptureSheet,QuickSheets}.swift` · `ios/Boop/{Naplo,BoopChat}/*` (`Terv/` deleted in B6 S1) ·
`ios/Boop/Nap/{MaPhases,MaDrill,ProposalDesk,RoomSwipeBack}.swift` · `ios/BoopKit/Sources/BoopCore/Morning/{DayPhase,DayPlan,Proposals}.swift` ·
`ios/BoopKit/Sources/BoopDesign/Napkelte/{SpineBar,Proposal,Drill}.swift` ·
B1: `ios/BoopKit/Sources/BoopCore/Health/{HealthKitReader,HealthReader,HealthSync,HealthBackground,SleepNightBuilder,WorkoutMapper}.swift` · `…/Push/PushRegistrar.swift` · `ios/Boop/App/{BoopAppDelegate,BackgroundSyncHost}.swift` · `ios/Boop.entitlements` · `ios/Boop-Paid.entitlements` · `backend/…/feature/wearable/service/{HealthSampleService,WearableDeletionService,WorkoutReconciler}.java` · `backend/…/feature/biometrics/sleep/service/SleepNightMerge.java` · `api/feature/device/device.yml` · `scripts/ops/boop-b1-merge-accounts*.sql`

*(Removed from the app on 2026-12-27 with the old look, `mezo-r36n9.421.76`; the server side stays.)* Éves terv (S3+S4, `mezo-r36n9.113`): `ios/BoopKit/Sources/BoopCore/Train/{YearPlanWire,YearPlanModel,NewBlockModel}.swift` · tests `YearPlanModelTests`, `NewBlockPrefillTests`

Blokképítő + heti átnézés: `ios/Boop/EdzesTerv/{BlockBuilderPage,DayEditSheets,WeekReviewDeck,PlanKit,PlanEnvironment,PlanPreview}.swift` · `ios/BoopKit/Sources/BoopCore/Train/{PlanTransport,PlanWire,PlanClient,BlockDraft,WeekReview,BlockBuilderModel}.swift` · `backend/…/feature/train/service/{TrainService#updateSettings,ExerciseStyler#restampRows}`

Gyakorlatonkénti SPE (`mezo-eiux9`): `ios/BoopKit/Sources/BoopCore/Train/{PlanWire,BlockDraft,TrainModels,TrainClient,WorkoutSession}.swift` · `ios/Boop/EdzesTerv/{TechniquePicker,BlockBuilderPage,PlanPreview}.swift` · `ios/Boop/Edzes/{WorkoutPlayer,PlayerTechnique}.swift` · tests `BlockDraftTests`, `BlockDraftEditTests`, `WorkoutTechniqueTests`, `TrainTechniqueWireTests`. The approved [specification](../superpowers/specs/2026-11-24-gyakorlat-spe-alkalmassag-design.md) and [plan](../superpowers/plans/2026-11-24-gyakorlat-spe-alkalmassag.md) preserve the static spike's screenshots; the spike entry point was removed once the live screen replaced it.

L0/b (az élő fal): `ios/BoopKit/Sources/BoopCore/Morning/{Wall,WallSources}.swift` · `ios/BoopKit/Sources/BoopDesign/Napkelte/Wall.swift` · `ios/Boop/Nap/{MaWall,MaPhases,MaiView}.swift`

2026-11-28 (Évad room, `mezo-r36n9.196` step 2): `ios/Boop/Evad/{EvadRoom,EvadMost,EvadHet,EvadHetPages,EvadTerv,EvadYearStrip,EvadKiserlet,EvadParts,EvadShared,EvadDaysPage}.swift` · `ios/Boop/Evad/Review/{WeeklyReviewFlow,WeeklyReviewPages,WeeklyReviewIllustration,WeeklyReviewReminder}.swift` · `ios/Boop/Etel/{EtelMenu,EtelList,EtelHet,EtelReceptek,RecipeDetail}.swift` · `ios/BoopKit/Sources/BoopCore/Evad/{EvadReview,EvadRoomLogic,EvadWall,EvadMenuStore}.swift` · tests `BoopCoreTests/{EvadReviewTests,EvadRoomLogicTests,EvadWallTests,EvadMenuTests}.swift`, `BoopTests/{EvadRoomTests,WeeklyReviewTests,EtelMenuTests}.swift`. **Removed:** the old Évad page, its overview/menu/list tab files and the recipes sub-page (the S1–S2 line below is historical).

B6 Évad S1–S2: `ios/Boop/Evad/{EvadSystemMap,EvadWhatIf,EvadRules,EvadNewSeason,EvadPreview}.swift` · `ios/BoopKit/Sources/BoopCore/Evad/{EvadClient,EvadStore,EvadWire,EvadLogic,EvadWall}.swift` · S2: `ios/Boop/Etel/{EtelHet,EtelRoom}.swift`, `ios/Boop/Nap/MaWall.swift` · backend [`season.md`](season.md)

L1+L2 Levél: `ios/Boop/Level/{LevelRoom,LevelMa,LevelSzabalyok,LevelFiokok,LevelDealCard,LevelModel,LevelPreview}.swift` · `ios/BoopKit/Sources/BoopCore/Level/{LevelWire,LevelClient,LevelStore,LevelLogic}.swift` · `ios/Boop/Nap/WallNotifier.swift` · backend [`mail.md`](mail.md)

L5 Pénz: `ios/Boop/Penz/{PenzRoom,PenzTabs,PenzSheets,PenzFaces,PenzPreview}.swift` · `ios/BoopKit/Sources/BoopCore/Penz/{PenzWire,PenzClient,PenzStore,PenzLogic,PenzOutbox}.swift` · `OutboxKind.penzExpense` in `Ritmus/{Outbox,RitmusPayloads,RitmusClient}.swift` · tests `BoopCoreTests/{PenzLogicTests,PenzClientTests}.swift`, `BoopTests/PenzRoomTests.swift`

Workout closing: `ios/Boop/Edzes/WorkoutClosing.swift` · tests `ios/BoopTests/WorkoutClosingTests.swift`
Workout ceremony: `ios/Boop/Edzes/{WorkoutCeremony,WorkoutCeremonyStage,WorkoutCeremonyCards,WorkoutCeremonyDetails,ClosingNoteSheet}.swift` · tests `ios/BoopTests/{WorkoutCeremonyTests,WorkoutCeremonyPageTests}.swift`
Ceremonial rules and kit (the meal parts are not used yet): `ios/BoopKit/Sources/BoopCore/{Train/WorkoutResult,Etel/MealResult}.swift` · `ios/BoopKit/Sources/BoopDesign/Napkelte/{CeremonyStars,CeremonyClock,CeremonyKit}.swift`

Kezdőlap + L0: `ios/Boop/Kezdolap/{KezdolapView,Area,KitGallery}.swift` · `ios/BoopKit/Sources/BoopDesign/Napkelte/{Area,AreaBlocks,OrbRing,Fog}.swift` · `ios/BoopKit/Sources/BoopDesign/Resources/Photos.xcassets/p-hegy.imageset`

B4: `ios/Boop/Etel/*` · `ios/BoopKit/Sources/BoopCore/Etel/{FoodClient,FoodModels,MealDraft,FoodOutbox,SensitivityRules}.swift` · `ios/BoopKit/Sources/BoopDesign/Napkelte/Etel.swift` · `api/feature/meal/{fuel-plan,meal-photo}.yml` · `api/feature/sensitivity/sensitivity.yml` · `api/feature/recipe/{recipe-import,recipe-image}.yml` · `backend/…/feature/{nutrition/service/dayplan,meal/service/dayplan,nutrition/service/SensitivityService.java,common/image}` · `…/db/changelog/1.1.0/script/20261113*_mezo-r36n9.14_*.sql`

B3: `ios/BoopKit/Sources/BoopCore/Ritmus/{Outbox,DayLedger,RitmusClient,RitmusPayloads,SnapshotBuilder,VoiceJournal,ChatStore,CheckInQuestions,CheckInSlot,GoalSuggestions,NaploDays}.swift` · `ios/Boop/Ritmus/{RitmusEnvironment,RitmusRouter,RitmusReminders,RitmusPreview,CheckinFlow,CheckinView,CheckinDone,EsteFlow,EsteView,ClosedDayCard,RefusedRow}.swift` · `ios/Boop/Nap/MaRitmus.swift` · `ios/Boop/Naplo/NaploView.swift` · `ios/Boop/BoopChat/BoopTabView.swift` · `ios/BoopKit/Sources/BoopDesign/Napkelte/Ritmus.swift` · `ios/BoopKit/Sources/BoopAPI/openapi-generator-config.yaml` · backend `feature/dayclose/**` · `feature/biometrics/checkin/service/{CheckInService,CheckInBiomarkerSource}.java` · `feature/wearable/service/WearableCheckInBiomarkerSource.java` · `feature/companion/service/BoopDayContext.java` · `feature/companion/controller/CompanionDayContextController.java` · `feature/companion/tools/DayTools.java` · `api/feature/dayclose/dayclose.yml` · migrations `202611121100…1130_mezo-r36n9.13_*.sql`.
- **Súly (`mezo-r36n9.158`):** `ios/Boop/Suly/{SulyRoom,SulyTabs,SulyFaces,SulyPreview}.swift`, `ios/BoopKit/Sources/BoopCore/Suly/{SulyLogic,SulyWire,SulyClient,SulyStore,SulyRows}.swift`, `ios/Boop/Kezdolap/Area.swift` (nine areas), `BoopDesign/Napkelte/Tokens.swift` (`Hue.suly`), `Glass.swift` (`body-cream`), `Frames.swift` (`NKCloseButton`, `NKSheetFrame(closable:)`); tests `BoopCoreTests/Suly*Tests.swift`, `BoopTests/{KezdolapRingTests,CaptureSheetTests,RitmusTickTests}.swift`.

2026-12-11 (Szakértők S2, `mezo-r36n9.362`): `ios/BoopKit/Sources/BoopCore/Szakertok/*` (tick / decide / measure) · `ios/Boop/Szakertok/{SzakertokCards,SzakertokRow,SzakertokPage,SzakertokPreview}.swift` (`SzDayDots`, `SzAskRow`).

2026-12-11 (Szakértők S3, `mezo-r36n9.362`): `ios/Boop/Szakertok/{SzakertokCards,SzakertokPage,SzakertokText,SzakertokPreview}.swift` (`predictionNew`, `predictionResult`, `szRecordLabel`) · `ios/BoopKit/Sources/BoopCore/Szakertok/SzakertokWire.swift` (`note`).

2026-12-11 (Szakértők redesign + ready card, `mezo-r36n9.362`): `ios/Boop/Szakertok/SzakertokPage.swift` rebuilt as one story — `VKHeroPanel` hero with `SzCouncilArc` (seven glossy orbs on an arc) and a summary line, then four full-bleed `VKSceneCarousel`s (Kísérlet · Jóslatok · Mérleg · Véleményeik rólad) whose scenes share the Ma card frame `SzSceneCard`/`SzSky` (extracted from `SzCardView`); opinions are `SzCardView` CONFIRM cards ordered by expert; calm `.boop` cards for empty sections. `SzCardView.waiting` draws the `ready` state (headline, ready values only, checked, no button). Wire: `SzCardData.ready`, `SzExperimentData.yesMean/noMean`, `SzPredictionData` + `SzakertokPageData.predictions`. Preview states `ready`, `rich`, `pageempty`; scroll ids `futo|joslat|merleg|velemeny`.
