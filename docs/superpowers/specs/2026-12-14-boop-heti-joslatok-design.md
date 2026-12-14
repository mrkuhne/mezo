# Boop — heti jóslatok az iPhone-on (design)

- **Issue:** `mezo-r36n9.457` (epic `mezo-r36n9`) · **Date:** 2026-12-14 · **Branch:** `feat/boop-elorejelzesek`
- **Origin:** the AI cost audit `mezo-r36n9.454` found that the weekly predictions are generated every Monday on the
  smart model and shown nowhere on the phone. Owner (2026-12-14): „ezt nagyon meg kéne jeleníteni”.
- **Parallel work:** `mezo-r36n9.453` moves `proactive_prediction` (and the other background features) to the cheap
  model by config only (`feature-models`, `LlmModelRoutingIT`). This design does not touch the model routing, its
  config or its tests; it touches the generator's prompt and payload, which `.453` does not.

## 1. Intent

Paid-for weekly predictions must be **seen**, must **say something measurable**, and must **close**: by next
Monday he sees whether each one came true, can say whether it was useful, and Boop's next predictions take that into
account. One honest record („Boop · 5/8 bejött”) tells him how far to trust them.

User-facing name: **heti jóslat** (never „előrejelzés” — that word is the capacity K4 Sunday preview, `capacity.md`).

## 2. Owner decisions (2026-12-14, this brainstorm)

1. **One place: the Szakértők system.** The weekly predictions join the existing Jóslatok carousel and Mérleg on the
   Szakértők page as **Boop's own** predictions, and the Ma Szakértők card shows them on Monday. Not a second block on
   „A héted”, not dropped. („mehet”, option 1 of 3.)
2. **A number, not a direction.** A weekly prediction states a threshold on the week's value, judged exactly like the
   experts' ones: „a heti alvásátlagod 7 óra fölött lesz (múlt héten 6,9)”. The direction-only form is retired.
   („mehet”, option 1 of 2.)
3. **A „Hasznos volt?” button that teaches.** On a resolved weekly prediction he can answer Igen / Nem; the next
   Monday's generation sees those answers and leans towards the topics he found useful. („mehet a gomb”.)

Proposed by the session, not objected to (2026-12-14): the Monday rhythm (§4.4), no phone notification for now, no
chat-memory change, stuck predictions closed as undecidable.

## 3. Goals, non-goals, anti-goals

**Goals**
- Every weekly prediction made from now on is visible on the phone within the Monday it is made.
- Each one closes automatically the following Monday with a measured value; undecidable ones close too.
- Boop has a record of its own on the Mérleg, counted only from number-based weekly predictions.
- He can rate a resolved weekly prediction; the rating reaches the next generation.

**Non-goals**
- No change to the experts' daily predictions (their generation, judge, cards, record) beyond sharing the carousel.
- No phone notification (no APNs device is registered — the paid team `mezo-r36n9.19` is still pending). The server's
  existing `PREDICTION_NEW` / `PREDICTION_OUTCOME` app notifications stay as they are and will reach the phone on their
  own once push works.
- No change to the chat or its memory: the chat already reads predictions on demand
  (`read_personal_records(source=prediction)`, `InsightsTools`), and the chat context is being reshaped by `.453`.
- No model/tier change (that is `.453`). The lazy `GET /api/proactive/prediction` stays (nothing on the phone calls it;
  the web app is retired).
- No widget, no new page, no new bottom-bar place.

**Anti-goals (a failure even if it works)**
- Predictions that cannot miss: a threshold so far from last week that it is a certainty („több mint 2 óra alvás”).
- A record that flatters: old direction-only results or undecidable weeks counted as hits.
- A second, competing place for predictions, or two records for the same voice.
- A „Hasznos volt?” that is visually confused with „Bejött / Nem jött be”.

## 4. The design

### 4.1 Generation (proactive, Monday 06:30 — unchanged schedule and cap)

`PredictionGenerator`:
- **Payload** gains, after the metric catalog, one `MÚLT HÉT` line per metric with last week's value (Mon–Sun before
  `weekStart`) and its unit, e.g. `sleep_avg: 6.9 óra (heti átlag)`, `training_volume: 4 edzés`,
  `weight_trend: 82.4 kg (heti átlag)`. A metric with no value last week is listed as `nincs adat` and may not be
  predicted.
