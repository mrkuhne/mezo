---
name: atepites
description: Rebuild one area of the Atlas iPhone app in the final Atlas · Porcelán look, one page or feature per session, from the current code, without losing a function (epic mezo-r36n9.421). Use when the owner types /atepites with a page or feature ("/atepites Test · Súly", "/atepites beszélgetés"), asks to rebuild / re-skin a page in the new look ("építsük át", "Porcelán", "új kinézet", "átépítés"), or asks what is left of the rebuild ("/atepites" alone, "mi van még hátra az átépítésből").
---

# /atepites — the app moves to Atlas · Porcelán, one area per session

Talk to the owner in Hungarian business language (CLAUDE.md §Communication). He names a page or a feature; you find out
what it is today, cut a piece that fits one session, agree on what the prototype does not cover, show it in the
simulator, and after **one OK** build it to the end. Session frame: the `munkamenet` skill. Environment, parallel
sessions, shipping: the `atlas` skill. This file adds only what the rebuild needs.

Five files drive it, all in this folder:

| File | What it is | Who changes it |
|---|---|---|
| `kanon.md` | The final look: grammar, colours, frame, text rules, character, icons, motion | Only §10 (new patterns), at the end of a run |
| `terkep.md` | Every area of the app with its rebuild state, size and order | Every run, at start (claim) and end (done) |
| `kepek.md` | Every character scene, icon and object that exists, and how each is used in code | A run that adds a picture |
| `elso-valtozat.md` | What the first cut must already get right: the sorting table and the checks, from the owner's recurring corrections | A run that meets a new kind of correction (its §6) |
| `SKILL.md` | This procedure | Only when the owner changes how the rebuild works |

## 0. Standing decisions — do not re-litigate

