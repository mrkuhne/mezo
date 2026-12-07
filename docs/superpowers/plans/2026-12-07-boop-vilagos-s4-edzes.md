# Boop világos S4 — the Edzés tab (plan)

- **Issue:** `mezo-r36n9.288.6` (parent `mezo-r36n9.288`) · **Branch:** `feat/boop-vilagos-s4-edzes`
- **Spec:** `docs/superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md` §5.6, §8, §11
- **Spike:** six rounds, owner OK 2026-12-07 („Jó, mehet a terv”, commit `2b3b22a05`,
  `-vtab edzes -edzesFul active|none|running|rest|start|plan|custom|calendar`, screenshots
  `docs/design_2.0/prototypes/boop-ios-spike/edzes-ful/v6-*.png`).

## Owner calls from the spike rounds (all 2026-12-07)

1. Keep the week strip at the top (only the week's days — no „mai terhelés / mai cél”); a **calendar button top-left**
   opens a month calendar for picking any day — **on every tab** (kit component; other tabs adopt it in their own work).
2. Today card: workout name, where it sits in the mezociklus, the muscles it works, three fact tiles (start · length ·
   exercise count), **Indítás** + **Másik nap**. No exercise list, no Előzmények, no Gyakorlatok list.
3. Mezociklus card shows where you are; tap → the existing mezociklus detail. No mezociklus → „Mezociklus építése /
   indítása” card → the start page (Új építése · Tervezett · Sablonok · Korábbiak, újra).
4. Under the mezociklus: **Heti terv készítése** (new page: gym days/times, mezociklus, sports — weekly or this week
   only), **Egyedi edzés** (saved own workouts: start, create, edit) and **Egyedi sport** (log one sport session).
5. **Terhelés a héten**: two Bevel-style dials in our orange — **Kardió** and **Izom** — this week's load against the
   band of the past weeks (Optimális / Alacsony / Magas / Tanulom).
6. **Izmok terhelése**: eight groups, each a cropped body-map icon, „NN % terhelés” and a 10-pill bar where the gym
   part (orange) and the sport part (blue) add up; the grey rest is the rested part.
7. Everything from Indítás onward stays exactly as today (player, briefing, ceremony, result, block builder, review…);
   at most the card look may match later (S6 repaints the deep screens after this merges).
8. Buttons quiet (tinted capsule, not loud orange); more spacing; each card a faint wash of its own colour.
9. **The dark ground becomes a softer grey (#202125) on every tab** („túl sötét”, Bevel-like).

## What gets built — four mergeable steps, in this order

### Step 1 — Kit (first merge; Kaja and S6 wait on it)
`ios/BoopKit/Sources/BoopDesign/Vilagos/`:
- `VKCalendar.swift` — `VKCalendarButton`, `VKCalendarSheet` (as in the spike).
- `VKWeekStrip.swift` — the spike's week strip made generic, as agreed with Kaja:
  `VKWeekStrip(days: [VKWeekDay], hue: VKHue, onPick: (String) -> Void)`,
  `VKWeekDay { date (yyyy-MM-dd), letter, number, isToday, isSelected, mark: .done|.planned|.missed|.none|.ring(Double),
  dot: Color?, accessibility }`.
- `VKMuscleMark.swift` — the small body map, cropped onto the group (one side for arms/shoulders), two-colour split.
- `VKTokens.swift` — `VK.ground` → `#202125`.
- Kit preview (`-previewKit`) shows the three new pieces. Merge, then tell Kaja, S6 and the parent session in one line
  each (the ground change reaches every tab).

### Step 2 — The new Edzés face, wired into the existing room
- `ios/Boop/EdzesFul/` keeps the spike's views (`EdzesFulView`, cards, gauges); fixtures stay DEBUG-only.
- **Builder (pure, TDD, `BoopTests/EdzesFul*`):** `edzesFulModel(edzes:sport:schedule:body:mezo:selected:now:)` from
  the stores the room already loads — `EdzesStore` (today, block, week done, session, other days), `SportStore`
  overview (week strip lanes), `SportScheduleStore.weeksLoad` (gauges), `SportBodyWeek` (muscles until step 4),
  `MezociklusokModel` (start page groups). Covers: workout / pótlás / running / done / rest / sport day / none /
  loading / unreachable / past day / future day; no mezociklus; offline (cached + age).
- **Gauges:** Kardió = the week's sport load, Izom = the week's gym load (`/api/train/sport/load`). Band = 0.8×–1.3× the
  average of the previous four weeks that had any load; < 3 such weeks → „Tanulom” (grey, no band). Scale top =
  max(value, band top) × 1.35, rounded to tens. Below the band „Alacsony”, inside „Optimális”, above „Magas” (red).
  **Dependency — one dial for the whole app (owner, 2026-12-07, relayed by the parent session):** every ring uses the
  Kaja session's `VKDialRing` (knurled bezel, 270–300° tick ring, lit ticks in the area's hue, number + word in the
  centre, „0”/top at the ends). If it is on main when step 2 merges, the two gauges are built on it (asked Kaja for an
  optional optimal-band mark); otherwise they ship on the spike's gauge and swap to `VKDialRing` in a small follow-up
  commit as soon as it lands — no second dial component is added to the kit.
- **Wiring:** `EdzesRoom` renders `EdzesFulView` as its face; every action maps to an existing flow: Indítás /
  Folytatom → the existing start; eredmény → result; Másik nap → `OtherDaySheet`; mezociklus card → existing detail;
  build card → start page layer (Új építése → existing builder; Tervezett/Sablon/Korábbi → existing
  `MezociklusokModel` start/activate/rerun); sport card → existing sport page, „Sport rögzítése” → `SportLogSheet`.
  All covers and sheets stay as they are. Sub-pages (start page, Heti terv, Egyedi edzés) are in-place layers.
- **Day picking:** week strip + calendar sheet select a day; the today card shows that day (past: what was done / missed;
  future: what is planned); days after the mezociklus's end are locked in the calendar.
- **Shell:** the `.edzes` case of `VilagosShell.tabPage` becomes one line (`EdzesRoom(...)` with the new face); rebase
  right before the merge.

### Step 3 — Heti terv készítése + Egyedi edzés + Egyedi sport
- **Heti terv page:** week switcher; Edzőterem card (mezociklus row or build button, „Mikor mész edzeni” — gym time
  slots via `GET/PUT /api/train/gym-schedule`, hand-written lenient client like the block builder's); day rows with
  „+” → Edzőterem ezen a napon (gym slot) · Sport minden héten (sport schedule slot) · Sport csak ezen a héten (sport
  event) — existing `SportScheduleStore` writes; remove by swipe with the existing undo.
- **Egyedi edzés page:** saved own workouts from `/api/train/custom-workouts` (new hand-written client: list, create,
  update, delete); Indítás starts it through the existing start path (`templateSessionId`); Új saját edzés →
  name + exercises with the block builder's existing add-exercise sheet; edit = same form.
- **Egyedi sport:** opens the existing `SportLogSheet` (one-off session).

### Step 4 — Muscle load now (server + app)
- **Server (contract first):** `GET /api/train/sport/recovery` → `{ asOf, muscles: [{ muscle, fatigue (0…1),
  gymPart (0…1), sportPart (0…1) }] }`. Pure `SportMath.recovery(gym, sport, now)`: every done gym set and sport
  session of the last 7 days adds its muscle load (same weights as the weekly body heat), decaying with a 48-hour
  half-life for gym and 36 hours for sport; 1.0 = the load of one hard session for that muscle (a fixed reference per
  muscle size, tuned on the owner's last month of data, read-only). Unit tests for decay, cap, split; one IT.
  Contract in `api/feature/…`, `api/openapi.yml` regenerated, `BoopAPI` not used (hand-written lenient client).
- **App:** the muscle card switches from the weekly heat to this read; 8 groups (Mell, Hát, Váll, Bicepsz, Tricepsz,
  Comb, Far, Törzs) map the server's muscle tokens; percent = fatigue, bar = gym + sport parts.
- **Deploy** the backend (no schema change, no data change), then install.

## Kész, ha…

- [ ] Every screen of the approved spike is there and matches it by eye: tab (active, running, rest, done, none, past
      day, future day), calendar sheet, start page, Heti terv, Egyedi edzés; quiet buttons, colour washes, spacing.
- [ ] Empty / loading / error / offline states on the tab and the three pages; smallest iPhone width; reduced motion.
- [ ] Dynamic Type at the largest sizes (grids fall to one column) and VoiceOver labels on every control, dial, bar and
      day; no emoji, no „Mezo” in any visible string.
- [ ] Parity: from Indítás onward everything behaves as before (start, resume, briefing, player, ceremony, result,
      other day, block builder, review, year plan, mezociklus flows); no behaviour change outside the spec.
- [ ] Cached content shows instantly, fresh data behind it; no new work at app launch; smooth scroll on the tab
      (Instruments if it stutters).
- [ ] The grey ground shows on every tab; nothing else in other tabs changed.
- [ ] Gates: `xcodebuild test` BoopKit + Boop green; backend focused ITs + `ArchitectureTest`
      (`-Dmezo.test.use-testcontainers=true`); `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0/0.
- [ ] Docs: `docs/features/boop-ios.md` (Edzés tab), the sport/train backend feature doc (recovery read), feature
      index row, milestone entry; handbook `docs/boop-handbook/07-edzes/edzes-ful.md`; `_dontesek.json`,
      `_kiadasok.json`, `_funkciok.json` (recovery reaches the app).
- [ ] Shipped: merged to main, backend deploy green and the version live, recovery read answering on production for
      the owner's account, the app installed on the phone and walked through; Notion synced; issue closed.

## Amire most adsz engedélyt

- **Merge to main** twice-plus (kit first, then the tab, then Heti terv/Egyedi, then the server read) — each local
  `--no-ff`, no self-PR.
- **The grey ground on every tab** — a kit change that other tabs' work will see; I tell those sessions.
- **The shared API file** (`api/openapi.yml`): the Napló work that held it is finished; I take it for the new read.
- **Backend deploy** of one new read-only endpoint (no database schema change, **no production data change**). I read
  the last month of your training data (read only) to tune what „100 %” means.
- **Phone install** at the end, if no other session is installing at that moment (I check first). If the phone is
  locked, it stays the one open item.
- **The `.edzes` line in the shared tab file** (my agreed slice of it).
- **Follow-up, not in this work:** putting an own workout on a specific day of the week needs a new server plan field —
  I file it as a ticket.

## Order of risk

Step 2 is the largest (the room is big); steps 1, 3, 4 are independent of each other after step 1. If step 4's tuning
needs more data than a month gives, the card keeps the weekly heat with a „Tanulom” note and the rest ships.
