# Boop Szakértők — the opinion asks, the experiment changes, the prediction proves

Issue `mezo-r36n9.362` (epic `mezo-r36n9`). Follows `mezo-r36n9.344` (fresh council, claim ageing, premium gate).
Spike: branch `spike/boop-szakertok` (`b9af663d6`), launch `-preview shell -previewSzakertok YES -maScroll szakertok`
(`-szakertokCard N`, `-szakertokMiss YES`, `-szakertokPage YES`, `-szakertokTapped YES`). Owner OK on the spike
direction 2026-12-10 („Tetszik, mehet tovább”).

## 1. Intent

The nightly expert council builds opinions about the owner, but today nothing in Boop shows them except the chat's
„Szakértők” pill, nobody asks whether they are true, and nobody measures whether the experts were right. Owner's goal
(2026-12-10): **trust the experts more and actually change something** („hogy jobban bízzak bennük és változtassak is”).

Three features, one place:
1. **The opinion asks** — „Így van / Már nem igaz / Nem tudom” on an expert opinion. Trust: wrong opinions leave in one tap.
2. **The experiment** — an expert proposes a 14-day trial tied to one measured value; a daily one-tap tick; a result
   from the data; „Megtartom / Elengedem”. Change.
3. **The prediction** — an expert makes a checkable prediction with a deadline; code (never the AI) decides hit or miss;
   each expert carries a visible record. Trust made measurable.

## 2. Owner decisions (2026-12-10)

- **Boop speaks and names the expert** („Boop · az Edződ szerint”), keeping decision #5 (one voice). Experts are
  visible as sources: own painted sky + own glossy object + name, never as separate chat characters.
- **A permanent full-width carousel on Ma**, in the hero card's look (the „Heti tanulás” card): chips, big value,
  glossy object top-right, page dots, one card per swipe.
- A „Boop szakértői” page collects everything (running/closed experiments, records per expert, current opinions).
- No notifications. One experiment at a time.

## 3. What the owner sees

Screens: `assets/2026-12-10-szakertok-*.png` (from the spike).

**Ma → „Szakértők” row** (title with chevron opens the page). Card order, highest first; at most **one** card of
kinds 2–6 per day besides the running experiment's tick (Boop decides which by this order):
1. Running experiment tick — `6/14 nap`, title, 14 dots (done / missed / today / future), „Csináltad tegnap este?”
   Igen / Nem. Always present while an experiment runs; after answering it shows „Rögzítve” and today's dot fills.
2. Experiment result — big `7,4 vs 6,6`, one sentence, Megtartom / Elengedem.
3. Prediction result — big „Bejött” / „Nem jött be”, what was measured, the expert's last-5 dots „az utolsó 5-ből 4”.
4. Experiment offer — „Boop · a Szomnológusod javasolja”, the trial, „Mérjük: alvásminőség”, Belevágok / Most nem.
   Only when no experiment runs.
5. New prediction — „Boop · az Edződ jósol”, the sentence, „Holnap este kiderül.” (or the deadline).
6. „Így van?” question — one ACTIVE opinion, Így van / Már nem igaz / Nem tudom.
7. Quiet fallback — an expert's record („Edző mérlege: 4/5 bejött”) + „Mind a szakértők”. Shown when 1–6 are empty,
   so the row never disappears.

**„Boop szakértői” page**: hero („Öt szakértő figyel rád”, the expert chips), Futó kísérlet, Lezárt kísérletek
(outcome + kept/dropped), Mérleg szakértőnként (dots of recent hits/misses, „n-ből k”; a percentage **only when n ≥ 10**),
Mostani véleményeik rólad (each with Így van / Már nem igaz).

**States:** loading = cached cards instantly, fresh behind; offline = cached cards, answer buttons queue through the
existing Outbox; empty (no premium / council never ran) = the row is hidden and the page shows one calm empty line;
error = the cached view plus the standard retry. Never emoji, never „Mezo”.

**Non-premium accounts**: no council → the row is hidden (the council is premium, `.344`).

## 4. How it works (server)

### 4.1 The opinion asks
- Reuses `POST /api/character/claim/{id}/feedback`: Így van → `TALAL`, Már nem igaz → `NEM_IGAZ` (retires at once),
  Nem tudom → new kind `NEM_TUDOM` (records the answer, no confidence change, sets `reviewed_at` so it is not asked
  again for 60 days).
- `TALAL` also stamps `reviewed_at` (it resets claim ageing from `.344`). The deliberately low self-confirmation cap
  (+0.05, max 0.85, `character.md` §9) stays: the owner's „yes” is evidence, not proof.
- Which opinion is asked: the ACTIVE claim with the oldest `coalesce(reviewed_at, updated_at)` that was never answered
  in the last 60 days, sensitive claims excluded. At most one per day.

