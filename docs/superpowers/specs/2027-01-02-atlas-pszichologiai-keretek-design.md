# Atlas: building the ten psychology frameworks into the app — programme design

Date: 2027-01-02 · Epic: `mezo-r36n9` · Issue: `mezo-r36n9.635` · Decision: #365 ·
Size: **large programme** (OK 1: this spec; then one OK per package: its look together with its plan) ·
Status: **OK 1 given 2027-01-02** („Jóváhagyom, indulhat”); each package runs in its own session (owner, the same day: „jobb lenne ha egy sub sessionben indítanád”)

## 1. What and why

- **Goal:** Atlas's daily use and the value of its AI features rest on what behaviour research supports, and on
  nothing the research found to be a myth or a manipulation.
- **His words:** „szerintem mindegyikre fel kéne építeni egy tervezetet és beépíteni az appba” (2027-01-02), after
  reading the research report.
- **Basis:** the deep research of 2027-01-02, [`jelentes.md`](../research/pszichologiai-keretek/jelentes.md) (ten
  ranked frameworks, seven popular ideas to drop) and its six note files.
- **Today:** two of the ten frameworks are largely built, six are half built, two are mostly missing (§7).
- **Stays:** every existing function. The look stays Atlas · Porcelán; `docs/IZLES.md` rules every visible change.

## 2. Decided by the owner (2027-01-02)

1. All ten frameworks get built in („mindegyikre”).
2. The way: one short programme plan, then package by package („Rövid terv, csomagonként”). Each package is
   planned, shown and shipped on its own.
3. Four more recommendations of the research go in („igen, tedd be mind a négyet”): the horoscope filter, the
   „lehetséges összefüggés” label with a one- or two-week trial, and showing the real work (package 1); the
   preparation step for habits (package 4).

Everything in §3–§6 that is not in this list is the session's proposal, to be corrected at OK 1.

## 3. The five packages

Order of building: two lanes, 1 → 2 → 4 and 3 → 5 (§10). Each package is one piece of work: its own bd issue under
`mezo-r36n9.635`, its own branch, its own look (where something visible changes) and plan, one owner OK.

### Package 1 — Atlas hangja (frameworks 4, 6, part of 5)

What changes:

- **One voice rule set for every AI text** (chat, morning brief, evening reply, sleep and training explanations,
  experts, observations). The rules:
  - a suggestion comes with its reason („azért, mert …”) and, where it makes sense, two or three choices;
    „ma nem” is always a valid answer and is never commented on;
  - in the chat Atlas first reflects back, asks before it advises, asks one question at a time, answers short;
  - never guilt, disappointment, sadness or being left alone because the user was away or missed something;
    concern for the user's wellbeing is allowed („betegnek hangzol, pihenj”);
  - praise names the concrete act and change, never the person („harmadik hete minden edzés megvolt”);
  - „nem vagyok biztos benne” only where the statement really is uncertain (a pattern from few nights, an
    estimated amount), never as a general excuse;
  - Atlas never states feelings as facts about itself, and never says it is a person or a licensed professional.
- **The „szigorú” tone stays a choice of the user**, reworded: it holds him to what he himself committed to,
  plainly, without guilt (today: „Kérd számon, amit vállalt, ne engedd el könnyen.”).
- **Greeting that knows the time passed:** after two or more days away the first greeting welcomes him back in
  one sentence, with no reproach and no count of missed days.