- **Porcelán is the final look** (owner, 2026-12-18, #263). The five main pages, colours, character, graphics, icon
  world, text layout and design principles in `kanon.md` §1–§8 are settled. Do not propose another direction, a sixth
  hue, a different character or another header. The 14 earlier look experiments are closed; their branches stay.
- **Behind a switch** (owner, 2026-12-18, #264: „Kapcsolóval"). The new look ships inside the app behind a setting he
  can flip on his phone. Switch off = today's look, untouched. A rebuilt page that links to a page not rebuilt yet
  opens the old one. The old look is removed only in the closing run, on his word. **One honest exception:** between
  A1 and its own Alap run a main page shows the prototype's version, which lacks what main gained since 2026-12-13;
  the A1 report lists that per page, and the map marks those rows `előzetes` until their run.
- **Function is the truth, the prototype is the look.** The prototype was cut from the code of 2026-12-13 and covers
  five main pages. Where today's app has more, less or different content, **today's app wins**; the prototype only
  says how it looks. Never rebuild from the prototype's screens or from memory of them.
- **No function is lost** („úgy, hogy featuret nem veszítünk"): every control, input, route, sheet, state and
  VoiceOver label of the area exists after the run. Nothing is invented either.
- **The first cut is designed, not carried over** (owner, 2026-12-21, #292: „Mehet, A"). Parity means **reachable**,
  not „on the first screen": every shown data field is sorted *elöl* / *ajtó mögött* / *elhagynám*
  (`elso-valtozat.md` §2). What is in front is only what he opens the page for; a shown data field or text may be
  proposed for dropping and he decides at the look OK; a control, input, route or state is never dropped.
- **Only the named area changes.** No other screen, no server or API change, no data change. Something that needs the
  server becomes its own bd issue.
- **What the prototype does not solve is flagged and decided with him** („jelezni kell és megépíteni együtt"), never
  filled in silently.
- **The same character and the same icon family everywhere** (`kanon.md` §6–§7). **Pick from `kepek.md` first**:
  183 character pictures, 48 clay icons and 11 objects exist; most subpages already have their scene.

## 1. Start of a run

1. `munkamenet` *kezdés* (red main first, running sessions, at most two works in progress), then read `kanon.md`,
   `terkep.md`, `kepek.md`, `elso-valtozat.md` and `docs/IZLES.md`.
2. **No area named** → show the map's state in one short table (kész · folyamatban · hátra, x of y) and recommend the
   next area from its order. Stop there.
3. **Find the area in the map.** It may be part of a wider row: then split that row. Not there at all → first check
   `ios/Boop/Shell/HiddenAreas.swift`: a hidden area gets no row and is not rebuilt (say so). Otherwise it is new
   since the map was written: add its row.
4. **Alap first.** Nothing can be built before **A1** (the kit, the pictures and the switch are not on main without
   it). A subpage, sheet or feature of a main page also waits for **that page's own Alap row** (A2–A6); the frame,
   the chat and sign-in rows need only A1. If the order is not met, tell him in two sentences and offer the Alap row
   that is next instead.
5. **Someone else on it?** `bd list --parent mezo-r36n9.421 --status in_progress`; an area another session holds is
   not yours. The shared kit (`ios/BoopKit/Sources/BoopDesign/Porcelan/`), the shell (`ios/Boop/Porcelan/PorcelanShell.swift`)
   the asset catalog's `Porcelan/` folder, the picture ledger (`assets/manifest/ledger.json`) and the „Állás" line of
   `terkep.md` are one-writer hot spots: list them under **Owns:** (paths or globs, in
   the issue's description, `atlas` skill §3) when you touch them.
6. One bd issue per run under `mezo-r36n9.421`, title „Átépítés — <terület>", with its **Owns:** list and the *Kész,
   ha…* list as acceptance; mark the map row `folyamatban` with the issue id.

## 2. Map the area as it is today

From the code on today's `main`, not from docs written before 2026-12-13 and not from the prototype. Dispatch the
`investigator` agent (sonnet) for anything above ~1,500 lines; read the entry files yourself. (`docs/CODEMAP.md` does
not know the Porcelán files before A1 regenerates it: read `ios/Boop/Porcelan/` directly.)

Write the result into the run's spec as three lists:

**Entries** — every place the area is opened from: a tab, a card or row on another page, the bell, the „+" panel, a
notification or widget link (`RitmusRouter`), a habit, the chat. With the switch on, **each** of them must land on the
new screen, also when the page it starts from is still the old one.

**Screens** — every main page, inner tab, pushed page, sheet, full-screen cover and wizard step of the area, each with
its Swift type and the states it really has (loaded · empty · loading · error · offline; past day and no profile
only where the area knows them).

**Parity list** — per screen, every control (what it does), every data field (where it comes from), every route out,
every visible string that carries meaning, every accessibility label, every AI part (generated text, proposal,
„miért?", memory, expert line). This list is the contract: each row ends the run reachable (*elöl* or *ajtó mögött*) with evidence, or dropped by the
owner at the look OK (§0, #292).

Also note what changed in the area since 2026-12-13 (`git log --since=2026-12-13 --oneline -- <paths>`) and whether
the prototype already has a Porcelán version (`ios/Boop/Porcelan/<Area>/`): then the run is a *sync*, and the diff
between that version and today's parity list is the work.

## 3. Cut a piece that fits one session

One run comfortably holds **one rebuild unit**:

- up to about **3,000 lines of existing view code**, or about **8 screens and sheets**;
- at most **two new patterns** (`kanon.md` §9) and about **5 new scenes** (10 pictures: man and woman);
- one hot spot at most (the kit *or* the shell, not both, unless the run is about them).

Bigger than that → split along the navigation: the page and its inner tabs first, then its pushed pages, then its
sheets and wizards. Write the parts that do not fit into the map as their own rows before you go on. Smaller areas that
share a parent page may ride together. Tell him in one table what this run covers and what stays for later.

## 4. What the prototype does not cover

Sort every row of the parity list into one of three:

| Kind | Meaning | What you do |
|---|---|---|
| **Megvan** | An existing Porcelán part shows it | Apply it; no question |
| **Új megoldás kell** | The canon has no pattern for it (a form, a wizard step, a long list with search, a chat bubble, a picker, a chart page, a destructive confirm …) | Try to compose it from existing parts first. If it really is new: 2–3 ways with your pick, **one question at a time**, in his words, with what each costs him |
| **Eltér a prototípustól** | Today's app has more, less or other content than the prototype showed | Add what main **gained or changed since 2026-12-13**, in the canon. Mention it; ask only if a whole block he approved would disappear or move |

**What he removed or moved on purpose stays removed.** A difference that an owner round decided on the five main
pages (`05-szoveg-dieta.md` rounds 2–6, the parity table of `04-rendszer-es-audit.md`; for example no Atlas message
and no count on Napló, no sport carousel on Edzés) counts as *megvan* as the prototype has it. Never rebuild it
because today's old page still shows it.

**Then sort every shown row by place** (`elso-valtozat.md` §2): *elöl*, *ajtó mögött* or *elhagynám*. This is where
the page gets designed: one lead part, a few cards with one thing each, the rich content on their own pages.

Also decide here, yourself: the area's hue (its main page's), where the one scene sits, which existing picture it
uses, which card is the lead. Name these under „Az én döntéseim" so he can correct them. Two cases are **his** to
see, not yours to settle: an area with no main page (chat, settings, sign-in: no hue rule exists yet, `kanon.md` §9),
and a prototype subpage that wears another hue than its main page (the weight page is teal under the violet Test
page): show both in the look round with your pick.

## 5. The look, then one OK

Build the first cut of the real screens behind the switch on the run's branch and open it in **your own simulator**,
light and dark, with real-looking sample content. **Before he sees anything, tick the checks of
`elso-valtozat.md` §3 on every screen and fix the misses, then have a separate agent review the first cut on the
most capable model** (`munkamenet` §Review before the look: the diff, the parity list and the checklist; logic,
navigation and swipe-back, empty and error states, accessibility, the smallest iPhone at the largest text size) **and
fix its Critical and Important findings.** Say in two or three lines what the review changed. Leave the simulator panel open on the screen he should
look at, show stills, say what to tap, and give the sorting table's result (what is in front, what went behind a
door, what you would drop and why). **No paid picture call before
the OK:** the first cut uses the nearest existing picture as a stand-in and says so; new pictures are made after the
OK and shown in the final report. For `/atepites` this first cut
**is** the spike the project rules ask for: it is not thrown away, because the switch keeps it out of his way, and it
is never HTML.

Then one message asks for the OK of look and plan together (`superpowers:writing-plans`, in
`docs/superpowers/plans/`): what he gets, the new patterns he just saw, the parity count („N elemből x elöl, y ajtó mögött, z elhagyásra javasolva"), the
*Kész, ha…* list (§8), and **„Amire most adsz engedélyt"**: merge, phone install, the exact picture budget, files
another issue owns. After the OK the run goes to the end without questions (`munkamenet` §After the plan OK).
**One OK per run is the rule here**, also for a run of several screens with a picture budget (the owner asked for it
this way, 2026-12-18): the look itself is already approved, the run only applies it. Questions about new patterns
(§4) come before it, one at a time.

A sync of an already approved main page with no new pattern skips only the stills: the plan and its „Amire most adsz
engedélyt" still need his OK before anything is merged or installed; the result is shown in the final report.

## 6. Build

- New screens live in `ios/Boop/Porcelan/<Area>/` with the `P` prefix; the shared parts in
  `ios/BoopKit/Sources/BoopDesign/Porcelan/` (`PC…`). The old screens stay as they are, byte for byte in behaviour.
- **Where the switch picks.** With the switch on the app runs in `PorcelanShell` (five tabs, its own navigation). Put
  the choice (`PorcelanLook.on`) at the **shared door** of the area (the route or room entry every caller goes
  through), not at one caller, so that every row of the *Entries* list lands on the new screen. Prove each entry.
- **Never fork logic.** Stores, models, clients, builders and navigation targets are shared with the old screen. A view
  that needs a new derived value gets a pure builder with a test (`superpowers:test-driven-development`).
- Every string of the **new** screen in Hungarian, „Atlas" never „Boop" or „Mezo", today's wording („Rutin", not
  „Évad"), no emoji. Text rules: `kanon.md` §5. The old screen's strings are not touched by a run.
- Motion and speed rules: `kanon.md` §8. Large lists stay lazy; nothing heavy at page open.

## 7. Pictures and icons

Everything below lives in `A = docs/superpowers/research/atlas-porcelan/assets/` (on main after A1).

1. **Reuse first**: `kepek.md` lists every scene, icon and object and how each is used; where a scene already shows is
   in `docs/superpowers/research/atlas-porcelan/07-karakterkepek.md` §2. In the parity list give every symbol of the
   area its `PCSymbol`, every scene its key. Order when something is missing: an existing picture → an existing icon
   for a new symbol (a line in `PCIconSet.keys`, no cost) → a new icon → a new scene (`kepek.md` §5).
2. A new picture only when no existing one fits. Write a batch `A/prompts/s<N>.batch.json` (copy the newest one's
   shape), then `node A/scripts/fal.mjs plan A/prompts/s<N>.batch.json` (no paid call; must print `FITS`) before
   `run`, then `A/scripts/lift.swift` (cut-out) and `A/scripts/clean.py` (edge).
3. **Character pictures:** identity references are the candidate-2 man and woman (`kanon.md` §6) plus, for a hard
   pose, a good sibling picture as the first reference. Always **man and woman**, same scene.
   **Icons** (`pc-ico-<key>`): text only, no reference picture and no man/woman pair: a line in
   `A/prompts/icons.json` (the subject first, then the shared `_style` sentence), `A/scripts/icons.py <round> <cap>
   <key>` writes the batch, `A/scripts/cut-ico.sh <raw> <key>` cuts it; then the symbol names go into
   `PCIconSet.keys`. Judge a new icon next to five existing ones at tab size and at row size. The object family
   (`pc-obj-…`) is closed.
   Check every face, hand and edge zoomed in, in light and dark, on the real card.
4. **Money**: no paid call before the plan OK. The plan's „Amire most adsz engedélyt" names the run's picture budget,
   **at most 1 USD** unless the owner OKs more for that run, **and the running total** („eddig X, ezzel legfeljebb Y
   dollár"; X = what `A/manifest/ledger.json` has committed). The script enforces two limits, use both: give the run
   its own round id and set the batch's `round_cap_usd` to the approved budget (the run's hard limit); then set
   `TOTAL_TARGET` in `fal.mjs` to committed + that budget and `TOTAL_CAP` to at least the same, never lower than it
   is, quoting his OK in the commit. Nothing is retried automatically; a failed job counts as spent. Never another
   provider or account.
5. **The key is never written or printed**; it is read into the environment at run time (`bd memories fal-kulcs`).
   Prompts carry no personal or health data, no name, no brand; only our own generated pictures are uploaded as
   references.
6. Update `assets/MANIFEST.md` and `07-karakterkepek.md` (scene, where it shows, cost).

## 8. *Kész, ha…* for every run

- [ ] **Parity:** every row of the parity list is reachable (*elöl* or *ajtó mögött*) with a still or a test as
      evidence, or was dropped by the owner at the look OK (named in the plan); nothing new invented.
- [ ] **Switch off:** the old look and behaviour of the area are unchanged (app tests pass; one still).
- [ ] **Entries:** every entry of the area lands on the new screen with the switch on.
- [ ] **Looks:** light and dark, the largest accessibility text size, the smallest iPhone, the empty / loading /
      error / offline states, Reduce Motion; a past day where the area has one.
- [ ] **VoiceOver:** every control labelled, every moved or replaced text carried by a label (a row the owner dropped
      is dropped here too), the figure hidden.
- [ ] **Canon:** one coloured card, the area's hue, one scene, no title or subtitle that repeats; every symbol through
      `PCSymbol` (no bare `Image(systemName:)` for a symbol the set knows), controls drawn; checked against
      `kanon.md`, `kepek.md` and `docs/IZLES.md`.
- [ ] **First cut:** the checks of `elso-valtozat.md` §3 ticked on every screen, also after his corrections.
- [ ] **Speed:** a day or tab change mostly 34–42 frames of 42 (`-pcSlide YES`) where the area has one.
- [ ] **Gates:** `xcodebuild test` for BoopKit and the app; `gen-codemap`; `lint-docs` 0 errors.
- [ ] **Books:** `terkep.md` row, `kanon.md` §10 for new patterns, `docs/features/boop-ios.md`, the roadmap row and
      milestone entry (`docs/milestones/roadmap.md`), an owner decision in `14-decisions.md`. No Notion and no
      `docs/boop-handbook/` edits: the mirror is frozen (CLAUDE.md, `mezo-r36n9.504`).
- [ ] **Shipped:** merged to main, installed on the phone, walked through with the switch on and off.

One full verification round, then only what a fix touched (`munkamenet` §Verification). The fresh-context review on
the most capable model runs **before the look OK** (§5, owner 2026-12-25, `mezo-r36n9.533`); before the merge only what
changed since is reviewed (his corrections, new pictures, later steps), with the parity list and that diff.

## 9. End of a run

- `kepek.md`: a line for every picture or symbol mapping the run added. `terkep.md`: the row to `kész` with date,
  issue and merge; rows for what was split off; the next recommended area.
- `kanon.md` §10: each pattern he approved in this run, in two lines. `docs/IZLES.md`: a dated line for anything he
  rejected for good. `elso-valtozat.md`: a new check when his correction is a new kind of miss (its §6).
- Report in Hungarian: what he can now see with the switch on, what was checked and what was not, „Eltérések a
  tervtől", the map's progress (x of y), your pick for the next area, and the *záró blokk*.

## 10. The Alap runs and the closing run

**Alap** (the first rows of the map) brings the prototype to main and makes the rest possible:

1. *Alap 1 — behozás és kapcsoló.* Bring `origin/spike/atlas-karakterkepek` (it contains `spike/atlas-porcelan`) onto
   today's main: the kit, the five pages, the pictures, the docs and scripts. Main is ~450 commits ahead of the
   branch's base. Files changed on both sides (2026-12-18): `RootView.swift`, `BoopChat/BoopTabView.swift`,
   `BoopChat/ChatComposer.swift`, `Edzes/EdzesRoom.swift`, `EdzesFul/EdzesFulModel.swift`,
   `EdzesTerv/UjBlokk/UjBlokkFlow.swift`, `Etel/Composer.swift`, `Etel/EtelMenu.swift`,
   `Sport/Het/SportHetSheets.swift`, `Suly/SulyRoom.swift`, `Test/TestPage.swift`, `BoopDesign/Napkelte/Area.swift`,
   `docs/CODEMAP.md` (regenerate), `docs/features/boop-ios.md`, `docs/boop-handbook/_jegyek.json` (**take main's,
   untouched**: the Notion mirror is frozen) and `.beads/issues.jsonl` (regenerate with
   `node scripts/check-beads-backup.mjs --fix`, never hand-merge). The picture rounds also wired the character
   and the clay icons into about a hundred places of the **old-look** screens on the branch (`PCSymbol`,
   `pcFigureSex`). Do not drop that work and do not let it show with the switch off: **gate it on the switch**
   (`PCIconSet.on` and the figure views follow `PorcelanLook.on`), so that off is today's app exactly and on shows
   the icons and the character wherever they were placed, also on pages not rebuilt yet. Turn `PorcelanLook.on` from a launch
   argument into a **stored setting, default off**, with one row in Settings in both looks („Új kinézet"). Switch off
   must be today's app, test for test. **The plan and the report list, per main page, what the prototype's version
   lacks against today's page** (he will see exactly that with the switch on until A2–A6), and the map marks those
   five rows `előzetes`.
2. *Alap 2–6 — the five main pages, one per run*, each a **sync** (§2; what he removed on purpose stays removed, §4): today's parity list against the prototype's
   page, then the missing blocks built in the canon.

**Zárás** (the last row): when every row is `kész`, ask him whether the new look becomes the default and when the old
screens and the old kit are removed. That removal is its own approved plan; never do it as part of another run.
Before anything is removed, re-check parity per row: `git log --since=<the row's merge date>` on the old screen's
paths shows what was added there after the rebuild and must exist in the new screen first.

**Until Zárás both screens of a `kész` area live.** Any later change to such an area (a new feature, a fix, a text)
lands in the old screen and its `P…` screen in the same change; the `atlas` skill says the same.
