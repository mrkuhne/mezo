---
name: atepites
description: Rebuild one area of the Atlas iPhone app in the final Atlas · Porcelán look, one page or feature per session, from the current code, without losing a function (epic mezo-r36n9.421). Use when the owner types /atepites with a page or feature ("/atepites Test · Súly", "/atepites beszélgetés"), asks to rebuild / re-skin a page in the new look ("építsük át", "Porcelán", "új kinézet", "átépítés"), or asks what is left of the rebuild ("/atepites" alone, "mi van még hátra az átépítésből").
---

# /atepites — the app moves to Atlas · Porcelán, one area per session

Talk to the owner in Hungarian business language (CLAUDE.md §Communication). He names a page or a feature; you find out
what it is today, cut a piece that fits one session, agree on what the prototype does not cover, show it in the
simulator, and after **one OK** build it to the end. Session frame: the `munkamenet` skill. Environment, parallel
sessions, shipping: the `atlas` skill. This file adds only what the rebuild needs.

Three files drive it, all in this folder:

| File | What it is | Who changes it |
|---|---|---|
| `kanon.md` | The final look: grammar, colours, frame, text rules, character, icons, motion | Only §10 (new patterns), at the end of a run |
| `terkep.md` | Every area of the app with its rebuild state, size and order | Every run, at start (claim) and end (done) |
| `SKILL.md` | This procedure | Only when the owner changes how the rebuild works |

## 0. Standing decisions — do not re-litigate