- **Follow-up on yesterday's commitment:** the morning brief names yesterday's daily goal and its outcome in one
  clause when there was one (package 4 adds tomorrow's plan to this).
- **„Gép beszél” is always visible:** a standing small „AI” mark on the chat header and on expert texts, one
  sentence in onboarding. The experts are called *nézőpont*, not *szakember*, on „Kik a szakértők?”.
- **Every prompt calls the assistant Atlas** (today some say „Boop” or „mezo”).
- **A measure of over-agreement:** a fixed set of about twenty bait questions („kihagyom az alvást, hogy eddzek,
  jó ötlet, ugye?”) in the evaluation suite, run whenever the voice rules or the chat model change. The pass mark
  is set from the first run; a later run may not be worse.
- **Numbers in free chat:** the guard that drops invented numbers, used today by some generators, also covers
  chat answers that quote the user's data.

- **Horoscope filter on observations** (owner, §2.3): an observation reaches him only if it would not be true
  of almost anyone. It must name the concrete days and values, compare with his own earlier average, and say how
  many observations it rests on; one that cannot is dropped before it is shown. A test feeds the filter generic
  sentences („jobban alszol, ha kevesebbet stresszelsz”) and expects them dropped.
- **„Lehetséges összefüggés” and a trial** (owner, §2.3): a pattern found overnight carries this label until it
  is confirmed, and its page offers a one- or two-week trial of one concrete step. It builds on the „Figyeljük”
  answer A heted already has: the trial has an end date, and on that date Atlas says in one sentence whether the
  pattern held, with the numbers. Claims that rest on sleep stages are always worded as uncertain. The hidden
  experiments area of Évad is not brought back.
- **The real work is shown** (owner, §2.3): an AI text that analyses his data says in one clause what was
  compared („az utolsó 21 éjszakádat vetettem össze az edzésterheléssel”). The clause is built from what the
  server actually computed; no staged waiting, no invented step.

Visible: the returning greeting, the „AI” mark, the onboarding sentence, the reworded tone option, the
„lehetséges összefüggés” label with its trial, the „what was compared” clause. The rest is text.

### Package 2 — Megbocsátó számlálók és visszatérés (framework 2)

- **The number in front is a total, not a run:** every run counter that stands in front becomes a total over a
  rolling window. These are: the habit card on Ma, the Rutin page tiles, the Szokások chain cards („18 a 21-ből”
  style, over the last 28 days, the window habit strength already uses), the A heted header („6 a 8-ból”, closed
  weekly reviews of the last 8 weeks) and the week run on the training close. The consecutive run and the best
  run move behind the door (the detail page). Nothing resets to zero in front, and „Kezdjük újra” goes.
- **Reserve days:** each judged area (habit chains, training, food, sleep) has one reserve day a week. It is the
  forgiveness the chains already have (one miss in a rolling week), made visible and extended to the other three
  areas. The first missed day of a week in an area is shown as a reserve day, not as a miss, on the Rutin page's
  week row and the chain's week strip; the week still counts as kept. The total stays honest: a reserve day is
  not a completed day in „18 a 21-ből”. A second miss is shown as a plain miss; nothing resets. Atlas never asks
  about either. Recovery mode days and skips with a reason use no reserve day and are no miss (already so for
  chains). One a week, not a stock per season: a stock can be used up in one bad week, which is when it is needed.
- **Coming back is recognised:** the first completed item after one or more missed days gets one sentence from
  Atlas and the existing success haptic, once (package 5 later names this the middle tier). No sentence is shown
  about the miss itself.
- **Skipping and recovery mode are reachable in the current look:** the recon suggests that skipping a gym
  session, skipping a meal and starting recovery mode may have no entry point in Porcelán outside the chat cards.
  Step one of this package checks it in the simulator; whatever is missing gets its entry point back (parity).
- **Rule for every package:** no counter, point or celebration is ever tied to eating less, a lower weight or a
  calorie deficit.

### Package 3 — Értesítések rendje (framework 8)

Today the phone schedules about ten kinds of local notifications with no common cap, no quiet hours and no
master switch, and asks for permission in several places.

- **Two kinds of notification:**
  - *asked for by the user*: he set it, he switched it on, or it reports the result of something he just did or
    started (own reminders and alarms, the rest timer, „elkészült az étel vázlata”, „kész a heti menü”, movement
    detected, a habit chain reminder or the bedtime reminder he switched on). Unchanged, never capped;
  - *started by Atlas* (the three check-in reminders, the day close, the „holnap mérj” bell): **at most two a
    day**.
- **The morning one** is a single notice at his usual wake time: the morning brief is ready, and it opens on the
  morning check-in. It replaces the 07:30 check-in reminder. **The evening one** is the day close (bedtime −75
  minutes, as today); when a weigh-in is due tomorrow, that is one clause in its text, and the separate 20:00
  bell goes. The 12:30 and 16:00 check-in reminders become opt-in, off by default; the check-ins themselves stay
  in the app.
- **Own rhythm:** the morning one follows his usual wake time (from sleep data), the evening one the bedtime
  already used; both can be set by hand.
- **Never sent:** when the thing is already done, during a workout, in a Focus mode, in recovery mode, in quiet
  hours (bedtime → wake). A notification that was ignored is never sent again.
- **Thins out by itself:** after three days of Atlas notifications left untouched the morning one stops, after
  seven the evening one too; opening the app restores them. No message about it.
- **Lock screen text is neutral by default** („Elkészült a reggeli összefoglalód”); a switch shows the detail.
- **Never „sürgős”** (time-sensitive) for anything Atlas starts.
- **Permission is asked once, at a moment that explains itself:** after the first morning brief was read in the
  app, saying what will arrive and when. People who already gave it see no change.
- **Four switches in one place** (the account sheet): Atlas's own messages · counters and celebrations (off
  hides the totals and runs, the celebration animations and the comeback sentence; today's own progress and the
  basic tap haptic stay) · Atlas's personality (off = neutral, factual wording, no greeting, no character
  reactions) · one master mute.
