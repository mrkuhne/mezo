# Atlas: „Párom” — cycle tracking and tips for the partner — design spec

Date: 2026-12-30 · Epic: `mezo-r36n9` · Issue: `mezo-r36n9.607` (step 1 `.607.1` with the AI trap
`.607.1.1`, step 2 `.607.2`, step 3 `.607.3`) · Decision: #TBD · Size: large (several screens, new data, two accounts). OKs: **this spec, given 2026-12-31** („Jó így”,
with her detailed entries staying on her phone, §5), then per step the look together with the plan. Nothing is built.
Step 1's look and plan:
[`2026-12-31-atlas-parom-1-par-kartya.md`](../plans/2026-12-31-atlas-parom-1-par-kartya.md), waiting for its one OK.

## 1. What and why

- **Goal:** Atlas helps him be good to his partner day by day: roughly where she is in her cycle, one concrete idea,
  and it learns what works for *her*.
- **His words:** „egy feature ami emlékeztet hogy hogy bánj a paroddal a ciklusa fázisa szerint és ezáltal kell ciklus
  követés és páros funkció” · „abból indulnék ki hogy neki is lesz Atlas appja” · „lehet egybol már C kene és A-rá
  opciót adni, ha valakinek a párjának nincs Atlas appja”.
- **Decided with him (2026-12-30):** the two-app mode is the target; entering it himself is the option when the partner
  has no Atlas; when linked he sees by default the stage, roughly the next period, and the tip („Mehet”).
- **Two modes, one card:**
  - **Solo:** the partner has no Atlas. He enters the start days, with the partner's knowledge.
  - **Linked:** both have Atlas. The partner tracks on their own phone and decides what he sees.

## 2. Principles

1. **An estimate, never a verdict.** Ranges and „valószínűleg”. No sentence says what mood she is in.
2. **The person outranks the stage.** Order of tips: what she asked for, then what worked before, then general ideas.
3. **Her data is hers.** Only she can create or widen sharing. Pausing and ending look the same to him as having no data.
4. **Nothing alarming goes to him:** no late-period, missed-entry, fertile-day or symptom notice, in any setting.
5. **Not birth control and not medical advice.** Said once at setup and behind the info button.
6. **Wording works for any couple.** The partner's name is used; the texts assume no gender of the reader.

## 3. The content list

Marks: *kiemelt* (the one lead) · *elöl* · *ajtó mögött* · *elhagynám*.

### 3a. Card on Ma (only when the feature is on)

| Information or action | Place | In a sentence |
|---|---|---|
| Today's idea | kiemelt | One sentence he can do today |
| The stage, in everyday words | elöl | „Valószínűleg a menstruáció előtti napok” |
| Opens the Párom page | elöl | The whole card is the door |
| Day number („19. nap”) | elhagynám | It suggests a precision we do not have |

### 3b. The Párom page

| Information or action | Place | In a sentence |
|---|---|---|
| Today's idea, with „Bejött” · „Nem jött be” · another one | kiemelt | This is what it learns from |
| The cycle as a ring, with today on it | elöl | The stage is read from the drawing |
| Next period as a range | elöl | „Várhatóan január 12–16.” |
| „Ma jött meg neki” | elöl, solo only | One tap; an earlier day can be picked |
| The partner's message to him | elöl, linked only | Shown only while there is one from today |
| What worked so far | ajtó mögött | Ideas marked „Bejött”, by stage |
| What Atlas knows about the partner | ajtó mögött | Existing facts learned from chat, same edit and forget |
| Earlier start days, fix or delete | ajtó mögött, solo only | Dates only |
| How the estimate works, what it is not good for | ajtó mögött (info) | Principle 5 |
| Notification switch, turn off, delete everything | ajtó mögött (settings) | Delete is final and says so |
| Her symptoms, mood, notes, fertile days | elhagynám | Never on his side by default; see 3d |

### 3c. The partner's own page: Ciklus, under Test

| Information or action | Place | In a sentence |
|---|---|---|
| Where I am now, and the next period as a range | kiemelt | The same ring |
| „Ma jött meg” · „Vége” | elöl | One tap; past days can be fixed |
| How I am today: a few symptoms and a note | ajtó mögött | Optional, never asked for daily |
| My earlier cycles and their length | ajtó mögött | A paged card |
| Read from Apple Health | ajtó mögött (settings) | Asked only of someone who turns the feature on |
| „Nincs rendszeres ciklusom” | ajtó mögött (settings) | Hormonal contraception, pregnancy, breastfeeding, menopause: no reason has to be given |
| What my partner sees | elöl, linked only | Opens 3d |

