# Boop Edzés — per-day record, last time and recommended weight for a repeated exercise

> bd `mezo-r36n9.235` · epic `mezo-r36n9` · 2026-11-30 · owner decisions #144 (per-day record, last time and weight),
> #145 (clean slate per block), #146 (a reorder keeps the record) · build waits for a green main ·
> **approved by the owner 2026-11-30**, including the §9 design calls · **simulator spike approved 2026-11-30** (#147,
> §5.9)

## 1. Intent — why

The owner: „Ha egy gyakorlat többször szerepel egy héten akkor saját rekordja legyen az adott napra - mi van ha kezdő
valahol és mi van ha záró gyakorlat". The same lift done fresh as an opener and tired as a closer is not one
performance. Today both share one history: the closer inherits the opener's weight, and neither can be judged fairly.
In the active block several exercises repeat, most at the same rep range on all their days, so the existing
rep-range rule cannot separate the days.

A second defect: the gold „Rekord" verdict compares with the **previous session's top set**, not with a record, so
a set can be gold without being his best.

## 2. Goals · non-goals · anti-goals

**Goals**
- For an exercise that repeats in the block, record, last time and recommended weight belong to the day.
- The all-time best stays visible next to the day's record.
- Gold means a real best: the day's for a repeated exercise, the all-time best otherwise.
- A first time on a day starts from the shared history and never asks for a step up.

**Non-goals**
- No change for an exercise that is on only one day, except that its gold verdict now uses the all-time best.
- No position rule (opener / middle / closer) and no automatic discount for a late exercise (§4).
- No day split of medals, the half-rep challenge, e1RM trends, stall detection, block reports or the chat's record
  tool (§5.7).
- No stored records, migration or backfill.

**Anti-goals**
- The closer gets the opener's weight because the opener was trained more recently.
- A day edit, moved session or swap silently loses the day's history or puts it on another day.
- A missing value (old cache, first time) produces a gold verdict.

## 3. Owner decisions

