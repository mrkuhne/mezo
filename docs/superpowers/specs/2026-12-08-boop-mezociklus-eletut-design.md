# Boop — A mezociklus teljes élete: üres állapot, létrehozás, szerkesztés, szünet, újraindítás, törlés (design)

- **Issue:** `mezo-r36n9.288.28` (under the Bevel-like redesign `mezo-r36n9.288`)
- **Date:** 2026-12-08 · **Status:** draft, waiting for the owner's OK
- **Builds on:** `2026-11-26-boop-mezociklus-kezeles-design.md` (Mezociklusaim page, detail page, restart,
  save-to-template, template mode). That spec's decisions stand. This spec adds the missing lifecycle states and moves
  everything into one home, in the Kaja-minta look (`2026-12-07-boop-vilagos-ujrahuzas-design.md` §12).

## 1. Intent — why

The owner (2026-12-08): „meg kéne tervezni hogy néz ki a mezociklus builder és szerkesztő — ehhez meg kéne tervezni
azt, hogy hogy néz ki amikor még nincsen mezociklus meg hogy tudsz újakat létrehozni, törölni, deaktiválni,
újraindítani, szerkeszteni.”

The pieces were built one at a time (S4 start page, Mezociklusaim, detail page, builder, restart sheet) and were never
designed as one lifecycle. This causes three problems:

- The redesigned Edzés tab has its own „Mezociklus építése / indítása” page, which starts a mesocycle **with one tap
  and no confirmation**. It also silently closes the running one. That breaks the rule „ami indítható, azt előbb
  megnézed” (2026-11-26).
- He cannot set a mesocycle aside for a week. He cannot clean up old or failed runs. He cannot change a running run's
  length.
- The same templates and closed runs appear in two places that behave differently.

Success: every action that can happen to a mesocycle lives in **one place**. Each state looks distinct, and every
serious step is confirmed in plain words. A kiesett hét no longer forces a fresh start, and an old run can be removed
without losing a single logged workout.

## 2. Goals · non-goals · anti-goals

**Goals**
1. One home, **Mezociklusaim**, that covers every lifecycle state: running, paused, none, planned, templates, closed.
2. **Empty state** with three ways in: *Boop javasol* · *Sablonból* · *Korábbiból újra*.
3. **Create** ends with a choice: *Indítás ma* · *Indítás később* (date) · *Mentés csak sablonként* · *Eldobom*.
4. **Pause → Folytatás** (owner: „Szünet, folytatással”).
5. **Delete** a mesocycle of any state. Only the plan and its report go; logged workouts, weights and records stay
   (owner: „Csak a tervet”).
6. **Delete a template** from the app.
7. **Edit weeks forward**: change the number of weeks and move the light (könnyítő) week, on not-yet-started weeks only
   (owner: „Igen, csak előre”).
8. Every start, restart, close, delete and replace is confirmed. Pause is undoable instead.
9. The whole home in the Kaja-minta look: `VKGlass*`, `VKGlossIcon`, drawn Edzés icons, the Terhelés hue.

**Non-goals**
- Restart semantics stay as decided on 2026-11-26 (current state, from week 1 today, the old run closes with a report).
- No second running mesocycle. One run is *running or paused* at a time. Starting another closes it, with
  confirmation. This was stated as the default and the owner did not object.
- No change to the player, the briefing, the ceremony, the weekly review deck, the year plan or the season.
- A new template from a blank page on the phone is out of scope (2026-11-26). A template only comes from *Mentés csak
  sablonként*, *Mentés a sablonba*, or the template mode of the builder.
- No change to the Évad or Terhelés features beyond reading the new *paused* state (§6.5).