### 3d. The partner's sharing page

| Information or action | Place | In a sentence |
|---|---|---|
| „Ezt látja most”: his card, exactly | kiemelt | No surprise about what is shared |
| Csak a tipp · Szakasz és tipp (default) · A közérzetem is | elöl | One choice; the third adds only the symptoms she ticked, never the note |
| „Ezt üzenem neki” | elöl | Ready sentences or her own: „ma fáradt vagyok, ölelés kell” |
| Szünet | elöl | One tap |
| What helps me, by stage | ajtó mögött | These come first among his tips |
| End the link | ajtó mögött | Takes effect at once, he gets no notice of it |

## 4. How it behaves

**Setting up solo.** Account sheet → „Párom” → name (or an existing person marked as partner) → „Tud róla, és rendben
van vele” (without it the feature does not start) → the last start day, optionally earlier ones → regular cycle: yes / no.

**Linking.** She turns on Ciklus, picks the sharing level, sees the preview, and sends a one-use code that expires. He
enters it. One link per person. He can ask to be linked only outside the app: the app gives him no button that nags.

**From solo to linked.** After linking, the start days he entered are offered to her: *Átveszem* or *Nem kell*. Either
way his copy is deleted; from then on only what she shares exists on his side. His own feedback on tips stays his.

**After the link ends** he sees „Most nincs megosztott adat”, the same as for a pause or no data. Solo does not switch
itself back on.

**Stages:** menstruáció · az azt követő napok · a ciklus közepe · a menstruáció előtti napok. „Ovuláció” is not named on
his side (app estimates of that day are poor, §6, and it reveals fertility).

**Estimate** (pure function, one implementation, BoopCore; **starting numbers, not measured**): the median of the last 6
cycles, 28 days until there are 2; the range follows the person's own spread, at least ±2 days. When the range has passed with no
new start: „Most nem tudom, hol tart”, with no lateness shown and no alert. „Nincs rendszeres ciklus” → no ring, no
stage; the tips keep working from what she asked for and what worked.

**Tips** are a hand-written Hungarian set, tagged by stage and kind (food, chore, quiet, together, words), at most one a
day, and not the same one twice within two weeks. **No AI in the first round:** no running cost and nothing of hers goes to an
AI provider. „Nem jött be” lowers that kind in that stage; „Bejött” raises it („Múltkor ilyenkor jólesett neki, hogy te
főztél”).

**Notification:** at most one per stage change, between 08:00 and 21:00, inside the existing daily cap. Lock-screen text
is neutral: „Van egy ötletem mára.” It never names the partner or the cycle.

## 5. Where the data lives

| Data | Where | Who can read it |
|---|---|---|
| Start days he entered (solo) | Server, his row, tied to the partner person | He |
| Her entries, symptoms, notes | **Her phone only**, plus her own Apple Health if she allows it | She |
| The shared summary: stage, date range, chosen level, today's message, ticked symptoms | Server, one row per link, overwritten | She and he, through one checked path |
| Feedback on tips | Server, his row | He |

- **Why her entries do not go to the server:** he operates it and could technically read every row, so „ő dönti el, mit
  lát” would not be true. *Price:* without Apple Health her history is lost with a lost phone, and her Atlas cannot
  talk about her cycle in chat. The app must tell her about the first at setup.
- The summary itself is readable by the operator, and it holds only what she chose to show him.
- **Not in chat, on either side, in the first round.** Prompts are kept in logs and memory, so it would survive a revoke.
  If he mentions her cycle in chat himself, that must not be stored as a health fact about *him* (§7).
- Deleting an account ends the link and deletes the summary (`mezo-r36n9.513`).
- Recording a third person's health data needs a **legal check before anyone outside the two of them uses it**.

## 6. Prior art

Flo's, Clue's and Natural Cycles' help pages were seen only as **search summaries**; Apple's pages were opened.

- **Adopted:** she makes the code, he gets a read-only view, she stops it alone (Flo, Clue Connect, Natural Cycles).
  <https://help.flo.health/hc/en-us/articles/19872048333972-What-data-will-be-shared-with-my-partner> ·
  <https://support.helloclue.com/hc/en-us/articles/29049992708509>