- **Payload** gains a `VISSZAJELZÉS` block: the last 8 rated weekly predictions (title, metric, Bejött/Nem jött be,
  „hasznos” / „nem hasznos”), newest first; omitted when there are none. The prompt says: prefer metrics and kinds of
  claim he rated useful; avoid repeating what he rated not useful.
- **Prompt** asks for `targetOp` (`lt|gt`) and `targetValue` per prediction instead of `expectedDirection`, and for a
  title that states the number in plain Hungarian. Rules in the prompt: at most one prediction per metric; the
  threshold must be near last week's value so the outcome is genuinely open; still only from the confirmed patterns.
- **Server-side guard** (pure, unit-tested) drops a parsed prediction when: the metric is not in the catalog or has no
  last-week value; `targetOp`/`targetValue` is missing; the value is outside the metric's plausible band
  (sleep 3–11 h, workouts 0–14, weight baseline ± 5 kg); or the threshold is farther from last week than the metric's
  „open” distance (sleep 1.5 h, workouts 3, weight 2 kg). Exact bands are constants the builder may tune.
- **Stored:** `target_op`, `target_value`, a new `baseline_value` (last week's value), `expected_direction` derived
  (`gt`→`up`, `lt`→`down`; the column is NOT NULL), `valid_from`/`valid_to` = the week as today, `expert_key` NULL.
- The `PREDICTION_NEW` app notification is kept.

Schema: one Liquibase changeset in `1.1.0/` adding `prediction.baseline_value numeric(8,2) NULL`.

### 4.2 Closing (proactive, daily 06:15)

`PredictionValidationService`, weekly rows only (`expert_key IS NULL`):
- **Number-based row** (`target_value` set): once `valid_to < today`, take the window's value (same computation as
  `MetricWindowEvaluator`, exposed as a new `windowValue(user, metric, from, to)`; the existing `evaluate` used by
  experiments is untouched) and compare strictly with `targetOp`/`targetValue` → `validated` | `missed`;
  `actual` = the measured value in words („7,1 óra lett”, „5 edzés lett”, „82,1 kg lett”); `resolved_at` = now.