**Anti-goals (a failure even if it works)**
- Anything starts, closes or deletes with one tap and no confirmation.
- A delete removes a logged set, a record or a „legutóbb” weight.
- Resuming a pause silently skips or repeats weeks in a way the screen did not say.
- A plain text-and-list page (#177). A carousel inside a card (#221).
- Emoji or „Mezo” in a visible string.

## 3. Constraints

- Owner decisions not to re-open:
  - restart (2026-11-26);
  - preview before start (2026-11-26);
  - Mezociklusaim layout (2026-11-26, round 2);
  - „…” menu holds the rare serious steps and the primary button is Szerkesztés (2026-11-27);
  - carousels bare under `NKBare`-style heads (2026-11-27);
  - Kaja-minta canon app-wide (2026-12-08).
- Kit tokens belong to the light-mode session (`mezo-r36n9.288.27`). This work **uses** them and does not edit them.
- Season gate (`SEASON_REQUIRED`) still applies to start and restart. Resume is not a start (§6.2).
- Server writes follow `docs/features/_platform-api-backend.md` §7:
  - contract first in `api/feature/train/train.yml`;
  - Liquibase in `1.1.0/`;
  - ITs + ArchitectureTest with Testcontainers.
- One server call per lifecycle action. No phone-side chains that can leave half a change (`boop-ios.md` §9).
- Production has 1 active run, 6 archived and 12 templates. Deleting any of them is a production data change, and
  only the owner does it in the app.

## 4. Approaches (owner picked A, 2026-12-08)

| | What | Trade-off |
|---|---|---|
| **A — One home** (picked) | One Mezociklusaim page. Its hero shows the running, paused or empty state. Below it are carousels for Következik, Sablonjaim and Lezártak. The S4 start page folds into it, and every Edzés-tab entry leads here. | One place for everything. The page shows more at once. |
| B — Two pages | Keep the S4 start page and Mezociklusaim side by side. Restyle both and add the missing actions. | The same items appear in two places with two behaviours. Twice the surface to keep in step. |
| C — All on the Edzés tab | Lifecycle actions inline on the tab, with no separate page. | Overloads the tab, which is about today's workout. Rejected without showing it. |

The owner's reason for A: today's confusion comes from two places that behave differently.

## 5. The states

A run is in exactly one state: `planned` · `active` · **`paused` (new)** · `archived`. Deleted is a soft delete and is
never shown. Templates have no state.

| State | Hero shows | Primary button | „…” menu |
|---|---|---|---|
| **Fut** (active) | title, „3. hét / 5”, the week strip (done · now · ahead · light week marked), the next workout, muscles body map | **Szerkesztés** | Szünet · Újraindítás · Mentés a sablonba · Lezárás · Törlés |
| **Szünetel** (paused) | the same card dimmed (desaturated, no tint), „Szünetel 6 napja — a 3. hétnél állt meg”, and the weeks still ahead | **Folytatás** | Szerkesztés · Újraindítás · Lezárás · Törlés |
| **Nincs** | empty-state hero: drawn icon, „Még nincs futó mezociklusod”, three choice cards (§7.1) | — | — |
| **Nincs, de van tervezett** | the planned run as the hero: „Indul hétfőn, dec. 14.” | **Megnézem** (detail page) | Indítás ma · Törlés |

## 6. Server design

### 6.1 New state `paused`

- `ck_mesocycle_status` gains `paused`. New nullable columns on `mesocycle`:
  - `paused_on date`;
  - `paused_week int` (the meso-week on the pause day).
- **`POST /api/train/mesocycles/{id}/pause`** → `MesocycleResponse`.
  - Allowed only for the owner's active run; otherwise 409 `TRAIN_MESO_NOT_ACTIVE`.
  - 409 `TRAIN_DAY_WORKOUT_RUNNING` while a workout is in progress.
  - Sets `status=paused`, `paused_on=today`, `paused_week=MesoWeeks.clampWeek(...)`.
  - Publishes `MesocyclePaused`. Idempotent on an already paused run.
- **`POST /api/train/mesocycles/{id}/resume`** → `MesocycleResponse`.
  - Allowed only for a paused run.
  - Shifts `start_date` and `end_date` by whole weeks, so that today falls in `paused_week` again. Reuse
    `RecoveryReturnPolicy.shiftDays(start, today, pausedWeek)`, the same whole-week shift kímélő mód uses. The run
    resumes at the start of the week it stopped in.
  - Sets `status=active` and clears the pause columns. Publishes `MesocycleResumed`.
  - A resume on the same day as the pause has shift 0, which is the undo.
- **Readers of „the active run”** must treat paused as *not training today*:
  - `BoopDay` today's workout;
  - `EffectivePlanService` planned gym days;
  - the week strip;
  - week proposals (no weekly review while paused);
  - technique AI;
  - capacity's train adapter;
  - season overview („szünetel”).
  Any reader that looks up the current run (for the Mezociklus card, the builder, the restart or close source) must
  find a paused run too. The builder lists every `status='active'` query and decides per site (left to the builder,
  §11).
- One run is active **or** paused. `archiveActiveMesos`, `activate`, `stampRun` and `restart` treat a paused run like
  an active one: starting another closes it.
  - Fix while there: the implicit archive in `archiveActiveMesos` must close the run the way `closeMesocycle` does,
    with `closed_at`, frozen report and event. Today it leaves no report.
  - Add a DB partial unique index: at most one `active|paused` per `created_by`, `deleted=false`.
- A template's runs carry their own stamped plan, so deleting a template never affects a planned or running run.
- **Kímélő mód** on a paused run does nothing: no shift, because nothing is running.
- **Planned auto-start** (`PlannedBlockStarter`) does **not** fire while a run is paused. The planned run waits, and its
  card says „Vár — a szünetelő mezociklus miatt”. He starts it by hand. *(My call: an auto-start must never silently
  close a run he deliberately paused.)*
- **Season gate:** resume is not gated, because the run already passed the gate.

### 6.2 Delete any run

- **`DELETE /api/train/mesocycles/{id}`** → 204. Allowed for any state of the owner's run.
- One transaction:
  - soft-delete the run, its `mesocycle_report`, its **unlogged** template-day sessions with their exercises, its
    volume rows and its pending week proposals;
  - release its year-plan block and season link (the same paths `discard` uses);
  - publish `BlockDaysChanged`.
- **Logged `workout_session` rows and their sets stay untouched.** They keep their `mesocycle_id`, which now points to
  a soft-deleted run.
- Every reader of logged history must keep working without the run. That means records, „legutóbb” weight,
  recommended weight, Napló, Terhelés and capacity. The builder audits joins on `mesocycle.deleted` and adds an IT
  that deletes a run and asserts records and last weight are unchanged.
- The **template is not deleted**: it has its own card. `discard` keeps its current behaviour for *Eldobom* on a
  just-created run.
- A running or paused run deleted means the day has no plan. Today's workout card shows the empty state.

### 6.3 Weeks forward

- **`PUT /api/train/mesocycles/{id}/weeks`** body `{weeks: int, lightWeek: int|null}` → `MesocycleResponse`.
  - Active, paused or planned run.
  - Validations:
    - `weeks ≥ current meso-week + 1` for an active or paused run, so the current week cannot be cut;
    - weeks within the existing generator bounds;
    - `lightWeek` > current week, or null for none;
    - otherwise 422 with a Hungarian reason.
  - Recomputes the weekly progression for the remaining weeks with the existing volume ramp. Done weeks and their sets
    are untouched.
  - Moves `end_date` and extends or shrinks the linked year block.
  - If the new end would overlap a planned run, returns 409 `TRAIN_MESO_WEEKS_OVERLAP` with that run's title. The
    phone shows it before saving.
- In **template mode** the builder edits weeks and light week freely through the existing `updateMesoTemplate` (full
  replace).
- `lightWeek: null` = no light week (allowed). If shrinking the weeks cuts off the light week, it moves to the new
  last week, and the editor says so before saving. *(My call.)*
- How the light week is stored today (phase curve / volume rows) is left to the builder (§11). The contract above is
  the shape the phone needs.

### 6.4 Template delete

- The existing `DELETE /api/train/meso-templates/{id}` (soft). The app only adds the client call.
- Runs that came from the template keep working (`rerun` and `restart` re-materialize, as today).

### 6.5 Season and Terhelés

- The season overview and the Évad wall show „Mezociklus szünetel” instead of the week.
- The Terhelés calculation is unaffected: it reads logged workouts, and a pause has none planned.
- The Terhelés session owns its code and is told about the new state through the contract.

### 6.6 Rename a day of a run (new, from the spike)

The editor lets him rename a day („Felső A” → anything). Templates already carry the name in `MesoDayInput.type`
through `updateTemplate`. A run's days have no rename today, so add
`PATCH /api/train/mesocycles/{id}/days/{dayId}` with `{ "type": "…" }` (1–40 chars, trimmed). It changes only the
label; sessions already logged keep theirs. Allowed for `active | paused | planned`.

## 7. Phone design (approved spike, rounds 3–9, owner OK 2026-12-08: „Jó, mehet a terv”)

Look: §12 Kaja-minta. The executable reference is the spike file `ios/Boop/Edzes/MezoEletutSpike.swift` on branch
`spike/boop-mezociklus-eletut` (commit `83e3898aa`). Production code follows it but uses the colour-scheme-aware kit
tokens (`VK.fg`, `VK.ink*`, `hue.text`, `VK.shade()`, `VK.onHue` on hue-filled badges, inverted pill =
`fill(VK.fg)` + `VK.ground` ink); the spike is dark-only.

### 7.1 The Mezociklusaim home

Top to bottom:

1. **Hero** (`VKHeroPanel`, Terhelés tone; `.nodata` while paused):
   - header: back, „Mezociklusaim”, a subtitle („X · fut / szünetel”), and a glass **„…”** circle (always visible);
   - **week strip** (`VKWeekStrip`): one cell per week, done = filled check, current = ring with progress, the light
     week labelled „könnyű”; desaturated while paused. **Tapping a week shows that week's summary** under it (no dial);
   - **week summary card**: „3. hét · most / kész / könnyítő / tervezett / itt állt meg”, „x / 4 edzés”, the day
     chips with checks, three numbers (sorozat kész or tervben · +N sorozat izmonként or −30 % terhelés · rekord) and
     one sentence („Holnap: Felső B · 7 gyakorlat, kb. 62 perc.”);
   - one primary button per state: fut = **Szerkesztés**, szünetel = **Folytatás**, tervezett = **Megnézem**.
2. **Two small cards** — icon, title, arrow, the value and a tick bar; **no caption**. A tap opens a details sheet:
   - fut: **Rekordok** (list: exercise, new best, previous best, week and day) · **Eddig** (per-week blocks of done
     vs due sessions, what was skipped);
   - szünetel: **Szünet** (N napja; what happens meanwhile, 14-day reminder) · **Hátra** (weeks left; they count
     from the resume day, the planned run moves with them);
   - tervezett: **Indul** · **Hossz** (the week bars and one sentence).
3. **Teendők** — a 2×2 grid of action tiles (drawn icon, verb, short line) and a quiet red **Törlés** row under it:
   - fut: Szünet · Újraindítás · Mentés sablonba · Lezárás;
   - szünetel: Szerkesztés · Újraindítás · Lezárás;
   - tervezett: Indítás ma · Szerkesztés.
4. **Empty state** (no run): the hero shows only its icon and line; instead of the small cards, „Hogyan kezdjük?”:
   a wide **Boop javasol** tile (AJÁNLOTT) and two tiles **Sablonból** · **Korábbiból**.

The **„Következik” row and the library are not on the home** (owner: „megint sok minden van”).

**Behind „…”** — a large sheet „Új és korábbi mezociklusok”:
- **Új mezociklus:** Boop javasol (AJÁNLOTT) + a line that a template or a closed run can also be started from below
  (and that starting one closes or queues the running one);
- **Tervezett:** the planned run(s), opening their detail page;
- **Könyvtár:** chips Sablonok · Lezártak and one carousel (template card: body map, mini weekly curve, „N×”,
  „N hét · split”; closed card: adherence ring, dates, report line). A card opens the detail page;
- **Éves terv** row.

Every card opens the **detail page**; nothing starts from a card.

### 7.2 Create

- **Boop javasol** opens the existing new-mesocycle flow (restyled). Choosing a candidate **no longer starts it**:
  it creates a template and opens the editor in *new* mode.
- New-mode bottom bar: **Indítás ma** (primary) · **Indítás később** (sheet: jövő hétfő · két hét múlva · másik nap) ·
  **Csak sablonként** · **Eldobom** (destructive confirmation). Ops: `createTemplate` → `updateTemplate` →
  `startTemplate {startDate, status: active|planned, yearBlockId?}`. No new server call.
- Closing the editor in new mode asks „Eldobod, vagy megtartod sablonként?”.
- **Sablonból / Korábbiból** open a sheet of that carousel; a card opens its detail page with Indítás / Újrafuttatás.
- The Edzés tab's mesocycle card opens this home. **`EdzesFulStartPage` is removed.**

### 7.3 Detail page

Hero (kind eyebrow, title, meta, week bars, a sentence), two fact cards (closed: Teljesítve + Erő; else Hetente N nap
+ Egy edzés kb. N perc), the report card (closed only), „A hét napjai” carousel, „Mit kapnak az izmok”. Bottom bar:

| Kind | Primary | Secondary | „…” |
|---|---|---|---|
| Sablon | Indítás | Szerkesztés | Törlés |
| Tervezett | Indítás ma | Szerkesztés | Törlés |
| Lezárt | Újrafuttatás | Zárójelentés | Szerkesztés (its template) · Törlés |

### 7.4 The editor — the whole builder, nothing lost

It replaces the look of `BlockBuilderPage` and keeps **every** control and rule of today's builder (inventory:
shared notes `mezociklus-szerkeszto-leltar.md`). Live evaluation stays `POST /meso-plans/evaluate`; save order stays
settings → priorities → days (template: `updateTemplate`), plus weeks (§6.3) and day names (§6.6).

