# Boop világos S3 — Napló fül (plan)

- **Issue:** `mezo-r36n9.288.5` (parent `mezo-r36n9.288`, epic `mezo-r36n9`) · **Branch:** `feat/boop-vilagos-s3-naplo`
- **Spec:** `docs/superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md` §5.5, §8, §11 (dark look)
- **Owns:** `ios/Boop/Naplo/**`, the Napló line of `ios/Boop/Shell/VilagosShell.swift`, one new tone in
  `BoopDesign/Vilagos/VKHero.swift`, the new backend package `feature/daymarker` + its Liquibase change, and (this
  round, by agreement) `api/openapi.yml` / `BoopAPI` (S4/S5 ask S3 for contract changes).
- **No spike:** the tab is built only from S1 kit pieces (hero panel, cards, value cards, tick bar, timeline rows);
  the one new piece, the quick-mark tile, is a `VKCard` with a glyph, a number and a „+”.

## 1. What the owner gets (top to bottom)

1. **Fejléc** — the lit top panel (new `.naplo` tone: deep amber → plum), „Napló”, today's date, one line on the
   day so far („2 bejelentkezés · utolsó 14:10” / „Még nincs mai bejegyzés”).
2. **Bejelentkezés** — today's latest check-in as five small 1–10 bars (energia, hangulat, stressz, test, fej) with
   its time; no check-in → „Még nincs mai bejelentkezés” + **Bejelentkezés** button. After 18:00 a second button,
   **Napzárás** (the existing evening close). Both open the existing (still dark) flows.
3. **Gyors jelölők** — tiles, one tap each:
   - **Víz** — +2 dl per tap (existing water log), shows the day total against the target.
   - **Koffein** — +1 csésze per tap, shows the count.
   - **Alkohol** — +1 ital per tap, shows the count.
   - **Kiegészítők** — opens the existing supplements sheet.
   A long press on a counter tile offers „Egy levonása” (undo one). Counts appear instantly and survive offline.
4. **Napló** — today's journal lines (newest first, time + text, pending ones marked) and an inline field „Mi történt
   ma?” with **Mentés**; a microphone button opens the existing voice journal sheet.
5. **Aktivitások** — today's workout (done / planned, minutes) and sport sessions; tap → Edzés tab;
   **Sport rögzítése** opens the existing sport log.
6. **Mai számok** — five value cards, all computed on the phone:
   | Szám | Source | Missing |
   |---|---|---|
   | Kaja-pontszám | average of today's scored meals (the same number as Ma's Kaja card) | „–”, „Még nincs pontozott étkezés” |
   | Stressz | latest check-in STRESS answer, 1–10, higher = worse; coloured against his own 14-day average (≥ +2 worse, ≤ −2 better, else neutral) | „–”, „Nincs mai bejelentkezés” — never 0 |
   | Edzés | minutes of today's finished gym workout | „–” when none |
   | Kardió | minutes of today's finished sport sessions (futás, röplabda, bármi a Sportból) | „–” when none |
   | Lépés | today's steps against the goal, as the tick bar | „–”, „Nincs mai lépésadat” |
7. **Korábbi napok** — the last 13 days (today is above), each row: date, check-in summary, closed-day line; empty
   days stay as rows. Tap → the existing day detail (still dark), same as today's „Napok”.

States: loading (placeholder cards), offline (cached ledger + marks shown, a quiet „offline” line; water says it needs
a connection), error lines per card, empty day. Dynamic Type to the largest sizes (tiles reflow to one column),
VoiceOver labels on every tile and card („Koffein, 2 csésze ma. Koppints a hozzáadáshoz.”), smallest iPhone width,
reduced motion (no number roll).

## 2. Alkohol and koffein — where they are stored (the one open question)

Nothing in the app or on the server stores alcohol or caffeine today. **Recommended:** a small new server store,
„napi jelölők”: one row per day and kind (`day_marker`: user, date, kind ∈ {ALCOHOL, CAFFEINE}, count, updated_at,
unique per user+date+kind). `GET /api/day-markers?from&to`, `PUT /api/day-markers/{date}/{kind}` `{count}` (idempotent,
last write wins, a date at most 7 days back). The phone keeps the counts in its day ledger (instant, offline) and sends
the PUT through the existing outbox. Later the Boop AI can read it (follow-up issue, not this slice).
Alternatives the owner may pick instead: phone-only storage (no server, lost on reinstall, Boop never sees it), or
leaving alkohol/koffein out for now (víz + kiegészítők only).

## 3. Steps (each a commit; one merge at the end)

1. **Backend „napi jelölők”** — contract in `api/feature/…` + merged `api/openapi.yml`; Liquibase in `1.1.0/`;
   `feature/daymarker` (entity, repository, service, controller, mapper); `ResetDatabase`; focused IT
   (`DayMarkerIT`: put/get/overwrite/range/7-day limit/other user isolation) + `ArchitectureTest`; feature doc
   `docs/features/day-markers.md` + index row; iOS `BoopAPI/openapi.yaml` synced (`check-ios-contract` green).
