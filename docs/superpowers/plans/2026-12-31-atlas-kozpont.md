# Atlas központ — the fifth tab becomes Atlas, sleep on Ma, the body in Napló: Implementation Plan

> **For agentic workers:** this repo runs plans inline with `superpowers:executing-plans` inside the `munkamenet`
> frame (CLAUDE.md §Claude-specific notes): one session, slice by slice, each slice merged on its own. Steps use
> checkbox (`- [ ]`) syntax. After the owner's OK the plan runs to the end without questions.

**Goal:** Move every element of the Test tab to the place its job belongs (the ring's measurements and sleep under Ma,
weight and body data on Napló), and turn the fifth tab into „Atlas”: what Atlas knows and thinks about him, with every
answer changeable, without losing one control or data field.

**Architecture:** Five mergeable slices (spec §8). Existing approved pages and cards are moved and re-hosted, not
redrawn: new hosts (`PAtlasPage`, `PEszrevettemPage`, `PEgeszsegPage`, the Tested group on Napló) compose views that
today live as private parts of `PTestPage` and `PTudasScreen`. One server rule changes (only a confirmed observation
keeps its fact in use) and the pattern list says who confirmed. No schema change.

**Tech Stack:** SwiftUI (iOS app `ios/Boop`, package `ios/BoopKit`: `BoopCore`, `BoopDesign`), Swift Testing;
Spring Boot 3 / Java 21 backend with the OpenAPI contract in `api/`, Testcontainers ITs.

**Spec:** `docs/superpowers/specs/2026-12-31-atlas-kozpont-design.md` (approved by the owner 2026-12-31: „Jóváhagyom”).
The executor reads the spec's §5 (content lists), §6 (move list, the parity checklist) and §7 with every task.
**Look reference:** the approved spike on branch `spike/atlas-kozpont` (throwaway, never merged): read a layout with
`git show spike/atlas-kozpont:<path>`; do not merge or cherry-pick from it.

**Issues:** `mezo-r36n9.612` (driver) · S1 `.612.1` · S2 `.612.2` · S3 `.612.3` · S4 `.612.4` · S5 `.612.5`.
One `feat/atlas-kozpont-s<n>` branch per slice, cut from fresh `origin/main`.

## Global Constraints

- Visible strings are Hungarian, never an emoji, never „Mezo” or „Boop”; the app and the companion are „Atlas”.
- The only look is Atlas · Porcelán: `PC*` parts only, rules in `.claude/skills/atepites/kanon.md`; taste in
  `docs/IZLES.md` (read both before any visible change).
- One lead per page, one coloured card per page, one primary button per page; a door card carries its name only;
  no count nobody acts on; a swipeable row floats free with page dots; cards run the full width.
- Nothing truncated or broken mid-word on the iPhone SE (3rd generation) at
  `accessibility-extra-extra-extra-large`; every touched control has a VoiceOver label; swipe-back from every pushed page.
- Parity: every row of spec §6.1–6.5 ends reachable at its new home (in front or one tap away) unless §5 lists it
  under *Elhagynám* and the owner agreed at the look OK.
- `PCTab.test` keeps its raw value `test`. Decision numbers are written `#TBD` until the final rebase of each merge.
- Never real personal data in fixtures, tests, docs or commits. Preview fixtures hold invented Hungarian content.
- Backend: generated API models come from `api/feature/companion/companion.yml`; layer rules are enforced by
  `ArchitectureTest`; no schema change and no hand-written production data change in this plan.
- Commit subjects are conventional and carry the slice's bd id; every commit ends with
  `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`.
- Commands (from `ios/README.md`; first `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`):
  - kit: `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath ../build/kit 2>&1 | tail -40`
  - app: `cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath build/app 2>&1 | tail -40`
  - backend focused: `cd backend && ./mvnw test -Dmezo.test.use-testcontainers=true -Dsurefire.failIfNoSpecifiedTests=false -Dtest='<classes>,ArchitectureTest' 2>&1 | tail -40`
  - docs: `node scripts/gen-codemap.mjs && node scripts/lint-docs.mjs` (0 errors, 0 stale)

## Amire most adsz engedélyt

- **Öt lépés beolvasztása a fő ágba, egyenként**, mindegyik a saját ellenőrzései után (S1 → S5).
- **A szerver frissítése kétszer:** az S1 után (a válasz átállításának szabálya, és a lista megmondja, ki erősítette
  meg) és az S5 után (a beszélgetésből nyitható képernyők listája). Az adatbázis szerkezete nem változik, éles adatot
  kézzel nem írok és nem törlök.
- **Mi változik a meglévő adataidban:** semmi a telepítéskor. A szabály attól kezdve él, hogy egy választ átállítasz:
  ha egy „Igaz” megfigyelést „Figyeljük”-re vagy „Nem rólam szól”-ra teszel, Atlas nem használja tovább tényként, és
  ha visszaállítod „Igaz”-ra, újra használja. (Ma 47 megerősített megfigyelés tényét használja; ezekhez nem nyúlok.)
- **Az app telepítése a telefonodra** minden lépés után, amelyik látható változást hoz (ehhez a telefonnak feloldva,
  a géphez csatlakoztatva kell lennie; ha nem az, a telepítés marad az egyetlen hátralévő tétel).
- **Mások ma beolvasztott munkáira építek** (a megfigyelés oldala, a „Jól tudom?”, a „mire való” sorok, a rajzolt
  tájak, az új Alvás oldal): ezek már a fő ágban vannak, tehát nincs mire várni. Ha közben egy másik futó munka
  ugyanahhoz a fájlhoz nyúl, vele egyeztetek, az ő ágához nem nyúlok.
- **Amit a jóváhagyott képeken elhagytunk** (spec §5 *Elhagynám*): a témánkénti darabszám-címkék a portré alatt, a
  Test oldal öt értékes fejléce, az elmúlt éjszaka lépésszáma, az ébrenlét külön száma, a „szokásos sáv” felirat.
- **Korábbi döntések, amiket ez felülír:** #210, #212, #215, #221, #224, #228, #233, #291 (spec §10).
- **Neked nincs teendőd közben.** A végén magyar összefoglalót kapsz arról, mi került a fő ágba, mi fut a szerveren
  és mi van a telefonodon.

## Order and waits

The five pieces of work this plan waited for all reached `main` on 2026-12-31 evening (`.599` the observation page,
`.606` „Jól tudom?”, `.603` „mire való”, `.610` the drawn landscapes, `.595` the Alvás page), so the slices run in
order: **S1 → S2 → S3 → S4 → S5**, each on fresh `origin/main`. S5 is always last.

Other sessions keep landing on `main`: fetch right before every merge and rebase (CLAUDE.md §Parallel sessions).
If a session is found editing a file a slice needs, it is settled with that session directly (`SendMessage` to its
session id), never by touching its branch; meanwhile the next slice that does not need the file goes first.
**Step 0 of every slice:** re-read the anchors this plan names (`grep -n` the type or function name): line numbers
below are as of `e41a77aaa5` plus the then-unmerged branches, and the files have moved since.

## What the look spike decided (2026-12-31)

The throwaway spike (`spike/atlas-kozpont`, never merged) was reviewed by a separate agent and shown to the owner.
Its stills are the reference for layout; where a task below says otherwise, this section wins.