**Head** (on the hero, no cards): close X, mode eyebrow (SZERKESZTÉS · 3. HÉT / ÚJ MEZOCIKLUS / SABLON
SZERKESZTÉSE), title, „N hét · split” and the status pill („minden a sávban” green / „N izom kilóg” amber /
„frissül…”), then **Heti keret** without a card (sorozat / kapacitás as a tick bar, „a legterhelőbb héten · N perces
edzésekkel”, Hangsúly n / max), then capsule tabs **Izmok · Napok · Mezociklus**.

**Izmok**
- „N hiányzó kiegészítő mozgás” line (not for templates).
- Carousel of **muscle cards**, each fitting one screen:
  - a small picture of the body with the group lit, showing a little of its surroundings;
  - name (serif) and verdict („a sávban” / „N sorozat hiányzik” / „túl sok”);
  - tier switch **Tartás · Építés · Hangsúly** (`canRaise` blocks with its reason);
  - today's **half dial** (track, band lit with its two numbers, his weekly sets as the bead, the number inside),
    small enough that the band numbers never touch the tier switch;
  - a **seven-day row H…V**: the days that train the group lit with their sets;
  - „a sport miatt lejjebb” when it applies;
  - the band proposal box („Javaslat: +1 X (hétfő) …”, **Elfogadom**, **miért?**);
  - the coverage hint (KIEGÉSZÍTŐ MOZGÁS, verdict, the exercise, **Hozzáadom** with undo, **Mást választok**);
  - „Miért ez a sáv?” → the why sheet.