### 4.2 The experiment
- Built on the existing `experiment` table/lifecycle (`proactive`): new `source = 'council'`, `source_claim_id`,
  `expert_key`, `schedule` (daily tick), `total_days = 14`, and a per-day tick store (date, did: yes/no).
- The council proposes at most one experiment at a time (a new proposal kind in the daily council output, or a
  follow-up `HYPOTHESIS` turned experiment — builder's call), only for a metric the code can measure.
- **Measured values** (closed set, code-evaluated): the existing `weight_trend | sleep_avg | training_volume`, plus
  `sleep_quality` (morning check-in), `energy` (check-in), `training_load` — builder may cut to what the data supports
  reliably today; every new value needs its evaluator and test.
- **Result rule** (prior art: Whoop 5+5): compare the measured value on „Igen” days vs „Nem” days; a verdict only with
  **≥ 5 days on each side**, otherwise „kevés adat” and the option to extend by 7 days. Wording neutral („a te
  adataidban együtt járt”), effect + both means shown. Megtartom / Elengedem is stored; a kept experiment becomes a
  claim („Képernyő nélkül jobban alszol”) through the normal council path.

### 4.3 The prediction
- Built on the existing `prediction` table (code-scored by `MetricWindowEvaluator`): new `expert_key`, `source_claim_id`,
  condition (optional „ha … akkor”), deadline. Conditional predictions resolve only when the condition happened
  (e.g. sleep < 6 h); otherwise they expire silently and do not count.
- The council emits at most one new prediction per day; validation stays the existing daily cron; no LLM in scoring.
- **Record**: per expert, resolved predictions only; card shows the last 5 as dots; page shows „n-ből k”, percentage only
  from n ≥ 10. Missing data never counts as a miss.

### 4.4 One feed for the app
- New `GET /api/character/szakertok/today` → the ordered card list for Ma (kinds above, each with expert key, texts,
  ids, values) and `GET /api/character/szakertok` → the page (experiments, records, opinions). Answer endpoints:
  claim feedback (existing), experiment decide (existing propose/decide extended), experiment tick (new).
- Contract in `api/feature/character/character.yml` (+ `proactive.yml` where the experiment lives), copied to
  `ios/BoopKit/Sources/BoopAPI/openapi.yaml`.

## 5. How it works (app)

- BoopCore: `Szakertok/{SzakertokWire, SzakertokClient, SzakertokStore}` on the `TudasClient`/`TudasStore` pattern
  (lenient decoding, cache first, optimistic answers with rollback, writes through the Outbox when offline).
- Boop: the spike's views (`ios/Boop/Szakertok/**`) promoted to real views fed by the store; the Ma row placed where the
  spike put it; per-expert sky + glossy object table in one place.
- Accessibility: Dynamic Type to the largest size (the carousel turns into a stack; chips must not break words — known
  spike defect), VoiceOver labels on every button and dot row („14 napból 5 kész, 1 kihagyva”), reduced motion.

## 6. Approaches considered

| Approach | Trade-off | Verdict |
|---|---|---|
| **A. Build on existing tables** (claim feedback, `experiment`, `prediction`) + one feed endpoint | Least new data; scoring already code-only; experiment/prediction gain an expert link | **Chosen** |
| B. New `character_experiment` / `character_prediction` tables inside the character feature | Cleaner ownership, but duplicates two working lifecycles and their evaluators | Rejected |
| C. Everything as council follow-ups (JSONB) | No migrations, but no per-day ticks, no queryable record | Rejected |

## 7. Slices (each mergeable, each shipped to the phone)

1. **S1 — The row and the question**: feed endpoints with kinds 6 + 7, `NEM_TUDOM`, `reviewed_at` on answers; iOS
   store, Ma row, page with records (empty) and opinions. Visible value on its own.
2. **S2 — Experiments**: council proposal, tick, result rule, decide; kinds 1, 2, 4; page sections.
3. **S3 — Predictions and records**: expert-linked predictions, condition handling, record; kinds 3, 5; record dots.

## 8. Non-goals / anti-goals

- No push notifications, no streak pressure, no more than one experiment at a time.
- The AI never decides a hit, a miss or an experiment result — code does.
- No percentage before 10 resolved predictions; no verdict before 5+5 days.
- Not for non-premium accounts (no council there).
- Failure even if it works: the row fills the Ma page with noise, or asks every day about trivia (hence one card/day,
  60-day re-ask gap, sensitive opinions never asked).

## 9. Left to the builder

Exact measured-value set (§4.2), how the council emits experiment/prediction proposals (new kind vs follow-up), table
column names, glossy objects for Pszichológus/Doki (spike used notebook/heart), the chip wrapping fix.