2. **BoopCore** — `DayMarks` in the ledger (counts per day), `OutboxKind.dayMarker` (PUT), client fetch for the
   14-day range merged into the ledger; `NaploNumbers` pure builder (kaja, stressz + baseline polarity, edzés,
   kardió, lépés, missing ≠ 0); `NaploCheckinSummary` (latest check-in of the day). TDD with `StubTransport`.
3. **Napló page** — `ios/Boop/Naplo/NaploPage.swift` + cards (`NaploCards.swift`), `.naplo` hero tone, rows of
   „Korábbi napok” in the kit look reusing `NaploDays` and `NaploDayDetail`; the shell's Napló line points to it;
   covers/sheets presented at page level (boop-ios.md §9); DEBUG preview data for the simulator.
4. **Verification** — simulator walk (own device „Boop · mezo-r36n9.288.5”): every section, empty / offline / error,
   largest Dynamic Type, smallest width, reduced motion, VoiceOver labels; `xcodebuild test` BoopKit + Boop.
5. **Docs** — `docs/features/boop-ios.md` (Napló tab), handbook page under `docs/boop-handbook/`, `_jegyek.json`,
   `_kiadasok.json`, `_funkciok.json` (napi jelölők row), milestone entry, `gen-codemap`, `lint-docs`.
6. **Final review** (most capable model, fresh context) → fix Critical/Important.
7. **Ship** — rebase on main, local `--no-ff` merge, push, deploy green with the version live, prod check that the
   `day_marker` table exists (SELECT only), phone install (only if no other session is installing at that moment),
   walk through on the phone, Notion sync once, close the issue, Hungarian report with screenshots.

## 4. Kész, ha…

- [ ] Napló tab shows the seven sections in the §11 dark kit look; every card/tile tappable as described.
- [ ] Check-in card shows the latest check-in of today; Bejelentkezés / Napzárás open the existing flows.
- [ ] Víz +2 dl per tap updates the total; koffein / alkohol +1 per tap, undo one by long press; counts survive an
      app restart and offline, and reach the server (prod row visible after a tap on the phone — SELECT count only).
- [ ] Journal: typed line saved (offline queued), appears at once, voice button opens the voice sheet.
- [ ] Aktivitások lists today's workout and sport sessions; Sport rögzítése opens the sport log.
- [ ] Mai számok: five values; stress missing shows „–” not 0; stress colour follows the 14-day baseline rule;
      unit tests cover every missing case.
- [ ] Korábbi napok: 13 rows incl. empty days; tap opens the day detail.
- [ ] Empty / loading / offline / error states; largest Dynamic Type; smallest iPhone width; reduced motion;
      VoiceOver labels on every touched control; no emoji, no „Mezo” in visible strings.
- [ ] Parity: everything the old Napló place offered (Napok list + day detail) still reachable; nothing outside the
      spec changed; hidden areas stay hidden.
- [ ] Gates: `DayMarkerIT` + `ArchitectureTest` (`-Dmezo.test.use-testcontainers=true`); `xcodebuild test` BoopKit
      and Boop; `check-ios-contract`; `gen-codemap`; `lint-docs` 0 errors / 0 stale.
- [ ] Docs + handbook + Notion synced; merged to main; deploy green, version live; installed on the phone and walked.

## 5. Amire most adsz engedélyt

- Merge to main, push, **deploy** of the backend (new table, two endpoints; additive, nothing existing changes).
- **Production data:** only the new empty `day_marker` table created by the release; the rows are his own taps.
  Rollback: the table can be dropped by a follow-up change; nothing else reads it.
- Phone install at the end (only when no other Boop session is installing; he may need to unlock the phone).
- One small edit in shared files: the Napló line of the shell, one new colour tone in the design kit.

## 6. Eltérések a tervtől

- No microphone on the tab: the journal is typed; „Másik napra" opens the existing journal sheet (voice stays there).
- Water has no „levonás" (the food server has no water undo); kávé/ital tiles have −1 via long press / VoiceOver action.
- No backend test populator (the shared IT base class imports are a hot spot); `DayMarkerApiIT` seeds over HTTP.
- Shared shell file: besides the Napló line, the bottom bar stays under the keyboard (`.ignoresSafeArea(.keyboard)`),
  otherwise it covered the journal field.
- The keyboard bar carries „Mentés" too (its own row covered the card's button); the section is „Mai bejegyzések".
- The Kiegészítők tile shows „Adagok" (it opens the existing supplements sheet).
- Review fixes: store-first taps (quick double tap, midnight), late server read, refused-write cleanup, native upsert.
- Found, not caused here: fixed-date test time bombs (Boop reminder tests, BoopKit `KapacitasStoreTests`) → `mezo-r36n9.282`/`.290`.