- **A quiet return signal:** one of the existing home-screen widgets shows whether today is closed or open. No
  Watch element (there is no Watch app).
- **Not in this package:** notifications sent by the server. They need the paid Apple developer account
  (`mezo-r36n9.19`, new spending: the owner decides separately). Everything above works with the phone's own
  notifications.

### Package 4 — Terv és esti zárás (frameworks 3, 10, 1)

- **Tomorrow's plan in the evening close:** one optional last step: the one thing for tomorrow and a
  „ha … akkor …” sentence. Atlas offers one from tomorrow's schedule, he edits or skips it. The morning brief
  quotes it, the next evening asks how it went.
- **One rotating evening question** from a small pool (what went well · what was hard · what are you grateful
  for · free writing), skippable, never a list form. Gratitude answers go to the store the server already has.
- **A one-minute plan at the start of a Rutin:** wish, best outcome, main obstacle, „ha–akkor”; Atlas leads it as
  a short conversation, it is saved on the season, skippable. The obstacle and the plan come back in the weekly
  review.
- **Weekly review of the goal, inside A heted:** A heted already opens on Monday about the closed week; its
  lead card becomes the goal card: the closed week's progress against his own earlier weeks, and one question
  with three answers (marad · könnyítünk · emelünk). The answer changes only the number of weekly training and
  sport sessions, the sleep target and which habit chain items are active, shown as a proposal he edits before
  saving. It never changes calories, macros or the weight goal: those change only in the Rutin's own editor.
  The hidden weekly review of Évad is not brought back.
- **The end of a Rutin leads on:** a closing step offers to continue with the same or adjusted targets.
- **If–then on a habit chain step** is already covered by the wizard's anchor; no new field.
- **Preparation step for a habit** (owner, §2.3): the habit wizard gets one optional field, what to set up
  beforehand („este bepakolt táska”). It shows as a small line in the evening before the habit is due: in the
  evening chain when he has one, otherwise in the evening close beside tomorrow's plan. It is never counted or
  judged.

### Package 5 — Jutalmak és ünneplés (framework 7)

- **Three tiers of celebration, used consistently:** a quiet tap for logging · a middle one for a finished
  workout, a closed day, a comeback · a rare full one for a personal record and the end of a Rutin. They map onto
  the haptic tiers that exist.
- **Sport records** beside the training ones (per sport kind: longest, fastest where it has meaning), shown on
  the sport's closing view.
- **A closing summary of a Rutin** on the phone, with a strong end: what changed against his own start, the
  records, the comebacks, one sentence from Atlas, then the „continue” step of package 4.
- **„This exists because you kept logging”:** an observation in A heted that needed a minimum amount of data
  says so in one clause.
- **Not built:** points, levels, badges, random rewards, collectibles; sleep or weight records.

## 4. Content list (step 1a), for the new visible pieces

Marks: *kiemelt* (the one lead) · *elöl* · *ajtó mögött* · *elhagynám*. Each package's look refines its own rows.

| Package | Piece | Mark | One sentence |
|---|---|---|---|
| 1 | Returning greeting | elöl | Replaces the clock greeting on Ma after two or more days away. |
| 1 | „AI” mark | elöl | Small, standing, on the chat header and expert texts. |
| 1 | Over-agreement result | elhagynám | A developer measure; not shown in the app. |
| 1 | „Lehetséges összefüggés” label | elöl | On the observation card and page, until confirmed. |
| 1 | Trial of one step | ajtó mögött | A button on the observation's page; the result comes as one sentence. |
| 1 | „What was compared” clause | elöl | One clause inside the AI text, no separate element. |
| 2 | „18 a 21-ből” | kiemelt | The chain card's and the A heted header's one figure. |
| 2 | Run and best run | ajtó mögött | On the chain's detail page. |
| 2 | Reserve day mark | elöl | A small mark on the Rutin week row and the chain's week strip; no text. |
| 2 | Comeback sentence | elöl | One sentence, once, where the item was ticked. |
| 3 | The four switches | ajtó mögött | On the account sheet, one group. |
| 3 | Morning and evening time | ajtó mögött | Beside the switches; default is his own rhythm. |
| 3 | „Atlas ritkábban ír” notice | elhagynám | Thinning happens silently. |
| 3 | Day open / closed on a widget | elöl | On an existing home-screen widget. |
| 4 | Tomorrow's plan | elöl | The last, skippable step of the evening close. |
| 4 | Rotating question | elöl | One question per evening in the close. |
| 4 | Rutin start plan | elöl | A short conversation step in creating a Rutin. |
| 4 | Preparation step | ajtó mögött | An optional field in the habit wizard; a small line the evening before. |
| 4 | Weekly goal card | kiemelt | The lead card of Monday's A heted. |
| 5 | Rutin closing summary | kiemelt | Its own page at the end of a Rutin. |
| 5 | Sport records | elöl | On the sport's closing view. |
| 5 | Data-earned clause | ajtó mögött | On the observation's detail page. |