**Napok**
- **Day pager, edge to edge, no card**: the day in the middle (weekday in caps, the name in serif with a pencil,
  minute bars, „N perc” / „most fut”, a warning triangle if the day has too much); its neighbours faint and smaller
  on both sides (the Sleep Cycle swipe already used elsewhere). Swipe or tap a neighbour.
- **Rename**: the pencil opens „A nap neve” with a text field (§6.6 for runs, `updateTemplate` for templates).
- **Day summary card**: always four drawn-icon facts — **perc · gyakorlat · technika · sorozat** — then the sport
  pill and „N túl sok beállítás” when they apply, then one bar per muscle with its sets (amber over 8 per session,
  with the reason), the running-day lock note, the techniques-off note.
- „Gyakorlatok · N”, then one row per exercise:
  - drag handle, drawn icon, name and sub-muscle, a **gear** (settings) and the **„…”** menu (Csere · Beállítások ·
    Videó és képek · Törlés with undo); on the running day swap/add/delete wait until after the workout;
  - three cells always visible: **sorozat** (−/+ 1–8), **ismétlés** („ismétlés · ajánlott” when it is the mode's
    range), **tartalék** (0 = „bukásig”, amber); the „te állítottad” dot;
  - the technique chip („+ technika vagy kihívás” / name / „Kihívás a végén”, a Boop tag when Boop placed it);
  - **too much is shown**: over 5 sets on one exercise, or 3–5 / 20–30 reps → amber cell, amber row border and a
    one-line reason.
