# Boop Terhelés — personal scale, honest session load, weekly label (`mezo-r36n9.288.20`)

Owner decision 2026-12-12: option B („tetszik a B, mehet a terv és utána egyből a végrehajtás. a sportokat is bele kéne
számolni szerintem, nem csak a gym edzést”). Replaces the formula of
[`2026-12-07-boop-vilagos-ujrahuzas-design.md`](2026-12-07-boop-vilagos-ujrahuzas-design.md) §10; its target band stays.

## Why
Today's score (1) counts gym rest as load (clock minutes × RPE), (2) lets a long walk rival a hard session, (3) gives
every Health-only workout the same guessed effort, (4) uses one 100 % for everybody, (5) says nothing about the week.

## Goals / non-goals
- Gym **and sport** enter today's score, the personal scale and the weekly label through the same load units (TE).
- Non-goals: heart-rate load (the owner's watch is a Huawei: its workouts carry no heart rate; day samples stopped on 2026-11-16 and are back with gaps since 2026-12-01),
  calendar / stress (they belong to Regeneráció), injury prediction, any change of the target band or of forma.

## Approaches
A fine-tuning only · **B A + personal scale + weekly label (picked)** · C calendar and stress on top (no evidence,
double counting with Regeneráció).

## Formula
**Session units** (`train/service/SessionLoad`, pure):

| Session | Units |
|---|---|
| Gym log | working sets × 4 min × RPE (`10 − mean RIR`, 5–10; none → 7). No logged set → clock minutes × RPE |
| Sport log | minutes × own RPE (none → 6) |
| Health strength, no log | minutes × 0.8 (rest) × `clamp(kcal/min, 6, 9)`; no kcal → 6 |
| Other Health workout, no log | minutes × `clamp(kcal/min, 3, 9)`; no kcal → 5 |

4 min per set is the owner-shaped pace of a set with its rest at sRPE scale, so a dawdled session does not grow.

**Movement:** `steps/1000 × 20`; an unlogged `walking` workout is movement, not training (it counts only without steps); no steps **and no session** → `activeKcal × 0.6` (the day's kcal may be the workout's
own, `mezo-r36n9.325`, so it must not count twice). Capped so that movement alone never reads above **25 %**.

**Score:** `round(100 × ln(1 + TE/300) / ln(1 + full/300))`, uncapped; no data → null.

**Personal `full` (100 %):** over the 28 days before the day, units of the training days (a day with a session).
≥ 6 training days → `max(90th percentile (nearest rank), 1.75 × median)`, clamped to 600–2400; fewer → the common
1200. The 1.75 × median keeps a *typical* training day near 70–75 % when all days are alike, so it stays inside the
normal band. History is already in the logs, so no four-week wait is needed when it suffices.

**Week:** units of the last 7 days (today included) ÷ the average week of the 28 days before them. Needs ≥ 6 training
days in those 28 and data in their first week, else null. `< 0.8` less · `0.8–1.3` usual · `> 1.3` more. Descriptive only (ACWR is contested:
Impellizzeri 2020), so no colour alarm and no advice.

## Contract and app
`BoopTerheles` gains optional `personal: boolean` and `week: { percent, state: less|usual|more }` (nullable).
Boop's prompt line carries the week's word; the brief hash carries its state. The Terhelés page gets one full-width
card „Heti terhelés” (percent of the usual week, the word, what it compares) and a new ⓘ text. Ma's ring is unchanged.

## Prior art
Session-RPE (Foster 2001; Haddad 2017 review); 7-vs-28-day label (Apple Training Load); personal 28-day baselines
(Apple, Garmin, Polar); calendar busyness as load: no evidence found.

## Codebase terrain
`BoopTerheles` (pure) ← `BoopScores` ← `BoopDay` ← `BoopDayAssembler.loads` (dedupe) ← `LoggedSessionReadPort`.
Regeneráció (`mezo-r36n9.288.21`) will read `BoopTerheles.yesterdayUnits(BoopDay)`; `SessionLoad` sits in train so
„Aznapi mozgás” can use the same number.