| # | Question | Decision |
|---|---|---|
| 144 | Record only, or record and weight? | **Both, plus last time, are per day.** The all-time best stays visible; gold compares with the real best; a first time on a day starts from the shared history. |
| 145 | What happens to the day's record in a new block? | **Clean slate per block** („Tiszta lap blokkonként"). The first weight comes from the shared history; the all-time best carries on. Rejected: inheriting by weekday. |
| 146 | The exercise moves within its day (first → last) | **The day keeps its record** („Marad a nap rekordja"). The first weight after the move may be too heavy; the next one follows that day's performance. Rejected: restarting the record on a big move. |
| 147 | The spike screens (§5.9) | **All accepted as shown** („mindegyiket elfogadom"). |

Everything else below is a design call the owner approved with this document (2026-11-30). §9 lists the ones he can feel.

## 4. Prior art

| Source | Finding | What we do |
|---|---|---|
| [Hevy — previous workout values](https://help.hevyapp.com/hc/en-us/articles/34105442929943) | A setting chooses „Any workout" or „Same routine". The second is keyed by exercise + routine; position is not part of it. It changes the displayed value only. What it shows on a first time is not documented. | **Adopted:** exercise + day, without position (matches #146). **Extended** to the record and the weight. **Rejected:** a global switch; the split is automatic for repeated exercises. |
| [Hevy — set records vs personal records](https://help.hevyapp.com/hc/en-us/articles/38279531346455-Set-Records-vs-Personal-Records) | Two record levels, only one is celebrated live. No routine-level record is documented. Whether a first entry counts is unclear. | **Adopted:** two levels, named separately. **Rejected:** hiding the lower level, because #144 asks for a day record. A first-ever entry is a silent baseline (our call). |
| [Alpha Progression — double progression](https://alphaprogression.com/en/glossary/double-progression) | Targets come from logged performance. How an exercise on two days is matched is not documented. | **Adopted:** the first session on a day corrects the weight through the existing progression. |
| Exercise order: [Nunes 2021](https://pubmed.ncbi.nlm.nih.gov/32077380/) (search summary only, not opened), [2013 acute study](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC3916922/) | Strength gains favour the first exercise, and a later one gets fewer reps. We found no size of drop reliable enough for a rule. | **Rejected:** a fixed percentage off for a late slot. **Adopted:** hold on a first time, then follow the day. |
| [WWDC25 session 334](https://developer.apple.com/videos/play/wwdc2025/334) | Glanceable watchOS surfaces show nothing when they have nothing to say. | **Adopted:** no placeholder record, and no celebration without a baseline. Boop has no Watch app today, so there is no Watch work. |

Not verified: how Strong, RP Hypertrophy, Juggernaut, Fitbod, Liftoff and Boostcamp handle this; user complaints;
current HIG text on records. No claim here rests on them.

## 5. Design

### 5.1 What identifies the day

**A day is the template day row: the `id` of the block's template `workout_session`.** A performance belongs to the
day in its instance's `template_session_id`. The exercise identity stays catalog id, else exact name
(`ExerciseHistoryResolver.identityKey`). The slot key is therefore **(template day id, exercise identity)**.

The link is safe as a key: `template_session_id` is written only when the instance is created, and is never
rewritten. The instance's `mesocycle_id` is copied from its template day at the same time, so it also identifies the
block of a day dropped since. A rerun or duplicated block makes new days and leaves the old instances alone.

Weekday, `order_index` and the instance's `day_label` are never keys: a rearrangement changes the first two, and a
moved session rewrites the third. `exercise.id` is not a key either, because a day edit can replace it.

| Case | Result |
|---|---|
| Day edit (exercise rows soft-deleted and re-inserted) | The day row is untouched, so the record survives. Removing an exercise and adding it back resumes its record. Deleted exercise rows still resolve the identity. |
| Reorder within the day | Same key, record kept (#146). |
| Weekly review changes sets, kg or technique | Same key. |
| Block days rearranged | A moved day keeps its id, and its record goes with its content. A copied day has a new id, so it is a first time. A dropped day's record is no longer shown; its sets stay in the shared history and the all-time best. |
| New block: generated, duplicated, rerun, or the active block restarted from week 1 | New day ids, so a clean slate (#145). |
| Session moved in the ledger, „másik nap ma", or past workout booked as planned | It belongs to the **template day it was started from**, not the weekday it was done on. |
| Custom workout | Not a block day. It uses the shared history and all-time best, and feeds both. It never changes a day's record or last time. |
| Template day without a mesocycle (legacy rows) | Treated as a custom workout. |
| Swap for today, or for the block | The new exercise has its own slot on this day, with its own history or a first time. It never inherits the replaced exercise's values. Sets on the instance-scoped row count for (this template day, new identity). Sets done before the swap stay on the old row on the server, so they count for (this template day, old identity). No marker or new field is needed; only the phone carries them over (§5.5). |
| Same identity twice on one day | Both rows share one slot. The active block has no such day. |
| Rename without a catalog link | New identity, as today. |

### 5.2 When an exercise is split by day

For a slot on a block day, collect the distinct days of **that day's block** (not „the active block"):
1. live template days with a live template row of this identity; plus
2. template days of completed instances where this identity has a working, non-skipped set with reps, including days
   dropped since; plus
3. this day itself.

**Two or more days → `DAY` scope. One day → `SHARED` scope.** Every custom workout is `SHARED`.

Trained days count so that the split does not flip back. If Monday's row is removed for good, Thursday must not
inherit Monday's opener weight. The accepted cost is that a one-off swap can split an exercise for the rest of the
block. Its other day then compares with its own record in this block, and the all-time best stays visible.

### 5.3 Where last time and the recommended weight come from

One decision per slot gives the **source** for both values. A „shared instance" is a completed instance of the
identity anywhere: any day, any block, or a custom workout. A „day instance" is a completed instance of the slot key,
so it is also a shared instance. These meanings hold everywhere in this document, including the 28-day rule and the
all-time best; only the scope test in §5.2 is limited to one block. An instance counts only if it has a working,
non-skipped set with reps for the identity. An open workout counts for neither.

| Source | When | Last time | Recommended weight |
|---|---|---|---|
| `SHARED` | `SHARED` scope | Newest shared instance, as today | Today's rule, unchanged |
| `DAY` | `DAY` scope, usable day history | Newest day instance | Today's rep-range rule, applied **only to day instances** |
| `FIRST_ON_DAY` | `DAY` scope, no day instance | Newest shared instance | Today's rule on shared instances, **no step up** |
| `DAY_STALE` | `DAY` scope, the newest shared instance is **more than 28 days newer** than the newest day instance | Newest shared instance | Same as `FIRST_ON_DAY` |

- **Today's rep-range rule** (`ExerciseHistoryResolver.reference`): the newest instance at the current rep range if it
  is at most `sameRangeMaxAgeDays` (56) old, else the newest instance, converted where the existing conversion rule
  applies. In `DAY`, **the day wins over the rep range**: a day instance at another range beats another day's
  instance at the same range, because the conversion exists for exactly this case.
- **Old data is judged relative to other days, not to today.** After a break every day is equally old, and each keeps
  its own reference, so the closer does not get the opener's weight. A day is stale only if the exercise was trained
  elsewhere much later. Exactly 28 days is not stale. The limit is a new setting, `day-max-lag-days: 28`, next to
  `same-range-max-age-days`.
- Once a stale day is trained again, its source is `DAY`.
- **No step up** (`FIRST_ON_DAY`, `DAY_STALE`): repeat the reference weight, with its reps clamped to the current
  range. A rep-range conversion is kept in both directions, because it translates the weight and is not a step. Deload
  and comeback rules still apply and may lower the weight. Do not reuse `capAtHold` unchanged: it would undo an upward
  conversion and say „Könnyített nap". A bodyweight or weightless reference also repeats its reps, without +1.
- The anchor weight and „Első alkalom — add meg a súlyt" still apply when there is no shared history either.
- Server rationale: `FIRST_ON_DAY` → „Ezen a napon most csinálod először, ezért a közös előzményedből indulunk.";
  `DAY_STALE` → „Ezen a napon rég csináltad, ezért a frissebb edzésedből indulunk." If a deload, a comeback or a
  lightened day changes the result, its own rationale is kept instead. A conversion is not such a case.
- Technique sets stay out of the progression reference. The last-time value keeps today's top-set rule (heaviest set
  with weight, reps and RIR), so as today it can come from a different instance than the progression reference. Only
  the instances it can choose from change. If the newest instance has no such set,
  last time is empty, as today.

The weekly review's load lines (`LoadLinePreview`) use the same rule, with each row's own template day, for both the
prescription and its „from" value. A hold still produces no line. Stored proposals are not recomputed.

### 5.4 Record baselines

Records use the existing best-set order, **heaviest weight, then most reps**. They come from completed instances'
working, non-skipped sets with weight and reps (0 kg is a weight; a missing weight never earns a record). Technique
sets' main part counts, as in today's all-time best. Every rep range counts.

- **Day record:** the best set over the slot's day instances. It has no age limit: a `DAY_STALE` day keeps its
  record. If it is absent, the day has no record yet.
- **All-time best:** the best set over all shared instances, across days, blocks and custom workouts. The same read
  computes both, so the day record can never exceed it.

The open workout is left out of both, so refreshing the plan mid-workout cannot raise the bar to a set he has just
done. `GET /exercise-records` stays as it is, including its active sets.

### 5.5 The gold verdict (phone)

Only working sets can be gold. The bar is:

| Scope | Bar | Gold |
|---|---|---|
| `DAY`, with a day record | Day record | Beats the day record. If it also beats the all-time best, it is labelled all-time |
| `DAY`, no day record (first time) | All-time best | **Only if it beats the all-time best.** Otherwise it silently sets the day's baseline |
| `SHARED` | All-time best | Beats the all-time best |
| No bar (first time ever, or baseline missing) | — | Never gold |

„Beats" means more weight, or the same weight with more reps. A tie is not gold.

- **The bar moves during the workout.** Each set is compared with the best of the table's bar and the working sets
  logged before it on this exercise in this workout, so repeating a new record is not gold again. This has no
  exceptions. On a `DAY` first time the all-time best stays the bar until a set beats it; then that set is the bar.
  The all-time label uses the same rule with the all-time best. After the workout is completed, its best set becomes
  the day record. With no server bar at all, sets logged today do not create one.
- **Swap:** sets carried to the replacement's row were done with the old exercise. They keep the verdict they had, and
  never count towards the new exercise's bar, its record rows or its medals on the closing screen. They stay
  attributed to the old exercise's name.
- **Edit or delete:** recompute that exercise's verdicts in order, from the first affected set. Carried-over sets are
  not recomputed.
- **Frozen on each gold set:** its level (day or all-time) and the previous bar. The rest card and closing screen read
  these, so a moving bar cannot change „az eddigi legjobb" later. A recompute replaces both.
- **Fresh plan mid-workout:** the new baseline applies to later sets. Verdicts already shown stay unless their set is
  edited or deleted.

Copy: a day record reads „Hétfői rekord · Az eddigi hétfői legjobb 80 × 8 volt."; an all-time record reads
„Összesített csúcs · Az eddigi legjobb 85 × 8 volt." (example values). The weekday comes from the **template
day's current label**, so a moved session still names its own day. Without a label, use „Napi rekord". Both levels
use the same gold medal; only the text differs. The closing screen's record rows carry the same labels.

### 5.6 Contract, and what the phone stores

Today's workout (`GET /api/train/workouts/today`) and the swap/add response share one exercise schema (`TodayExercise`).
All changes are optional additions:

- `LastWeekRef.date` — the date of the source instance. Replace the stale schema description with the §5.3 rule. The
  field name `lastWeek` stays.
- `recordBaseline` on the exercise:
  - `scope`: `DAY | SHARED`
  - `source`: `SHARED | DAY | FIRST_ON_DAY | DAY_STALE`
  - `allTimeBest`: nullable `RecordSetRef`
  - `days[]`: `{ templateSessionId, dayLabel, isCurrent, best }`, where `best` is a nullable `RecordSetRef`. Filled only
    in `DAY` scope, in block order. It holds live template days that have the exercise planned or trained, plus the
    current day. Dropped days are left out, although they count for the scope (§5.2). The current day's `best`
    **is** the day record. In `SHARED` scope `days` is an empty list.

A new server always sends `recordBaseline`, even with no history, and whether or not the recommendation engine is
on. `source` describes last time too, so it must not depend on that switch.

Phone rules:
- The new fields on the stored plan and running workout are **optional and decode from older data**. An unknown future
  enum value must not break the whole plan; that exercise's `recordBaseline` is then treated as missing.
- `bestKg/bestReps` remain only as the **last-time prefill fallback**. The gold verdict never reads them. Their
  misleading comment is corrected.
- **Offline:** the day plan's cache (`train/today/<template day>`) carries its own baseline, so the verdict works
  offline. If another workout was completed after the plan was cached, the bar may be too low and a set may get a
  gold mark on the phone. Accepted: nothing is stored on the server from it, and medals are calculated separately.
- **An old cached plan or a workout started on an older app version** has no baseline, so it gets no new gold until a
  fresh plan arrives. Verdicts already shown stay. Cached targets and weights stay as they were until the next fetch.
- A fresh plan **replaces** a stored baseline as a whole, including empty values. If `recordBaseline` is missing (an
  older server), the stored one stays. Last time follows the same rule: with `recordBaseline` present, an empty
  `lastWeek` clears the old value.
- An older app on the new server gets the new last time and weights. Its gold verdict still uses last time until the
  app is updated, so until then gold is more generous than intended. Accepted for the short gap before the phone install.

### 5.7 Everything else that uses exercise history

| What | Per day? | Why |
|---|---|---|
| Last time and its date | **Per day** (§5.3) | #144. The mission line says „legutóbb 80 × 8", not „múlt héten": the value may be older than a week. |
| Missions | **Per day** | Their target and „from" values come from §5.3. „Rekordkísérlet" compares the target with the §5.5 server bar instead of the records matched by name. The rep range does not matter, as for any record (§5.4). No baseline means no record mission. `FIRST_ON_DAY` and `DAY_STALE` hold, so they create no mission. Declining a mission returns to the last-time value, as today. |
| Weekly review load lines | **Per day** | They must match the next workout (§5.3). |
| Medals | Shared | They are his all-time collection, calculated from every set. A day split would change past medals. „új rekord" on block pages still counts medals, not gold marks. |
| Half-rep challenge best | Shared | It is already split by weight and technique setup. Splitting by day too would leave most challenges with nothing to beat. |
| `workingWeightsEverLogged`, missing weights, technique weight steps | Shared | They describe which weights the machine has. The day does not change that. |
| Discomfort notes | Shared | They are about the body and the exercise. |
| Swap list: „Legutóbb" | Shared | It helps choose an exercise by when he last did it anywhere. Once chosen, the player uses the day's values. |
| e1RM, session volume, e1RM trend, stall detection, block report, chat's record tool | Shared | They describe long-term progress. |

### 5.8 The Rekordok sheet and other screens

**`DAY` scope**, top to bottom:
1. **Hero: the day's record** — „Hétfői rekord", weight × reps in gold, and its date. With no record: „Ezen a napon
   ez az első alkalmad. A mai edzésed lesz az alap." No invented number.
2. **Összesített csúcs** — directly below, always visible when it exists, with its date and clearly second in
   emphasis. The same number may appear in both places.
3. **A hét napjai** — a small graphic comparing this block's days by best weight × reps, with this day highlighted. A
   day without a record says „még nincs". This makes the opener/closer difference visible without guessing at it.
4. The existing all-time rows (e1RM, most volume in one workout, totals), under an „Összesen" heading. „A legnehezebb
   szett" moves up as „Összesített csúcs", so it is not repeated.

**`SHARED` scope:** the all-time best is the hero, with the existing rows under it. There is no day section.

Records in the hero, the all-time row and the current day include today's working sets, so they may show a new
record straight away. Sets carried over by a swap are left out. With no baseline, today's sheet stays as it is and
does not guess at a day.

Only the existing all-time rows come from `GET /exercise-records`. Match them by catalog id when both sides have one,
else by name as today; add the optional `catalogId` to `TodayExercise` (the records response already has it) and to the phone's types. If that request fails,
the sections built from the plan still appear and the all-time rows show their loading or error state. An exercise
with no history at all keeps today's empty state.

Accessibility: each graphic row is one VoiceOver element with day, value and „ez a nap". Nothing relies on gold
alone. At the largest text sizes the graphic becomes stacked rows. Reduced Motion adds no animation.

**The simulator spike (owner OK before the plan) covers:**
- the Rekordok sheet: `DAY` with records, `DAY` first time, `SHARED`, and offline / no baseline;
- the rest screen's verdict card: day record and all-time record;
- the closing screen's record rows with both labels.

Check the small iPhone width and the largest text size. **No spike:** the mission line's „legutóbb" wording and the
server's rationale text, because their layout does not change. The Live Activity and notifications show none of
these values.

### 5.9 The approved look (simulator spike, owner OK 2026-11-30)

Pictures (invented numbers) are in [`assets/napi-rekord/`](assets/napi-rekord/): `1-rekordok` (`DAY`, first time,
`SHARED`), `2-net-nelkul` (all-time rows failed; no baseline), `3-piheno-es-zaras` (both verdict cards, closing
screen), `4-kis-telefon` (iPhone SE), `5-legnagyobb-betu` (iPhone SE at the largest text size). The code is the
throwaway branch `spike/boop-napi-rekord` (`abe782379`, `ios/Boop/Edzes/NapiRekordSpike.swift`). **Never merge it.**

**Rekordok sheet** — separate glass cards in §5.8's order, opening at full height:
- **Hero:** `workoutCard(.hero)`, gold medal, serif label, large gold weight with smaller gold reps, mono date.
  A first time has a dim orb instead of the medal, and the sentence with no number. `SHARED` uses the same hero with
  „Összesített csúcs".
- **Összesített csúcs** (`DAY`): a small card, white value.
- **A hét napjai:** one line per day with its name and value. This day is bold, with a filled „ez a nap" pill and a
  larger, lit orb. Each orb is a **position on a shared weight scale**, never a filled bar, because the scale does
  not start at zero. The spike runs it from 5 kg below the lowest record to 5 kg above the highest and prints both
  ends. A day without a record has a dashed line and „még nincs".
- **Összesen:** the existing rows. If they fail to load: „Ezek most nem töltődtek be." With no baseline, today's
  sheet is unchanged.

**Verdict card:** today's layout and medal. „Hétfői rekord" or „Összesített csúcs" replaces „Rekord" as its title. The
set table keeps its short „rekord" mark for both levels. **Closing screen:** each row adds its gold level label under
the exercise name, above „előtte …".

**Largest text:** sheet rows stack and the scale is hidden. Closing rows put the new value under the label, above
„előtte …". The verdict card's top line wraps instead of cutting off the reps.

**Not shown or checked:** the all-time rows while loading, VoiceOver (the spike has labels, but nobody listened to
them), Reduced Motion, and a real phone. Check these on the build. On SE, scrolled at normal text, the closing
screen's fixed bright sky weakens the record rows and hides the kcal line and counters. At the largest text size the
gold values are hard to read too. Existing defect, `mezo-r36n9.243`, outside this spec.

## 6. Approaches

| Approach | Trade-off | Verdict |
|---|---|---|
| **A. Calculate on the server from logged sets, by template day** | No stored copy, so corrections and existing history work at once. The history read must be batched. | **Chosen** (technical call). It follows the existing records and medals (ADR 0016). |
| B. Store records in a table | Fast reads, but it needs a backfill, and must be corrected after every edit, deletion and rearrangement. | Rejected: it can drift from his workouts. |
| C. Calculate on the phone | No contract change, but the phone does not hold the full history and the server sets the weight. | Rejected: it cannot deliver per-day weights. |

For the day key, weekday, position and the exercise row id were rejected for the reasons in §5.1.

## 7. Data, existing history, rollout

- **No schema or stored-data change, and no production write.** The day is already on every block instance.
- Read-only production check (2026-11-30, structure and counts only): every completed workout of the active block
  points to its template day, and every training day has at least one. Per-day values therefore work for this block
  straight away. Days where an exercise was never logged show `FIRST_ON_DAY`.
- **Older history is empty today, and that is deliberate.** Performance history before the active block was
  soft-deleted once, with the owner's approval, on 2026-11-23 (`mezo-1im9f`). Closing a block does not delete its
  workouts. Soft-deleted instances and sets never count, so „all-time" starts with the active block. Do not restore
  the old rows. The next block's shared history will include this block.
- **Rollout:** server first, then the app. The optional fields keep old and new versions compatible (§5.6). A rollback
  needs no data repair.
- **Performance:** load a day's identities, instances and block membership with a fixed number of queries, not one
  set per exercise. A test checks that the number of **new** queries for the split and the baselines does not grow with
  the number of exercises. The existing per-exercise reads may stay. The phone calculates verdicts only from
  what it already has.

## 8. Codebase terrain

Paths: `BE` = `backend/src/main/java/io/mrkuhne/mezo/feature/train`, `Core` = `ios/BoopKit/Sources/BoopCore/Train`.
Line numbers are from `c4d97b7a2`.

**Affected features:** `train` (server, contract, weekly review) and Boop Edzés (player, Rekordok sheet, closing
screen, missions). Docs: `docs/features/train.md` and `docs/features/boop-ios.md`.

| Area | Files |
|---|---|
| History and recommendation | `BE/service/ExerciseHistoryResolver.java:50-186`, `BE/repository/ExerciseSetRepository.java:34-73` (already joins the instance), `BE/service/SetRecommendationService.java:75-200`, `BE/service/ProgressionDecider.java:265-289` |
| Today, instances | `BE/service/WorkoutService.java:202-475` (today), `:376` (prescribe), `:769` (last time), `:842` (the instance copies the block id and points to its template day) |
| Weekly review | `BE/service/LoadLinePreview.java:104-125` |
| Day edit, rearrange, swap | `BE/service/TrainService.java:567-610`, `BE/service/BlockDayArrangeService.java:100-150`, `BE/service/WorkoutExerciseChangeService.java:53-155` |
| Unchanged shared readers | `ExerciseRecordService`, `MedalService`, `PartialsBest`, `TechniqueWeights`, `WeightGapService`, `SubstituteReads` (all in `BE/service/`) |
| Contract | `api/feature/train/train.yml`: today's exercise (about `:5290`), `LastWeekRef` (`:5576`), `RecordSetRef` (`:4963`) |
| Phone logic | `Core/WorkoutSession.swift`: `:108` fields, `:248`/`:563`/`:639` mapping, swap and refresh, `:320`/`:487` log and edit, `:615` prefill, `:696` verdict. Also `Core/TrainModels.swift:164-235` (tolerant decoding), `Core/TrainClient.swift:193`, `Core/Missions.swift:73-125` |
| Phone screens and cache | `ios/Boop/Edzes/WorkoutPlayer.swift:524-565` (verdict card) and `:1169` (Rekordok), `WorkoutCeremony.swift:328-345`, `WorkoutBriefing.swift:221`, `EdzesStore.swift:417-496` (cache, refresh) |

**Patterns to follow**
- Records are calculated, not stored (ADR 0016).
- Use the one shared identity function. Resolve exercise identity with soft-deleted **exercise rows** included, but
  ignore soft-deleted **instances and sets**.
- Add contract fields first, as optional, then regenerate. New fields on saved phone types are optional.

**Traps**
- On a swapped row, `ExerciseEntity.workoutSessionId` is the **instance**. `getToday` must pass the
  template day id explicitly. The weekly review can use its template row's owner.
- A moved instance's `day_label` is the weekday it was done on. Use the template day's label.
- Records and medals count an active workout; the history resolver and `PartialsBest` count only completed ones. The
  baseline must use completed ones (§5.4).
- `SubstituteReads` also uses `latestCompletedWorkingSets`. It must stay shared, so day scope must be an explicit
  argument, not a changed default.
- `WorkoutSession.swap` carries `logged` over to the replacement; §5.5 depends on this.
- Today's verdict ignores the set kind, does not move its bar, and the closing screen reads the live `bestKg`.
- `apply(plan:)` keeps the old last time when the fresh one is empty; §5.6 changes that.
- The swap/add response embeds `getToday` (`WorkoutExerciseChangeService:85`), so it gets the baseline with it.
  `completeAsPlanned` (`WorkoutService:914`) and the hidden `OverloadChallengeGenerator:58` also read `getToday`, so
  their targets follow the day's rule too. That is intended.
- `.232` and `.233` changed the player and are on main, waiting for the owner's phone check; `.234` (video) comes
  later. Check the „Owns:" lists of in-progress player issues (`.15`, `.125`, `.150`) before building.

**Existing tests to keep or update:** `ExerciseHistoryResolverRangeIT`, `WorkoutTodayPrescriptionIT`,
`WorkoutServiceIT`, `WorkoutTodayProgressionIT`, `SetRecommendationServiceIT`, `WorkoutExerciseChangeIT`,
`ExerciseRecordServiceIT`, `MedalApiIT`, `PartialsBestIT`; on iOS `WorkoutSessionTests`, `MissionsTests` and
`TrainClientReadTests`.

## 9. Design calls the owner can feel

1. An exercise on only one day keeps its shared history; only its gold verdict changes (§5.2, §5.5).
2. A one-off swap can split an exercise by day for the rest of the block (§5.2).
3. A first time on a day repeats the shared weight without a step up, and earns gold only for an all-time best
   (§5.3, §5.5).
4. If the exercise was trained elsewhere more than 28 days after this day, the fresher workout sets the weight. The
   day keeps its record (§5.3, §5.4).
5. Custom workouts count towards the all-time best, never towards a day's record (§5.1).
6. Medals and the half-rep challenge stay shared (§5.7).
7. Repeating a new record in the same workout is not gold again, and warm-ups are never gold (§5.5).
8. The Rekordok sheet also compares the block's other days (§5.8).

## 10. Acceptance — what must be shown to work

**Server**
- Two days at the same rep range each keep their own record, last time and weight, whichever was trained last.
- Every row of the §5.1 table, including both swap types, a moved session, another day's workout, a workout booked as
  planned, a rearranged, copied or dropped day, a new block and a custom workout.
- Scope stays `DAY` after the other day's row or the whole day is removed.
- Each source; 28 versus 29 days; every day equally old after a break; the day wins over a same-range instance from
  another day; conversion in both directions on a first time.
- No step up on a first time, including bodyweight; deload and comeback still lower the weight; no history at all
  still asks for a weight.
- Baselines ignore open workouts and soft-deleted instances and sets, and are limited to the owner's data.
- The weekly review's line matches the next workout's recommendation for that day.
- Shared readers return what they did before; the query-count check passes.

**Phone**
- Every row of the §5.5 table; ties; warm-ups; a moving bar; edit and delete; swap with carried-over sets; a plan
  refresh mid-workout with empty values.
- A saved plan and running workout from the previous version still load, with no false gold. An unknown enum value
  does not break the plan.
- Missions use the day's bar, and none appears on a first time.
- The approved spike screens, offline and error states, small width, the largest text size, VoiceOver and Reduced
  Motion.

**Shipping:** the gates and docs in CLAUDE.md §Kész, ha… (including the handbook pages on the player, the progression
engine and exercise history), then a walk-through on the phone.

## 11. Left to the builder

Class and method names, how the batched read is built, internal phone types, and the graphic's exact form within
the approved spike. These must not change the rules in §5.

**Next step:** the implementation plan (owner OK), built to §5.9. Building starts only with a green main.
