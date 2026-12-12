# Plan — Boop Terhelés, personal scale (`mezo-r36n9.288.20`)

Spec: [`2026-12-12-boop-terheles-szemelyes-design.md`](../specs/2026-12-12-boop-terheles-szemelyes-design.md).
Branch `feat/boop-terheles-szemelyes`. The owner's go for plan and build: 2026-12-12.

1. **Engine** (test first): `SessionLoad`, `LoggedSession.sets`, `LoggedSessionReadPort.loggedSessionsByDay`,
   `BoopDay.LoadItem{sets,kcal}`, `BoopDay.loadHistory`, range-based `BoopDayAssembler.loads`, `BoopTerheles`.
2. **Contract:** `boop.yml`, bundled `openapi.yml`, iOS copy; mapper, prompt line, hash.
3. **App:** `Brief.Terheles` fields, „Heti terhelés” card, ⓘ text, tests.
4. **Gates, review, docs, handbook, merge, deploy, production check, phone install, one Notion sync.**

## Amire most adsz engedélyt
Merge to main, push, server deploy, phone install, Notion sync. **No production data change**, no migration, no spending.

## Kész, ha…
- [x] Gym rest no longer adds load; sport counts in the score, the scale and the week (unit + IT).
- [x] Movement alone never exceeds 25 % on the common scale or the personal one.
- [x] Under 6 training days: common scale, no weekly label; never a fake 0.
- [x] Terhelés page shows the weekly card with, without data, at the largest text size, with one VoiceOver sentence.
- [x] Older-server brief still decodes; every existing field stays.
- [x] Backend focused ITs + ArchitectureTest; BoopKit + Boop tests; codemap; docs lint 0 errors / 0 stale.
- [x] Docs, handbook page, `_funkciok`, `_dontesek`, `_kiadasok`, `_jegyek`.
- [ ] Main green, deploy green, live version checked, live score sane on real data, app on the phone.