- **Landscapes.** The fifth tab keeps `.pcLandscape(.aurora)`: behind the Atlas root's lead and behind the shelf's
  lead („Amit észrevettem”). The facts page and „Amit elengedtem” have none. Ma · Egészség gets a scene of its own,
  `PCLandscapeScene.meadow` (first light over a meadow, round trees on the far line beside the title; the drawing
  is in the spike's `PCLandscapeTabs.swift`, copy it as it is). Napló keeps `.valley`.
- **Headers.** The Atlas root: wordmark · bell · gear; no calendar (nothing on it changes with the day); the
  credit counter stays on Ma and Napló only, as today. Pages pushed under Atlas (facts, shelf, topic, let-go, one
  observation): the back button alone (a centred wordmark would sit on the aurora's snowy peak). Ma · Egészség:
  back · wordmark · „i”.
- **„Atlas concluded this by itself” is said in words**, never with a mark that needs a legend: the coloured line
  „Erről még nem kérdeztelek” under the observation's sentence, on cards and on topic rows; VoiceOver reads the
  sentence, then that line.
- **The Atlas root is a map, not a list (second look round, 2027-01-02).** The owner rejected the first root („nagyon
  gyenge lett … nincs egyedi grafika, nincs dashboard feeling csak sorok és kártyák … WOW moment kell, hogy mennyit
  tanult rólam”, recorded in `docs/IZLES.md`). The spike's `PAtlasPage.swift` is the reference, top to bottom:
  1. **Lead**, in the aurora: the one number beside its words, „78 · dolgot tanultam már rólad”, and under it
     „Ebből n új az elmúlt két hétben” when n > 0 (facts younger than `TudasShelves.freshDays` plus observations
     first seen in that window). The number = facts + observations Atlas builds on + observations it watches.
  2. **The map** (`PAtlasMap`, drawn natively, no picture): the woven ring `PCAtlasMark` in the middle with a soft
     breathing glow (off with reduced motion), the areas of his life around it as clay-icon discs; a disc grows
     with its count and carries the count as a badge in the area's hue, with small lights around it; the links
     start at the ring's edge (its middle stays empty, #313). Every disc is a button, VoiceOver „<area>, n dolog”.
     At accessibility text sizes the map becomes a tray of rows (icon · name · count). Its height follows the
     screen width. Areas = the fact topics (`TudasShelves.topicOrder`) joined by name with the observation topics.
  3. **Under the map: statement cards, one subject each** (fourth look round, 2027-01-02). The third round put
     headed cards with rows under the map, after `mezo-r36n9.620`'s draft grammar; the owner, with his eight Oura
     stills: „na várj, ez így nem az igazi, amit én néztem oura referencia az ilyen volt mint a képeken”. What
     those stills show and what is built: a tall full-width card for one subject, the subject's colour over the
     whole card, a head (`PCCardHead`: clay icon, name, one short state, chevron), then **one large statement**
     (`PCFont.display(26)`), one plain sentence, **one graphic**, and at most one wide quiet button
     (`PCQuietButton`). No list inside a card, no carousel, no small tile. Ours, not Oura's: the clay icons stand
     bare, the headline face is Outfit, the glass and the drawn lead stay. The spike's `PAtlasFeature.swift` is the
     reference (`PAtlasFeature`, `PAtlasCardTint`, `PAtlasEvidence`, `PAtlasSteps`, `PAtlasGrowth`). All five
     stand in one column, 12 pt apart, top to bottom:
     - **„Igaz még?”** (honey; only with a queue): state „n vár rád”, the first queued fact as a quote, the
       sentence „Ezt csak egyszer hallottam tőled. Mondd meg, áll-e még, hogy ne építsek tévedésre.”, button
       „Nézzük át”; the statement does what the button does. Offline the sentence says „Most nem tudom elmenteni
       a válaszod.” in the warning colour and the button is off.
     - **„A heted”** (blue; while the week is open): state „n gyors kérdés vár” / „Már csak le kell zárni”, the
       memoir's title as the statement (without one: „Nézzünk rá együtt a hetedre”), the first sentence of its
       first paragraph, a strip with one mark a question, lit when answered (an open one wears the colour faintly); the whole card opens the week. A
       closed week is one row at the foot of the page; a week that has not arrived keeps its door as one row.
     - **„Így ismerlek”** (teal, pressed: only read): the portrait's first sentence as the statement, the rest
       under it.
     - **„Amit észrevettem”** (the pattern's own area colour): state „n megfigyelés”, the strongest built pattern
       as the statement, one mark for every time Atlas looked, lit where it held (one bar above sixteen), what
       Atlas saw as the line under the marks, button „Mire alapozom” → the observation page; the head opens the
       shelf. Nothing built: one row.
     - **„Amit tudok rólad”** (rose): state „n tény”, the newest of all facts as a quote (never the one „Igaz
       még?” quotes), „Nemrég tanultam: <date>” (the date never breaks), and the number of facts over the last
       twelve weeks as one rising line („12 hete: n tény” … „ma”; no line when it did not move); the whole card
       opens the facts page. No fact: one row.
     Loading keeps the map's place and three bones of a card's height; failed and nothing-known keep the
     three-door tray. Nothing the earlier rounds opened is lost: the week, the review, the shelf, an observation's
     „Mire alapozom”, the facts.
     **The independent review of this round** (13 / 18, two Critical, three Important, all fixed in the spike):
     the week's door vanished while the week had not arrived; a date broke between month and day at the largest
     text; the facts card folded to a row when no fact was recent; the statements broke into one-word lines at
     the largest text (they now scale only to `xxxLarge`); the growth line did not say what it counts.
     `firstSentence` uses the language's sentence rules, so „jan. 3.” does not end one.
     *For the build:* „n vár rád” counts before the shelf's cap (`TudasShelves.reviewMax`); the growth line needs
     every fact's `createdAt` (present on the wire) and counts undated facts from the start; an area's „Amit
     elmondtál” opens the facts page at that area; an area page shows a bone while the facts load.
     **Colour:** a tint over the whole card (`PAtlasCardTint`; off with Reduce Transparency and Increase
     Contrast). It is stronger than `.620`'s corner light; which one the four other tabs get is `.620`'s decision
     with the owner, and a note with his words stands in that issue.
     **Kit:** S2 ships `PAtlasFeature` in `ios/Boop/Porcelan/Atlas/`; if `.620` lands a kit card of this form
     first, the Atlas page uses that.
  **An area's page** (`PTemaPage`) holds everything its badge counts, so the numbers add up, as three headed cards
  with rows: „Erre építek” · „Ezeket figyelem” (each with „n megfigyelés”, a row opens the observation) ·
  „Amit elmondtál” („n tény”, the facts as read-only rows, the head's chevron opens the facts page). A facts-only area opens
  the same page. Empty / loading / failed keep the lead's sentence, the two doors and „A heted”; offline shows the
  last map under the offline line. „Nothing known” means no fact, no person and no observation.
  *For the build:* the counts come from `TudasStore.page` and the shelf model of Task 3, never from a second
  request; offline, „Igaz még?” and „Újra tanulhatsz” are disabled; the lights and the glow are one `Canvas`, no
  per-frame work.
- **The shelf's lead** is „Ezeket láttam meg rajtad. Ami nem stimmel, javítsd ki.” The observation page is the
  weekly page's (`PAHetedObservationPage`) with a `shelf:` parameter, not a second page.
- **An observation card** holds the sentence about him, what Atlas saw in words („10 hétfői edzésből 8 után
  láttam.”) and, where it applies, the not-asked line. No ring: it repeated the numbers of the line under it without
  a label. On a mixed row („Ezeket figyelem”, „Nem rólad szól”, „Amit elengedtem”) the card starts with its topic's
  icon; on a topic's own page it does not. A row of a topic card on the shelf opens that topic's page with the
  tapped observation first.
- **Napló · Tested is two rows in the journal's own row style** (`PNaploRow` in one `PCTray`, between the journal
  and „Amit rögzítesz”), not the two large cards: „Súly” (line: „Még X kg a célig”, or the weekly pace when there is
  no goal, or „Még nincs mérésed”; value „84,1 kg”; a round „+” that opens the quick weigh-in, as on the Víz row;
  the row opens the Súly page) and „Testadatok és célok” (line „A napi alapod”, value „2183 kcal”; without data the
  line „Add meg a testadataidat és a célod”; the row opens the Testadatok page, where the guided set-up starts).
  The one-time nudge stays under the tray. The curves, the weekly pace and the goal stay one tap away on their
  pages. The page is about two screens long, so „Amit a nap hozott” stays in front.
- **„Ma este”** (Alvás) is one card: Atlas's advice · „Esti levezetés HH:MM-kor” · „Lefekvés HH:MM-kor” (or „Korai
  lefekvés HH:MM-kor. Ma pihenj többet.”) · tonight's tip · the „Lefekvés emlékeztető” switch row, whose switch goes
  under its name at accessibility text sizes. The times are the target and the target minus thirty minutes.
- **What the independent review of the spike added (2027-01-02; no Critical, fixed in the spike before the look):**
  - *Napló rows never claim „nincs” too early.* While the weight or the body data is loading, the row shows its name
    only (VoiceOver: „Töltöm…”); after a failed load „A súlyodat most nem érem el.” / „A testadataidat most nem érem
    el”; an old number read offline says „<age> adat, nincs net” in its line. While the one-time nudge shows, the
    Testadatok row has no line: the nudge asks. The guided set-up starts from the nudge („Beállítom”) and from the
    Testadatok page's own „Beállítom” button, one tap from the row.
  - *The Atlas root keeps „A heted” and the two doors in every state* (nothing known yet, loading, failed, offline):
    the weekly page and the shelf do not depend on the facts list. The week card is drawn whenever the weekly store
    exists, as Napló's door was; without a current week it has no state line.
  - *Ma · Egészség on a past day names the day* under the title, on one line („dec. 29., kedd”).
  - *Still learning is said once:* while the lead says „Még tanulom a szokásodat · n / 7 nap”, the tiles under it do
    not repeat „Még tanulom · n / 7 nap”.
  - *Kept on purpose:* the short grey line under a group's title („mire való”, #354) and the nudge's round „Most
    nem” button under its card (as on today's Test page).
  - *Only in the real build:* a changed answer moves the observation to its new group at once (Tasks 3 and 4); the
    spike's shelf is a fixed list. A card's „n … -ból m után láttam” and the observation page's ring show the same
    two numbers and the same unit word (Task 5 checks one observation end to end).
- **Napló · Tested: the owner chose the rows** (2027-01-02: „a tömör sorok jobban tetszenek”).
- **Swipe-back** was tried by hand on the spike from the shelf, topic, observation, facts and Egészség pages and
  works (every pushed page goes through `vkPage()`). The real build repeats it by tapping through: a page pushed at
  launch by a debug flag does not pop by swipe, which is a property of the flag, not of the page.
- **The spec follows.** §5.1 (the Atlas root: the map, the counts, „Erre építek”), §5.3 (the ring on a card), §5.4 (the landscape) and §5.6 (Tested as two cards) of the spec
  are brought in line with this section in the first commit after the OK, with the owner's words in the decisions log.
- **Small fixes that ride along:** a review still opened scrolled (`-pcScrollY`) starts with the shelf behind its
  header (`PCPage`: `under` starts from the flag, the scroll callback only fires on a change); on Ma's Egészség card the second deviation is not capitalised mid-sentence
  („Nyugalmi pulzus magasabb, alvás rövidebb a szokásosnál”).

## Review Focus

1. **A changed answer that cannot be sent** (offline, server error): the observation returns to its old group, one
   plain line says it was not saved, nothing is lost. Pinned in Task 4 (`changeThatFailsReturnsTheItem`).
2. **An observation decided or forgotten elsewhere while the shelf is open** (404/409 on the decision): it leaves
   the shelf quietly, no error. Pinned in Task 4 (`changeOnAGoneItemDropsIt`).
3. **A fact he switched off himself** must not be switched back on by a later „Igaz” on its observation, and a fact
   he made Atlas forget must not come back. Pinned in Task 1 (two tests).
4. **An old chat card** that still says `test`, or any unknown screen name: opens Napló, respectively does nothing;
   never a crash or an empty page. Pinned in Task 14 (`oldTestCardOpensNaplo`, `unknownScreenDoesNothing`).
5. **The bedtime reminder when the switch is on but notifications are refused, and after sign-out:** no schedule, no
   crash, nothing left pending for the signed-out user. Pinned in Task 9.

---

# S1 — The shelf (`mezo-r36n9.612.1`, branch `feat/atlas-kozpont-s1`)

### Task 1: Only „Igaz” is built on (server)

**Files:**
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/PatternService.java` (`decide` :116-147, `applyConfirm` :164-172, its javadoc)
- Test: Create `backend/src/test/java/io/mrkuhne/mezo/feature/companion/service/PatternServiceRetractIT.java`
  (same shape as `PatternServiceConfirmIT`: `@ActiveProfiles("companion-fake")`, `extends AbstractIntegrationTest`, `PatternPopulator`, `UserPopulator`)

**Interfaces:**
- Consumes: `KnowledgeFactEntity.mute(String, Instant)`, `.unmute()`, `MUTED_REFUTED`, `MUTED_USER`;
  `FactSupersession.supersede(...)`; `PatternService.originalFactOf(userId, drift)`; `KnowledgeFactChangedEvent`.
- Produces: no new public method. Behaviour of `PatternService.decide(UUID, UUID, PatternDecisionRequest)`:
  - **reject** → the row's promoted fact (if any, in use or not) is muted with `MUTED_REFUTED`;
  - **monitor** → the same, but only when the row's status before the call was `confirmed` (a tested row that
    is already `monitoring` keeps the fact its weekly reply promoted);
  - a **confirmed drift row** that is rejected or set to monitor: additionally the original fact whose
    `supersededBy` is the drift's fact gets `unmute()` (its own validity end comes back via `releaseSuccessor`);
  - **confirm** (also the engine's, both go through `applyConfirm`) → when `promotedFactId` is set and that fact is
    muted with `MUTED_REFUTED`, it gets `unmute()`; a fact muted for another reason, or deleted, is left alone;
  - **confirm of a drift row through `decide`** goes through `applyDriftConfirm` (today it skips the supersession
    the weekly reply path does), so yes → no → yes on a drift row ends where the first yes did.
  - Every mute/unmute here publishes `KnowledgeFactChangedEvent(userId, factId)`.
  Helpers are private in `PatternService` and use the already injected `knowledgeFactRepository` and
  `eventPublisher`; do **not** inject `KnowledgeFactService` (constructor-cycle risk).

- [ ] **Step 1: Write the failing tests** (seven; statuses and reasons are the entity constants)

```java
@Test void testDecide_shouldMuteThePromotedFact_whenAConfirmedRowIsRejected()
// decide(confirm) → fact.includeInPrompt == true; decide(reject) → pattern.status == "rejected",
// fact.includeInPrompt == false, fact.mutedReason == "refuted", fact.deleted == false
@Test void testDecide_shouldMuteThePromotedFact_whenAConfirmedRowIsSetToMonitoring()
// same, pattern.status == "monitoring"
@Test void testDecide_shouldReviveTheSameFact_whenARejectedRowIsConfirmedAgain()
// yes → no → yes: promotedFactId unchanged, includeInPrompt == true, mutedReason == null,
// exactly one knowledge_fact with source "pattern" for the user
@Test void testDecide_shouldLeaveAUserMutedFactMuted_whenTheRowIsConfirmedAgain()
// fact.mute("user", now) by hand between the no and the second yes → stays muted, reason "user"
@Test void testDecide_shouldNotMintAFact_whenTheObservationWasForgottenAndIsConfirmedAgain()
// a DOMAIN_PATTERN veto for the row + fact soft-deleted → decide(confirm) creates no fact, throws nothing
@Test void testDecide_shouldRestoreTheOriginalFact_whenAConfirmedDriftRowIsRejected()
// original row confirmed → fact A; drift row (pairKey "drift-" + original id) confirmed via decide →
// fact B, A.supersededBy == B, A.includeInPrompt == false; decide(reject, drift) →
// B.mutedReason == "refuted"; A.includeInPrompt == true, A.supersededBy == null, A.validTo == null
@Test void testDecide_shouldKeepTheFact_whenATestedMonitoringRowIsSetToMonitoringAgain()
// row with a test plan, applyUserConfirm → status monitoring + fact in use; decide(monitor) → fact still in use
```

- [ ] **Step 2: Run and see them fail**: backend focused with `-Dtest='PatternServiceRetractIT'`. Expected: 6 fail
  (the fact stays in use / is not revived / the drift original stays superseded), the last one passes already.
- [ ] **Step 3: Implement** in `PatternService`: read `boolean wasConfirmed` and the drift flag before the status
  changes in `decide`; `private void retireFact(UUID userId, PatternEntity pattern)`;
  `private void reviveRetiredFact(UUID userId, PatternEntity pattern)` called at the end of `applyConfirm`;
  route `decide`'s confirm of `pattern.isDrift()` to `applyDriftConfirm`. Rewrite `applyConfirm`'s javadoc sentence
  „later un-confirms leave the fact alone” to the new rule with the issue id.
- [ ] **Step 4: Run**: `-Dtest='PatternServiceRetractIT,PatternServiceConfirmIT,CompanionPatternApiIT,DriftSupersessionIT,ForgetServiceIT,GraphRetractionEventIT,GraphPromotionEventIT,ArchitectureTest'`. Expected: all pass.
- [ ] **Step 5: Commit** `feat(companion): only a confirmed observation keeps its fact in use (mezo-r36n9.612.1)`

### Task 2: The list says who confirmed (server + contract)

**Files:**
- Modify: `api/feature/companion/companion.yml` (`PatternResponse` :2476): add optional
  `confirmedBy: { type: string, enum: [user, engine], nullable: true }` with a description
- Modify: `.../companion/repository/PatternEventRepository.java`: add
  `List<PatternEventEntity> findByCreatedByAndKindInAndDeletedFalseOrderByOccurredAtAsc(UUID createdBy, Collection<String> kinds);`
- Modify: `PatternService.list` (:81-92) and `decide` (the response of a user decision: `user` when confirmed);
  `CompanionMapper.toPatternResponse` (`.../companion/mapper/CompanionMapper.java:125`) gains a `String confirmedBy`
  parameter; every other caller passes `null` (find them with `grep -rn "toPatternResponse(" backend/src/main`)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/CompanionPatternApiIT.java`

**Interfaces:**
- Produces: `PatternResponse.confirmedBy`: only on a `confirmed` row. Rule, walking the row's `confirmed`,
  `rejected`, `monitoring` events oldest first: a rejected/monitoring event clears it; a confirmed event with payload
  source `user`, **or with no source** (rows from before the source was recorded), sets `user`; a confirmed event with
  source `engine` sets `engine` unless it is already `user`. One query for all rows of the user, no per-row query.
  The phone reads `engine` as „Erről még nem kérdeztelek”.

- [ ] **Step 1: Failing test** in `CompanionPatternApiIT`:

```java
@Test void testList_shouldSayWhoConfirmed()
// row A: applyConfirm(engine) → GET /api/companion/pattern → A.confirmedBy == "engine"
// row B: decide(confirm) → "user";  row C: applyConfirm(engine) then decide(confirm) → "user"
// row D: decide(confirm) then decide(monitor) → confirmedBy absent/null;  row E: proposed → null
```

- [ ] **Step 2: Run, see it fail** (`confirmedBy` unknown property / null).
- [ ] **Step 3: Implement** contract → regenerate (`./mvnw -q compile`) → repository → service → mapper.
- [ ] **Step 4: Run** `-Dtest='CompanionPatternApiIT,PatternServiceRetractIT,ArchitectureTest'`: pass.
- [ ] **Step 5: Docs + commit**: the companion feature doc (find it: `grep -ln "PatternService" docs/features/*.md`),
  §API and §Behaviour: the retract rule and `confirmedBy`. `feat(companion): the pattern list says who confirmed (mezo-r36n9.612.1)`

### Task 3: The shelf model (phone core)

**Files:**
- Modify: `ios/BoopKit/Sources/BoopCore/AHeted/AHetedWire.swift` (`AHetedPattern` :70): add `confirmedBy: String?`
  (decoding an absent key as `nil`); add `public var askedYet: Bool { confirmedBy != "engine" }`
- Create: `ios/BoopKit/Sources/BoopCore/AHeted/Eszrevettem.swift`
- Test: Create `ios/BoopKit/Tests/BoopCoreTests/AHeted/EszrevettemTests.swift`

**Interfaces — Produces:**

```swift
public struct EszrevettemShelf: Equatable, Sendable {
    public struct Topic: Equatable, Identifiable, Sendable {
        public let id: String            // the name
        public let name: String          // categoryLabel, or „Egyéb” when nil or empty
        public let items: [AHetedPattern]
    }
    public let built: [Topic]            // status "confirmed"
    public let watched: [AHetedPattern]  // "monitoring"
    public let notMe: [AHetedPattern]    // "rejected"
    public let letGo: [AHetedPattern]    // "refuted", "dormant"
    public var isEmpty: Bool             // all four empty
    public func pattern(_ id: String) -> AHetedPattern?
}
/// `overrides`: pattern id → the status an answer inside its undo window gives it.
public func eszrevettemShelf(_ patterns: [AHetedPattern], overrides: [String: String] = [:]) -> EszrevettemShelf
public func eszrevettemStatus(for verdict: AHetedVerdict) -> String   // yes/refined → confirmed, watch → monitoring, no → rejected
public func eszrevettemVerdict(of pattern: AHetedPattern) -> AHetedVerdict?  // confirmed → .yes, monitoring → .watch, rejected → .no, else nil
```

Order: topics by item count descending, then name (Hungarian collation); items by `hits` descending, then
`lastDetectedAt` descending, then `id`. `proposed`, `trivial` and unknown statuses are on no list.

- [ ] **Step 1: Failing tests** (Swift Testing, in `EszrevettemTests`):
  `everyAnsweredPatternAppearsExactlyOnce` (10 patterns over all seven statuses → the ids across the four lists are
  the six answered ones, each once) · `proposedAndTrivialAreNotOnTheShelf` · `topicsAreOrderedByCountThenName` ·
  `aMissingTopicNameIsEgyeb` · `anOverrideMovesTheItem` (confirmed + override `monitoring` → in `watched`, not in
  `built`) · `aTopicLeftEmptyByAnOverrideDisappears` · `askedYetIsFalseOnlyForEngine` ·
  `confirmedByDecodesWhenAbsent` (JSON without the key → `nil`, `askedYet == true`).
- [ ] **Step 2: Run the kit tests, see them fail to compile / fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run the kit tests: pass.**
- [ ] **Step 5: Commit** `feat(ios): the shelf model of answered observations (mezo-r36n9.612.1)`

### Task 4: Changing an answer, with the four-second undo (phone core)

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/AHeted/EszrevettemStore.swift`
- Test: Create `ios/BoopKit/Tests/BoopCoreTests/AHeted/EszrevettemStoreTests.swift` (the fake client pattern of
  the neighbouring `AHetedStore` tests)

**Interfaces:**
- Consumes: `AHetedClient.patterns()`, `AHetedClient.decide(pattern:_:)`, `AHetedPatternDecision`, `ServerCache`,
  the `LoadState` enum `TudasStore` uses (reuse it, do not add one), Task 3's functions.
- Produces:

```swift
@MainActor @Observable public final class EszrevettemStore {
    public private(set) var shelf: EszrevettemShelf?
    public private(set) var state: LoadState
    public private(set) var pending: [String: AHetedVerdict]   // inside the hold
    public private(set) var failed: String?                    // id of the last change that was not saved
    public init(client: AHetedClient?, cache: ServerCache?, hold: Duration = .seconds(4),
                onSaved: @escaping @MainActor () -> Void = {})
    public func load(force: Bool = false) async
    public func change(_ id: String, to verdict: AHetedVerdict)  // .yes, .watch, .no; a no-op for the current answer
    public func undo(_ id: String)
    public func flush() async     // sends what is still inside its hold (page disappears, tab switch, scene inactive)
    public func clear()
}
```

`change` moves the item at once (override), sends after `hold` unless `undo` comes first; `onSaved` lets the owner
of `AHetedStore` reload it so „A heted” shows the same. The weekly answer flags of `AHetedStore` are **not** touched:
a shelf change is no weekly answer. Cached list first, fresh behind it (`ServerCache`, endpoint key `"eszrevettem"`).

- [ ] **Step 1: Failing tests**: `changeMovesTheItemAtOnce` · `undoInsideTheHoldSendsNothing` (fake client saw 0
  decisions; shelf as before) · `afterTheHoldTheDecisionGoesOut` (`.no` → client saw `(id, .reject)`; `onSaved`
  called once) · `flushSendsAtOnce` · `changeThatFailsReturnsTheItem` (client throws `.server` / `.offline` → item
  back in its old group, `failed == id`, `pending` empty) · `changeOnAGoneItemDropsIt` (client throws `.notFound` or
  `.conflict` → the id is on no list, `failed == nil`) · `aSecondChangeInsideTheHoldReplacesTheFirst` (one decision
  sent, the later one) · `choosingTheCurrentAnswerSendsNothing` · `loadShowsTheCacheThenTheFreshList`.
- [ ] **Step 2: Run, fail.** · [ ] **Step 3: Implement.** · [ ] **Step 4: Kit tests pass.**
- [ ] **Step 5: Commit** `feat(ios): change an observation's answer from the shelf, with undo (mezo-r36n9.612.1)`

### Task 5: The shelf pages and the door on „A heted”

**Files:**
- Create: `ios/Boop/Porcelan/Atlas/PEszrevettemPage.swift` (the shelf: lead, topic cards, the two free rows, the door)
- Create: `ios/Boop/Porcelan/Atlas/PEszrevettemParts.swift` (the observation card, the topic card, the „Erről még nem kérdeztelek” line)
- Create: `ios/Boop/Porcelan/Atlas/PEszrevettemListPage.swift` (one topic's observations, and „Amit elengedtem”)
- Create: `ios/Boop/AHeted/EszrevettemPreview.swift` (fixtures; launch argument `-previewEszrevettem full|empty|one`)
- Modify: `ios/Boop/Shell/VilagosShell.swift` (`ShellPage` :6-12): add `case eszrevettem`,
  `case eszrevettemLista(EszrevettemList)`, `case megfigyeles(String)`;
  `enum EszrevettemList: Hashable { case topic(String), letGo }`
- Modify: `ios/Boop/Porcelan/PorcelanShell.swift` (pushed pages ~:234-275; DEBUG route `-pOpen eszrevettem`)
- Modify: `ios/Boop/RootView.swift` (build `EszrevettemStore` next to `AHetedStore` ~:261, `onSaved` reloads it; `.environment`)
- Modify: `ios/Boop/Porcelan/AHeted/PAHetedObservationPage.swift`: usable for an answered observation:
  the current answer shown as chosen, a change calls back, the stamp and „Visszavonom” as on the weekly page
- Modify: `ios/Boop/Porcelan/AHeted/PAHetedPage.swift`: one permanent door row „Amit észrevettem” under the read-only
  kept/watched rows (:431-463), drawn also when both lists are empty; `PAHetedPage` gains `onShelf: () -> Void`
- Test: `ios/BoopTests/EszrevettemPageTests.swift`: `theLeadHasNoDigits` (the lead sentence for 0, 1 and 60 items
  contains no digit) · `everyObservationCardSpeaksItsAnswer` (the VoiceOver label of a card in each group ends
  with „Igaz”, „Figyeljük”, „Nem rólam szól”) · `theEngineMarkIsSpoken` („Erről még nem kérdeztelek”)

**Content and layout:** spec §5.3, exactly; layout as on the spike (`polc-*` stills). The lead is one sentence in
Atlas's voice without a number. „Ezekre építek” = one card per topic in the facts page's topic-card skeleton, a row
opens `eszrevettemLista(.topic(name))`; „Ezeket figyelem” and „Nem rólad szól” are free-standing swipeable rows with
page dots; the door „Amit elengedtem” carries its name only. Empty shelf: the shelf's icon and title and one sentence
that Monday's „A heted” brings the first ones, no countdown. `flush()` on disappear and on scene inactive.

- [ ] **Step 1: Failing page tests** (above). · [ ] **Step 2: Run the app tests, fail.**
- [ ] **Step 3: Build the pages**, fixtures (about 47 built-on over six topics, a dozen `engine`, 10 watched,
  7 rejected, 30 let go), routes and the door.
- [ ] **Step 4: App tests pass.**
- [ ] **Step 5: Walk it in the simulator** (own device; SE at the largest text and Pro Max): full, empty, one item,
  a change with undo, a change that fails (`-previewEszrevettem full -eszrevettem offline`), swipe-back from all
  three pages, VoiceOver order. Fix what breaks; stills into the issue's evidence folder.
- [ ] **Step 6: Docs + commit**: `docs/features/boop-ios.md` (new section „Amit észrevettem”), CODEMAP.
  `feat(ios): the shelf of what Atlas noticed, answers changeable (mezo-r36n9.612.1)`

### S1 merge
- [ ] Gates: kit + app tests, backend focused (Task 1–2 classes + `ArchitectureTest`), codemap, lint-docs.
- [ ] Fetch, rebase, take decision numbers for C11/C12 in `14-decisions.md` (owner's words: „Minták polca is”),
  rerun what the incoming changes touch, `--no-ff` merge via detached HEAD, push, delete the branch.
- [ ] `deploy` green for the commit, the version live; `GET /api/companion/pattern` in production carries
  `confirmedBy` (a read). Install on the phone, walk the shelf. `bd close mezo-r36n9.612.1`, ÁLLAPOT in `.612`.

---

# S2 — The hub as a page (`mezo-r36n9.612.2`, branch `feat/atlas-kozpont-s2`)

### Task 6: The facts page and the hub's parts come apart

**Files:**
- Modify: `ios/Boop/Porcelan/Tudas/PTudasPage.swift` (`PTudasScreen` :10): it becomes the **facts page**
  „Amit tudok rólad”: `var initialDeck: TudasDeckTarget?`, `let onBack: () -> Void`; keeps „Legtöbbet használom”,
  the topic cards, „Még nem kellett”, „Korábban”, „Akikről meséltél”, „Most ne tanulj”; loses the lead, the portrait,
  the count chips, „Frissen tanultam” and „Bezárom”
- Create: `ios/Boop/Porcelan/Tudas/PTudasHubParts.swift`: the parts the hub shows, cut out of today's page
  unchanged: `PTudasPortrait` (lead „Így ismerlek” + portrait + its fallback, with the pause line and „Újra
  tanulhatsz” under it), `PTudasReviewStrip` („Igaz még?”, opens the review cover), `PTudasFreshRow`
  („Frissen tanultam”, a card opens the fact deck)
- Modify: `ios/Boop/Tudas/TudasPage.swift:14` (`TudasScreen`): removed at the end of this slice (its two callers go in Task 7)
- Test: `ios/BoopTests/` Tudás page tests that exist today (find: `grep -rln "PTudas\|TudasScreen" ios/BoopTests`)
  keep passing against the split; add `theFactsPageHasNoPortraitAndNoCloseButton`

**Interfaces — Produces:** `PTudasScreen(initialDeck:onBack:)`; `PTudasPortrait()`, `PTudasReviewStrip()`,
`PTudasFreshRow(onDeck: (TudasDeckTarget) -> Void)`, all reading `TudasStore` and `LearningPauseStore` from the
environment as the page does today. The fact deck and the review are presented by the **host** page.

- [ ] Steps: failing test → split (move code, no redesign) → app tests pass → commit
  `refactor(ios): the facts page and the hub's parts come apart (mezo-r36n9.612.2)`

### Task 7: The Atlas hub page and its doors

**Files:**
- Create: `ios/Boop/Porcelan/Atlas/PAtlasPage.swift`, `ios/Boop/Porcelan/Atlas/PAtlasParts.swift` (the „A heted”
  card with the state logic of Napló's door, `PNaploParts.swift` ~:519-538; the two door tiles)
- Modify: `ShellPage`: `case atlas`, `case tudas`; `PorcelanShell` pushed pages + `-pOpen atlas|tudas`
- Modify: `ios/Boop/Porcelan/Keret/PAccountSheet.swift` (:16, :27, :55) and
  `ios/Boop/Porcelan/Chat/PChatSettingsSheet.swift` (:13, :19, :52): the row closes the sheet and pushes `.atlas`
  (callback from the shell); the `fullScreenCover` goes
- Test: `ios/BoopTests/AtlasPageTests.swift`

**Interfaces — Produces:** `PAtlasPage(asTab: Bool, isFront: Bool, onBack: (() -> Void)?, onFacts: () -> Void,
onShelf: (() -> Void)?, onHeted: () -> Void)`. `asTab: false` in this slice (back button, swipe-back);
`onShelf` is optional only so the page can be previewed without a shelf store.

**Content:** the map root of §What the look spike decided („The Atlas root is a map, not a list”), which replaces
spec §5.1's order: lead with the one number · `PAtlasMap` · five statement cards: „Igaz még?” (only with a queue) · „A
heted” (while open) · „Így ismerlek” · „Amit észrevettem” · „Amit tudok rólad” (`PAtlasFeature`).
`PTudasReviewStrip` and `PTudasFreshRow` are not used on this page any more (the facts page keeps its own).
S1 (the shelf model) merges before this slice, so the map and „Erre építek” read the shelf model from the start. States: full, paused, nothing to review, empty („Még
keveset tudok rólad”), offline line, loading. Also Create: `ios/Boop/Porcelan/Atlas/PAtlasMap.swift`
(`PAtlasArea`, `PAtlasMap`) and extend `PTemaPage` with the area's facts.

**Rules (spec §7.8):** a pending forget commits (`TudasStore.commitPendingForgets()`) when the page disappears, when
`isFront` turns false, when the scene goes inactive and when the toast ends, on the hub and on the facts page alike;
the fact deck is presented so that it covers the bottom bar (as the review cover is); the review stays a cover.

- [ ] **Step 1: Failing tests**: `theReviewStripIsAbsentWithAnEmptyQueue` · `thePauseLineBelongsToTheLead`
  (paused → the portrait part's VoiceOver text holds „Szünetel a tanulás”) · `theShelfDoorIsHiddenWithoutAShelf` ·
  `theTwoCardCountsAddUpToTheLeadNumber` · `aCardWithNothingFoldsToARow` · `theFactsCardNeverQuotesTheReviewCardsFact` · `growthStepsCountUndatedFactsFromTheStart` · `anAreaPageListsAsManyItemsAsItsBadge` (facts + built + watched) ·
  `nothingKnownNeedsNoFactNoPersonAndNoObservation` · `aPendingForgetCommitsWhenThePageLeavesTheFront`
  (a `TudasStore` with a fake client: `forget` → `isFront` false → the client saw the delete).
- [ ] **Step 2: fail** · [ ] **Step 3: build** · [ ] **Step 4: app tests pass**
- [ ] **Step 5: Simulator walk** (SE largest text, Pro Max): the six states, both entry rows, swipe-back from the
  hub, the facts page, a fact page; forget + leave; the deck over the bar; every row of spec §6.4 ticked.
- [ ] **Step 6: Docs + commit + S2 merge** (gates, rebase, numbers for C5/C9, merge, push, install, walk,
  `bd close mezo-r36n9.612.2`). `feat(ios): the Atlas hub as a page, the facts one level down (mezo-r36n9.612.2)`

---

# S3 — Ma · Egészség (`mezo-r36n9.612.3`, branch `feat/atlas-kozpont-s3`)

### Task 8: The page, the permanent door, and the Test root without the ring's parts

**Files:**
- Create: `ios/Boop/Porcelan/Ma/PEgeszsegPage.swift` (pattern: `PScoreDetailPage`, `Porcelan/Ma/PScoreDetailPage.swift:10`)
- Create: `ios/Boop/Porcelan/Ma/PEgeszsegParts.swift`: the Egészségfigyelő lead cut out of `PTestPage.summary`
  (`Porcelan/Test/PTestPage.swift:88-137`) as `PEgeszsegFigyelo(state: TestState, onConnect: () -> Void)`; the metric
  rows stay `PTMetricGroup(group:)` (`PTestParts.swift:141`)
- Modify: `ios/Boop/Porcelan/Test/PTestPage.swift`: `summary` and the two metric groups go; the hero (:61) loses
  Pulzus and HRV; `ios/Boop/Test/TestPage.swift`: the Health-connect cover and `connecting` go with them
- Modify: `ios/Boop/Porcelan/Ma/PMaPage.swift` ~:510: the `.egeszseg` door is in the list **always** (today and a
  past day); both branches call a new `onEgeszseg: () -> Void` in place of `onTab(.test)`; the tile's VoiceOver hint
  „Megnyitja az Egészség oldalt”; `PMaEgeszsegTile` (`PMaBParts.swift:82`) draws a past day's reading from that day's brief
- Modify: `ShellPage`: `case egeszseg`; `PorcelanShell`: `PMaPage(... onEgeszseg: { push(.egeszseg) })`, the pushed
  page, `-pOpen egeszseg`
- Test: `ios/BoopTests/EgeszsegPageTests.swift`; `ios/BoopTests/TestTabTests.swift` keeps passing

**Interfaces — Produces:** `PEgeszsegPage(onBack: () -> Void)`: builds its `TestState` exactly as `TestTab` does
(`Test/TestData.swift:36-57`: today from `VitalsStore`, a past day from that day's brief via `PCChromeState.day`),
loads `VitalsStore` on appear and on scene active, and presents the Health-connect cover itself.

**Content:** spec §5.4: header back · wordmark · „i”; lead = the dial „n / m”, the one-sentence verdict and what is
off as whole sentences (learning: „Hét nap után látom, mi nálad a szokásos.” with n / 7; no Health: the headline and
„Kapcsold össze”); „Szív és légzés”; „Erőnlét és hőmérséklet”; the „i” sheet: two or three plain sentences on what the
Egészségfigyelő compares to. **Landscape:** `.pcLandscape(.meadow)` behind the lead, a new scene of its own (see the spike section; `\.pcOnLandscape` makes the lead draw no pane). The Test tab's `.aurora` stays with the fifth tab. The dial is teal when every value is in range and coral when one is off, as on Test.

- [ ] **Step 1: Failing tests**: `theDoorIsDrawnOnAPastDay` · `theDoorIsDrawnWithoutABrief` ·
  `offValuesAreSaidAsSentences` (a state with resting pulse high → the lead's text and VoiceOver label hold a whole
  sentence naming it, no sign characters) · `learningShowsOneProgressUnit` („n / 7” once, no percent) ·
  `aPastDayReadsThatDaysBrief`.
- [ ] **Step 2: fail** · [ ] **Step 3: build and move** · [ ] **Step 4: app tests pass**
- [ ] **Step 5: Simulator walk**: `-previewVitals none|calibrating|off|ring|ringnew`, a past day, the connect flow,
  SE at the largest text, VoiceOver for spec §6.1 rows 12, 22, 27, 36, 42 that live here; tick the §6.1 rows of the
  health parts.
- [ ] **Step 6: Docs + commit + S3 merge** (numbers for C1, `bd close mezo-r36n9.612.3`).
  `feat(ios): Ma · Egészség, the ring's measurements get their page (mezo-r36n9.612.3)`

---

# S4 — Alvás on Ma (`mezo-r36n9.612.4`, branch `feat/atlas-kozpont-s4`)

### Task 9: The bedtime reminder is re-scheduled in a permanent place

**Files:**
- Modify: `ios/Boop/RootView.swift` (`ReminderTriggers` :350-372): also runs the bedtime refresh
- Modify: `ios/Boop/Nap/MaiView.swift` (:132, :197-199): the `.task(id: BedtimeRefreshKey…)` goes
- Modify: `ios/Boop/Nap/BedtimeReminder.swift` only if the trigger needs a hook (no behaviour change inside `refresh`)
- Test: `ios/BoopTests/BedtimeReminderTests.swift`

**Interfaces — Produces:** `BedtimeReminder.refresh(target:)` (:346, unchanged signature) is called from
`ReminderTriggers`: at start for a signed-in user, when the scene becomes active, and whenever
`BedtimeRefreshKey(target: reminderTarget(brief), settings: …)` (`Nap/MaiMode.swift:70,79`) changes: the key is
computed there from the morning brief and the reminder settings. Sign-out cancels (the existing `clear` path).

- [ ] **Step 1: Failing tests**: `theReminderIsRescheduledWhenTheSettingChangesWithoutMaiView` (a trigger model
  fed a settings change schedules with the fake notification centre; today nothing calls it) ·
  `refusedNotificationsScheduleNothing` · `signOutLeavesNothingPending`.
- [ ] **Step 2: fail** · [ ] **Step 3: implement** (extract the key computation into a small testable type
  `BedtimeTrigger` in `ios/Boop/Nap/BedtimeReminder.swift` if `ReminderTriggers` cannot be tested as a view) ·
  [ ] **Step 4: app tests pass** · [ ] **Step 5: commit**
  `fix(ios): the bedtime reminder is re-scheduled wherever the setting changes (mezo-r36n9.612.4)`

### Task 10: What joins the Alvás page

**Files (re-check spec §6.2 against the merged page first):**
- Modify: `ios/Boop/Porcelan/Alvas/PAlvasEjszakaPage.swift`: `tonightPart` (:199) becomes one card holding the
  server-written advice first, then the wind-down and bedtime lines („Esti levezetés 21:45-kor”, „Lefekvés
  22:15-kor”; when recovery asks: „Korai lefekvés 21:45-kor. Ma pihenj többet.”), the tonight tip and the switch
  „Lefekvés emlékeztető” with its state line („Kikapcsolva” / „Emlékeztetlek 22:15-kor”), using
  `BedtimeReminder.toggle(target:)` (:320) as `PAlvasPage.swift` ~:176-216 does, with its permission flow and
  messages; an „Előzmények” icon button in the header pushes the history page; the „Mély alvás” tile (`trendTile`,
  :297) opens the deep-sleep sheet; the night card shows the night pulse number also when there is no curve
  (§6.2 A11, N4), and its pulse row opens the night-pulse page under the same hidden-area gate as today
  (`Shell/HiddenAreas.swift`); no bell and no gear on the page; `PSleepSheet` stays as it is, from „+” and the empty state
- Move: `ios/Boop/Porcelan/Test/PAlvasDoors.swift` → `ios/Boop/Porcelan/Alvas/PAlvasDoors.swift`
  (`PAlvasDeepSheet(brief:ask:)` :11, `PAlvasHistoryPage(brief:onBack:)` :135)
- Modify: `ShellPage`: `case alvasElozmenyek`; `PorcelanShell` pushes it
- Test: `ios/BoopTests/` sleep page tests of `.595` keep passing; add `theSwitchLineSaysTheTime`,
  `earlyBedtimeIsOneSentence`, `theDeepTileOpensTheSheet`

- [ ] Steps: failing tests → build → app tests pass → simulator walk (switch off / on / early variant, history,
  deep sheet; SE largest text; VoiceOver for §6.2 rows A7 and B4) → commit
  `feat(ios): bedtime, reminder, history and deep sleep join the Alvás page (mezo-r36n9.612.4)`

### Task 11: The Test-side sleep retires

**Files:**
- Delete: `ios/Boop/Porcelan/Test/PAlvasPage.swift`, `PAlvasNightSheet.swift`, `ios/Boop/Nap/AlvasRoom.swift`
  (after `grep -rn` shows no caller left); `PTestPage.sleepGroup` (:142) and the hero's Alvás value
- Modify: `ios/Boop/Shell/HiddenAreas.swift:72` (`shellPlace`): `.alvas` → `.score(.alvas)`;
  `ios/Boop/Porcelan/PorcelanRoomRoute.swift:6-18` and `PorcelanShell.openScreen` (:279): `alvas` →
  `push(.score(.alvas), on: .ma)`; the sleep pointers of spec §6.5 (`Szokasok/SzokasokKit.swift:19-26`,
  `Evad/EvadTerv.swift:10-11,105`, `Csengo/CsengoModel.swift:54`, the two chat card maps)
- Test: update `ios/BoopTests/HiddenAreasTests.swift` (`coreRoomsLandOnTheirTab` :21-25: alvas → `.score(.alvas)`),
  `PorcelanRoomRouteTests.swift` (:22-23), `EvadRoomTests.swift` (`planRowsOpenTheirRooms` :58-59: „sleep”)

- The debug hooks follow: `-previewRoom alvas` and `-testOpen sleep` open the Alvás page on Ma
  (`PorcelanShell.swift:383-412`, `Test/TestPage.swift:81-104`).
- Before deleting `PAlvasNightSheet.swift`: every N row of spec §6.2 is shown by the merged page (tick them first).

- [ ] Steps: change the three tests first (they fail) → reroute and delete → app tests pass → walk every sleep
  pointer of §6.5 in the simulator → tick §6.2 → docs → commit → **S4 merge** (`bd close mezo-r36n9.612.4`).
  `refactor(ios): sleep lives on Ma only (mezo-r36n9.612.4)`

---

# S5 — The swap (`mezo-r36n9.612.5`, branch `feat/atlas-kozpont-s5`, one merge)

### Task 12: Napló with the body

**Files:**
- Create: `ios/Boop/Porcelan/Naplo/PNaploTested.swift`: the Tested group = one `PCTray` with two `PNaploRow`s
  (see the spike section and the spike's `PNaploBody.rowsTray`), fed by what `PTestPage.weightGroup` (:176) and
  `testadatokGroup` (:229) compute today, and the one-time nudge (`nudge` :280) under it; no prominent button
- Modify: `ios/Boop/Porcelan/Naplo/PNaploPage.swift` (`PNaploPage` :10; section order ~:196-345): order per spec
  §5.6: lead (four moments) · journal and the day's lines · on a past day the evening close · „A napod átlaga” ·
  **Tested** · what he records · what the day brought. The „A heted” door goes (`onHeted` removed).
  New parameters: `onWeight: () -> Void`, `onWeightLog: () -> Void`, `onTestadatok: () -> Void`.
  Napló's lead keeps its `.610` landscape (`.pcLandscape(.valley)`, `PNaploHero` without a pane) untouched
- Modify: `ios/Boop/Naplo/NaploPage.swift`: the root takes over what `TestTab` does for these cards
  (`Test/TestPage.swift:52-82`): `suly?.load()`, reload on `ritmus?.weightTick`, `testadatok?.load()`, the nudge
  flag (`TDNudge.key`, `TDNudge.shouldShow`), the `RutinWizardCover`; the calendar's marks (`entryMarks` :19-27)
  also mark days with a weigh-in (the Test calendar's `weighIns`, `TestPage.swift:129-130`, moves here)
- Modify: `PorcelanShell.tabPage` (`.naplo`): pass the three new callbacks
  (`open(.room(RoomEntry(.suly), over: .naplo))`, the quick weight sheet, `push(.testadatok(.page))`)
- Test: `ios/BoopTests/NaploTestedTests.swift`

- [ ] **Step 1: Failing tests**: `napHasOnePrimaryButton` (with Tested shown, the only prominent button is the
  check-in's) · `theBodyRowSaysWhatItsNumberIs` (the row's line is „A napi alapod” beside „… kcal”) · `theWeightRowSpeaksItsGoalAndItsAction` (VoiceOver: weight, distance to the goal, a „Mérés rögzítése” action) · `theNudgeKeepsItsConditions` (`TDNudge.shouldShow` cases drive the card on Napló as on Test) ·
  `aWeighInMarksTheCalendarDay` · `aPastDayShowsThatDaysWeight` · `theHetedDoorIsGone`.
- [ ] **Step 2: fail** · [ ] **Step 3: build** · [ ] **Step 4: app tests pass**
- [ ] **Step 5: Simulator walk**: today full, no weigh-in and no body data, a past day, loading; the weight page,
  the quick weigh-in, Testadatok, the wizard, Heti tanulás, Testösszetétel through the Súly page; SE largest text;
  every row of spec §6.3 and the body rows of §6.1 ticked. The page's length is as approved at the look OK
  (if „Amit a nap hozott” became a door there, it is built as one).
- [ ] **Step 6: Commit** `feat(ios): Napló holds the body: weight and body data (mezo-r36n9.612.5)`

### Task 13: The fifth tab becomes Atlas

**Files:**
- Modify: `ios/BoopKit/Sources/BoopDesign/Porcelan/PCChrome.swift`: `PCTab.title` (:10) `test` → „Atlas”;
  the tab's mark is the woven ring (`PCAtlasMark`) in the bar's icon style (`symbol` :19 has no SF Symbol for it:
  `PCNavBar` :413 draws the mark for this tab); `PCHeader` (:81): `onCalendar` becomes optional and the button is
  not drawn when it is `nil`
- Modify: `ios/BoopKit/Sources/BoopDesign/Vilagos/VKChrome.swift` (`VKTab.title` :7) the same label
- Modify: `PorcelanShell.tabPage` (`.test`): `PAtlasPage(asTab: true, isFront: selected == .test, onBack: nil, …)`
  with header wordmark · bell · gear, no calendar; `ShellPage.atlas` is removed (the hub is the tab)
- Modify: `PAccountSheet.swift`: the „Mit tud rólam Atlas” row goes; `PChatSettingsSheet.swift`: the row closes
  the sheet and selects the tab
- Modify: `ios/Boop/Shell/HiddenAreas.swift:72`: `.suly` → `.room(e, over: .naplo)`; the debug hooks
  `-previewRoom suly`, `-testOpen weight`, `-ptab test`, `-previewTudas …` follow the new homes
- Delete: `ios/Boop/Test/TestPage.swift` (`TestTab`), `ios/Boop/Porcelan/Test/PTestPage.swift` and what is left
  unused in `PTestParts.swift` (the still used `PTMetricGroup`, `PTMetricTile`, `PTReading` move into
  `Porcelan/Ma/PEgeszsegParts.swift`); keep `ios/Boop/Test/TestData.swift` (`TestState`) as the shared read model
- Test: update `ios/BoopKit/Tests/BoopDesignTests/VilagosKitTests.swift` (`tabsInOrder` :14 → `["Ma","Napló","Edzés","Atlas"]`),
  add `PCTab` test `theFifthTabIsAtlas` (`PCTab.test.title == "Atlas"`, `rawValue == "test"`);
  `ios/BoopTests/HiddenAreasTests.swift` (suly → over `.naplo`); `TestTabTests.swift`: the tests that still describe
  shared types (`aRingsPulseIsCalledTheNights`) move to `EgeszsegPageTests`, the file goes

- [ ] Steps: change the tests first (fail) → swap → kit + app tests pass → `grep -rn '"Test"' ios/Boop ios/BoopKit/Sources`
  shows no visible tab label left → commit `feat(ios): the fifth tab is Atlas (mezo-r36n9.612.5)`

### Task 14: The screens the chat may open

**Files:**
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/chataction/service/OpenScreenActionHandler.java:17-20`:
  remove `test`; add `Map.entry("atlas", "Atlas")`, `Map.entry("egeszseg", "Egészség")`
- Modify: `backend/.../feature/chataction/tools/ProposeTools.java:452-455` (the model's list and wording)
- Modify: `PorcelanShell.openScreen` (:279): `atlas` → `open(.tab(.test))`; `egeszseg` → `push(.egeszseg, on: .ma)`;
  an old `test` → `open(.tab(.naplo))`; `ios/Boop/Porcelan/Chat/PChatCards.swift:128-137` and
  `ios/Boop/BoopChat/ChatActionCard.swift:133-140`: symbol, hue and title for `atlas` and `egeszseg`, `test` kept as Napló
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/chataction/service/ChatActionPlanIT.java` (:230);
  `ios/BoopTests/OpenScreenTests.swift` (extract the name → action mapping of `openScreen` into a pure
  `func screenTarget(_ name: String) -> ScreenTarget?` so it can be tested)

- [ ] **Step 1: Failing tests**: backend `testOpenScreen_shouldOfferAtlasAndEgeszseg_andNotTest`; phone
  `atlasOpensTheFifthTab` · `egeszsegOpensThePageOnMa` · `oldTestCardOpensNaplo` · `unknownScreenDoesNothing` ·
  `alvasOpensTheSleepPageOnMa`.
- [ ] **Step 2: fail** · [ ] **Step 3: implement** · [ ] **Step 4: backend focused (`ChatActionPlanIT,ArchitectureTest`) + app tests pass**
- [ ] **Step 5: Commit** `feat(chat): the chat opens Atlas and Egészség, an old Test card opens Napló (mezo-r36n9.612.5)`

### Task 15: Docs, the full check, the merge

- [ ] `docs/features/boop-ios.md` (the tab map, Napló, Ma · Egészség, Alvás, the hub), the companion and chat-action
  feature docs, the feature-index rows, `docs/IZLES.md` („Így néz ki most az app”, and the lines the owner gave at
  the look OK), `docs/milestones/roadmap.md` (a dated entry), `14-decisions.md` (O1, O2, C1–C13 with his words, the
  superseded numbers marked), the `atlas` skill's slice map; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs`.
- [ ] **The one full verification round** against spec §11: every row of §6.1–6.5 ticked with a still or a VoiceOver
  read (count per table reported); nothing in two places; `design-taste` matrix for the five screens (SE and Pro Max,
  default and largest text, empty / partial / full) with no *súlyos*; reduced motion; offline; kit + app tests;
  backend focused + `ArchitectureTest`.
- [ ] **Independent review** on the most capable model, fresh context: the S5 diff plus what earlier slices' reviews
  did not see. Fix Critical and Important; minors become bd issues.
- [ ] Fetch, rebase, decision numbers, rerun what the incoming changes touch, `--no-ff` merge, push, delete the branch.
- [ ] `deploy` green, version live; install on the phone; walk the five screens on the phone.
- [ ] `bd close mezo-r36n9.612.5 mezo-r36n9.612`; `node scripts/check-beads-backup.mjs --fix` → commit;
  `git pull --rebase && bd dolt push && git push`; delete the spike branches and the session's simulators.
- [ ] Hungarian final report: merged / deployed / installed stated separately, „Eltérések a tervtől”, what was not checked.

## Kész, ha…

Spec §11, in full, is this plan's done-list; each slice's own list is in its bd issue (`.612.1`–`.612.5`).
Tick only with evidence (a test run's tail, a still, a VoiceOver read, a production read).