- **Legacy direction row** (`target_value` NULL): unchanged logic, but also sets `resolved_at`.
- **No data:** while `valid_to + 7 days ≥ today` the row stays pending; after that it becomes `expired` with
  `resolved_at` set (`actual` = „nem volt elég adat”). Applies to the 7 rows stuck since August–December too, on the
  first run after deploy (this is the code's normal behaviour, not a hand-written data change).
- The `PREDICTION_OUTCOME` app notification is kept for validated/missed, not sent for expired.

### 4.3 The Szakértők read model (character)

The weekly stream is shown under the voice **`boop`** without changing the stored `expert_key` (it stays NULL, so the
expert queries and the weekly queries keep their `IS NULL` / `IS NOT NULL` split — recon trap).

- **Page `predictions`:** pending weekly (number-based) first, then pending expert ones (soonest deadline first), then
  the resolved ones of both streams merged by `resolved_at`, newest first, at most 10. Weekly rows carry
  `expertKey: "boop"`, `weekly: true`, `baseline` („múlt héten 6,9”), `value` („> 7”), `metricLabel` with the week wording
  („óra alvás, heti átlag”), `note` (pending: „hétfő reggel kiderül”; resolved: the `actual` text), and `feedback`
  (`up` | `down` | null — his current answer). Legacy direction rows and expired rows are not listed.
- **Records:** Boop gets its own record (`expertKey: "boop"`) from resolved number-based weekly rows only; placed
  first in the Mérleg. Same rules as the experts (percentage from 10). Expired rows never count.
- **Ma card (`today`):** a new card kind **`WEEKLY`**, picked ahead of everything else on the **Monday** of a week
  that has a weekly result resolved that morning and/or a new weekly prediction. It carries `result` (last week's
  first resolved weekly prediction: sentence, Bejött / Nem jött be, measured value, `predictionId`, `feedback`) and
  `prediction` (this week's first pending weekly one: sentence, value, baseline, deadline, `predictionId`), plus
  `more` (how many other weekly predictions this week has, shown as „+1 a Szakértőknél”). Either half may be absent;
  if both are, the normal pick runs. From Tuesday the day's normal expert pick runs again.
- **Re-pick on Monday:** a Monday day row picked before the weekly generation time (06:30 local) is picked again on
  the next read after it, the same way the existing `predatesJob` handles the 05:40 job.
- **Summary line** on the page counts pending weekly predictions in „n jóslat vár”.

Contract: `api/feature/character/character.yml` — `SzakertokPrediction` gains `weekly` (bool, default false),
`baseline` (string, nullable), `feedback` (enum up|down, nullable); the card kind enum gains `WEEKLY` with its
`result` / `prediction` / `more` fields. iOS decoding is hand-written and lenient (`SzakertokWire`), unknown kinds are
already skipped.

Reading the feedback inside `character`: directly through `MessageFeedbackRepository`, the same way `character`
already reads `PredictionRepository` (ArchUnit enforces layers, not feature boundaries; plan-time correction).

### 4.4 Feedback („Hasznos volt?”)

- Shown only on a **resolved weekly** prediction (Ma `WEEKLY` card's result half, and the resolved weekly scene in the
  Jóslatok carousel). Two buttons, „Igen” / „Nem”, under the outcome, visually a separate row with its own label so it
  never reads as the hit/miss verdict. After answering: the chosen one is marked, the other stays tappable (change of
  mind overwrites).
- Sent with the existing `PUT/POST /api/companion/feedback/prediction/{id}` (`artifactKind = prediction`, verdict
  `up|down`, no reason), offline-first through the `Outbox` (new `OutboxKind.predictionFeedback`, coalescing per
  prediction id, last answer wins). The store updates the card at once.
- The generator's `VISSZAJELZÉS` block (§4.1) is the only consumer that changes behaviour; the existing nightly
  feedback rollup keeps counting it as before.

### 4.5 The phone (Boop app, current look of the Szakértők screens)

- **Szakértők page, Jóslatok carousel:** the weekly scene uses the existing prediction scene with Boop as the voice:
  head „Boop · heti jóslat”, the big threshold („> 7”) with unit „óra alvás · heti átlag”, the sentence, then
  „múlt héten 6,9 · hétfő reggel kiderül”. Resolved: „Bejött” / „Nem jött be”, the sentence, „7,1 óra lett”, then the
  „Hasznos volt?” row.
- **Mérleg:** Boop's record scene first (existing record scene; Boop's hue).
- **Ma:** the Szakértők card shows the `WEEKLY` scene on Monday: eyebrow „A héted jóslata”; top half last week
  („Múlt hét · Bejött · 7,1 óra lett” + „Hasznos volt?”), bottom half this week's big threshold and sentence; „+1 a
  Szakértőknél” opens the page.
- **States:** loading and offline show the cached page/card (`ServerCache`, as today); no weekly prediction (no
  confirmed patterns, or the generator returned none) = nothing extra is shown, the page is exactly as today; failed
  feedback send = stays queued, the button shows the answer.
- **Quality bar (playbook §9):** largest Dynamic Type (carousel folds to a stack as today), VoiceOver labels for the
  threshold („heti alvásátlag 7 óra fölött”), the outcome and the two feedback buttons; smallest iPhone width; reduced
  motion; no emoji; never „Mezo”.

## 5. Approaches considered

| Approach | Trade-off | Verdict |
|---|---|---|
| **A. Join the Szakértők system as Boop's voice** (this design) | Reuses the carousel, record, Ma card, cache and outbox; one record; the page gets a little fuller | **Chosen** by the owner |
| B. A separate „A heted jóslatai” block on „A héted” | New block and store; two places and two records for predictions | Rejected (confusing, more work) |
| C. Stop the weekly generation | Saves money, nothing to build; loses the week-scale view | Rejected |
| Display the direction as-is (arrow + sentence) | No server change; weak, flattering record | Rejected by the owner (decision 2) |
| Store weekly rows with `expert_key = 'boop'` | Simpler read model; breaks every existing `expert_key IS NULL` weekly reader (memoir, weekly review, calibration detector) and the expert judge's scope | Rejected — map to `boop` at read time |

## 6. Prior art (researcher, 2026-12-14)

- **Calibration records** (Metaculus track-record analyses —
  https://www.metaculus.com/notebooks/16708/exploring-metaculuss-ai-track-record/): a plain „n of m came true” first,
  percentages only after enough outcomes; misses always counted. *Adopted*: the existing record rule (percentage from
  10), expired weeks excluded but never counted as hits. *Rejected*: a calibration curve (far too few points).
- **Weekly cadence with a data gate** (Oura Cumulative Stress — https://support.ouraring.com/hc/en-us/articles/45979919957395):
  updates weekly, hidden until enough data, shows its contributors. *Adopted*: no weekly prediction without last
  week's value; the reason sentence is always shown.
- **Notifications** (Apple HIG, Managing notifications): a weekly digest is not time-sensitive; one passive
  notification at most, none per resolution. *Adopted as the later shape*: the server's existing notifications, once
  push works; none built now.
- **Neutral outcome language, rating separate from the result** (general pattern from WHOOP/Oura/Gentler Streak;
  not fetched, the researcher's own knowledge): *Adopted*: „Bejött / Nem jött be” as today, „Hasznos volt?” as its
  own row.
- Swift Charts range bands: *Rejected* for this slice (a threshold, not a range).

## 7. Codebase terrain (investigator, 2026-12-14)

- **Backend `proactive`:** `PredictionEntity` (shared table with the experts' rows), `PredictionGenerator`
  (prompt + `gather`, `completeSmart`, feature `proactive_prediction`), `PredictionValidationService` +
  `MetricWindowEvaluator` (shared with experiment outcomes — do not change `evaluate`), `PredictionJob`
  (06:15 validate, Mon 06:30 generate), contract `api/feature/proactive/proactive.yml`, doc `docs/features/proactive.md`.
- **Backend `character` (Szakértők):** `SzakertokFeedService` (`today`, `page`, `pagePredictions`, `predatesJob`),
  `SzakertokRecordService`, `SzakertokCardPicker`, `SzakertokCatalog`, `CharacterSzakertokDayEntity`; contract
  `api/feature/character/character.yml`; doc `docs/features/character.md`.
- **Feedback:** `api/feature/companion-feedback/companion-feedback.yml` already accepts `prediction`; rollup in
  `FeedbackLearningService`.
- **iOS:** `BoopCore/Szakertok/{SzakertokWire,SzakertokClient,SzakertokStore}.swift` (hand-written client over
  `RawJSONClient`, `ServerCache`, `Outbox` writes via `OutboxKind.szakertokAnswer` as the pattern),
  `ios/Boop/Szakertok/{SzakertokPage,SzakertokMaCard,SzakertokCards,SzakertokPreview}.swift`; `SzExpertKey.boop`
  already exists. Ma section `.szakertok` in `ios/Boop/Ma/MaSections.swift`.
- **Traps:** always filter `expert_key IS NULL` / `IS NOT NULL`; the lazy GET generates on read (the phone must not
  call it); contract drift gate (`check-ios-contract.mjs`) after a contract edit; ArchUnit layers and no cross-feature
  repository access; regenerate `docs/CODEMAP.md` after every merge; `ios/Rpg*` is a different app; several design
  experiments (`.419`, `.421`, `.432`, `.434`, `.438`) restyle `SzakertokMaCard`/`SzakertokExperts` on their own
  branches — keep this slice's edits to those files small and additive.

## 8. Left to the builder

- Exact plausibility / „open distance” constants, Hungarian number formatting, the deadline wording.
- How the Monday `WEEKLY` pick is stored in `CharacterSzakertokDayEntity` (a pick kind with the two ids or with
  none, resolved at read time).
- The port name and shape for reading feedback verdicts into `character`.
- Whether the `VISSZAJELZÉS` block reads verdicts through `proactive`'s own port or a shared read.

**Settled by the session after the builder check (2026-12-14):**
- **Thin weeks:** a week's sleep average counts only with at least 4 nights logged in the window, a weight average
  with at least 2 weigh-ins; otherwise it is „no data” (stays pending, then expires). The workout count is always a
  value (0 is a real week). The same minimums apply to the `MÚLT HÉT` baseline in the payload.
- **Monday closing:** the window is Monday–Sunday by the log's own date; a night that ends on Monday morning belongs
  to the new week, so the 06:15 run has the whole closed week. No delay is added.
- **Monday re-pick:** extends the existing `predatesJob` idea with the weekly generation time; no new mechanism.