- **Porcelán is the final look** (owner, 2026-12-18, #262). The five main pages, colours, character, graphics, icon
  world, text layout and design principles in `kanon.md` §1–§8 are settled. Do not propose another direction, a sixth
  hue, a different character or another header. The 14 earlier look experiments are closed; their branches stay.
- **Behind a switch** (owner, 2026-12-18, #263: „Kapcsolóval"). The new look ships inside the app behind a setting he
  can flip on his phone. Switch off = today's look, untouched. A rebuilt page that links to a page not rebuilt yet
  opens the old one. The old look is removed only in the closing run, on his word.
- **Function is the truth, the prototype is the look.** The prototype was cut from the code of 2026-12-13 and covers
  five main pages. Where today's app has more, less or different content, **today's app wins**; the prototype only
  says how it looks. Never rebuild from the prototype's screens or from memory of them.
- **No function is lost** („úgy, hogy featuret nem veszítünk"): every control, data field, route, sheet, state and
  VoiceOver label of the area exists after the run. Nothing is invented either.
- **Only the named area changes.** No other screen, no server or API change, no data change. Something that needs the
  server becomes its own bd issue.
- **What the prototype does not solve is flagged and decided with him** („jelezni kell és megépíteni együtt"), never
  filled in silently.
- **The same character and the same icon family everywhere** (`kanon.md` §6–§7). Reuse the 183 existing pictures first.

## 1. Start of a run

1. `munkamenet` *kezdés* (red main first, running sessions, at most two works in progress), then read `kanon.md`,
   `terkep.md` and `docs/IZLES.md`.
2. **No area named** → show the map's state in one short table (kész · folyamatban · hátra, x of y) and recommend the
   next area from its order. Stop there.
3. **Find the area in the map.** Not there → it is new since the map was written: add its row first.
4. **Alap first.** While the map's *Alap* rows are not `kész`, nothing else can be built: tell him in two sentences
   and offer the next Alap row instead. (Without Alap the kit, the pictures and the switch are not on main.)
5. **Someone else on it?** `bd list --parent mezo-r36n9.421 --status in_progress`; an area another session holds is
   not yours. The shared kit (`ios/BoopKit/Sources/BoopDesign/Porcelan/`) and the asset catalog's `Porcelan/` folder
   are one-writer hot spots: name them in your issue's **Owns:** when you touch them.
6. One bd issue per run under `mezo-r36n9.421`, title „Átépítés — <terület>", with its `_jegyek.json` row; mark the
   map row `folyamatban` with the issue id.

## 2. Map the area as it is today

From the code on today's `main`, not from docs written before 2026-12-13 and not from the prototype. Dispatch the
`investigator` agent (sonnet) for anything above ~1,500 lines; read the entry files yourself.

Write the result into the run's spec as two lists:

**Screens** — every main page, inner tab, pushed page, sheet, full-screen cover and wizard step of the area, each with
its Swift type, how he gets there, and its states (loaded · empty · loading · error · offline · past day · no profile).

**Parity list** — per screen, every control (what it does), every data field (where it comes from), every route out,
every visible string that carries meaning, every accessibility label, every AI part (generated text, proposal,
„miért?", memory, expert line). This list is the contract: each row ends the run as *megvan* with evidence.

Also note what changed in the area since 2026-12-13 (`git log --since=2026-12-13 --oneline -- <paths>`) and whether
the prototype already has a Porcelán version (`ios/Boop/Porcelan/<Area>/`): then the run is a *sync*, and the diff
between that version and today's parity list is the work.

## 3. Cut a piece that fits one session

One run comfortably holds **one rebuild unit**:

- up to about **3,000 lines of existing view code**, or about **8 screens and sheets**;
- at most **two new patterns** (`kanon.md` §9) and about **10 new pictures**;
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
| **Eltér a prototípustól** | Today's app has more, less or other content than the prototype showed | Follow today's app. Mention it; ask only if a whole block he approved would disappear or move |

Also decide here, yourself: the area's hue (its main page's; neutral if it has none), where the one scene sits, which
existing picture it uses, which card is the lead. Name these under „Az én döntéseim" so he can correct them.

## 5. The look, then one OK

Build the first cut of the real screens behind the switch (not a throwaway, not HTML) on the run's branch and open it
in **your own simulator**, light and dark, with real-looking sample content. Show stills and say what to tap.

Then one message asks for the OK of look and plan together (`superpowers:writing-plans`, in
`docs/superpowers/plans/`): what he gets, the new patterns he just saw, the parity count („N elemből N megvan"), the
*Kész, ha…* list (§8), and **„Amire most adsz engedélyt"**: merge, phone install, the exact picture budget, files
another issue owns. After the OK the run goes to the end without questions (`munkamenet` §After the plan OK).

A sync of an already approved main page with no new pattern needs no look round: show the result in the final report.

## 6. Build

- New screens live in `ios/Boop/Porcelan/<Area>/` with the `P` prefix; the shared parts in
  `ios/BoopKit/Sources/BoopDesign/Porcelan/` (`PC…`). The old screens stay as they are; the switch (`PorcelanLook.on`)
  picks at the place where the area is entered.
- **Never fork logic.** Stores, models, clients, builders and navigation targets are shared with the old screen. A view
  that needs a new derived value gets a pure builder with a test (`superpowers:test-driven-development`).
- Every string in Hungarian, „Atlas" never „Boop" or „Mezo", no emoji. Text rules: `kanon.md` §5.
- Motion and speed rules: `kanon.md` §8. Large lists stay lazy; nothing heavy at page open.

## 7. Pictures and icons

1. **Reuse first**: `docs/superpowers/research/atlas-porcelan/07-karakterkepek.md` lists every scene and where it shows.
2. A new picture only when no existing one fits. Scripts in `docs/superpowers/research/atlas-porcelan/assets/scripts/`:
   a batch in `prompts/`, then `node scripts/fal.mjs plan <batch>` (no paid call) before `run`, then `lift.swift`
   (cut-out) and `clean.py` (edge). Identity references: the candidate-2 man and woman (`kanon.md` §6) plus, for a
   hard pose, a good sibling picture as the first reference.
3. Always **man and woman**, same scene; check every face and hand zoomed in, in light and dark, on the real card.
4. **Money**: the plan names the run's picture budget, **at most 1 USD** unless the owner OKs more for that run; raise
   the script's total cap by exactly that amount, quoting his OK in the commit. Never past the cap, never another
   provider or account.
5. **The key is never written or printed**; it is read into the environment at run time (`bd memories fal-kulcs`).
   Prompts carry no personal or health data, no name, no brand; only our own generated pictures are uploaded as
   references.
6. Update `assets/MANIFEST.md` and `07-karakterkepek.md` (scene, where it shows, cost).

## 8. *Kész, ha…* for every run

- [ ] **Parity:** every row of the parity list is *megvan*, with a still or a test as evidence; nothing new invented.
- [ ] **Switch off:** the old look and behaviour of the area are unchanged (app tests pass; one still).
- [ ] **Looks:** light and dark, the largest accessibility text size, the smallest iPhone, a past day, the empty /
      loading / error / offline states, Reduce Motion.
- [ ] **VoiceOver:** every control labelled, every removed text carried by a label, the figure hidden.
- [ ] **Canon:** one coloured card, the area's hue, one scene, no title or subtitle that repeats; checked against
      `kanon.md` and `docs/IZLES.md`.
- [ ] **Speed:** a day or tab change mostly 34–42 frames of 42 (`-pcSlide YES`) where the area has one.
- [ ] **Gates:** `xcodebuild test` for BoopKit and the app; `gen-codemap`; `lint-docs` 0 errors.
- [ ] **Books:** `terkep.md` row, `kanon.md` §10 for new patterns, `docs/features/boop-ios.md`, the handbook page,
      `_jegyek.json`, `_kiadasok.json`; Notion once at the end (`boop-notion`).
- [ ] **Shipped:** merged to main, installed on the phone, walked through with the switch on and off.

One full verification round, then only what a fix touched (`munkamenet` §Verification). A fresh-context review on the
most capable model before the merge, with the parity list and the diff.

## 9. End of a run

- `terkep.md`: the row to `kész` with date, issue and merge; rows for what was split off; the next recommended area.
- `kanon.md` §10: each pattern he approved in this run, in two lines. `docs/IZLES.md`: a dated line for anything he
  rejected for good.
- Report in Hungarian: what he can now see with the switch on, what was checked and what was not, „Eltérések a
  tervtől", the map's progress (x of y), your pick for the next area, and the *záró blokk*.

## 10. The Alap runs and the closing run

**Alap** (the first rows of the map) brings the prototype to main and makes the rest possible:

1. *Alap 1 — behozás és kapcsoló.* Bring `origin/spike/atlas-karakterkepek` (it contains `spike/atlas-porcelan`) onto
   today's main: the kit, the five pages, the pictures, the docs and scripts. Main is ~450 commits ahead of the
   branch's base: expect conflicts in the shell, `Test/TestPage.swift`, `Kaja/`, `Nap/NapView.swift`,
   `Edzes/EdzesRoom.swift`, `BoopChat/ChatComposer.swift`, `_jegyek.json` and `.beads/issues.jsonl` (regenerate the
   last one with `node scripts/check-beads-backup.mjs --fix`, never hand-merge it). Turn `PorcelanLook.on` from a
   launch argument into a **stored setting, default off**, with one row in Settings in both looks („Új kinézet").
   Nothing else changes for him: switch off must be today's app, test for test.
2. *Alap 2–6 — the five main pages, one per run*, each a **sync** (§2): today's parity list against the prototype's
   page, then the missing blocks built in the canon.

**Zárás** (the last row): when every row is `kész`, ask him whether the new look becomes the default and when the old
screens and the old kit are removed. That removal is its own approved plan; never do it as part of another run.
