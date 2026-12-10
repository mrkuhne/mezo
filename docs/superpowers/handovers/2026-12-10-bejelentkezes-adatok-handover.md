# Handover — the redesigned daily check-ins: what data you get (2026-12-10)

**From:** session „Daily check-in kérdések és UX" (spec `docs/superpowers/specs/2026-12-10-boop-napi-negy-bejelentkezes-design.md`).
**To:** Regeneráció — számítás bővítése (`mezo-r36n9.288.21`) and Terhelés-számítás (`mezo-r36n9.288.20`).
**Owner decision 2026-12-10:** the load and recovery **calculation** stays with you („regeneráció és terhelés
számítást most ne piszkáljuk … majd ott csinálom"). The check-in redesign does not touch `BoopScores`,
`BoopTerheles`, `EnergyCurveModel`, `capacity/**` or `ReadinessAssessor`. It only reads what you publish.

## 1. What changes in the data

Today the phone asks the five core items + one rotating „question of the day". After the redesign every moment asks
a **fixed set, decided by the server** (`mezo.checkin.plan.slots` in `application.yml`; the phone reads the slot
plan's `items`). The question of the day is retired (the plan returns `adaptive: null`).

| Slot | Moment | Items (ask order) |
|---|---|---|
| `06:30` | Reggel | energy, mood, stress, body, mental, motivation, hunger, craving, **rested, soreness, pain** |
| `10:00` | Délben | energy, mood, stress, body, mental, motivation, hunger, craving, digestion |
| `14:00` | Délután | energy, mood, stress, body, mental, motivation, hunger, craving, digestion, pain |
| `20:00` | Este (evening close) | energy, mood, stress, body, mental, motivation, hunger, craving, digestion, connection, day |

Slot is chosen by the phone's clock at capture: before 10:00 → 06:30, until 14:30 → 10:00, later → 14:00; the
evening close writes 20:00. Catch-ups from the Napló are stamped at the slot's own time (up to 7 days back).

**Expect dense data:** every item that is in a slot's list is asked every time; a NULL means skipped or „Most csak
ennyi" (`quick_exit = true`), never zero.

## 2. Field names and scales (unchanged — promised stable)

- Every scale item is an **int 1–10**. Ids unchanged (`CheckInItem`).
- Polarity: **higher = better** for energy, mood, body, mental, rested, motivation, digestion, connection, day.
  **Higher = worse** for stress, soreness, pain intensity. hunger and craving are neutral (state, not good/bad).
- `body` keeps its id; only the phone label changes to „Fizikai fáradtság" (question „Mennyire friss a tested?",
  1 = fáradt, nehéz … 10 = friss) — polarity unchanged.
- pain = `pain` boolean + `painRegions[]` (FEJ, NYAK, VALL, KONYOK, CSUKLO_KEZ, FELSO_HAT, DEREK, CSIPO, HAS, TERD,
  BOKA_LABFEJ, EGYEB) + `painIntensity` 1–10. „Nem" = `pain=false`, no regions, no intensity.
- craving = 1–10 + `cravingKinds[]` (EDES, SOS, ZSIROS, BARMIT).
- `asked_items` lists what was asked; asked + NULL = skipped; not asked = absent.
- **Evening:** today `mergeEvening` writes only `energy` + `day_rating` (1–5 ×2). After the redesign the evening
  close writes the full evening set to the 20:00 slot, and the slot's `day` is a true 1–10 (old phones: 1–5 still
  doubled). The `day_close.day_rating` record **stays 1–5** (derived as `ceil(day / 2)`), so capacity's
  `GOOD_RATING = 4` and other `day_close` readers are unchanged.

Read check-ins through `CheckInService` / existing ports (no direct table access; ArchUnit).

## 3. What the summary screen will read from you

The *Amit most kiszámoltunk* card shows only figures you publish; anything absent is hidden.

- **Terhelés** — existing `BoopBrief.terheles {score, targetMin, targetMax, state}` (Terhelés session: these four
  stay stable; option B may add weekly balance + raw units, shown if present).
- **Regeneráció** — existing `metrics[key=forma].score` on the brief, and — when you ship it — a nullable
  `regeneracio` block with `contributors[] {key, label, points}`; the card shows `key=checkin` points as „a
  reggeli bejelentkezésed +N pontot mozdított rajta". Until then that line is hidden.
- Please keep `key=checkin` (or tell this session the final name) so the card can find it.

## 4. Agreed so far between the sessions

- Regeneráció: will read the **morning** check-in (rested, soreness, energy, stress, pain) via `CheckInService`,
  capped ±10 points; later slots do not move the morning score; no extra morning tap of its own.
- Terhelés: stays physical-only (RPE × minutes + movement); stress / mental / motivation belong on the recovery side
  if anywhere. soreness and pain are not read by Terhelés.

## 5. Things you may want to know

- Capacity's „Reggeli érzés" factor reads the **latest** answered slot, not the morning one (label mismatch, not ours).
- The brief's input hash covers only slot + done (`BoopBriefService`). If your formula reads check-in values, add them
  to the hash or the cached brief will not refresh after a check-in.
- `ReadinessAssessor` (training lighten suggestion) will now always have rested/soreness/motivation/pain in the
  morning.
- Denser data changes the day averages in `MetricSeriesService` (all slots averaged) — morning-only items (rested)
  are unaffected.
