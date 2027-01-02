# Boop — native iOS app

Boop is the native iPhone app that replaces the Mezo web app once complete (epic `mezo-r36n9`).
Spec: [`docs/superpowers/specs/2026-11-09-boop-ios-v1-design.md`](../docs/superpowers/specs/2026-11-09-boop-ios-v1-design.md) ·
Plan: [`docs/superpowers/plans/2026-11-09-boop-ios-v1.md`](../docs/superpowers/plans/2026-11-09-boop-ios-v1.md) ·
Look: **[`docs/IZLES.md`](../docs/IZLES.md)**, kit `BoopDesign/Vilagos/`. Older pages and the icon: Napkelte — [spec](../docs/superpowers/specs/2026-11-10-boop-napkelte-design.md), reference spike
[`docs/design_2.0/prototypes/boop-ios-spike/`](../docs/design_2.0/prototypes/boop-ios-spike/README.md) (`Aura*.swift`).

## Layout

- `Boop.xcodeproj` — app target `Boop` (bundle `io.mrkuhne.boop`) + unit tests `BoopTests`.
- `Boop/` — screens, one folder per area (file-system synchronized group: new files are picked up automatically).
- `BoopKit/` — local Swift package: `BoopAPI` (client generated from the backend contract),
  `BoopCore` (session, token, API wiring), `BoopDesign` (the Napkelte kit in `Napkelte/`, plus the remaining Lágy tokens and glyph assets),
  `BoopShared` (the widget snapshot and the shared-Keychain store, linked by the app and the widget extension).
- `BoopWidgets/` — widget extension `io.mrkuhne.boop.widgets`: the workout Live Activity and the Következő / Mai nap /
  Lock Screen widgets. `BoopLive/` — sources compiled into both the app and the extension (activity attributes, the
  widget and Live Activity intents; their `perform` runs in the app). The free team has **no App Group**, so app and
  widgets share data through the Keychain access group `$(AppIdentifierPrefix)io.mrkuhne.boop.shared`
  (`Boop.entitlements`, `BoopWidgets.entitlements`).
- `scripts/sync-openapi.sh` — copies `api/openapi.yml` into `BoopKit/Sources/BoopAPI/openapi.yaml`
  (rewriting the 3.1-style `exclusiveMinimum: N` the Swift generator rejects); `--check` fails when stale.

## Build and test