- „+ Gyakorlat hozzáadása” (Boop ajánl).

**Gear → Beállítások sheet**
- **Sorozat** and **Tartalék (RIR)** on two wheels, the too-many-sets warning under them, a line on what RIR means.
- **Ismétlés** from research-backed ranges: 3–5 · 5–8 · 6–10 · 8–12 · 10–15 · 12–20 · 15–25 · 20–30, each with a
  short meaning. The range the **edzésmód** gives for this exercise (main lift vs accessory) is marked **AJÁNLOTT**
  and is the default; any other marks the exercise „te állítottad”, and „Visszaállítom az edzésmódra” resets it.
- Kezdősúly (± 0.5 kg, törlöm), Technika · videó és képek, the reset row.

**Other sheets (unchanged behaviour, new look):** Hozzáadás „Mit tegyünk a napra?” (muscle chips with „kevés”,
Ajánlom ≤ 5 with reasons and last top set, search with „legutóbb fájt” / „nincs hozzá eszközöd”) · Csere „Mire
cseréljük a mezociklus végéig?” · Technika (Boop ajánlása card with „Ezt választom”, the 7 techniques with
availability per exercise, Rest pause forcing 20–20, „A nap kihívása” one per day) · Miért ez a sáv.

**Mezociklus**
- **Hetek** card: − / + (min max(3, current week + 1), max 8), week tiles (started weeks locked with a lock and the
  explanation, tap a future week → „Ez legyen a könnyítő hét?”, „Ne legyen könnyítő hét”), a cut-off light week
  moves to the last week (§6.3).
