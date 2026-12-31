---
title: Day markers — alcohol & caffeine counts per day
type: feature-domain
status: done
updated: 2026-12-31
tags: [boop, backend, ios, napló, outbox]
key_files:
  - backend/src/main/java/io/mrkuhne/mezo/feature/daymarker
  - api/feature/day-marker/day-marker.yml
  - backend/src/test/java/io/mrkuhne/mezo/feature/daymarker/DayMarkerApiIT.java
related: [boop-ios, journal, dayclose, habit, _platform-api-backend, _platform-data-layer]
---

# Day markers — alcohol & caffeine counts per day

> **2026-12-31 — one source for every AI feature, the base (`mezo-r36n9.585`, slice 2).** `DayMarkerFactReader` offers
> the markers to the common source, and the database notes the changed day. Details: [`lifelog.md`](lifelog.md).

> **2026-12-07 — new (`mezo-r36n9.288.5`, Világos S3 Napló).** The server half of the Napló tab's „Gyors jelölők”
> Koffein and Alkohol tiles. No web client (the web app is retired); the only consumer is Boop. Look and the on-phone
> logic: [`boop-ios.md`](boop-ios.md) (top entry).

## 1. Summary

„Napi jelölők” stores **one whole number per owner, day and kind** — how many coffees (`CAFFEINE`) and how many
alcoholic drinks (`ALCOHOL`) were had that day. Nothing in the app or on the server stored them before. It is a
deliberately tiny store: no switch, no populator, no progression/habit hook. Later the Boop AI may read it
(follow-up, not built).

Status: **backend ✅ · iOS ✅** (Napló tab, outbox, offline).

## 2. User-facing behavior

On Boop's Napló tab the **Koffein** and **Alkohol** tiles add +1 per tap; a long press (or the VoiceOver action)
offers „Egy levonása”. The count shows instantly and survives an app restart and offline; the same number is
sent to the server. **Korábbi napok** rows show the coffee/drink counts of past days. A day or kind never set is
absent — the phone shows nothing, never a zero it was not told. Water is **not** here (existing water log,
online-only).

## 3. Architecture & data flow

```
tile tap → RitmusEnvironment.stepDayMark (count from the store, store first, rolled back if the enqueue throws)
         → DayMarksStore (per-user day-marks.json, instant)
         → Outbox (OutboxKind.dayMarker, group daymark|day|kind, in order)
         → RitmusClient.sendDayMarker → PUT /api/day-markers/{date}/{kind} {count}
page load → RitmusClient.fetchDayMarkers → GET /api/day-markers?from&to
         → DayMarksStore.merge (server wins, except day/kinds still queued in the outbox
                                or tapped after the read started — dayMarkGeneration stamps)
```

Backend: `DayMarkerController` (implements the generated `DayMarkerApi`) → `DayMarkerService` →
`DayMarkerRepository` → `day_marker`. The owner comes from the security context; the date window uses
`OwnerZoneProperties` (the owner zone, same as the check-in slice).

## 4. Data model & API

Table `day_marker` (Liquibase `1.1.0/202612071800_mezo-r36n9.288.5_create_day_marker.sql`): `id`, `created_by`,
`is_deleted`, `created_at`, `updated_at`, `marker_date`, `kind` (`ALCOHOL|CAFFEINE`), `count` (0..30); partial unique
index on live rows per (`created_by`, `marker_date`, `kind`).

| Method + path | Behavior |
|---|---|
| `GET /api/day-markers?from&to` | Inclusive range, **max 62 days**, oldest first; days/kinds never set are **absent**, not zero |
| `PUT /api/day-markers/{date}/{kind}` `{count}` | Upsert of the whole count, **last write wins** (idempotent); `date` must be within **7 days back … 1 day ahead** in the owner zone, else error `DAY_MARKER_DATE_OUT_OF_WINDOW` |

Contract: [`api/feature/day-marker/day-marker.yml`](../../api/feature/day-marker/day-marker.yml).

## 5. Integrations

- **Boop** only: `BoopCore/Ritmus/DayMarks.swift` (`DayMarkKind`, `DayMarkerPayload`, `DayMarksStore`),
  `OutboxKind.dayMarker`, `RitmusClient.sendDayMarker/fetchDayMarkers`; page `ios/Boop/Naplo/NaploMarks.swift`.
- Alcohol/caffeine are **not** read by habits, needs, journal or the companion today.

## 6. How to use it (consume)

```
PUT /api/day-markers/2026-12-07/CAFFEINE   {"count": 2}
GET /api/day-markers?from=2026-11-25&to=2026-12-07
```

Send the **whole** count, not a delta; the phone computes „+1” / „−1” locally.

## 7. How to extend it

A new kind = a new enum value in the contract + the DB check/enum, a tile, and a `DayMarkKind` case. Do not add a
feature switch unless the data must be hidden from some environments. Letting the AI read it: add a tool in the
companion package, reading `DayMarkerRepository` (owner-scoped).

## 8. Testing

`DayMarkerApiIT` (6 tests, HTTP-only, no populator): put/get, overwrite, range order and absence, range cap,
date-window error, other-owner isolation. iOS: BoopKit `NaploNumbersTests`; Boop `NaploMarksTests` (two quick
taps both count, range clamp, a server read started before a tap does not undo it). Run with `-Dmezo.test.use-testcontainers=true`.

## 9. Decisions, gotchas & deferred

- Whole count, last write wins — two phones offline overwrite each other; accepted for a personal counter.
- Window of 7 days back mirrors the day-close/check-in catch-up rule; a day further back is refused, not clamped.
- The server merge keeps the day/kinds still queued in the outbox, otherwise a refresh would roll the tile back;
  it also keeps any day/kind tapped after the read started (the tap may already be delivered and out of the queue).
- A tap computes the next count from the store, not from the rendered value — two quick taps both count and a tap
  after midnight starts the new day. An older refused write of the same day/kind is removed when a newer is queued,
  so „Újra" can never resend an old count over a new one.
- The server sets the count with one native `insert … on conflict … where is_deleted = false do update` on the
  partial unique index, so two first writes at the same moment never end in a unique-key error.
- Deferred: AI reading, a „víz levonása”, a voice note from the tab.

## 10. Key files

- `backend/src/main/java/io/mrkuhne/mezo/feature/daymarker/{entity/DayMarkerEntity,repository/DayMarkerRepository,service/DayMarkerService,controller/DayMarkerController}.java`
- `api/feature/day-marker/day-marker.yml` · Liquibase `1.1.0/202612071800_mezo-r36n9.288.5_create_day_marker.sql`
- `ios/BoopKit/Sources/BoopCore/Ritmus/{DayMarks,NaploNumbers,Outbox,RitmusClient}.swift` · `ios/Boop/Naplo/NaploMarks.swift`