Xcode 27 is installed but `xcode-select` may point at the Command Line Tools, so export the path:

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
```

The only simulators are the ten shared ones, named „… (Atlas N)” (owner, 2027-01-02). Borrow one and use its id; the same
issue always gets the same device back (`.claude/skills/atlas/SKILL.md` §Your own simulator):

```bash
SIM=$(node scripts/sim-pool.mjs claim <issue-id> "<session title>")
```

```bash
cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination "id=$SIM" -skipPackagePluginValidation -derivedDataPath ../build/kit
```

```bash
cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination "id=$SIM" -skipPackagePluginValidation -derivedDataPath build/app
```

### Simulator review flags (DEBUG builds only)

Pass them after the bundle id: `xcrun simctl launch <sim> io.mrkuhne.boop -preview shell -previewEvening YES`.

The exercise SPE design spike (`mezo-eiux9`) opens without sign-in or server via
`-previewSPE YES`. Add `-previewSPEView hammer|hip|press|player|logged` to open the
three technique selectors or the Hip Thrust player before/after logging. Its
exercise rows and numbers are invented, and no workout is saved.

| Flag | What it does |
|---|---|
| `-previewNotify checkin\|este` | rings the real check-in / close reminder at the next whole minute (background the app; a tap opens the cover) |
| `-preview shell` / `-preview onboarding` | signs in a local preview user; the brief and Health endpoints answer from `PreviewTransport` |
| `-previewEdzesRestEnd YES` | the Edzés room opens on the „Pihenő vége” sheet (rest-end signal setting, mezo-r36n9.172); reach the room with `-previewDrill mozgas` (the Ma launch ignores it in some builds — tapping the Edzés orb works) |
| `-previewLiveActivity set\|rest\|stale\|technique\|debrief` | puts a sample workout card (invented numbers) on the Lock Screen / Dynamic Island; combine with `-preview shell`, then lock the simulator. Its buttons act on no workout, and in this run no real card is started or ended (mezo-r36n9.172) |
| `-previewWidgets home\|states\|live\|lock` | the Atlas · Porcelán widgets and workout card at their real sizes with invented content (`PWidgetGallery`, row 31, mezo-r36n9.421.77): the two Home Screen widgets, every state, the live card in each phase, the Lock Screen line and the island |
| `-previewLaunch splash\|offline` | the launch moment and the „Nem érem el a szervert" page in Porcelán (`PSplash`, `POffline`, Zárás Z3, `mezo-r36n9.421.76`); no sign-in needed |
| `-holdLoading YES` | keeps Ma, Kaja and Testadatok in their loading look (the skeletons, mezo-r36n9.405); combine with `-preview shell` |
| `-previewStale YES` | Étel shows its day as the last saved one, with the „Nincs net” note in the scene (mezo-r36n9.610) |
| `-previewEmpty YES` | Nap shows the empty states instead of the brief |
| `-previewVitals none\|calibrating\|off\|ring\|ringnew` | what Health hands over on Test and the score pages (default: all in range); `ring` = a month of a ring's nights without a resting pulse („Éjszakai pulzus”), `ringnew` = five such nights (`mezo-r36n9.529`). With `-ptab test` |
| `-previewHome nap\|napok\|chat\|evad\|alvas\|etel\|edzes\|energia\|suly\|forma\|penz\|level` | opens the home already moved on: the Nap room (`nap`, alias `nap-oldal`; `napok` = its Napok tab), Boop's chat, the Évad room, or an area room. No flag = the ring (the home has no bottom bar since 2026-11-28; `-previewTab` and `-previewSwitch` are removed) |
| `-previewPhase reggel\|napkozben\|este` | Ma's clock reads 08:10 / 13:40 / 21:10 today (the phase strip, plan card, MOST, close-out follow) |
| `-previewWhy YES` | opens the first proposal's *miért?* page |
| `-previewOrb alvas` | opens Ma on that orb (`forma`, `alvas`, `mozgas`, `fuel`, `pulzus`) |
| `-previewDrill alvas` | opens Ma with that orb's room (the domain drill-down) pushed (`forma`, `alvas`, `mozgas`, `fuel`, `pulzus`) |
| `-previewSheet sleep\|heart\|day`, `-previewDetent large` | opens that detail sheet (at the large detent) |
| `-previewKept YES`, `-previewScrub 15.5` | A napod sheet: conflict kept; magnifier held at 15:30 |
| `-previewCapacity szoros\|tulSok\|laza\|rendben\|nocal` | the brief carries a day-capacity block (B7): the verdict row in the plan card, the A napod blocks (`nocal` = no calendar); `-previewDayBottom YES` opens the A napod sheet scrolled to its end, `-previewCapacityPick YES` opens the first event's „Hogy hat rád?" sheet, `-previewCapacityLabelled YES` starts with two labels already stored on the preview server (the rows show „te: …" straight from the brief, as after a relaunch) |
| `-previewStep <step>` | onboarding opens on that step |
| `-previewEvening YES` | the clock reads 21:10 and the brief is an evening one: dusk sky, *Esti check-in* / *Esti levezetés* pills, evening paths |
| `-previewRecovery YES` | kímélő mód, day 2 of a cold: calm grey-blue sky, the banner, no session |
| `-previewScroll 850` | tab pages open scrolled to that offset |
| `-previewOpen capture\|account` | opens the "+" capture sheet (the nine quick-log doors + the meal chips) or the account sheet |
| `-reminders page\|edit\|edit-linked\|denied` | seeds six sample reminders (invented; nothing reaches AlarmKit or notifications) and opens the Emlékeztetők page (`mezo-r36n9.172`): `edit` also opens a new reminder's edit sheet filled as in the spike, `edit-linked` the supplement-linked reminder's sheet, `denied` shows the row states „Ébresztő helyett értesítés” / „Nem sikerült beállítani” / notifications off; `-previewOpen reminderNew` opens the blank edit sheet (the page's own "+"; the "+" sheet's door opens the page); the supplement list sheet with its „Emlékeztess” rows is `-previewHome etel -etelSheet supplements` |
| `-previewMaReminders YES` | same sample reminders; with `-previewHome nap` Ma shows its „Emlékeztetők” fold under the wall. Also writes the widget snapshot: add Boop's Következő / Mai nap from the Home Screen editor (long-press → edit → Add Widget → Boop) and tick on Mai nap. The Simulator's Lock Screen editor does not open — check the Lock Screen line on the phone |
| `-reminders page -pEmlHue neutral` / `-pEmlOpen atlas\|info\|new\|days` / `-pEmlState empty\|signedout` | the Porcelán Emlékeztetők screens (`mezo-r36n9.421.78`) on the same sample reminders: the lead card without its hue (the alternative the owner was shown), a sheet open (Atlas's nudges, the notes, a new reminder, one on chosen days), the empty page (preview store only) and the signed-out page. `-previewMaReminders YES` shows Ma's card |
| `-previewOpen water\|supplements\|sport\|weight\|sleep\|journal` | opens one quick-log sheet of the "+" (víz · kiegészítők · sport · súly · alvás · napló) |
| `-previewLearning YES` | the brief is "learning" (Forma unknown, 9/14 nights): the ring blanks Forma alone, the other orbs keep their numbers |
| `-previewHome suly -sulyTab Ma\|Test\|Napló` | the Súly area (`mezo-r36n9.158`) on invented figures from `Suly/SulyPreview.swift` (the Évad preview's season: 84,1 kg → 82, planned −0,4 kg a week, the ring says 84); `-sulyState full\|noseason\|empty\|offline\|error` (no active season · no weigh-ins and no trend · no net, cache primed five hours old · the server failing) |
| `-previewOpen checkin\|checkinDone` | opens the check-in (its first item / its payoff after every item is answered and saved), the clock reads 16:02 |
| `-previewOpen este\|esteDone` | opens the evening close (esteDone: already closed), the clock reads 21:32 and the day has its goal |
| `-previewOpen naploDay` | Napló opens yesterday's day (its sheet with the PÓTLÁS block, `mezo-r36n9.159`) |
| `-previewWhen tegnap` | the Súly / Alvás / Sport / Napló quick sheets and the Ital sheet open on yesterday (the Mikor row's Tegnap chip) |
| `-previewOpen checkin -previewCatchup YES` | the check-in as yesterday's missed dél catch-up (PÓTLÁS · TEGNAP · DÉL) |
| `-previewOpen drink` | the composer in drink mode (Ital · Mit ittál?, `mezo-r36n9.160`); `-previewHome etel -previewDrinks YES` puts two drinks on the preview day (the ITALOK group) |
| `-previewMealMoment ot\|ketto\|foto` | with `-preview shell`: opens the meal result sheet through the shared presenter 1.5 s after launch, on an invented meal (5 stars · 2 stars · 4 stars with „a fotó még a telefonon vár”); any real save in preview mode also opens it (the preview save scores 0.68) (`mezo-r36n9.240`) |
| `-previewOpen megvolt` | the Megvolt sheet for yesterday's preview template day (`mezo-r36n9.161`) |
| `-previewOpen chatAnswer\|chatAsk\|chatQueued` | the Boop tab: one answered question / one asked at launch whose answer takes 8 s / one question waiting for the net (use with `-previewOffline YES`) |
| `-preview shell -previewLayer chat -previewOpen chatLearnFail` | the memory notes under an answer; every tap on them fails, so the „nem sikerült” line shows (`mezo-r36n9.485.26`) |
| `-etelDay over\|empty\|error\|deletefail` | the Étel room's Ma tab (`mezo-r36n9.184`): a big lunch puts the day over budget („a kereten túl −120”) / nothing logged yet / the day and the plan fail (each card shows its own Újra) / the server refuses a meal delete (the meal comes back with a calm line); `-previewRecovery YES` also makes the Étel day a kímélő one („ma nincs keret”) |
| `-previewHome etel -etelDay photo -etelSheet meal` | a photographed, estimate-only meal on the Étel Ma tab, opened on its own page (`mezo-r36n9.227`); without `-etelSheet meal` the row alone; `-etelDay pair` puts that meal into the breakfast window too (two meals in one card) |
| `-mealCase low\|mid\|sweet\|nofibre\|zerocarb\|noitems\|noscore\|noenvelope\|nocoach\|missing\|english\|parts\|longtitle\|drink` | with `-etelDay photo -etelSheet meal` (`mezo-r36n9.227`): that meal as a low / middle (empty Boop tip list) / high band with known sugar and no Boop tips (the computed swaps), unknown fibre, a real 0 g of carbs, no items (no blood-sugar card), no score, a score without its details, a failed Boop load, two missing + two weight-0 dimensions, English stored labels, recipe parts with six items, a long title, or a drink without a photo |
| `-mealDim <dimension id>\|glucose` | with the same flags: opens that dimension's drawer, or the blood-sugar drawer, over the meal page |
| `-previewOffline YES` | no network: captures stay pending on the phone (waiting glyph), the mic keeps a recording for later upload |
| `-previewColdTap checkin\|este` | simulates a notification tap from a cold launch: the cover is asked for before any view exists |
| `-previewRefuse YES` | the server refuses the daily loop's writes (check-in, goal, close, journal line) with 400: the quiet "nem sikerült elküldeni · Újra" rows |
| `-previewHome etel -etelTab Receptek\|Kamra` | opens the Étel room on that tab (`-etelSheet compose-recipe\|compose-pantry` opens the meal composer's recipe / shelf picker with its search and filter; `-etelSheet cooked\|cooked-filled\|cooked-review\|kamra-estimated` then opens „Ezt főztem" empty / with text and three photos / read into the review, or an estimated Kamra food; add `-etelReview other\|added\|facts` to the review to open the „Másik" list / quick-add the first missing row / open its facts) |
| `-receptState slow\|error\|writing\|failed` | a recipe page's evaluation: still loading, unavailable, its explanation still being written (after `RecipeProsePoll.maxWait` the late line and „Megnézem újra”), given up by the server; use `defaults write io.mrkuhne.boop receptState …` instead of the launch argument to switch it while the app runs |
| `-previewHome edzes -previewEdzesSwap YES` | starts today's preview workout and opens the player on the swap sheet of the first exercise (`-previewEdzesSwapAt N`: the N-th, from 0 — 3 is the curl that asks which kit is missing); the preview answers suggestions, the gym profile and „nem esik jól" statefully |
| `-previewEdzesSwapFail YES` | the preview's suggestions answer 503: the swap sheet's fallback line over the plain list |
| `-previewHome edzes -previewEdzesPlayer YES` | starts today's preview workout and opens the player on its lifting screen (the scales, the plan line — no warm-up sets since mezo-r36n9.170); `-previewEdzesSheet note\|menu\|swapBlock` opens that sheet of the first exercise (mezo-r36n9.147) |
| `-previewHome edzes -previewEdzesPlayer YES -previewEdzesTechnique YES -previewEdzesAt 4 -previewEdzesSkipped deload\|gentle\|sport` | the player opens on the N-th exercise (`-previewEdzesAt`, from 0); `-previewEdzesSkipped` makes today leave the technique / challenge out as on that day and the head shows the dim „Ma kimarad” line (mezo-r36n9.195) |
| `-previewHome edzes -previewEdzesCeremony estimate\|watch\|none` | starts today's preview workout and opens the closing ceremony with its kcal line: the server's estimate, the watch's figure, or none (mezo-r36n9.170); nothing is sent |
| `-previewHome edzes -previewEdzesBriefing YES` | opens today's briefing (Eligazítás) straight away (mezo-r36n9.197.5) |
| `-previewTechnique none\|youtube\|instagram\|edit\|badlink\|share\|removed\|rest\|over\|loading\|catalogfail\|offline\|slow\|gone\|embedoff\|error\|savefail\|forbidden\|notfound\|readonly\|unlinked` | opens the Technika sheet alone in that state with an invented exercise and a **stub** player that loads nothing; add `-previewTechniqueLive YES` for the real web player (manual playback check). DEBUG only (mezo-r36n9.234) |
| `-preview shell -previewHome edzes -previewEdzesPlayer YES -previewTechniqueVideo yt\|ig` | the first exercise of the preview day starts with an invented video link, so card B shows the photo button and the sheet can be walked (mezo-r36n9.234) |
| `-previewHome edzes -previewEdzesPlayer YES -previewEdzesStep rest\|debrief` | the player on the rest after one set, or on the three questions after the first exercise's last set (logged on the phone only); `-previewEdzesSheet` also takes `edit\|records\|technique\|pick` (mezo-r36n9.197.5) |
| `-previewFrameDump <name>` | DEBUG: every `frameProbe`-marked control of the workout screens writes its window frame to `Documents/frames-<name>.json` in the app container — diff a before and an after run to prove no control moved (mezo-r36n9.197.5) |
| `-previewHome penz -penzTab Ma\|Pénzem\|Költés\|Gyakorlás` | the Pénz area (L5) on invented figures; `-penzState review\|calm\|close\|empty\|offline\|error`, `-penzSheet capture\|review\|edit\|close\|budgets\|goal\|invest\|month`, `-penzPending 1890` (a typed cash row; with `-previewOffline YES` it waits), `-previewOpen penzCapture` (the "+" Kiadás sheet); L6: `-penzPortfolio full\|empty\|stale\|unpriced\|error`, `-penzDigest ready\|pending\|quiet\|unhealthy\|failed\|limited\|error` (`pending` turns `ready` after the refresh ask; `limited` answers it 429), `-penzPage news1\|news2\|news3\|sleeve\|sleeve-short\|sleeve-mid`, `-penzSheet record\|event\|allocation`; L7: `-penzPractice full\|quiet\|empty\|error`, `-penzProposals open\|accepted\|none`, `-penzSheet newTrade\|tags\|cap\|live\|trade\|trade-plan\|trade-closed\|why`, `-penzPage journal\|strategy\|catalog\|proposal\|proposal-accepted`; weekly review (`mezo-r36n9.120`): `-penzWeekly ready\|pending\|quiet\|failed\|error`, `-penzPage weekly\|weekly-short\|weekly-mid` |
| `-previewHome evad -evadState full\|maintain\|empty\|offline\|error` | the Évad room (B6 S1, rebuilt 2026-11-28) on invented figures from `Evad/EvadPreview.swift`: a cut season in week 7 / a maintain season inside its band / no season yet (empty state → Új évad) / no net (cache primed five hours old) / the server failing; `-previewOffline YES` = `offline`. `-evadTab Most\|Hét\|Terv\|Kísérlet` (the Évad room's four tabs since 2026-11-28; the old Évad / Menü / Lista / Hatás tabs are gone), `-evadOpen modositas\|szabalyok\|uj\|kiserlet\|ujkiserlet` (opens the sub-page; `kiserlet` = the newest finished experiment, `-evadExperiment <id>` picks another; S4's Hatás tab: `-evadExp empty\|noProposal`, default a proposal, a running experiment and three finished ones from `Evad/EvadExperimentPreview.swift`), `-evadLit 0…3` (lights a pillar of Mi mire hat), `-evadSessions 5` / `-evadPace 0.6` (pre-set Módosítás), `-evadStale YES` (the first accept answers 409 SEASON_PREVIEW_STALE), `-evadAutoAccept YES` (taps Elfogadom once the first changed preview is in), `-evadBottom YES` (sub-pages open scrolled to their actions) |
| `-previewOpen review` / `-reviewPage 1\|2\|3\|4\|5` | opens the guided Sunday weekly review („Heti átnézés”, `mezo-r36n9.196`) outside its Sunday 18:00 – Monday 23:59 window, on invented figures; `-reviewPage N` alone also opens it, on page N |
| `-previewHome etel -etelTab Hét -etelMenuOnly YES` | `-etelTab Hét` opens the Étel room on the Hét tab, which now carries the weekly menu + shopping list cards (moved from Évad, 2026-11-28); `-etelMenuOnly YES` opens Receptek with the „Menübe jöhet · N” filter on (also valid with `-etelTab Receptek`) |
| `-previewHome evad -capacitySeason none\|oneweek` | the Évad overview's *Teher és pihenés* block (B7 K2): `none` = no active season (both capacity blocks left out), `oneweek` = the season's first week, only week 1 lived (its recovery is a short tick) |
| `-previewHome evad -evadQuiet YES` | the Évad page (B6 S2) with no Hogy megy, no insights and no Alvás → Étel number yet (data still short — the S1 look); without it the overview carries last week's counts (one excused day) and three insights |
| `-pcSex M\|F`, `-pcIcons NO`, `-pcStill YES`, `-pcSlide YES` | the onboarding's answer to „Férfi vagy nő?” (the pictures show Atlas for everyone) · the drawn symbols instead of the clay icons · animations frozen for stills · the day and tab tour that logs drawn frames |
| `-pcWide NO` | the Porcelán look with the full-width card rule off (`PCWide.swift`, `mezo-r36n9.421.70`): every card back inside the page's margin, for a before / after still |
| `-pcHapticLog YES` | writes every haptic the app asks for to the log (`haptic: tap`), because the simulator has no motor; read it with `xcrun simctl spawn <sim> log show --last 60s --predicate 'eventMessage BEGINSWITH "haptic:"'` (`mezo-r36n9.590`) |
| `-pcRelief 1` | the Porcelán look with the first, stronger relief of cards and icon seats (`PCRelief.swift`, `mezo-r36n9.421.73`); any value up to 1, the shipped one is 0.5 |
| `-previewRoom etel -previewEtelSub score\|quality\|glucose\|factors\|goals\|calendar\|ready` | the Porcelán Étel page with that sub-page open; `calendar` the day picker with the scored days marked, `ready` the drawer of a finished background meal analysis (sample meal; `mezo-r36n9.421.5`). `-pcScrollY 1` opens the page scrolled to the hour grid |
| `-evadEndSoon YES` | the season is in its last week: with `-previewHome nap` the Ma wall shows the Évad season-end card (the learned-expenditure „Átnézem" card shows unless `-evadQuiet YES`; „Átnézem" opens Évad → Módosítás) |

Adding an API operation: add its `operationId` to `BoopKit/Sources/BoopAPI/openapi-generator-config.yaml`
and run `scripts/sync-openapi.sh` whenever `api/openapi.yml` changes.

## App icon

The icon is generated, not hand-drawn: the woven ring, five bands in the area colours of Atlas · Porcelán. Regenerate it
after any change to those colours (`PCTokens.swift`) or to the mark:

```bash
swift ios/tools/genatlasicon.swift ios/Boop/Assets.xcassets/AppIcon.appiconset
```

It writes `icon.png`, `icon-dark.png` and `icon-tinted.png` (1024 px, no alpha). The same drawing is Atlas's mark inside
the app (`PCAtlasMark` in `BoopDesign/Porcelan/PCSurfaces.swift`); BoopDesign is iOS-only, so the script carries a copy:
change the two together. Owner decision: `14-decisions.md` #313; the turned-down directions are in
`docs/superpowers/research/atlas-ikon/`. The Napkelte icon and its script are in git history (#8).
watchOS has no icon yet (B5).

## Signing

- Today: the owner's **free Personal Team** (7-day profiles). **Never commit a team id**; pass it at build time (or `~/.config/boop/team`).
- `Boop.entitlements` = HealthKit + HealthKit background delivery (the free team accepts both; the background wake code is present but **unverified on a device**). Push is not in it — the free team refuses the Push Notifications capability.
- `Boop-Paid.entitlements` = the same plus `aps-environment`. When the paid team is active, `touch ~/.config/boop/paid` and `install-on-phone.sh` builds with it (`CODE_SIGN_ENTITLEMENTS=Boop-Paid.entitlements`). Follow-up: `mezo-r36n9.19`.

## Telepítés a telefonra (legalább hetente)

1. Dugd be az iPhone-t kábellel a Macbe, és oldd fel a képernyőt.
2. Futtasd: `ios/scripts/install-on-phone.sh`
3. Csak az első alkalommal: a telefonon *Beállítások › Általános › VPN és eszközkezelés* → a fejlesztői
   profilnál *Megbízom*.
4. Kész. A szkript kiírja, meddig él az app engedélye (a valódi dátumot, az appba épített engedélyből olvasva).

Az ingyenes fejlesztői fiók engedélye a **létrehozásától** számít 7 napig, és az Xcode addig a régit használja, amíg az
le nem jár, ezért a napi telepítés korábban nem tolta ki a lejáratot (`mezo-r36n9.502`). A szkript most félreteszi a saját
(Boop + widget) gyorsítótárazott engedélyeit, ha 20 óránál régebbiek, így az Xcode újat kér, friss 7 nappal; ha nem kap
újat (nincs net), visszateszi a régit. Amíg a lejárat előtt jön új telepítés, a telefonon nem kell újra megbízni a
fejlesztőben; ha egyszer mégis lejárt, a 3. lépés kell megint. Kapcsolók: `BOOP_RENEW=1` mindig újat kér, `BOOP_RENEW=0`
soha, `BOOP_RENEW_AFTER_HOURS` az óraküszöb.
