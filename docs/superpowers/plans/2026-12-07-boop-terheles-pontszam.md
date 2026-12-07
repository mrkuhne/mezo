# Boop S2 — Terhelés daily score (plan)

- **Issue:** `mezo-r36n9.288.2` (programme `mezo-r36n9.288`, epic `mezo-r36n9`) · **Branch:** `feat/terheles-pontszam`
- **Spec:** `docs/superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md` §5.4, §7 S2, §8, **§10 (formula)**
- **Owns while it runs:** `api/openapi.yml`, `ios/BoopKit/Sources/BoopAPI/**` (+ the backend files below)
- Invisible server change + optional API field → no spike. The S1 iOS session renders it.

## Steps (each a commit; one merge at the end)

1. **Train: RPE on the logged session.** `LoggedSession` gains `Double rpe` (7-arg delegating constructor keeps
   old callers). `LoggedSessionReadPort`: sport → `sport_session.rpe`; gym → `10 − mean RIR` of the instance's done,
   non-skipped sets (one repository query for all instances of the range), clamped 5–10, null without RIR.
2. **Boop day: today's load.** `BoopDay` gains `List<LoadItem> todayLoad` (`kind`, `minutes`, `Double rpe`;
   delegating constructor of the current shape, `withSeasonRules` carries it). `BoopDayAssembler` builds it with the
   `yesterdayLoad` dedupe (logs are the truth, matched Health workouts lend minutes, unmatched ones count with
   RPE null → 5).
3. **Score.** New pure `BoopTerheles` (service): load units, log curve, band table, kímélő cap, state — formula of
   spec §10; constants in `BoopProperties` (`terheles.full-load-units` 1200, `terheles.curve-units` 300).
   Unit test (`BoopTerhelesTest`): null on no data, examples of §10, uncapped >100, each band edge, learning,
   kímélő, active-kcal fallback.
4. **Contract.** `api/openapi.yml`: `BoopTerheles` schema + optional `BoopBrief.terheles`; mapper fills it;
   `BoopBriefService` **overlays it fresh on every read** (stored briefs only refresh on an input-hash change; the
   score must follow the live day) and adds its state to the input hash (Boop's words refresh when the day crosses
   the band). `scripts/sync-openapi.sh` → BoopAPI copy; `swift build` of BoopKit compiles.
5. **Boop's words.** `BoopPrompts.context` gets a `[Terhelés]` line (score, band, state; "nincs adat" when null).
6. **Tests + gates.** Focused ITs: `BoopBriefServiceIT`/controller IT asserting `terheles` in the payload, the
   assembler IT for `todayLoad` dedupe and RPE; `ArchitectureTest`; all with
   `-Dmezo.test.use-testcontainers=true`; BoopKit `swift build`/`swift test`; `node scripts/gen-codemap.mjs`;
   `node scripts/lint-docs.mjs` 0/0.
7. **Docs.** `docs/features/boop-ios.md` (score formulas section) + feature-index row if needed; handbook page for
   the Terhelés score; `_jegyek.json` row; `_kiadasok.json` row; `_funkciok.json` entry.
8. **Ship.** Rebase main → local `--no-ff` merge → push → deploy green, pod on the release tag → live check: the
   owner's brief payload has `terheles` (read-only, shape only) → Notion sync once → close issue → beads backup →
   Hungarian report.

## Kész, ha…

- [ ] `BoopTerhelesTest` covers no-data null, §10 examples (±1), >100 uncapped, every band edge, learning, kímélő.
- [ ] Today's load counts each session once (log + matched Health workout = one item) — assembler IT.
- [ ] Gym RPE from RIR, sport RPE from the log — read-port test.
- [ ] `GET` brief payload carries `terheles {score,targetMin,targetMax,state}`; old clients unaffected (optional).
- [ ] Score follows the live day on a cached brief (IT: stored row, then more steps → higher score, no regeneration).
- [ ] Prompt context has the `[Terhelés]` line (unit test).
- [ ] Focused ITs + `ArchitectureTest` green with Testcontainers; BoopKit builds with the regenerated contract.
- [ ] `gen-codemap` regenerated; `lint-docs` 0 errors / 0 stale; feature doc + handbook updated.
- [ ] Merged to main, deploy green for the merge commit, pod on that version, live payload shows the field.
- [ ] Notion synced (`check` exit 0), issue closed, beads backup refreshed, pushed.
- No UI in this slice → Dynamic Type / VoiceOver / states items belong to S1, which renders the field.

## Amire most adsz engedélyt

- Merge to `main` and push (local `--no-ff`, house rule).
- Backend deploy (the normal pipeline after the push) — a new optional field, nothing removed.
- One extra Boop-words generation per day on the first open after deploy (the input hash changes) — a few cents.
- No production data change, no migration, no phone install (S1 shows the ring).