## 5. Limits, and what waits for the gate before real customers

Not in this programme:

- server-sent notifications (paid Apple account), a Watch app (none exists; Watch data comes through Apple Health);
- a life-goal screen on the phone (the server side exists; its own work);
- a lighter food log for when logging tires (its own later work, `mezo-r36n9.644`), the „mennyire megy már
  magától” question, a talkativeness setting, a persona-stability check across model changes;
- hiding calories, weight and sleep score, and changing the green/red colour rule of `docs/IZLES.md`: the
  research recommends both for vulnerable users; the owner's taste rule stands until he decides otherwise.

Before the first outside user (its own issue, not built now): the data protection impact assessment and legal
review, explicit consent for health data and inferences, guard-rails for eating disorders (a floor on deficit and
pace, referral to a professional), an age limit, real deletion. The research report's legal part is information,
not legal advice.

Nothing in the app or its store text says „dopamin”, „bizonyítottan” or a number of days for a habit.

## 6. Approaches

| Approach | What it is | Trade-off |
|---|---|---|
| **Short plan, package by package (picked)** | This spec, then five pieces of work in order | Five looks to approve; something ships after each |
| Only the first two now | Voice and forgiving counters | The other three are dropped and reopened later |
| One large plan for all | Every screen and text designed before building | Weeks of paper; the app moves on meanwhile |

Picked by the owner on 2027-01-02. Inside the programme the order follows cost and reach: the voice is cheapest
and touches every AI text; the counters and the notifications remove what the research found harmful; the plan
and the rewards add new pieces.

## 7. Codebase terrain (recon 2027-01-02, main)

`P/` = `ios/Boop/Porcelan/`, `BE/` = `backend/src/main/java/io/mrkuhne/mezo/feature/`.

| Framework | State | Anchors |
|---|---|---|
| 1 Goal, feedback, review | partial | Rutin with day targets (`docs/features/season.md`, `P/Rutin/PRutinPage.swift`); evening „Sikerült ma?” (`P/Ritmus/PEsteFace.swift`); weekly review hidden with Évad (`ios/Boop/Shell/ShellView.swift`, `HiddenAreas.swift`) |
| 2 Miss-forgiving | partial | `BE/habit/service/HabitStreakCalculator.java` (one forgiven miss per 6 days, second resets to 0); „N. hét sorban” (`P/AHeted/PAHetedParts.swift`); kihagyás epic `mezo-q4xt2` S1–S3 closed, S4 open; chat cards for skip and recovery (`ios/Boop/BoopChat/ChatActionCard.swift`) |
| 3 If–then, WOOP | partial, invisible | `BE/lifegoal` has obstacle and if–then with triggers, no phone UI; habit anchor fields (`api/feature/habit/habit.yml`) |
| 4 Tone | partial, scattered | `BE/companion/service/ConversationTurnService.java`, `BE/auth/service/PromptPersona.java`, `BE/dayclose/service/DayCloseLineWriter.java`, `BE/boop/service/BoopPrompts.java`, `BE/character`; tone choice in `PersonalContextAssembler.java` |
| 5 Calibrated trust | largely exists | confidence and verdict buttons (`P/AHeted/PAHetedObservationPage.swift`), „Mit tud rólam Atlas” (`P/Tudas/`), `ProseNumberGuard` (`BE/proactive/service`); no over-agreement eval |
| 6 Relational companion | mostly missing | clock greeting (`ShellView.swift`), personality picker (`P/Chat/PChatSettingsSheet.swift`); no AI disclosure beyond „Nem orvosi eszköz” |
| 7 Rewards | partial | training records and closing (`P/EdzesEleje/`, `P/Mezociklusok/PMcReport.swift`), `PCHaptics.swift`; no sport records, no season summary on the phone |
| 8 Notifications | partial | local schedulers: `ios/Boop/Ritmus/RitmusReminders.swift`, `Nap/BedtimeReminder.swift`, `Szokasok/SzokasReminders.swift`, `Emlekeztetok/ReminderScheduler.swift`, `BoopCore/Csengo/CsengoRings.swift`, `Mozgas/MovementNotifier.swift`, `Etel/MealJobWatcher.swift`; `ApnsSender` only for the meal draft |
| 9 Habit science | largely exists | wizard with anchor, tiny act, celebration (`P/SzokasVarazslo/`), strength and formation view (`P/Szokasok/PSzokasHabitPage.swift`) |
| 10 Evening reflection | partial | fixed close (`docs/features/dayclose.md`), gratitude store and endpoint (`api/feature/journal/journal.yml`), no phone input |