- **Edzésmód** 2×2 tiles (Kiegyensúlyozott · Sok ismétlés · Nagyobb súly · Két sorozat bukásig, each with its ranges;
  leaving „Két sorozat bukásig” asks first, as today).
- **Meddig tarthat egy edzés**: 45' · 60' · 75' · 90' · Nincs.
- Toggles: Technikák · „A heti javaslatot én hagyom jóvá” (hidden for templates).
- **Hétről hétre** bars with phases and technique marks; **Izmonként** rows (band gauge + tier) opening the why sheet.

**Bottom bar:** running / template = **Igazítsd a sávba** while a muscle is outside its band and nothing changed,
**Mentés** / **Sablon mentése** after a change (with the pending weekly proposal confirmation as today), „Nincs mit
menteni” otherwise; new = the §7.2 bar. Closing with unsaved changes asks „Elveted a változtatásokat?”.

### 7.5 Confirmations and undo

| Action | Form | Text |
|---|---|---|
| Szünet | done at once + undo toast | „Szünetel. A heted megáll…” · **Visszavonás** |
| Folytatás | confirmation | „Folytatod ott, ahol abbahagytad — a 3. héten?” (+ the planned run's new date) |
| Indítás / Újrafuttatás while one runs or pauses | confirmation | „A most futó „X” lezárul, és megmarad a lezártak között.” |
| Újraindítás · Lezárás | as today | — |
| Törlés (run) | destructive | „Törlöd a(z) „X” mezociklust? A terv és a zárójelentés eltűnik. Az elvégzett edzéseid, súlyaid és rekordjaid megmaradnak.” |
| Törlés (template) | destructive | „Törlöd a(z) „X” sablont? A belőle futott mezociklusok megmaradnak.” |
| Eldobom (new) | destructive | „Eldobod az új mezociklust? Még nem indult el, semmi nem vész el.” |
| Exercise delete · coverage add | undo toast | „X törölve” · „Hozzáadva hétfőhöz” + **Visszavonom** |

### 7.6 Long pause reminder

After 14 days paused, one quiet Ma-wall card (once per pause, dismissal on the phone keyed by run id + pause day):
„A(z) „X” 2 hete szünetel.” · Folytatás · Megnézem. Computed on the phone from `paused_on`. No push.

### 7.7 States

Cached first; offline shows the cached page with its age and disables actions („Net kell hozzá”); error = retry;
the page is never blank (the empty hero is always there).

## 8. The spike

Branch `spike/boop-mezociklus-eletut`, simulator „Boop · mezo-r36n9.288.28”, `-mezoEletutSpike YES`. Rounds:
r1 too plain → r2 Kaja-shaped hero → r3 no dial, the week strip picks a week summary → r4 the full editor →
r5 half-dial muscle cards, edge-to-edge day pager, renamable days, iconed summary, Heti keret without card →
r6 gear settings with wheels and rep ranges, fixed four facts, too-much warnings → r7 muscle card fits one screen,
seven-day row → r8 actions on the home, library behind „…” → r9 small cards without captions open details,
Következik removed. Owner OK 2026-12-08. The spike branch is deleted after the build ships.

## 9. Kész, ha… (to be repeated in the plan)

Each item is backed by evidence: test output, simulator screenshots, an IT, or the deploy commit.

- Every hero state, small card + details sheet, Teendők tile, the „…” sheet, detail kind, editor tab, sheet,
  warning, confirmation and toast matches the approved spike (§7); every builder control of today is still there.
- Dynamic Type at the largest size and VoiceOver labels on every control.
- Smallest iPhone width and reduced motion both work.
- Server ITs pass:
  - pause, resume (shift), undo-resume;
  - delete keeps logged sessions, records and last weight;
  - weeks forward (cut guard, overlap 409);
  - one active-or-paused index;
  - implicit archive writes a report;
  - day rename (§6.6).
- ArchitectureTest passes. `xcodebuild test` passes for BoopKit and Boop.
- Codemap is regenerated, and lint-docs reports 0 errors and 0 stale.
- Docs are updated:
  - `docs/features/train.md`;
  - `boop-ios.md`;
  - the handbook page;
  - `_funkciok.json`, `_jegyek.json`, `_kiadasok.json` and `_dontesek.json`.
- Shipped: merged, deploy green, the app on the phone. Walked through without touching production runs, unless the
  owner names a run to delete.

## 10. Prior art

- **RP Hypertrophy** — one „plan a new mesocycle” page serves both the first run and the next one. It offers template,
  scratch, or copy of a previous one ([help](https://hypertrophy.zendesk.com/hc/en-us/articles/32430129362327), [v0.31
  notes](https://help.rpstrength.com/hc/en-us/articles/34725726510999); snippets only, the help center refused
  automated fetch). **Adopted:** one entry with three paths. Copy maps to *Korábbiból újra*.
- **Hevy** — routines are templates. Deleting a routine keeps logged workouts, and deleting a workout is separate and
  permanent ([help](https://help.hevyapp.com/hc/en-us/articles/35119576252951)). **Adopted:** plan and log are
  separate, so delete removes the plan only. **Rejected:** no block, weeks or pause.
- **Centr** — restarting a program keeps past completions
  ([help](https://help.centr.com/en-US/how-do-i-restart-a-program-3233638)). This is consistent with our restart (old
  run kept).
- **Apple HIG** — no alert for common undoable actions. Alerts are for rare destructive or irreversible steps, with a
  specific verb, and Cancel is never the default. On iOS an action sheet is used for choices tied to an intentional
  action
  ([alerts](https://developer.apple.com/design/human-interface-guidelines/alerts),
  [undo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)). **Adopted:** pause is undo
  instead of a dialog, and delete uses a destructive confirmation.
- Juggernaut AI, Fitbod and Strong: there was no verifiable lifecycle documentation. No source showed a „pause” state,
  so ours is our own design, reusing kímélő mód's whole-week shift.

## 11. Codebase terrain

- **Server** (`backend/.../feature/train`):
  - `MesocycleEntity.status` is a String with the DB CHECK `active|planned|archived`
    (`202606111400_mezo-n5q_create_train.sql:24`).
  - `TrainService.archiveActiveMesos` `:759` archives with no report (fix, §6.1). `activateMesocycle` `:354`,
    `stampRun` `:251`, `closeMesocycle` `:474`, `requireSeason` `:420`.
  - `MesocycleDiscardService.discard` `:44` gives the release paths to reuse for delete.
  - `MesoTemplateService` (`delete` `:105`, `start` `:112`, `restart` `:153`, `saveToTemplate` `:183`).
  - `PlannedBlockStarter` `:28`.
  - `MesoWeeks.weekOf`.
  - `RecoveryReturnPolicy.shiftDays` plus `RecoveryReturnService.apply/revert` `:225-270` is the whole-week shift
    precedent.
  - Many features read `getStartDate()` of the active run: capacity, boop day, fuel, season, character. A shift keeps
    them correct, which is why resume shifts dates rather than storing an offset.
  - Contract `api/feature/train/train.yml`. Gate `mezo.season.mesocycle-gate.enabled` is off in the test profile.
- **Phone:**
  - `ios/Boop/Edzes/Mezociklus/` (`MezociklusokPage`, `MezoDetailPage`, `MezoCurrentCard`, `MezoRestartSheet`,
    `MezoCloseSheet`, `MezoReportPage`, `MezoKit`, `VKMezoParts`).
  - `ios/Boop/EdzesFul/EdzesFulStartPage.swift`: removed. Its wiring is in `EdzesRoom.swift` `fulLayerView`,
    `fulStart`, `openMezo`.
  - `ios/Boop/EdzesTerv/` (`BlockBuilderPage`, `DayEditSheets`, `UjBlokk/**`).
  - `BoopCore/Train/{Mezociklusok,NewBlockModel,BlockBuilderModel,PlanClient,PlanTransport,PlanWire}.swift`, and
    `PlanPreview.swift` stubs (each new op needs one).
- **Kit:**
  - `BoopDesign/Vilagos/` (`VKGlass`, `VKGlassCard`, `VKGlossIcon`, `VKHeroPanel`, `VKTokens`; tokens read-only);
  - drawn icons `ios/Boop/Edzes/EdzesArt.swift`;
  - reference `ios/Boop/Kaja/KajaGloss.swift`, `KajaPage.swift`.
- **Traps:**
  - `replaceDayExercises` re-mints ids, so re-read after save.
  - A cover keeps its first model.
  - A cover cannot rise over a dismissing sheet (450 ms).
  - `.refreshable` leaks into sheets.
  - Regenerate the codemap after every merge.
  - Run the full suite with Testcontainers.
  - Restart and start supersede planned runs, so warn in the confirmation.

## 12. Calls I made (owner can overrule)

- Pause is instant with an undo toast, not a dialog (HIG). Resume confirms with the new end date.
- Resume restarts the week it stopped in from its first day, using kímélő's whole-week shift.
- A planned auto-start waits while a run is paused.
- Deleting a run never deletes its template. Deleting a template never touches runs.
- Choosing a Boop candidate creates a template and opens the builder. Starting happens at the end, which is what
  makes *Mentés csak sablonként* possible.
- The long-pause reminder: one wall card after 14 days, no push.
- The S4 start page is removed and its entry leads to the home.
- Resume keeps the done days of the stopped week and brings back only the rest; a planned run in the way moves later.
- Delete keeps every workout instance (also half-done or skipped); only plan rows, report and proposals go.
- No light week is allowed; a cut-off light week moves to the new last week.
- Leaving a new mesocycle unchosen asks discard-or-keep-as-template.

**Order:** this spec → owner OK → simulator spike (owner OK) → plan with „Kész, ha…” (owner OK) → build. The kit
(`BoopDesign/Vilagos/VKGlass*`, `VKHeroPanel`) is already on main.
