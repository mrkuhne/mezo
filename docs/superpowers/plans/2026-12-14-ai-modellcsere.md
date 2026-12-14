# AI model switch to the newer, cheaper OpenAI models — plan (mezo-r36n9.479)

**Goal:** every Boop AI feature runs on the recommendation of the model eval (`mezo-r36n9.466`,
`docs/superpowers/research/ai-modell-osszevetes/README.md`), which brought the ~40 % monthly cost cut.
**Owner decision (2026-12-14, verbatim):** „igazából mindegyik jó volt, ahol mást választottam az azért volt mert a
tagolás szimpibb volt. de válasszuk kérlek mindenhol az olcsóbb és újabb modelleket, amivel a 40%-os árcsökkenés jött.”
**Spec:** the eval README + this plan (small change: spec and plan folded into one OK). No spike (nothing visible).

## Approach (decided: tier-wide, like the eval measured it)

The eval arms set the whole cheap and smart tier to one model, so the closest production match is the same:
tier defaults move, and the per-feature pins follow the per-feature picks. A per-feature-only switch would need router
code (the chat's deep and simple calls share one feature key) and would be a mix nobody measured.

| Setting (`mezo.companion.llm.openai.*`) | Now | New |
|---|---|---|
| `chat-model` (cheap tier: simple chat, fast path, action cards, meal text + photo, brief, coach lines…) | gpt-5.6-luna | **gpt-6-luna** |
| `smart-model` (smart tier: deep chat answer + planner, other smart call sites) | gpt-5.6-terra | **gpt-6.1-terra** |
| `feature-models` feed, weekly review, memoir, profile | gpt-5.6-luna | **gpt-6.1-terra** |
| `feature-models` character, character_edition, fact merge, prediction, challenge, proactive_weekly | gpt-5.6-luna | **gpt-6-luna** |
| `feature-models` companion_hypothesis (new pin; critique + revise) | smart tier | **gpt-6.2-sol** |
| `reasoning-effort.features` companion_fact_merge (new) | tier (high) | **low** |

Efforts otherwise unchanged (chat high, smart high, meal_draft none, chat_fast_path low). Prices of the 6.x models are
already in `mezo.llm-log.pricing` (merged with `.466`).

## Steps

1. **Live probe before any change (≈ 0.05 USD):** one real call each on the exact production paths that the eval did
   not cover: a meal **photo** draft on gpt-6-luna (vision), and one hypothesis night on gpt-6.2-sol with the
   production prompt-cache setting. Expected: 200, parseable output. If gpt-6-luna refuses images →
   `call-kind-models.VISION: gpt-5.6-luna` keeps photos where they are (small deviation, reported).
2. **Config:** the table above in `backend/src/main/resources/application.yml`; `EvalArm.PRODUCTION_FEATURE_MODEL_KEYS`
   gains `companion_hypothesis` (its test parses the yml and must keep overriding every pin).
3. **Gates:** `EvalArmTest`, `LlmModelRouterTest`, `ArchitectureTest`, the companion LLM config ITs
   (`-Dmezo.test.use-testcontainers=true`); `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs`.
4. **Docs:** `docs/features/companion.md` model section; handbook `10-ai/melyik-ai-mire.md` (table, settings, a dated
   „Miért így” paragraph); `_dontesek.json` + `14-decisions.md` row; `_kiadasok.json` row on merge; `_jegyek.json` row.
5. **Merge → push main → deploy** (the push deploys); pod image tag = the release version.
6. **Live check (read-only):** `llm_log_history` from the deploy on — `requested_model` per feature matches the table,
   no new `status`/`error_code` failures; the first chat, feed and hypothesis runs after deploy. Anything failing →
   revert the config commit (one push) and report.
7. Notion sync once, beads backup, Hungarian report.

## Kész, ha…

- [ ] Probe: photo draft on gpt-6-luna and a hypothesis night on gpt-6.2-sol both succeed (output in the issue)
- [ ] application.yml as in the table; gates green
- [ ] Deployed; pod runs the release version
- [ ] Production log after deploy shows the new model for every feature that ran, with no new errors
- [ ] Docs, handbook page, decision, release row; Notion pushed

## Review focus

1. A request that carries tools on gpt-6.2-sol fails (it rejects `none`) — hypothesis must not carry tools (probe).
2. Photo recognition on gpt-6-luna is unmeasured for quality — the probe only checks it works; photos are a known gap.
3. Budget degrade lands on `chat-model` = gpt-6-luna — still the cheapest tier, intended.
4. Unmeasured smart call sites (meso review, technique notes…) move to gpt-6.1-terra — same family step as measured.
5. The Gemini fallback provider is untouched.

## Amire most adsz engedélyt

- **Költés:** kb. 0,05 USD a két élő próbára (a mérés keretén belül maradunk: 8,23 + 0,05 USD a 15-ből).
- **Beolvasztás a fő ágba és élesítés** (a beállítás-csere élesbe megy, minden felhasználónál).
- **Éles adat:** csak olvasás (a hívásnapló ellenőrzése); adatot nem írunk, nem törlünk.
- **Visszaállítás:** ha élesben hiba jön, a régi beállítást egy lépésben visszateszem, külön kérdés nélkül.