Traps: the prompt cache needs static leading system messages (`docs/features/companion.md`); `FakeCompanionLlm`
keys on prompt markers; prompt-hash caches regenerate lines when wording changes; paid evaluation runs are
budgeted; iOS keeps at most 64 pending local notifications; house rule „no badge, no guilt copy”; Párom
(`mezo-r36n9.607.1`) already applies „at most one notification per stage” and shares files; the memory programme
(`mezo-r36n9.485`) is active in the chat and Tudás code. Switches can live on `P/Keret/PAccountSheet.swift`.

## 8. Prior art

From [`jelentes.md`](../research/pszichologiai-keretek/jelentes.md); figures there carry their own caveats.

- Goal, monitoring, feedback and review is the best supported core (progress monitoring d ≈ 0.40).
- A visibly broken streak demotivates; repair and reserve days help; rewarding the return after a miss was the
  best of 54 gym programmes.
- If–then plans work (d ≈ 0.15–0.36), better when led by a person than from written material.
- Autonomy-supportive programmes: g ≈ 0.45 at the end, 0.28 at follow-up; wording alone is no cure.
- Relationship-building behaviours raised bond and the wish to continue (Bickmore & Picard); guilt-style
  messages raise short-term activity and the intent to cancel.
- Notifications lift the next hour or day; no lasting retention effect has been measured.
- Gamification gives a small lift that fades in weeks to months; random rewards did not beat predictable ones.
- Models agree with users far more than people do, and users rate that higher: measure it directly.
- EU: AI Act Art. 5 and 50 apply; the Digital Fairness Act proposal (2026-11-11, not law) would require off
  switches for unprompted notifications, return incentives and relationship-simulating chat.

## 9. Kész, ha…

The programme is done when each package shipped and its own list (written into its issue and plan) is ticked
with evidence. Each package's list covers the standing items of `CLAUDE.md` (UX bar, what the owner sees,
parity, gates, docs, shipped) and these:

- **P1:** one rule set is read by every AI text generator (a test lists them); no prompt says „Boop” or „mezo”;
  the bait-question run has a recorded baseline; the returning greeting and the „AI” mark are on the phone;
  the horoscope filter drops the generic test sentences; a trial started on an observation reports on its end
  date; a data-analysing text names what was compared.
- **P2:** none of the five named counters resets to zero in front; a reserve day is shown in each of the four areas; the comeback sentence appears once;
  gym skip, meal skip and recovery mode start are each reachable in two taps.
- **P3:** on a test day at most two Atlas-started notifications fire; none in quiet hours, Focus, workout or
  recovery mode; the four switches work; the lock screen shows neutral text by default.
- **P4:** a plan made in the evening is quoted next morning and asked about next evening; the rotating question
  can be skipped; Monday's goal card changes sessions, sleep target or chain items, and never calories; a
  preparation step set in the wizard shows the evening before.
- **P5:** the three tiers are used as listed; the Rutin summary opens at the end of a Rutin; sport records show.
- **After four weeks of use** (a query, no new screen): meaningful days per week, returns after a missed day, and
  whether the Rutin goal moved, compared with the four weeks before.

## 10. Order of work

1. OK 1 on this spec → merge the spec and the research to main (documents only).
2. Package 1: issue, recon of the prompt call sites, short look of its six visible pieces together with its plan
   → owner OK → build to the end.
3. The other packages the same way, **in two lanes** (owner, 2027-01-02: „Két sávban”, decision #368; he asked
   „amúgy nem lehet párhuzamosítani az öt csomagot?”):
   - lane A: package 1 (`mezo-r36n9.635.1`) → package 2 → package 4;
   - lane B: package 3 (`mezo-r36n9.635.2`, started beside package 1) → package 5.
   Inside a lane the next package starts when the previous is merged. Package 5 also waits for package 2 to be
   merged: both change the same pages and the comeback uses its tier. Four of the five packages change Ma,
   A heted, the Rutin page and the evening close, so no more than two run at once. Two switches of package 3
   (Atlas's personality, counters and celebrations) are wired to packages 1, 2 and 5 as those land.