- **Rejected:** the calendar with fertile days they share. Ours is narrower: stage, range, tip.
- **Phase does not decide mood:** a review of 47 daily-rating studies found no clear evidence of a premenstrual negative
  mood in the general population; a smaller group is strongly affected. <https://pubmed.ncbi.nlm.nih.gov/23036262/> → principle 2.
- **Cycle length:** median 28 days, 5th–95th percentile 22–38, over 165,668 cycles.
  <https://www.medrxiv.org/content/10.1101/2022.09.30.22280382v1> → ranges.
- **Ovulation day in apps:** at most 21 % accurate. <https://www.tandfonline.com/doi/full/10.1080/03007995.2018.1475348>
- **Apple Health:** an app cannot tell a refused read from no data, so there is one neutral empty state; we found no way
  for an app to read another person's Health data. App Review 5.1 asks for consent, easy withdrawal and no advertising use.
  <https://developer.apple.com/documentation/healthkit/hkhealthstore/authorizationstatus(for:)> ·
  <https://developer.apple.com/app-store/review/guidelines/>
- **FTC v. Flo:** health data reached advertising firms → no third-party analytics near this data.
- No source checked for how contraception or perimenopause affects estimates; the switch in 3c follows general knowledge.

## 7. Codebase terrain

- **People:** `feature/people/entity/PersonEntity.java` has `relationship = partner` and no link to an account; facts in
  `PersonFactEntity`. iOS shows people only in `Porcelan/Tudas/PTudasPage.swift` and cannot create one → the setup needs it.
- **Accounts:** invites are registration codes only. Every row belongs to one user (`OwnedEntity`, `OwnershipGuard`), and
  no two normal accounts share anything → a link table, one read path that returns only the summary, an ADR, and
  isolation tests for unlinked, pending, paused, narrowed and ended links. `OwnershipGuard` is not loosened.
- **Health:** `BoopCore/Health/HealthKitReader.swift` has one global `readTypes` and no write permission. Adding the
  menstrual type there would ask **every** user, and `HealthSync` would upload it → a separate, phone-only reader. Saving
  into her Health needs a write permission, new for this app.
- **Ma:** `Porcelan/Ma/PMaPage.swift`, a conditional card like `PMaMozgasCard`. Switches: `Keret/PAccountSheet.swift`.
  Page to copy: `Porcelan/Testadatok/PTestadatokPage.swift`; `Test/PAlvasPage.swift` for stages.
- **Notifications:** local ones work. Server push is not live as far as the repo shows (`mezo-r36n9.19`), so in linked
  mode a message or a revoke reaches his phone when his Atlas next refreshes. Pending tips are queued only a few days
  ahead, and the text is neutral.
- **AI trap:** `OpenAreas` opens the `health` area for any food or training question, so „megjött neki” learned from chat
  could be told back as if it were about him → recognise cycle words and keep them on the person (step 1).
- **Others:** `ResetDatabase` truncate list, `api/generate/merge.yml`, contract sync, the server-wide „today” (stage is
  computed on the phone), and „cycle” already means medication and mezociklus → the package is called `partner`.

## 8. Steps

| Step | What he gets | Needs |
|---|---|---|
| **1. Pár-kártya** (solo) | Ma card, Párom page, setup, tips that learn, one notification per stage | server + app |
| **2. Ciklus** | The partner's own page under Test, Apple Health | app only; Atlas on the partner's phone |
| **3. Összekapcsolás** | Code, sharing page, message, handover | server + app; account deletion first (`.513`) |

Each step ships on its own, with its own look and plan OK. Before step 2 goes on a second phone, the paid Apple team has
to be settled (`mezo-r36n9.19`): the free one needs a reinstall every week. Paid membership is a yearly cost he
already agreed to in decision #3; whether it is active was not checked.

**Not in this round:** AI-written tips, chat about the cycle, pregnancy mode, fertile days, shared calendar or lists,
more than one partner, temperature-based refinement, Watch and widget.

## 9. Kész, ha… (whole feature; each plan makes its own)

- Solo and linked show the same card from the same summary shape; the estimate has unit tests for 0, 1, 2 and 6+ cycles,
  irregular cycles and a passed range.
- He can never read more than the chosen level: isolation tests for every link state, and no raw entry in any response.
- Pause, end and no data look identical to him, also after a cold start and offline.
- „Delete everything” leaves no row and no pending notification.
- Nothing about the cycle in AI prompts, logs, or on the lock screen.
- Empty, loading, error and offline states; smallest iPhone at the largest text; VoiceOver; swipe-back; reduced motion.
- `docs/features/` page, ADR for reading across accounts, milestone entry.
