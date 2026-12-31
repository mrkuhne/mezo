---
title: Intention — Daily Creed, Foci & Evening Reflection
type: feature-domain
status: done
updated: 2026-12-31
tags: [today, habit, growth, backend, frontend, data-layer, progression]
key_files:
  - backend/src/main/java/io/mrkuhne/mezo/feature/intention
  - api/feature/intention/intention.yml
related: [dayclose, boop-ios, today, habit, growth, _platform-data-layer, _platform-api-backend]
---

# Intention — Daily Creed, Foci & Evening Reflection

> **2026-12-31 — one source for every AI feature, the base (`mezo-r36n9.585`, slice 2).** `IntentionFactReader` (the
> day's focus) and `CreedStandingReader` (the creed) offer the owner's own words to the common source. The chat
> knows the day's focus by the reader's own opening words (`IntentionFactReader.FOCUS`), so the two cannot drift apart.
> Details: [`lifelog.md`](lifelog.md).

> **2026-11-12 — Boop B3 Napi ritmus (`mezo-r36n9.13`).** `intention_focus` gained a nullable **`client_ref`** (unique per owner among live rows with a ref): `POST /api/intention/focus` accepts an optional `clientRef`, so a retried write from the phone's outbox returns the same focus instead of adding a second (`IntentionService.addFocus(clientRef)`; the 3-foci cap still answers 409, which the phone treats as final). The web sends no ref and is untouched. The goal of the day in Boop is the first focus; the evening outcome reaches `daily_intention.reflection` through the day close (`IntentionService.reflect`, see [`dayclose.md`](dayclose.md)). Migration `202611121110_mezo-r36n9.13_client_refs.sql`; test `IntentionFocusClientRefIT`.

> **2026-10-10 — Folyadék F2 · Nap (`mezo-n4wf5.2`).** `IntentionSheet` („Mi ma a fókuszod?") and `ReflectSheet` („Szándékkal élted a napot?") are light `fo-sheet`s with the shared `FoSheetHead`; they open from the Rutin page's intention rows and its hero button („Leírom" / „Válaszolok"). **Mai no longer opens `IntentionSheet`:** the companion block and its creed line went with the old hub, so the surfaces of this feature are `/nap/rutin` and Napzárás act 4 (the inline `Igen` / `Részben` / `Nem` pills). Data, contract and XP rules are unchanged. See [`today.md`](today.md), [`habit.md`](habit.md).

> **2026-10-07 — Kihagyás S3 (`mezo-q4xt2.3`).** No intention change; `NapHubPage` only passes the Fuel `guidance` flag, `skippedKcal` and `fuelMode` to the Fuel preview (see [`today.md`](today.md)).

> **2026-09-30 — Kihagyás S2 (`mezo-q4xt2.2`).** No intention change; `NapHubPage` gained the kímélő mód slot above the Napzárás card ([`today.md`](today.md)).

> **2026-09-23 — Üveg U3 (`mezo-me75u.3`).** The intention and reflect sheets opened from Nap · Rutin wear the floating glass sheet with lit flat buttons. Behavior unchanged. Look: [`uveg-style-bible`](../design_2.0/2026-09-23-uveg-style-bible.md), parity reference [`uveg-nap.html`](../design_2.0/prototypes/uveg-nap.html).

> A two-layer intentionality practice — a standing **creed** (one editable north-star sentence) + up to **3 daily foci** + a holistic **evening reflection** (`igen`/`részben`/`nem`) — surfaced on the Nap spine (`/nap`) as the hub's **Kreed tile** opening `IntentionSheet` (the Design 2.0 re-face, mezo-d20.2.1, replaced the `IntentionBanner` creed chip + evening reflection block), plus two **DERIVED** habits in the morning/evening chains and one **DERIVED** `growth_intention` daily quest. **Status: ✅ done** (backend + FE real + FE mock). It has **no route/tab of its own** — it rides Today, [habit.md](habit.md), and [growth.md](growth.md). Driving spec: [`2026-07-20-daily-intention-design.md`](../superpowers/specs/2026-07-20-daily-intention-design.md); tone ADR [0010](../decisions/0010-gamified-growth-xp-feedback-not-payment.md) (XP is feedback, not payment). bd `mezo-a686`.

## 1. Summary

**Intention** is a small deliberate-living practice built to counter drift ("csak úgy vagyok"). It has two layers plus a nightly close:

- a **standing creed** — a single editable north-star sentence shown every day (the constant reminder, quiet/italic);
- up to **3 daily foci** — concrete one-line intentions for *this* day (the prominent, display-font lines);
- a **holistic evening reflection** — one `yes|partial|no` answer over the whole day.

It lives in its **own `feature/intention` domain** (not piggybacked on the activity log or `goal.identityFrame`) so the home-screen reads are deterministic and cleanly testable. It surfaces on three seams: the **`IntentionBanner`** on Today (two variants), two **DERIVED** habits in the existing chains (`daily_intention` MORNING / `intention_reflect` EVENING), and a **DERIVED** `growth_intention` GROWTH quest. Crucially it adds **no new progression source** — every XP amount rides the existing **HABIT** + **QUEST** completion tails ([habit.md](habit.md), [growth.md](growth.md)); the intention endpoints award nothing themselves. Only the **first** focus of the day earns the reward (habit + quest + XP); extra foci are free (no XP farming — ADR 0010). The LIFE skill is **`mindset` (Szemlélet)**.

Status per layer: **backend** ✅ (`feature/intention` — 3 tables, `IntentionService`, `IntentionController`, `IntentionProperties`, switch-gated), **FE real** ✅ (both `IntentionBanner` variants + the sheets over the real endpoints), **FE mock** ✅ (deterministic seed: a creed + 2 foci + no reflection; first-focus mock also moves the account XP total). Design decisions are spec §2 **D1–D6**.

## 2. User-facing behavior

Intention has no page of its own — it is exercised through three surfaces:

### `IntentionBanner` on Today — two variants (`features/today/components/IntentionBanner.tsx`)

Since the daypart-faces re-composition (`mezo-j7u4`, [ADR 0014](../decisions/0014-today-daypart-faces.md)) the component takes an explicit **`variant: 'chip' | 'reflect'`** prop and **the daypart decision moved OUT of it into the caller** — whichever daypart component mounts it. The full-card `.intent*` banner is gone (its CSS retired). Since the iOS listanyelv rewrite (`mezo-e26w`) both variants render into `DayGroups`' `focus` slot as their **own `TodayList`** (`features/today/components/TodayList.tsx`) — `DayGroups` adds no heading of its own over the slot; each variant supplies its own `label`, so the chip and the reflection sit in two separate boxes, not one shared "Fókusz" group. The five states survive, redistributed:

**`variant="chip"` — the creed chip** (mounted by `DaypartMorning.tsx:43` and `DaypartDay.tsx:79` into their `DayGroups` `focus` slot, i.e. the 🌅 Reggel and ☀️ Nap dayparts). A `TodayList label="Fókusz"` (or `"Fókusz · {n} / {cap}"` once foci exist, the header's `action` slot carrying the one CTA) wrapping a `.td-creed` block plus one `TodayRow` per live focus (`IntentionBanner.tsx:57-85`):
1. **No creed** — a plain `<span className="td-creed-q">` prompt + the header CTA opens `CreedSheet`.
2. **Creed, no focus** — the creed as a `button.td-creed-q` + the header CTA `+ Mai fókusz` (opens `IntentionSheet`).
3. **Foci set** — the header counter plus **one `TodayRow` per live focus** (`tone="plain" icon="✦" accessory="none"`) underneath the creed. **This row list is load-bearing, not decoration:** without it the feature is write-only — you add a focus, save, and it appears nowhere on Today. (It was: the first cut of the chip dropped the foci, and mutating `onSave` to a no-op left all 202 `features/today` tests green. Caught in review, fixed, now covered.)
   The **creed text itself is the `CreedSheet` opener** (`button.td-creed-q`, `IntentionBanner.tsx:72-75`) — the retired banner's separate `szerkeszt` affordance. Without it `CreedSheet`/`setCreed` would be **unreachable app-wide**, since the creed line is its only surface.
   The foci rows now ride **`TodayRow`, not `shared/ui/ItemRow`** (`IntentionBanner.tsx:83`) — the Today-wide `mezo-e26w` rule that `ItemRow` stayed Fuel/routine-editor territory (see [today.md](today.md); `ItemRow` itself was deleted as dead code in `mezo-8slef`); a focus row still carries no subtitle or action, just the `✦` icon and the user's own prose as the title.

**`variant="reflect"` — the evening reflection** (mounted by `DaypartEvening.tsx:139` into the 🌙 Este daypart's `DayGroups` `focus` slot). Its own `TodayList label="Reflexió"` wrapping a `.reflect` block:
4. **Reflect row** — `Szándékkal élted a napot?` + three inline buttons **`Igen` / `Részben` / `Nem`** (write `reflect(value)` directly — no sheet).
5. **Reflected** — once answered, collapses to `✓ {label} — a mai szándékodra reflektáltál.`

The reflect variant **ghosts when there is nothing to reflect on** (no creed, or no foci) — a stricter guard than the chip's, and its own: `DaypartEvening` mounts it unconditionally, so the check has to live in the component.

**Honest ghost (both variants):** renders `null` when the day is still unresolved (real mode before data / switch off) — `isPending && no foci && no creed` (`IntentionBanner.tsx:26`).

**Note on the timing seam:** which variant a user sees is now decided by the **sleep-anchored face model** (off `useSleepGoal()`'s wake/bed) rather than by `daypartNow()`'s fixed 4–11 / 12–17 / 18–3 bands. A consequence of „act-anywhere": selecting the **Este** capsule at 16:00 shows the reflection, and selecting **Reggel** at 22:00 shows the chip — deliberate, and the same retroactive affordance every other Today row gained.

### Two DERIVED habits in the chains ([habit.md](habit.md))
- **`daily_intention`** (MORNING, position 7, „Napi szándék", anchor „reggeli rutin után", xp 10) — its `Logolás` button opens `IntentionSheet` (add a focus). The habit completes **derived** off `intention_focus_set` (today has ≥ 1 focus), never self-claimed.
- **`intention_reflect`** (EVENING, position 3, „Szándékkal éltem?", anchor „konyhazárás után", xp 5) — its button opens a tiny `ReflectSheet` (the 3 choices), completing derived off `intention_reflected` (today's reflection is set).

Both map to the `mindset` LIFE skill. The CTA kinds are `intention-sheet` / `intention-reflect` in `features/today/logic/habitAction.ts` (the `sleep-sheet`/`meal-sheet` precedent — the sheet is the honest log surface, the habit stays DERIVED); since `mezo-j7u4` both are **dispatched by `TodayPage`'s `act()`** (`TodayPage.tsx:243-244`) from the habit's row on its own daypart face, rather than by the retired `RoutineCard`.

### One DERIVED `growth_intention` quest ([growth.md](growth.md))
A GROWTH-slot daily quest („Fogalmazd meg a mai szándékod", xp 20, `metric: intention_focus_set`) that completes derived on the same focus signal via `QuestEvaluator`.

## 3. Architecture & data flow

```
IntentionBanner chip+reflect (Today faces) / TodayPage act() (habit CTAs)
  → useIntentionDay(date) / useIntentionActions(date)   (@/data/hooks)
      mock: mockIntentionDay seed (+ awardGamificationEvent on the FIRST focus only)
      real: intentionApi → GET /api/intention/day/{date}
                         | PUT /creed | POST /focus | DELETE /focus/{id} | POST /reflect
              → IntentionController (implements IntentionApi, INTENTION_SWITCH-gated)
              → IntentionService (getDay / setCreed / addFocus[cap→409] / removeFocus / reflect)
              → {IntentionCreedRepository, IntentionFocusRepository, DailyIntentionRepository}
              → intention_creed | intention_focus | daily_intention (Postgres)

  HabitEvaluator / QuestEvaluator read the intention repos directly (intention_focus_set /
  intention_reflected) → completion + XP flow through the HABIT + QUEST award tails.
```

- **`useIntentionDay`** (`data/intention/intentionHooks.ts:12`) is a **`useDualQuery`**: mock returns `mockIntentionDay` synchronously via `initialData`; real fetches and, while unresolved, returns the **honest-empty** `EMPTY(date)` (`{ creed:null, foci:[], reflection:null, focusCap:3 }`) — never the seed. Query key `['intentionDay', date]`.
- **`useIntentionActions`** exposes `setCreed / addFocus / removeFocus / reflect` (+ `pending`). A **real** write invalidates `['intentionDay',date]` **+ `['habitDay',date]` + `['dailyQuests',date]` + `['progressionProfile']`** (so the habit/quest cards and account XP reflect the derived completion). **Mock** writes patch the cache directly and, on the **first** focus of the day only, call `awardGamificationEvent(qc, { type:'HABIT', xpOverride:10 })` (`intentionHooks.ts:49` — the account-XP precedent; the side effect is lifted out of the pure updater, mirroring `habitHooks`); foci 2–3 award nothing. The mock `reflect` additionally mirrors the server-side `intention_reflected` derivation (`mezo-o5hx`): it calls `completeMockDerivedHabit(qc, date, 'intention_reflect')` (from `@/data/habit/habitHooks`) so the EVENING chain row ticks immediately, and awards `{ type:'HABIT', xpOverride:5 }` only when the row actually flipped — a re-reflect updates the stored value but never re-awards.
- **Backend** (`IntentionService`): `getDay` composes `{ creed?, foci[] (oldest-first), reflection?, focusCap }`; `setCreed`/`reflect` **upsert** the single creed row / the day's `daily_intention` row; `addFocus` inserts a focus and throws **409 `INTENTION_FOCUS_CAP`** when the day already holds `focus-cap` (3) live foci — the **cap is service-enforced, not a DB constraint** (`IntentionService.java:83-87`); `removeFocus` soft-deletes (the typo path). **No XP is awarded in any endpoint** — completion is derived by the habit/quest evaluators reading these repos.
- **Ownership** is server-side from `CurrentUserId`; every finder is owner-scoped + soft-delete-aware. Text is stripped, blank-rejected (400 `INTENTION_TEXT_REQUIRED`), and truncated to the configured limit (`requireText`).

## 4. Data model & API

### Frontend types (`frontend/src/data/types.ts:840-849`)
- `Reflection = 'yes' | 'partial' | 'no'`
- `IntentionFocus { id, focusDate, text }`
- `IntentionDay { date, creed: string|null, foci: IntentionFocus[], reflection: Reflection|null, focusCap: number }`

Wire↔domain mapping in `data/intention/intentionApi.ts` (`toDay`/`toFocus` off `api.gen.ts`); mock seed in `data/intention/intentionMock.ts` (`mockIntentionDay` — a creed + 2 foci, no reflection).

### Contract ([`api/feature/intention/intention.yml`](../../api/feature/intention/intention.yml), tag `Intention` → `IntentionApi`, `IntentionController implements IntentionApi`, gated `mezo.feature.intention.enabled` — off ⇒ the whole surface 404s and no intention beans exist)

| Method + path | Operation | Returns | Errors |
|---|---|---|---|
| `GET /api/intention/day/{date}` | `getIntentionDay` | `IntentionDayResponse{date, creed?, foci[], reflection?(yes\|partial\|no), focusCap}` | — |
| `PUT /api/intention/creed` (`{text}`) | `setCreed` | `IntentionCreedResponse{text}` | 400 `INTENTION_TEXT_REQUIRED` |
| `POST /api/intention/focus` (`{date, text}`) | `addFocus` | `IntentionFocusResponse{id, focusDate, text}` | 400 `INTENTION_TEXT_REQUIRED`; **409 `INTENTION_FOCUS_CAP`** |
| `DELETE /api/intention/focus/{id}` | `removeFocus` | 204 | 404 `INTENTION_FOCUS_NOT_FOUND` |
| `POST /api/intention/reflect` (`{date, value}`) | `reflect` | `IntentionDayResponse` | 400 `INTENTION_REFLECTION_INVALID` |

Errors go through `SystemRuntimeErrorException` + `SystemMessage` (codes in `backend/src/main/resources/messages.properties:34-37`) per [`error_handling.md`](../references/error_handling.md).

### Tables (migration [`202607201200_mezo-a686_create_intention.sql`](../../backend/src/main/resources/db/changelog/1.0.0/script/202607201200_mezo-a686_create_intention.sql) — all `extends OwnedEntity`, UUID pk, soft-delete via `@SQLDelete`/`@SQLRestriction`)
- **`intention_creed`** — the standing creed, **one live row per user**: `text varchar(280)`; partial-unique `uq_intention_creed_user (created_by) where is_deleted = false`. Upserted.
- **`intention_focus`** — the day's foci, **many per day**: `focus_date date`, `text varchar(200)`; index `idx_intention_focus_user_date (created_by, focus_date) where is_deleted = false`. The **max-3-per-day cap is enforced in the service (409)**, not the DB.
- **`daily_intention`** — the day's holistic reflection, **one per day**: `intention_date date`, `reflection varchar(8)` (`ck_daily_intention_reflection` CHECK `yes|partial|no`); partial-unique `uq_daily_intention_user_date (created_by, intention_date) where is_deleted = false`. Upserted.

**No `level_up_event` CHECK change** — intention adds no progression source (XP rides HABIT + QUEST). The three tables are prepended to the `ResetDatabase` TRUNCATE list (`support/ResetDatabase.java:40`).

### Config
- **Switch:** `mezo.feature.intention.enabled` (`FeaturesConfiguration.INTENTION_SWITCH`, default `true`; `@ConditionalOnProperty` on the controller + service).
- **Tunables:** `IntentionProperties` (`@Validated`, prefix `mezo.intention`): `focus-cap` 3, `creed-max-len` 280, `focus-max-len` 200 (`application.yml:541`). Never code constants ([`configuration_conventions.md`](../references/configuration_conventions.md)).

## 5. Integrations

**Companion source access:** Chat can read stored intention days and reflections across historical dates through the owner-scoped full-source reader. See [companion source access](companion.md#complete-personal-source-access-mezo-rj21410) for ownership, pagination and continuation rules.

All inbound edges are **pure reads** — habit/quest depend on intention; intention depends on neither (`feature_slices_are_cycle_free` holds).

- **← Habit** (`HabitEvaluator`, `mezo-a686`): injects `IntentionFocusRepository` + `DailyIntentionRepository` directly (plain JPA beans, always present — the `MealItemRepository` cross-feature-read precedent) and gains two metrics, both in `INTRADAY_METRICS`: **`intention_focus_set`** (today's live focus count ≥ 1) and **`intention_reflected`** (today's `daily_intention.reflection` non-null). The `daily_intention` / `intention_reflect` catalog habits complete derived off these. `NapRutinPage`'s row action opens `IntentionSheet` / `ReflectSheet` from the habit's row (`TodayPage`'s `act()` until the Design 2.0 cleanup). Contract: the two metric signals + the `mindset` LIFE skill. See [habit.md §3/§5](habit.md).
- **← Quest** (`QuestEvaluator`, `mezo-a686`): injects `IntentionFocusRepository` and gains the **`intention_focus_set`** case for the DERIVED `growth_intention` GROWTH quest. Contract: the focus signal + the `mindset` skill. See [growth.md §4](growth.md).
- **→ Karakter (`mezo-1gim.15`):** the character dossier's trend window reads intention alongside needs, the decision journal and gratitude — one more **pure outbound read**, no write-back and no new intention-side code. See [`character.md`](character.md).
- **→ Progression:** **none directly** — intention writes no `level_up_event`; XP lands only through the **HABIT** + **QUEST** award tails already in place (`ProgressionService.applyHabit` / `applyQuest`).
- **→ Today:** both `IntentionBanner` variants read `useIntentionDay(localDateString())` themselves (the component owns its data; the faces pass only `variant`). The chip rides the Reggel + Nap faces, the reflection the Este face. `DayArc` no longer exists to sit above/below. See [today.md §2](today.md).
- **↔ Account progression / `AppHero` (mock-mode side-effect):** the first-focus mock write calls `awardGamificationEvent({type:'HABIT', xpOverride:10})` so the account XP ledger moves in an offline demo (one more call site of the mock account-XP precedent, [growth.md §2](growth.md)); real mode never calls it (account XP is derived from the profile). Foci 2–3 award nothing in either mode.

## 6. How to use it (consume)

```ts
import { useIntentionDay, useIntentionActions } from '@/data/hooks'

const date = localDateString()                                  // shared/lib/dates.ts (local tz)
const { data, isPending } = useIntentionDay(date)               // IntentionDay (real: EMPTY(date) while unresolved)
const { setCreed, addFocus, removeFocus, reflect, pending } = useIntentionActions(date)

await addFocus('Ma jelen leszek minden beszélgetésben')         // 409 INTENTION_FOCUS_CAP past the cap
await reflect('partial')                                        // yes | partial | no
```

- **Ghost-guard:** render nothing while `isPending && data.foci.length === 0 && !data.creed` (real mode before data / switch off) — the `IntentionBanner` honest ghost, shared by both variants; `variant="reflect"` additionally ghosts without a creed **or** without foci.
- Never import `intentionApi` / `mockIntentionDay` directly — go through `@/data/hooks`.
- The cap is enforced both server-side (409) and, in mock, by an under-cap check before the optimistic patch; the banner simply hides `+ Fókusz` at the cap.

## 7. How to extend it

- **New focus/reflection-derived habit or quest:** the signal already exists — reuse `intention_focus_set` / `intention_reflected` in a new catalog entry (`content/habit-catalog.json` or `quest-catalog.json`, `metric` = one of those) with a `mindset` (or other LIFE) skill; no evaluator change needed. A *new* intention signal → add a `case` to `HabitEvaluator.satisfied` / `QuestEvaluator.satisfied` reading the intention repos (pure reads only — honest completion) and register it in the right closure set.
- **New intention field/endpoint:** contract-first ([`api_contract_conventions.md`](../references/api_contract_conventions.md)) → `IntentionService` + repo/entity per [`docs/references/*.md`](../references/) → migration ([`liquibase_conventions.md`](../references/liquibase_conventions.md), remember the `ResetDatabase` TRUNCATE list) → dual-mode hook (`useDualQuery` recipe in [`_platform-data-layer.md`](_platform-data-layer.md)) → both `pnpm test` modes green.
- **New tunable** → `IntentionProperties` (`mezo.intention.*`), never a code constant ([`configuration_conventions.md`](../references/configuration_conventions.md)).
- **Mock parity:** mirror any new field in `data/intention/intentionMock.ts` so both test modes stay green.

## 8. Testing

- **Backend ITs** (`feature/intention/`, extend `ApiIntegrationTest`/`AbstractIntegrationTest` + real Postgres; data via `support/populator/IntentionPopulator`, the three tables in `ResetDatabase`):
  - `IntentionApiIT` — creed upsert + read, focus add up to the cap then **409**, blank → 400, remove focus, reflect upsert + invalid value 400, `getDay` composition + `focusCap`, switch-off → 404.
  - `IntentionServiceIT` — `setCreed` single-row upsert, `addFocus` cap-at-three, `removeFocus` frees capacity, `reflect` upsert, `getDay` exposes cap.
  - `IntentionDerivedIT` — `intention_focus_set` / `intention_reflected` satisfy the habit metrics after a focus / reflection.
  - `IntentionEntityIT` — owner-scoped soft-delete round-trip.
  - **Sibling counts:** `HabitCatalogIT` / `QuestCatalogIT` cover the +2 habits / +1 quest; `HabitApiIT` + `HabitServiceIT` were updated for the new chain sizes (MORNING **7**, EVENING **5**, catalog **12**) and the perfect-day chain now includes `daily_intention` / `intention_reflect`.
- **FE** (both modes green): `data/intention/intentionHooks.test.tsx` (dual-mode read; mock cache-patch + first-focus-only `awardGamificationEvent`; real invalidation fan-out) and `features/today/components/IntentionBanner.test.tsx` (both variants' state branches + the foci rows the write path depends on). Sheet coverage and the Today-side composition (which face mounts which variant) live under `features/today`.
- **Gate:** `cd frontend && pnpm build && pnpm test && VITE_USE_MOCK=true pnpm test`; `cd backend && ./mvnw clean test -Dtest='Intention*IT,Habit*IT,QuestApiIT,QuestCatalogIT' -DargLine=-Xmx3g`.

## 9. Decisions, gotchas & deferred

- **Web screens retired 2026-11-19 (#52, mezo-r36n9.97.3).** The web app was switched off; the frontend paths this doc used to list are in git history.
- **Re-dress review (visszaöltöztetés close-out, `mezo-ju4j6.16`, 2026-09-21).** A tracked path (`NapHubPage.tsx`) moved after this doc, in the Nap orbit re-dress (`mezo-izma7`). Reviewed: the change is **skin only** — no route, hook, contract, mutation or state machine moved, and the slice closed with a reverse parity checklist on its own bead. Nothing in §§1–8 needed a correction; for how these screens now LOOK, the canon is the [restored-world style bible](../design_2.0/2026-09-17-restored-world-style-bible.md), not this doc.

- **A napom review, `mezo-yjzhw.4` (2026-09-24) — another skin-only `NapHubPage.tsx` move, unrelated to intention.** `NapHubPage` now mounts `<NapzarasCard now={tick} />` (`frontend/src/features/today/pages/NapHubPage.tsx:61`) directly above the `.nap-center-orbit` (the Kreed tile lives inside that orbit, untouched). The card is the evening Napzárás entry point — shown 20:00–24:00 local time unless the ritual is already closed — and is unrelated to the intention/creed/reflection flow this doc covers; see [ritual.md](ritual.md) for what it is and [today.md](today.md) for the "A napom" page it links to.

- **Decisions (spec §2 D1–D6):** standing creed + daily foci (D1); morning set + evening reflect mapping onto the two habit chains (D2); own `feature/intention` domain, not the activity log / goal identity (D3); short list, max 3, holistic single reflection, first-focus-earns (D4); **no new progression source** — HABIT + QUEST tails, skill `mindset` (D5); `IntentionBanner` on Today, five states (D6 — **the placement half was superseded by [ADR 0014](../decisions/0014-today-daypart-faces.md)**: the five states are split across a `chip` variant on the Reggel/Nap faces and a `reflect` variant on the Este face; no state was lost). Tone: ADR [0010](../decisions/0010-gamified-growth-xp-feedback-not-payment.md).
- **Gotcha — the focus cap is service-only.** `intention_focus` has no DB row-count constraint; the max-3 is enforced in `IntentionService.addFocus` (409) and echoed as `focusCap` in `getDay`. A direct insert would bypass it — intentional (spec §3).
- **Gotcha — only the FIRST focus earns.** Foci 2–3 are free by design (no XP farming, ADR 0010). In mock mode the account-XP award is gated on `current.foci.length === 0`; real mode simply completes the habit/quest once (idempotent per `habit_day.id` / quest id).
- **Gotcha — no XP in the intention endpoints.** All XP is derived by the habit/quest evaluators reading the intention repos; the intention writes only invalidate the habit/quest/profile query keys so the FE reflects it.
- **Gotcha — creed & reflection upsert to a single live row.** `setCreed` (one per user) and `reflect` (one per user × day) reuse the existing non-deleted row, so repeated saves don't accumulate rows.
- **Out of scope (spec §9):** per-focus checkable "did I hold this" state (foci are stated intentions; the reflection is holistic); a weekly intention review on Insights; editing a focus in place (v1: remove + re-add); AI suggestions for foci/creed; streaks/analytics beyond the two habits' 28-day strength; push/notification reminders.

## 10. Key files

- **Backend** (`backend/src/main/java/io/mrkuhne/mezo/feature/intention/`): `service/IntentionService.java` · `controller/IntentionController.java` (implements `IntentionApi`) · `entity/{IntentionCreedEntity,IntentionFocusEntity,DailyIntentionEntity}.java` · `repository/{IntentionCreedRepository,IntentionFocusRepository,DailyIntentionRepository}.java` · `mapper/IntentionMapper.java` · `config/IntentionProperties.java`. Switch: `techcore/configuration/FeaturesConfiguration.INTENTION_SWITCH`. Evaluator seams: `feature/habit/service/HabitEvaluator.java` (`intention_focus_set`/`intention_reflected` cases + `INTRADAY_METRICS`) · `feature/quest/service/QuestEvaluator.java` (`intention_focus_set` case).
- **Migration:** `backend/src/main/resources/db/changelog/1.0.0/script/202607201200_mezo-a686_create_intention.sql` (3 tables) · messages `INTENTION_TEXT_REQUIRED`/`INTENTION_FOCUS_CAP`/`INTENTION_FOCUS_NOT_FOUND`/`INTENTION_REFLECTION_INVALID` in `messages.properties`.
- **Catalog:** `content/habit-catalog.json` (`daily_intention` MORNING/pos7/xp10 + `intention_reflect` EVENING/pos3/xp5) · `content/quest-catalog.json` (`growth_intention` GROWTH/xp20).
- **Contract:** `api/feature/intention/intention.yml` (tag `Intention`, 5 endpoints, `IntentionDayResponse`/`IntentionCreedResponse`/`IntentionFocusResponse`/`SetCreedRequest`/`AddFocusRequest`/`ReflectRequest`).
- **FE data:** `frontend/src/data/intention/{intentionApi,intentionMock,intentionHooks}.ts` (+ barrel line in `data/hooks.ts:37`; types `Reflection`/`IntentionFocus`/`IntentionDay` in `data/types.ts`).
- **FE UI:** `features/today/pages/NapHubPage.tsx` — the **Kreed tile** (the hub's one remaining sheet owner, `focusOpen` → `IntentionSheet`) · `features/today/sheets/{IntentionSheet,ReflectSheet}.tsx` (`IntentionBanner.tsx` and `CreedSheet.tsx` were deleted with the `TodayPage`/`Daypart*` composition in the Design 2.0 cleanup `mezo-d20.9.1`) · `features/today/logic/habitAction.ts` (`intention-sheet`/`intention-reflect` kinds, now dispatched by `NapRutinPage`'s row action) · CSS: `.td-creed`/`.td-creed-q` (the creed block) + `TodayRow`/`TodayList` (`prototype.css`'s `.td-*` family, see [today.md](today.md)) + the surviving `.reflect*` block — the `mezo-j7u4`-era `.creedchip*` family is unused since `mezo-e26w` (dead CSS, not yet swept), see [`_platform-design-system.md` §3](_platform-design-system.md).
- **Tests:** `backend/src/test/java/io/mrkuhne/mezo/feature/intention/{IntentionApiIT,IntentionServiceIT,IntentionDerivedIT,IntentionEntityIT}.java` + `support/populator/IntentionPopulator.java` · `frontend/src/data/intention/intentionHooks.test.tsx` + `frontend/src/features/today/components/IntentionBanner.test.tsx`.
- **Docs:** spec [`docs/superpowers/specs/2026-07-20-daily-intention-design.md`](../superpowers/specs/2026-07-20-daily-intention-design.md) · ADR [0010](../decisions/0010-gamified-growth-xp-feedback-not-payment.md).
