# Atlas — új indulás (onboarding redesign) · design

> Issue `mezo-r36n9.421.18` · map row **30 — Belépés és indulás** · look: Atlas · Porcelán, neutral (#274), behind the
> „Új kinézet" switch (#264) · research: [`atlas-onboarding/01-felfedezo.md`](../research/atlas-onboarding/01-felfedezo.md)
> · status: **OK ① given** (owner, 2026-12-19: „Jóváhagyom"). The look and the plan are OK ②.

## 0. Tulajdonosi összefoglaló

**Mit építünk.** Az új kinézetben a belépés és az első indulás nem a mai három egymás utáni folyamat lesz, hanem egy
rövid, vezetett út: kb. 18 rövid oldal, 3–4 perc, egy haladásjelzővel, mindenhonnan visszalépéssel, megszakítás után
folytatva. A végére az új ember három dolgot kap, ami ma hiányzik:

1. **Ígéret** az első képernyőn: mi az Atlas, és mit ad.
2. **Első érték öt percen belül:** egy rá szabott alapterv (napi kalóriakeret, alvásigény, cél), és két-három igaz
   összefüggés a saját 60 napjából, ábrával.
3. **Vezetés az első napon:** a Ma oldalon három első lépés és a tanulás kijelzője.

**A menet:** üdvözlő → fiók → Rólad (nem, születési dátum, magasság, súly; a súly kihagyható) → egy kutatási tény
ábrával → A célod (cél, tempó, életmód, kelés vagy fekvés) → elkészült az alapterved → Egészség a haszonnal →
behúzás → „Ezt már látom rólad" → naptár → Atlas bemutatkozik és értesítést kér → a teljes Rutin felajánlva (most
vagy később) → Ma oldal.

**Amit eldöntöttél** (2026-12-19): B irány a közbeszúrt tájékoztató oldalakkal · „Alapterv most, Rutin később" ·
„Kapcsoló mögött" · „Számolt, azonnal" · a menet: „Jó, írd meg".

**Ami nem változik:** kikapcsolt kapcsolóval a mai belépés és indulás pontosan úgy marad, ahogy van. A szerveren
semmi nem változik, éles adatot nem írunk át. A Rutin-felépítő és a Testadatok oldal a sajátja marad, csak a
számításaikat használjuk.

**Két szállítás:** ① az indulás az üdvözlőtől a Rutin felajánlásáig; ② az első nap a Ma oldalon. Mindkettő önállóan
működik.

**Külön, későbbre:** kényelmes belépés (elfelejtett jelszó, Face ID, jelszó nélküli belépés), fióktörlés, Atlas
saját szavával írt felismerés, „első hét" program. Ezekről külön jegy készül.

**Képek:** a legtöbb oldalhoz megvan a jelenet. Új képről az első szimulátoros változat után döntünk, a tervben
pontos összeggel; addig fizetős kép nem készül (a 10 dolláros keretből 9,39 elment).

## 1. Intent and why

Owner, 2026-12-19: „az legyen az onboarding átalakítása … ott kezdjük azzal, hogy küldj egy részletes felfedezőt hogy
a profi appok hogy csinálnak onboardingot, mert a miénk hiányos szerintem". After the report: „tetszik a B irány.
nekem az tűnt még fel, hogy a profik sokszor csinálnak olyat, hogy két interaktív oldal közé beszúrnak egy olyat ami
csak grafikai és informatív".

What a new person should feel after five minutes (owner, verbatim): „izgatottak legyenek abban, hogy most egy
revolutionary AI fog majd segíteni nekik összehangoltan elérni a céljaikat súly, kaja, alvás, mozgás … kapjanak egy
wow fakrtort, hogy ezek mennyire összefüggenek és mlyen jó hatással van az életre ha minden egyben van kezelve … attól
még hogy ez egy összetett app nagyon smooth és könnyű a használata".

Who: invited acquaintances who have never seen the app (my assumption, stated to him, not corrected).

## 2. Goals, non-goals, anti-goals

**Goals**
- G1 A promise before any form. G2 A personal base plan within about three minutes. G3 A true cross-area insight from
  the person's own 60 days right after the Health import. G4 Trust: Atlas says what it sees, what it remembers, and
  that nothing changes without a tap. G5 Ease shown, not told: one question per page, large drawn controls, one
  progress indicator, back everywhere, resumable. G6 A first day that is not empty.

**Non-goals** (each becomes its own issue, not built here)
- Password reset, Face ID, passkeys, Sign in with Apple; account deletion; an Atlas-written (generated) insight; a
  day 2–7 programme; rebuilding the Rutin wizard (row 28) or the Testadatok page (row 25); fixing the Rutin wizard's
  hard-coded sample values (`mezo-r36n9.510`); the old-look onboarding.

**Anti-goals** (would make it a failure even if it works)
- An invented statistic („X felhasználó…") or a number that is not the person's own or a cited study.
- A fake wait („építem a terved" with no work behind it). Real work (the import) may show progress.
- A permission wall: two system dialogs in a row with no reason between them; a pre-alert button named „Engedélyezem".
- Atlas claiming to know the person before it does. A screen that disappears on a timer.
- Any change with the switch off. Any production data change. A forked copy of the plan or sync logic.

## 3. Owner decisions (all typed in this session, 2026-12-19)

| # | Decision | Verbatim |
|---|---|---|
| D1 | Direction B: short onboarding, fast first value, with informative interstitial pages | „tetszik a B irány" |
| D2 | A base plan inside onboarding; the full Rutin offered at the end and from the Ma card, not mandatory | „Alapterv most, Rutin később" |
| D3 | Behind the „Új kinézet" switch; default with the new look at Zárás; replayable from Settings with sample data | „Kapcsoló mögött" |
| D4 | First insights computed on the phone, shown at once, in Atlas's surface | „Számolt, azonnal" |
| D5 | The 18-page flow below | „Jó, írd meg" |

Standing: Porcelán is final (#263), behind the switch (#264), areas with no main page are neutral (#274), one voice
called Atlas (#234), never „Boop"/„Mezo"/emoji in a visible string, back in every multi-step flow (#226), little text
and more drawing (`docs/IZLES.md`).

## 4. Prior art

Full report with sources: `docs/superpowers/research/atlas-onboarding/01-felfedezo.md` (what was re-read at the
source: its §7). What this design takes from it:

| Pattern | Evidence | Where it lands here |
|---|---|---|
| Value before the ask | Duolingo: moving sign-up back ≈ +20 % DAU (First Round interview) | Promise page before the account form (the account itself cannot move: data lives on the server, invite-only) |
| Few questions, each with a visible result | Headspace/Irrational Labs: quiz doubled course starts (31 → 63 %) | Every question carries a half-line why; the answers end in the base plan reveal |
| A plan made from the answers, editable | Cal AI teardown; Mobbin's „five things that make long flows feel short" (progress bar, personal questions, a mirror, a taste, a plan) | Page 12, built by the existing plan engine, every value editable |
| Permissions one at a time, primed, in context | Apple HIG Privacy + HealthKit + notification docs; NN/g (+12 % with a reason, +81 % good vs poor reason) | Pages 13, 16, 17: one priming page each, single „Tovább" button |
| Honest calibration | WHOOP, Oura, MacroFactor state days to weeks | „Ezt már látom rólad" has an honest low-data state; the Ma page shows „n / 14 éjszaka" |
| The AI says what it reads and remembers | Oura Advisor help page | Page 17 |
| Informative interstitials | Noom, Cal AI, Flo teardowns; today's Rutin wizard already has three | Page 7 (a cited study), page 12 (the plan), page 15 (own data) |
| No timed screens, motion optional | Apple HIG Motion / Accessibility | Every page has a button; Reduce Motion cross-fades |

The research fact of page 7 (checked at the abstract and the university's release, 2026-12-19): a meta-analysis of 11
controlled studies with 172 people found that after short sleep people ate about 385 kcal more the next day, while
they did not burn more ([Al Khatib et al., Eur J Clin Nutr 2017](https://www.nature.com/articles/ejcn2016201)). The
page says „rövid, laboratóriumi vizsgálatokban" and names the source.

## 5. Codebase terrain

From the code at main `d0aa4fa75` (raw reports with path:line anchors:
`docs/superpowers/research/atlas-onboarding/_recon/mai-atlas-kodbol.md` and `_recon/epitesi-terep.md`; re-check an
anchor before relying on it).

**Where the flow is chosen.** `ios/Boop/RootView.swift` switches on `Session.State` (`loading · signedOut · offline ·
needsOnboarding(me) · ready(me)`): `.signedOut → AuthFlow()`, `.needsOnboarding → OnboardingFlow(me:)`. No look check
exists there today; the root already holds `@AppStorage(PCLook.key) newLook`. The two cases become
`newLook ? P… : old`. **RootView.swift is a shared file**: the diff stays at those two cases, agreed with the chat
sessions before the edit. The stores the flow needs (`HealthLink`, `TestadatokStore`, `RutinHub`, `SulyStore`) are
already in the environment for both states. `pcFigureSex` is nil until the profile is saved: the new flow overrides it
with the just-picked sex, as `OnboardingFlow` does.

**Today's models, reused.**
- `Session` (`BoopCore`): `signIn`, `register`, `markOnboarded()` (re-reads `/me`), `loginExpired`; errors and their
  Hungarian texts in `APIErrorText.swift`; local form rules in `Auth/AuthForm.swift` (reused as is).
- `OnboardingModel` (`BoopCore`): profile → weight → `completeOnboarding`. Today `finish()` runs right after the
  weight. It gets an **additive** option (default = today, old tests untouched): with it, saving the weight does not
  complete, the weight can be skipped, and `complete()` is called by the new flow at its end.
- `HealthLink` (`Connect/`): `requestPermissions()` asks Health then the calendar and sets `connected`. It gets two
  additive methods (Health alone, calendar alone); the old method stays for the old step.
- `HealthSync` (`BoopCore/Health`): phase, progress, `pending` and `Summary` counts drive page 14 as they drive
  today's import step. It **keeps no nights or days**: the insight builder's input is read again from the
  `HealthReader` protocol (`sleepSamples` → the public pure `buildNights`, `dayTotals`, `workoutChanges`) for the same
  60 days, after the import finishes. `VitalsStore` already reads this way for the scores.
- The plan: `TestadatokStore` (`BoopCore`) is the public driver: `saveProfile(TDProfileEdit)` (lifestyle),
  `tempoPreviews(trajectory:targetKg:)` (the proposal per tempo), `applyGoal` with the pure `tdGoalDraft(...)` (goal,
  tempo, sleep anchor). `TDWizard` itself keeps private state and is not reused as a view. **The proposal is computed
  by the server** (`POST /api/seasons/draft/preview`) and **needs a weight**: `SeasonPreviewService.goalFields` throws
  when there is no weigh-in and no goal. Hence §8's rule for a skipped weight.
- The Rutin: `RutinHub.startLaunch()` + `RutinWizardCover(launch:hub:)` as the Ma page opens it. „Később" needs no
  code: with no draft the Ma card says „Építsük fel a Rutinod".
- Notifications: `SystemReminderCenter().request()`; once allowed, the existing refreshes schedule today's defaults.
- The Ma page: sections come from the pure `maSections(...)` (shared by both looks, pinned by `MaSectionsTests`: new
  inputs must default so old expectations hold); the empty card from `NapEmptyState` (`.learning(nights:)`,
  `nightsNeeded = 14` already exist); first-steps signals: check-ins and the evening close from the day ledger
  (`RitmusEnvironment`), today's meals need their own light read (the meal store is local to the food page).

**The Porcelán kit** (`BoopKit/Sources/BoopDesign/Porcelan/`; existing files belong to the chat sessions this round,
so new parts go into **new** kit files): `PCChoiceTiles`, `PCScale` (ruler), `PCWell`, `PCTile`, `PCShelfRow`,
`PCPrimaryButton`, `PCSecondaryButton`, `PCRoundButton`, `PCAtlasNote` / `PCAtlasMark` (the pearl), `PCDial`, `PCBar`,
`PCSpark`, `PCDots`, `PCCarousel`, `PCHeadFigure` / `PCFigure`, `PCSymbol`, `PCGround`. Neutral is a convention, not a
skin: inject no area skin, use `PCHue.action` / `.neutral`. **Missing, to be built:** a full-screen step page with
progress and back (`PCSheetPage` forces a close button and is for sheets), a text field with a problem line, a birth
date control (`PCWhenPicker` is for „which day to log"), a page that composes a chart as its hero.

**Sample data.** `PreviewTransport`, `PreviewVitalsReader` and `Session.debugPreview` are `#if DEBUG`, and the phone
build is Release. The replay therefore cannot use them: §12.

**Project file.** New Swift files need no project edit (file-system synchronized groups). The system dialogs' purpose
strings are build settings in the shared project file and also show with the switch off: not part of this work.

**Tests that pin today's behaviour:** `OnboardingModelTests`, `SessionTests`, `APIErrorTextTests`, `AuthFormTests`
(copy never says „Mezo"), `ConnectCopyTests`, `HealthSyncTests`, `NapEmptyStateTests`, `MaSectionsTests`,
`PorcelanSwitchTests`. Stills: `-porcelan YES`, `-pcSex`, `-pcStill YES`, `-preview onboarding`, `-previewStep …`.

## 6. The flow

One full-screen flow, hosted outside the tab shell, in the neutral skin. A page = one idea. Frame of every step page:
a thin chapter progress bar on top (four chapters: Rólad = pages 3–7 · A célod = 8–12 · Az adataid = 13–16 · Atlas = 17–18; the bar fills by page inside a chapter; pages 1–2 have no bar), a round back button, one
scene on the right of the head that melts into the ground (hidden at accessibility sizes and while typing), the
question big on the left with a half-line why under it, the control in the middle, one primary action at the bottom.
Texts follow `kanon.md` §5; the Hungarian copy below is the draft the look round shows, wording may be tightened there.

| # | Page | What it shows / asks (draft copy) | Scene (existing) |
|---|---|---|---|
| 1 | **Üdvözlő** | „ATLAS" wordmark · „Az alvásod, az evésed, a mozgásod és a súlyod egy helyen, egy társsal, aki egyben látja." · four small clay icons joined by one line (bed, cutlery, shoe, scale) · „Meghívóm van" (primary) · „Már van fiókom" | `udvozles-p` (the pair) |
| 2a | **Regisztráció** | „Kezdjük el" · Meghívókód · A neved · E-mail cím · Jelszó (legalább 8 karakter) · „Regisztrálok" · „Már van fiókom" | `udvozles-p` |
| 2b | **Belépés** | „Jó újra látni" · E-mail cím · Jelszó · „Belépek" · „Meghívóm van" · the „Lejárt a belépésed…" note when it applies. A device that has signed in before opens here, not on page 1 | `udvozles-p` |
| 3 | **Nem** | „Szia, ‹név›" · „Férfi vagy nő?" · why: „Ebből számolom az alapigényed." · two raised tiles; the scene switches to the chosen figure at once | `udvozles-p` → `profil` |
| 4 | **Születési dátum** | „Mikor születtél?" · why: „A korod is számít a számításban." | `profil` |
| 5 | **Magasság** | „Milyen magas vagy?" · drawn ruler, value pressed in, „centi" | `meres` |
| 6 | **Súly** | „Mennyi vagy ma?" · why: „Ébredés után a legpontosabb." · ruler, tenths with haptics · „Rögzítem" · quiet „Most nincs mérlegem" (skips; §8 says what the plan shows then) | `merleg` |
| 7 | **Közbeszúrt: miért együtt** | Drawn bar pair: a rested day and a short-sleep day, the second 385 kcal higher · „Kevés alvás után az emberek átlagosan napi 385 kalóriával többet ettek." · small: „11 rövid, laboratóriumi vizsgálat összesítése · Al Khatib és társai, 2017" · Atlas note: „Ezért nézem egyben az alvásod, az evésed és a mozgásod." · „Tovább" | none (the chart is the hero) |
| 8 | **Cél** | „Merre tartasz?" · Fogyás · Tartás · Izomépítés (raised tiles, the labels of today's setup) | `cel` |
| 9 | **Tempó** | „Milyen tempóban?" · the existing tempo choices; skipped for Tartás, as today | `cel` |
| 10 | **Életmód** | „Milyen egy napod?" · Ülő · Vegyes · Fizikai | `eletmod` |
| 11 | **Alvás** | „Mikor kelsz?" / „Mikor fekszel le?" (one anchor, switchable, as today) · why: „Az alvásigényt én számolom, az időpontot te adod." | `ebredes` / `alvas` |
| 12 | **Az alapterved** | „Elkészült az alapterved" · three wells: napi keret (edzésnapon / pihenőnapon), alvásigény, cél és tempó · each row opens its question again (edit one, keep the rest) · „Így jó" saves · without a weight: §8 | `tervez` |
| 13 | **Egészség** | „Kössük össze az Egészséget" · three shelf rows with clay icons: alvás · mozgás és pulzus · súly · Atlas note: „Amikor az iPhone megkérdezi, mennyi adatot adjon, a teljeset válaszd: így látom mind a 60 napot." · „Tovább" (opens Apple's sheet) · quiet „Most kihagyom" | `osszekotes` |
| 14 | **Behúzás** | „Behúzom az elmúlt 60 napot" · drawn dial with percent · live counts „‹n› éjszaka · ‹n› nap · ‹n› edzés" · states: running, done, no data (with the path in the Health app), failed (retry, „Most kihagyom") | `kave` |
| 15 | **Ezt már látom rólad** | A swipeable row of two or three insight cards (page dots under it), each: one sentence + one drawn chart (§7) · low data: „Még kevés az adat: ‹n› éjszakát látok, 14 kell az első összefüggéshez." · „Tovább" | none (charts) |
| 16 | **Naptár** | „A naptárad is számít" · „Ebből látom, mennyi időd marad edzésre és evésre." · „Tovább" (opens the system dialog) · denied later: the existing hint with the Settings path, saying Atlas | `naptar` |
| 17 | **Atlas bemutatkozik** | The pearl, large · „Szia, Atlas vagyok." · three shelf rows: „Ezt látom: amit rögzítesz, az Egészség adatait és a naptárad." · „Erre emlékszem: amit elmondasz magadról. Bármikor megnézheted és törölheted." · „Semmit nem változtatok a koppintásod nélkül." · small: „Nem orvosi eszköz." · Atlas note: „Holnap reggel jelentkezem az első üzenetemmel." · „Tovább" opens the notification dialog | `beszelget` |
| 18 | **A Rutin** | „Építsük fel a teljes terved?" · „Edzés, étkezés és alvás egy tervben. Kb. 10 perc." · „Most felépítem" (opens the existing Rutin wizard; on leaving or finishing it the flow ends) · „Később" (ends the flow; the Ma card keeps offering it) | `tervez` |

After page 18 the shell opens on Ma.

**When answers are written.** Pages collect answers on the device; the server is written at fixed points, so going
back never writes twice: the profile (sex, birth date, height) when page 5 is left forward (an idempotent save, so
going back and changing it simply saves again); the weight once, when page 6 is left with „Rögzítem" (the server has
no weight edit: coming back to page 6 after that shows the logged value pressed in with „Rögzítve", and it is
changed later on the Súly page); the lifestyle when page 10 is left; goal, tempo and sleep anchor together at „Így
jó" on page 12. A kill before a write point loses only the unwritten answers of that chapter.

**Health skipped, empty or thin.** „Most kihagyom" on page 13 skips pages 14 and 15. An import that finds nothing
shows page 14's no-data state (the way into the Health app, retry) and then skips page 15. With 1–6 nights page 15
shows the low-data card; from the fallback's floor up it shows insights. Page 16 (calendar) always shows.

**Page 18 and the base plan.** „Most felépítem" opens the existing Rutin wizard with its draft **pre-filled from
pages 8–11** (goal, tempo, lifestyle, sleep anchor mapped by a small pure function onto the draft's public fields;
the wizard's own files are not edited), so nothing the person just answered is asked from a blank or overwritten by a
default. The wizard is presented from inside the flow as today's first run does it. The flow completes when the
wizard is finished or left.

**States of the whole flow** (all exist today and stay): loading; „Most nem érem el az adataidat." with „Újra
próbálom" (scene `nincsnet`); offline („Nem érem el a szervert." …); login expired; server and field errors on the
forms; an expired session mid-flow signs out. New: a „Folytatjuk" resume (§10).

**Skipping.** Skippable: the weight (page 6), Health (13), the import after a failure (14), the Rutin (18). Calendar
and notifications are declined in the system dialog itself (one-button priming, Apple's rule). Not skippable: sex,
birth date, height (the plan cannot be computed without them, as today), goal, lifestyle, sleep anchor (defaults are
preselected, one tap goes on).

## 7. „Ezt már látom rólad": the computed insights

A pure builder in `BoopCore` (tests first): input = the nights, daily metrics and workouts of the import window;
output = an ordered list of at most three insights, each `{kind, sentence parts, chart data}`. No network, no AI, no
stored state. The input is read from Apple Health a second time after the import (the import keeps nothing), for the
same 60 days; the day rows already carry steps and resting pulse. Kinds, each with a floor below which it is not shown:

| Kind | Sentence (draft) | Floor |
|---|---|---|
| Weekday vs weekend sleep | „Hétköznap átlag ‹6 ó 40 p›-et alszol, hétvégén ‹55 perccel› többet." | ≥ 10 weekday and ≥ 4 weekend nights; difference ≥ 20 min |
| Short sleep and next-day movement | „Amikor ‹7 óra› alatt alszol, másnap átlag ‹1 300 lépéssel› kevesebbet mész." | ≥ 8 nights in each group; difference ≥ 10 % |
| Sleep after a training day | „Edzés utáni éjszakán átlag ‹25 perccel› többet alszol." | ≥ 6 workouts with a following night; difference ≥ 15 min |
| Bedtime spread | „A lefekvésed ‹1 ó 50 p›-en belül ingadozik; a legtöbbször ‹23:10› körül." | ≥ 14 nights |
| Resting pulse direction | „A nyugalmi pulzusod két hónap alatt ‹62›-ről ‹59›-re ment." | ≥ 10 days in each half; change ≥ 2 |
| Most active weekday | „A ‹szombatod› a legmozgékonyabb: átlag ‹11 200› lépés." | ≥ 4 of every weekday; top ≥ 15 % above the mean |
| Fallback (plain averages) | „Átlag ‹6 ó 52 p›-et alszol és napi ‹8 300› lépést mész." | ≥ 7 nights and ≥ 7 days |

Rules: cross-area kinds rank first (that is the „összefügg" feeling), then by relative size of the difference; at
most three; wording states that things go together („együtt jár", „átlag"), never that one causes the other and never
advice; values rounded as the app rounds elsewhere; under the fallback's floor the honest low-data card shows. Each
chart is a native drawing (two bars, a band, a small line), each with a VoiceOver label carrying the whole sentence.
The same builder feeds the replay (sample data) and stills.

Later, not now: an Atlas-written sentence may be layered on a card (the card keeps the computed one until it arrives).

## 8. The base plan

Uses the existing short-setup engine (the one behind the Testadatok guided setup, steps 4–8): the same inputs (goal,
tempo, lifestyle, sleep anchor), the same server-computed proposal and the same save. No second implementation and no
local copy of the maths: page 12 renders that proposal; „Így jó" calls the same save. Editing a row re-opens its
question page and returns to page 12. While the proposal loads the wells show their bones; if it fails, the page says
so in one line with „Újra próbálom" and still lets the person go on (the answers are kept as below).

**With the weight skipped** the server cannot compute a plan (it needs a weigh-in). Then: the lifestyle is saved as
usual; goal, tempo and sleep anchor are kept on the device (per user, in the flow's own storage) as a *waiting plan*; page 12 shows what is known (cél,
tempó, kelés vagy fekvés) and in the calorie and sleep-need wells „Az első mérlegelés után számolom."; the flow goes
on. The first weigh-in from anywhere (the „+" panel, the Test page, a weight that arrives from Apple Health) lets the
waiting plan be applied through the same save, once, and then it is cleared. The first-steps card of §11 carries the
fourth row „Első mérlegelés" for such a person and is where the waiting plan is applied (delivery ② completes this
path; after delivery ① alone a person who skipped the weight has no calorie budget until they set a goal in
Testadatok, exactly as someone who leaves today's setup early).

## 9. Permissions

| What | When | How |
|---|---|---|
| Apple Health (read) | Page 13 | Priming page, single „Tovább" → Apple's own sheet. „Most kihagyom" stays (today's function). Read denial cannot be detected: page 14's no-data state shows the way |
| Calendar | Page 16 | Its own priming page, single „Tovább" → system dialog. Shown also when Health was skipped |
| Notifications | Page 17 | „Tovább" → the standard dialog (explicit, not provisional: the morning message and the check-in reminders should arrive as banners). The reminders that exist today are scheduled with today's defaults once granted |
| Microphone, camera, alarms | Unchanged: at first use | — |

The purpose strings of the system dialogs still say „A Boop…". They are settings of the shared project file and show
with the switch off too, so changing them is **not** part of this work: it belongs to the rename (`mezo-r36n9.421`),
noted there as an issue.

## 10. Completion, resume, and the old flow

- The server's „onboarded" mark is set **at the end of the new flow** (after page 18), not after the weight as today.
  Until then a relaunch returns to the flow.
- The flow remembers its page per user on the device. On relaunch: „Folytatjuk" opens the remembered page; with no
  local memory (reinstall) the page is derived from what the server already has (a profile → skip Rólad; a goal →
  skip A célod).
- A person who was already marked onboarded never sees the flow (except through the replay).
- Nothing on the server depends on the mark besides the `/me` answer (checked: only the auth service reads it), so the
  plan, the import and the Rutin work before it is set. The app's background triggers start at `ready` as today; inside
  the flow the import is started explicitly, as today's step does.
- The shared model's additive option covers its `start()` too: with it, an existing profile and weight do **not**
  complete on their own.
- „Signed in before on this device" is a device flag set at the first successful sign-in or registration; it only
  chooses between page 1 and page 2b and survives sign-out.
- **Switch off: byte-for-byte today's behaviour**, including today's early mark. The new behaviour lives in new types;
  the shared model gets an additive option, default = today.

## 11. Delivery 2: the first day on the Ma page (new look only)

- **Három első lépés**: one card on the new Ma page for a person in their first days: első étkezés · első check-in ·
  esti zárás (plus „Első mérlegelés" first, for a person who skipped the weight: §8). Each row opens the existing door; a done row is ticked; the card leaves when all three are done or after
  the third day. Raised rows (they open something), no new function behind them.
- **Tanulás kijelzője**: where the page says „Még ismerkedem a ritmusoddal" today, the new look shows the count drawn:
  „‹n› / 14 éjszaka", and what opens at 14. Read-only (a well). The count already exists in the empty card's state;
  only its drawing is new.
- **The chat's empty page**: for a person with fewer than 14 nights it says „Még ismerkedünk. Miről beszéljünk?"
  instead of „Ismerem a napjaidat…" (the chat pages belong to rows 2–3: agreed with that session, or left as an issue).

## 12. Replay from Settings

With the new look on, the account sheet has a row „Indulás megnézése". It presents the flow full screen with sample
data: nothing is read from or written to the account, no system dialog appears (the pages show, „Tovább" goes on),
closing returns to Settings. This is how the owner walks it on his phone without signing out.

The phone build is Release and the existing sample transports are debug-only, so the flow is written against **one
small interface with two implementations**: the live one (the session, the stores, Health, the calendar, the
notification centre) and a sample one compiled into every build (canned answers, a scripted import, a fixed set of
sample nights, days and workouts that makes every insight kind appear, real-looking but nobody's data). The same sample
implementation drives the simulator stills and the flow's tests. The account sheet (`Porcelan/Keret/`) gets one row:
agreed with whoever holds that folder at build time (the Keret run is closed).

## 13. Parity with today's flow

Everything today's sign-in, registration, first run, connection, offline and failure screens do is kept or
consciously replaced. Summary (the full list with evidence is the plan's checklist):

| Today | In the new flow |
|---|---|
| Sign-in: e-mail, password, local checks and their messages, server error card, login-expired note, door to register | Page 2b, same checks, same messages |
| Register: invite, name, e-mail, password, per-field server answers (invalid invite, e-mail taken), door back | Page 2a, same |
| Profile: sex (with „Válaszd ki az egyiket."), height ruler 50–260, birth date ≤ today, problem card | Pages 3–5, same ranges and checks |
| First weight: ruler 30–250 by tenths, haptics, problem card | Page 6, plus the skip |
| Connect: Health + calendar rows, the „teljeset válaszd" request, the calendar-denied hint, allow, skip | Pages 13 and 16 (two asks instead of one), same texts saying Atlas |
| Import: percent, counts, the summary line, no-data card with the path, calendar notes, failure with retry and skip, expired session | Page 14, all states; the summary line becomes page 15 |
| The Rutin wizard in first run (or the short setup when the Rutin is off) | Pages 8–12 (the short setup's questions, always) + page 18 (the Rutin, offered) |
| „Szia, Boop vagyok" hello, timed | Page 17, with a button |
| Loading, failed („Most nem érem el az adataidat."), offline, splash | Same, in the neutral skin |
| The Ma card's „Összekötöm" and the Rutin card | Unchanged |

## 14. What the canon does not cover (shown in the look round, OK'd once)

1. **Step page** (`PStepPage`): the frame of §6 with the chapter progress bar. New pattern.
2. **Text field** with its problem line under it, for the two forms. New pattern (unless the chat's field fits).
3. **Interstitial page**: no question, one drawn chart as the hero, one Atlas note, one „Tovább". New pattern.
4. Composed from existing parts: choice tiles, the ruler, the sheet head's scene, wells, shelves, the pearl note, the
   floating row with page dots. The birth date uses the system wheel inside a well (a drawn date wheel is not worth a
   pattern).

That is three new patterns in one work, above the usual two per run: the look round shows all three together.

## 15. Pictures

All 18 pages have an existing scene or are deliberately without one (charts, the pearl). Candidates for a new picture,
decided after the first cut, never before OK ②: a welcome scene that shows the four areas together, and a morning
„Atlas jelentkezik" moment for page 17. A scene pair costs about 6–13 cents; 9.39 of 10 USD is spent. New icons: none
expected (bed, cutlery, shoe, scale, calendar, bell, heart exist).

## 16. Approaches

**Product direction** (owner picked B): A „rendbe tett mai" (same steps re-skinned, cheapest, stays ~38 screens, no
aha) · **B „rövid indulás, gyors első érték"** · C „Atlas beszélgetve vezet végig" (most personal, most expensive, no
independent evidence, overlaps the chat rebuild).

**How it is built** (my call; he handed the how over):
1. **A new flow in its own folder beside the old one, chosen at the root by the switch** (picked). Old files are not
   edited in behaviour; shared models, stores and the sync are reused; new logic is pure builders with tests. The flow
   has one model that owns the page order, the page memory and the completion, and talks to the world through the
   interface of §12 (live / sample).
2. Re-skin the old step views in place with `if PorcelanLook.on` branches. Rejected: the step order and the completion
   point differ, so the branches would fork logic inside files the old flow depends on.
3. A server-driven flow (steps from the backend). Rejected: no server change is wanted, and nothing here needs it.

## 17. Az én döntéseim (correct me)

- The account form stays one page (it is a form; splitting four fields into four pages adds taps without a payoff).
- A device that has signed in before opens on the sign-in page, not the welcome.
- Notifications are asked explicitly at Atlas's introduction, not provisionally.
- Sex, birth date and height stay mandatory; goal, lifestyle and sleep come preselected.
- The research interstitial uses the sleep-and-eating study above; the page names its limits and source.
- Insights never give advice and never claim cause.
- The first-steps card lives three days at most.
- Texts are drafts; I tighten them in the look round per the „szövegdiéta".

## 18. Size and order

Above one rebuild unit (about 20 screens, three new patterns), so two deliveries, each merged on its own:
**① the flow** (pages 1–18, the insight builder, resume, replay) and **② the first day on Ma**. One look round covers
both; one plan, one OK ②.

## 19. Kész, ha…

- [ ] **Flow:** with the switch on, a fresh account goes from page 1 to the Ma page through every page of §6; each
      page's states (loading, error, offline, low data, denied) reachable and shown in a still.
- [ ] **Parity:** every row of §13 is *megvan* with a still or a test.
- [ ] **Switch off:** today's sign-in and first run unchanged: the existing tests pass without edits (every addition
      to a shared type has a default that is today's behaviour, named in the plan), one still per screen.
- [ ] **Insights:** the builder's tests cover every kind at, under and over its floor, the ranking, the fallback and
      the low-data state; no sentence without its own data.
- [ ] **Plan:** page 12 shows the same numbers the short setup shows for the same answers (test); with the weight
      skipped the waiting plan is kept and shown honestly (delivery ①, test) and applied exactly once after the first
      weigh-in by the first-steps card, which only reads the weight store (delivery ②, test). The Rutin opened from
      page 18 starts pre-filled from the answers (test of the mapping).
- [ ] **Resume:** killing the app on pages 6, 12, 14 and 17 returns to that page; the server mark is set only after
      page 18 (test).
- [ ] **Permissions:** Health, calendar and notifications are three separate moments, each after its own page; no
      dialog appears in the replay.
- [ ] **Replay:** reachable from Settings in the new look in a Release build, writes nothing and shows no system
      dialog (test: the sample implementation records no call to the live one).
- [ ] **Looks:** light and dark, the largest accessibility text size (scenes leave, nothing clips), the smallest
      iPhone, Reduce Motion; VoiceOver: every control labelled, charts carry their sentence, figures hidden.
- [ ] **Canon:** neutral skin, one scene per page, symbols through `PCSymbol`, texts Hungarian, „Atlas", no emoji;
      checked against `kanon.md`, `kepek.md`, `docs/IZLES.md`.
- [ ] **First day (delivery 2):** the three-steps card and the learning indicator on the new Ma page, with tests for
      their visibility rules; the old Ma page unchanged.
- [ ] **Gates:** `xcodebuild test` for BoopKit and the app; `gen-codemap`; `lint-docs` 0 errors.
- [ ] **Books:** `terkep.md` row 30, `kanon.md` §10 (the new patterns), `kepek.md` (if a picture is added),
      `docs/features/boop-ios.md`, roadmap and milestone, the decision in `14-decisions.md`, issues for the non-goals.
- [ ] **Shipped:** merged to main. **Not in this run:** the phone install (owner: „majd telepítjük később").

## 20. Left to the builder

File and type names, the layout numbers, the chart drawing, the exact rounding, how the page memory is keyed, test
structure. Not left to the builder: anything in §2's anti-goals, §3, §9, §10 and the copy's meaning.
