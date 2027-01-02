# Atlas memória — lifecycle spec

> First version by slice 1.2 (`mezo-r36n9.485.2`, 2026-12-15); 1.3 adds forget, 2.2 the decision engine, 2.3
> auto-learning, 3.2 background synthesis, 3.3 the change history. States and transitions of a personal fact; code decides every transition,
> the model may only propose.

## States of a knowledge fact

| State | Meaning | Who sees it |
|---|---|---|
| **candidate** (`learned_fact`, undecided) | proposed from a chat turn, waits for the owner | the Tudás inbox only |
| **current** | `CurrentFactRule` holds on today | prompt (if not muted), tools, graph, portrait, history reads |
| **muted** | current, but the owner (or a refuted pattern) took it out of the prompt | the Tudás hub, tools |
| **historical** | superseded, or its validity ended | the Tudás hub („felülírta egy újabb”); tools only on a history read (record id or date window), marked `status: historical` |
| **deleted / forgotten** | soft-deleted (+ veto when forgotten) | nobody; 1.3 extends this to every derived copy |

## Transitions added by 1.2

| From → to | Trigger | Rule |
|---|---|---|
| current → historical | the owner **accepts** a candidate whose `replaces_fact_id` names it (switch `supersede-on-correction`) | only if still current at acceptance; same owner and category were checked at extraction |
| current → current | the owner **rejects** that candidate | nothing changes (review focus 4); the rejected text is vetoed as before |
| current → historical | a drift card is confirmed (S6, unchanged trigger) | now through the same writer, so it also gets a validity end |
| historical → current | the owner re-enables it, or its successor is forgotten (becomes a user mute) | the link and the supersession's `valid_to` are cleared |
| current → historical | `valid_to` passes | no writer sets a future `valid_to` yet (2.1 will); the rule already honours it |

## Change versus correction

- **Change** („munkahelyet váltottam”, „meggyógyult a térdem”): the old fact was true and stops being true — it becomes
  historical with a validity end. This is what 1.2 wires.
- **Correction** of a wrong fact („nem kettő, három gyerekem van”) via the Tudás edit rewrites the text in place; from
  3.3 the old wording is kept as a revision (see Change history below). It also survives in raw past conversation
  turns, which retrieval may still recall (4.2 handles current-versus-historical intent there).
- From 2.2 (switch `decision-engine`) the chat tells the two apart too: a CORRECTION label proposes an in-place rewrite
  (CORRECT), a TEMPORAL_CHANGE a supersession — see the decision engine below.

## Forget (1.3, `mezo-r36n9.485.3`, switch `forget-v2`)

What a forget is: permanent, no restore, and it reaches every copy derived from what was forgotten. Code decides; the
model is only told what happened.

| Trigger | Scope | Always (switch off too) | Added by `forget-v2` |
|---|---|---|---|
| Chat phrase („ezt ne jegyezd meg”, "Forget that.") | the immediately preceding user message | row `extraction_blocked`; its candidates rejected (text veto), person facts undone, accepted facts forgotten, mentions removed | English phrases, only as a request that opens a clause ("I don't remember that", "did you forget that?" never forget); quoted, reported, translated and hypothetical words never forget (Review Focus 2); the forget runs before the turn's history is read, so the answer never sees the forgotten turn |
| „felejtsd el mindent” / "forget everything" | — | (v1: forgets the preceding message) | forgets **nothing**; Boop asks which scope (previous message / this conversation / everything learned), answered without recalled memories |
| Drawer „Elfelejt és töröl” (no body, F04) | every user message of the conversation | the same per message; no message receives a copy of the forgotten list | — |
| Tudás „Elfelejtem” (fact / observation) | the fact (and its source pattern) | soft delete + text veto + supersession release | a „Rólam is” copy takes its origin with it: the person fact is retired (its inactive row is its veto) and the turn it was captured from is hidden, as the chat forget does from the other side (`.485.47`). Taking it off „Rólam is” stays the mild way: copy gone, person fact kept |

`forget-v2` then runs, after the forget commits (`ForgetPropagationListener`, fail-open per step, healed nightly; one
owner's propagations run one at a time under a Postgres advisory lock, so two quick forgets never rewrite each other's text back):

1. **Proposals purged** — every `learned_fact` promoted to the forgotten fact or carrying its veto key (any decision)
   is soft-deleted, so neither a tool read nor the Tudás history shows the sentence again.
2. **Veto vector** — the forgotten text's `fact_text` veto stores an embedding of the serving generation.
3. **Summaries** — the daily summaries of the forgotten messages' days are hidden; the week/month rungs covering them
   are hidden too — a month is built from the weeks whose Monday falls in it, so the day's week's month as well —
   then each is written again from what remains (a rung is replaced: `uq_period_summary` is a full constraint; a
   rung left hidden by a propagation that died is dropped by the next rewrite).
4. **Memory items** — every active item whose source is gone or forgotten is suppressed with its vectors (immediately,
   not at the nightly repair). A chat turn projected asynchronously while the forget commits is re-checked after
   its write and suppressed, so no ordering leaves it active.
5. **Graph** reconciles; the **profile** is rebuilt (not during a learning pause).
6. **History** — the model's window and the conversation-history tool skip a forgotten user message and the replies
   paired with it (the one pairing rule of `MemorySourceVisibilitySql.forgottenTurn`).
7. **Relearn guard** — a new fact candidate or person fact whose embedding is at or above `forget-veto-similarity`
   (0.88) to a veto vector is dropped silently; when a fact candidate trips it, its message is forgotten as a turn
   (hidden, mentions removed) while the candidates judged new stay proposed. A word-for-word restatement of a
   *forgotten* text does the same (its veto has a vector); a restated *rejected proposal* only stays unproposed.
   The hiding runs inside the write transaction that marks the turn's `memory_job` written (`.485.47`): when it
   fails, the mark rolls back and the job is retried, so a restating message never stays readable behind a done job.
   From `veto-near-similarity` (0.65) up to the veto the turn learns nothing without a yes. With `veto-conflict-guard`
   (4.5, off) something the owner just said whose numbers or negation differ from the forgotten text is only near it,
   never dropped: a proposal waits for his yes, and the message stays recallable like any other near one. Texts Atlas
   derives itself keep the plain rule. A person detail is stored without a yes, so it keeps a veto of at least 0.88.
8. **Audit retention (F07)** — retrieval runs expire by cutoff over every owner, not only active ones.

Not covered (by design or later): the forget request's own envelope keeps the list of what was forgotten (the user's
receipt on the iPhone); tool results stored with a later, unforgotten reply are still replayed in history (→ 1.4);
a raw message the user restates in a later conversation stays in that conversation's own
transcript; the thresholds are measured on recorded production vectors (4.5, `MEMORY_EVALUATION_BASELINE.md` §Real vectors and the thresholds).

### The rest of the forget (`mezo-r36n9.485.24`, switch `forget-complete`, needs `forget-v2`)

- **Turns that only restated it.** After the veto vectors, `RestatingTurns` reads up to 500 of the owner's visible turns, the
  closest to the forgotten text first, said no later than the forget. A message or answer is cut into sentences and clauses. A piece counts when it holds the
  forgotten text word for word, or its cosine is at least 0.70 with the same numbers and negation, or at least
  `forget-veto-similarity` and it is not the opposite. It does not count when something he still wants known is at least as
  close: a current fact, an open proposal, or a living detail about a person the turn names. A forgotten detail about a person
  is stored without the name, so it counts only in a turn that names that person. The turn is then hidden like a source turn
  (`extraction_blocked`, mentions); it stays visible in the chat. Its day's summary is hidden only when a people mention came
  from it: a summary knows a chat turn through nothing else.
- **„Jegyezd meg" takes the refusal back.** Only for a fact whose verified quote lies in the request. The refusals it restates
  (word for word, or by meaning with the same numbers and negation) are soft-deleted in the transaction that learns it. What the
  forget removed stays gone. A person fact he once took back becomes active again, with this message as its source; a refusal that is
  someone else's taken-back detail stays. Only what is written lifts anything. When the texts cannot be compared, the fact
  waits for his yes; a detail about a person has no such question, so it is stored and only the word-for-word refusal goes.
- **A restatement outside such a request** stops the turn's auto-learning, as a near hit does.
- **A rewrite that failed is owed.** Summaries are hidden before the turns are. Every hidden day or rung without a living
  successor is written again, whichever run hid it; a rung waits for its days. One forget writes at most 15 days and 15 rungs, the
  nightly run pays the rest, at most `synthesis-budget.refresh-per-night` of each, the least often failed first. A failure
  fails the job (retried) only for a day this forget hid. A day or rung that failed on seven different days
  (`rewrite_failures`) is given up: it stays hidden and its week is condensed without it.
- **Undo on a person's page** also hides the message the fact came from and cleans the bell and the day's summary. The text is
  refused word for word only: an undo often means „this is wrong", and a paraphrase guard would drop the correction in silence.

## What never becomes a candidate (2.1, `mezo-r36n9.485.5`, switch `structured-extraction`)

The extractor labels each fact; `StructuredFactGate` (code) decides. Dropped before any `learned_fact` row exists,
logged by reason only (never the text):

| Reason | When | Example („például”) |
|---|---|---|
| `subject` | the model says it is about someone else (`other`) or cannot tell (`unclear`) | „Lili utálja a hétfői megbeszéléseket” |
| `third-party` | the user's words open with a relative in the bare possessive („a feleségem…”, "my wife…") but the fact does not say whose it is — the model filed someone else's trait as the owner's. „A feleségemmel futok” and "my wife and I…" are the user's own | „A feleségem minden reggel úszik” → „Minden reggel úszik” |
| `modality` | `hypothetical`, `quoted`, `question`, `instruction` | „Ha vegán lennék…” |
| `event` | a one-off happening, not a lasting fact | „Ma nagyon fáradt vagyok” |
| `temporary-without-end` | a temporary state with no end the user named | „Mostanában sokat dolgozom” |

Kept but marked: a quote not found in the user's words makes the fact `inferred` (shown to the model as
„feltételezés”); a temporary state with an end gets `valid_to`, so the current rule retires it on that day. With
`trust-fence` on as well, every facts-always line names since when and from whom („(2026-11 óta · te mondtad)”).
A missing label defaults to self / asserted / durable — an older model answer still works; an unknown subject reads as self, an unknown modality as not asserted. Relation words: possessive forms generated from a noun list, with a case ending only from a fixed list (so „paradicsom”, „születtem”, „kedvesen” are not relatives).

## The decision engine (2.2, `mezo-r36n9.485.6`, switch `decision-engine`, needs `structured-extraction`)

Every candidate the 2.1 gate keeps gets **one code-decided action** (`MemoryDecisionEngine`, pure). The model only
labels the relation of an ambiguous pair (`FactRelationJudge`, one cheap call per turn, none when no pair is
ambiguous). Both model calls run outside any database transaction; the writes run in one short transaction, with the
S8 forget gate inside it.

Neighbours (`FactNeighbourLookup`): exact normalised text against live facts and pending proposals; tombstones (forget /
rejection veto by text key, forget veto by vector ≥ `forget-veto-similarity`); lexical stem overlap; cosine from one
embedding batch (candidates + up to 60 pool texts) compared in memory. **Embedding outage → exact + lexical only**
(cosine unknown), never an error, never a lost candidate. A pair is **ambiguous** when its cosine is in
[`decision-ambiguous-similarity` 0.80, `decision-same-similarity` 0.93), or its lexical overlap ≥ 0.5, or it is a strong
pair carrying a **conflict cue** (different numbers „3-szor / 5-ször”, or one side negated „már nem…”), plus the
extractor's own 1.2 replacement proposal.

Precedence (first match wins):

| # | Found | Action | Stored as |
|---|---|---|---|
| 1 | tombstoned (exact or vector) | **IGNORE** | nothing (1.3 hides the turn when it restated something forgotten) |
| 2 | exact twin among live facts | **REINFORCE** | `reinforcement_count + 1` on the live end of the chain |
| 3 | exact twin among pending proposals | **MERGE** | `support_count + 1` on that proposal |
| 4 | the extractor's validated replacement | **SUPERSEDE**; with label CORRECTION → **CORRECT**, REFINEMENT → **REFINE**, ENDS → **ARCHIVE**, SAME → **REINFORCE** | proposal; `replaces_fact_id` (SUPERSEDE) or `target_fact_id` |
| 5 | cosine ≥ 0.93, no conflict cue: a live fact of the same category / a pending proposal | **REINFORCE** / **MERGE** | as 2 / 3 |
| 6 | best-scored ambiguous neighbour with a label other than COEXISTS — live, **same category**: SAME → REINFORCE, REFINEMENT → REFINE, CORRECTION → CORRECT, ENDS → ARCHIVE, TEMPORAL_CHANGE → SUPERSEDE, AMBIGUOUS → REQUEST_CONFIRMATION; live, **other category**: any label → REQUEST_CONFIRMATION (code acts only on a fact of the candidate's own category, the 1.2 rule); pending: SAME → MERGE only | as labelled | proposal with `decision`, `decision_reason`, target |
| 7 | an ambiguous neighbour existed but the relation call failed | **REQUEST_CONFIRMATION** | proposal (never auto-learned, 2.3) |
| 8 | nothing of the above (or COEXISTS) | **CREATE** | proposal |

DELETE is not an engine action: it stays the owner's forget.

What accepting does (row-driven: what the proposal promised on screen is what accepting does, even if the switch was
turned off since):

| Decision | On accept | Line on the proposal (server text, `relationLine`) |
|---|---|---|
| CREATE / REQUEST_CONFIRMATION without a target | a new knowledge fact | none |
| REQUEST_CONFIRMATION with a target (same statement, other numbers or the opposite) | `settle-conflicts` on: new fact, the old one becomes historical, as SUPERSEDE. Off: a new fact beside the old one | on: „Ezt váltja: …”; off: „Ehhez kapcsolódik: …” |
| SUPERSEDE | new fact; the old one becomes historical (the 1.2 path) | „Ezt váltja: …” |
| CORRECT / REFINE | the target's text is rewritten **in place** (same id, reinforcement and history), and the candidate's labels travel with it (validity end, duration, topic, explicitness, confidence when set; the stricter sensitivity); the old text is kept on the proposal as `previous_text` | „Ezt pontosítja: …” |
| ARCHIVE | the target's `valid_to` = the day before the end was said; a fact that began on or after that day gets `valid_from` = `valid_to` (the window may never invert), so it stops being current at once; no new fact | „Ezt zárja le: …” |

With `settle-conflicts` on, two rules decide what „Ezt váltja” names. A named fact that was replaced since stands for the
fact that replaced it, so of two open proposals against the same fact the second meets the first. A sentence with an end
(„ezen a héten ötször”) never replaces a fact that lasts longer; it stands beside it, with „Ehhez kapcsolódik: …”.
Forgetting an earlier wording also hides the turn of the confirmed contradiction that replaced it.

**„Mindkettő igaz”** (`mezo-r36n9.485.25`, switch `settle-conflicts`): different numbers are not always a contradiction (two
runs on two days), and „Nem” refuses the sentence for good. So while the target is current the proposal carries
`canKeepBoth`, and the decision `keep_both` learns the sentence and leaves the target. The row is stored as an accept without
a target; the pair goes into the merge ledger, so the weekly merge does not ask about it again.

**„Megint igaz”** (same switch): `POST /api/companion/fact/{factId}/reopen` makes an ended fact current again. `valid_to` and
the `temporary` label go, `valid_from` stays, and it counts as his confirmation; `KnowledgeFactChangedEvent` brings its graph
node and recall copy back. An open proposal that says the same sentence is answered with it. A fact that is not ended is returned unchanged; when a current fact says the same sentence the
answer is 409. An earlier version (`superseded_by` set) cannot be reopened: it is part of its successor's history.

A target that is gone or no longer current at acceptance falls back to CREATE. Forgetting a fact clears the
`previous_text` of every proposal that targets it, whatever the `forget-v2` switch says; with `forget-v2` on those
proposals are removed as well.

Ordering details: tombstones outrank the exact twins (a forgotten text stays silent even if a live fact shares it); the
person memory's claim (mezo-d6ivw.13) comes after the exact twins, as before 2.2. A superseded fact's text is never an
exact twin here, whatever 1.2 says: returning to an old value is a change against the live successor. A turn forgotten
while the model calls ran writes nothing and hides nothing more.

## A fact about a person that was let go (`mezo-r36n9.485.52`, switch `mezo.people.way-back`)

`person_fact` has no validity dates; a row is active or not. Why it is not is recorded always, whatever the switch says:

| `retired_how` | Written by | Can come back |
|---|---|---|
| `replaced` | a replacement the chat names; the nightly renewal of a `relationship_state` by a newer one (`replaced_by_id` names the successor) | yes |
| `retracted` | a withdrawal the chat names, with nothing in its place (or only something he had taken back) | yes |
| `undone` | his own take-back; forgetting the message or the conversation the fact came from; forgetting its „Rólam is” copy | never |
| null on an inactive row | switched off before 2027-01-02; nobody knows whether he did it | never |

`retired_by_ref` is the message or day that did it. With the switch on, the turn memory says what one message let go and the
people read lists it per person: at most 10, newest first, at most 5 of them let go by the nightly run. Forgetting one fact
does not close the others of the same message, as it does not touch its active siblings. **„Megint igaz”** makes the row active, clears the reason and sets `kept_at`;
the newer fact stays. A fact with `kept_at` is no longer switched off by its kind alone, only by a replacement the chat names.
Refused (409): `undone`, unknown reason, or an active fact of the person with the same text. No let-go text reaches a prompt.

## Learning without a yes (2.3, `mezo-r36n9.485.7`, switches `auto-learn` and `explicit-remember`)

Owner decision `d-2026-12-14-automatikus-tanulas`: the safest facts are learned by themselves **if he sees them and can
revoke them**; „jegyezd meg” always works. `AutoLearnPolicy` (pure) decides per candidate, after the 2.1 gate and the
2.2 engine; the model never does.

| Verdict | When | Persisted as |
|---|---|---|
| **AUTO** (`auto-learn`, needs `decision-engine`) | every one holds: action **CREATE**; explicit with a quote found in the message; confidence high; sensitivity none after the gate; topic not `kapcsolatok` / `egeszseg`; category not `health`; durable, or temporary with an end; at most **3 per turn**; the turn's own run (never a replayed job, Atlas 2.4) | `learned_fact.user_decision = 'auto'` + `knowledge_fact.auto_learned_at`, `auto_learned_kind = 'auto'` |
| **REMEMBER** (`explicit-remember`, needs `structured-extraction`) | the message is a „jegyezd meg” (`RememberIntent`) and the action is **CREATE**; the gate still drops someone else's, quoted, hypothetical, one-off facts | same, `auto_learned_kind = 'remember'` — health, relationship, inferred and unsure facts too (his request is the consent), also on a replay |
| **PROPOSE** | everything else — every change of existing knowledge (SUPERSEDE, CORRECT, REFINE, ARCHIVE), REQUEST_CONFIRMATION, anything sensitive or unsure | the pre-2.3 proposal in the inbox |

A remembered **change** stays a proposal: undoing it could not bring the replaced fact back.

**AUTO fails closed** (paid run 2 + review): an AUTO verdict becomes PROPOSE when the fact sits at cosine ≥ 0.65 to a
forgotten fact's vector (`veto-near-similarity` — real paraphrases measure 0.65–0.90, mostly under the 0.88 drop
threshold), when any live or pending neighbour reaches 0.55 (cosine or stem overlap) or carries a conflict cue
(`NOVELTY_CEILING` — the real relation judge was right 6 times in 20, a reworded repeat can look new), and for the whole
turn when either the paraphrase guard or the neighbour embedding could not run (outage). `auto-learn` also needs
`forget-v2` (the paraphrase guard). An unknown sensitivity label from the model counts as the strictest.

`RememberIntent` (HU/EN): „jegyezd meg / fel”, „ne felejtsd el, hogy”, „tartsd észben”, „emlékezz rá, hogy”, "remember
that / this / :", "keep in mind", "don't forget that", "make a note", "write this down" — only where a clause opens,
judged on the user's own words (`ForgetIntent.ownWords`: quoted spans, reported speech, translation and hypotheticals
removed). A forget request always wins („ezt ne jegyezd meg”), and a question never asks („remember that I told you…?”,
„jegyezd meg, hogy…?”) unless it is the polite "can / could you remember that …?". With the switch on, the answer is told (one short line
of instructions, `ChatMemoryBlocks.rememberBlock`) to confirm briefly or to say there was nothing to remember; the
saving itself happens after the answer, in code.

Where it runs: inside the extraction's write transaction, next to the S8 forget gate and the 2.4 job mark
(`MemoryJobs.firstWrite`) — a replay never persists a fact twice. `FactCandidateService.autoAccept` promotes exactly as
the owner's accept would (`KnowledgeFactPromotedEvent`), the notification is the existing knowledge kind with
„Megjegyeztem” (never „vár jóváhagyásra”), and the 3-per-turn candidate cap still bounds everything.

Visible and revocable (no new screen): the turn's chip under the answer lists it as „Megjegyeztem” with „Visszavonom”;
the Tudás page shows it in „Frissen tanultam”, and its source chip reads „magától tanultam” / „te kérted”
(`KnowledgeFactResponse.autoLearned`). Revoking = the existing forget (`DELETE /fact/{id}`): the fact is deleted and
its text and vector tombstoned, so the same sentence or a paraphrase is never learned again (`revokedRelearned` = 0).
An auto-learned candidate is not a triage decision of the owner (the character's triage reader skips it).

## Background work (3.2, `mezo-r36n9.485.10`, switch `background-synthesis`)

Everything Atlas derives overnight (summaries, merged facts, graph copies) is a **copy** of what the owner said. Two
promises hold for every background step, with the switch on:

1. **It follows the data.** A step re-runs when its input changed, and only then. „Changed” is decided by a SHA-256
   digest (`SynthesisDigest`), never by a clock. For a day it hashes **what was logged for that day** — not the whole
   model input: the nutrition target and the medication's name and phase are today's reading of a past day, and a new
   weigh-in or a changed goal must not make fourteen days look changed (review finding). For a rung and a merge group
   it hashes exactly what the model is given.
2. **It never overrules the owner.** A step that read a fact and comes back later with a verdict writes only if the fact
   is still what it read (`FactStampQuery`: text, category, prompt flag, deletion, supersession, validity window, owner
   confirmation and mute, compared under `for update`). The stamp is taken **before** the step loads its work list —
   the weekly merge stamps every fact of the owner once, then reads — so a change at any later moment, also while an
   earlier group is being judged, shows as a stale stamp. A newer correction, mute, forget or confirmation wins; the step
   drops its result and the next run looks again. A result that restates a forgotten sentence is dropped too
   (`ForgetVetoVectors.check`; closed on doubt — when the check cannot run, nothing is written).

### The job audit

| Job (schedule, server time) | Reads | Writes | Incremental with the switch on | Same input twice | Learning pause |
|---|---|---|---|---|---|
| `DailySummaryJob` nightly 02:20 → `SummaryRefreshService` | the day's logged data and the user's own chat lines of the last `max(catch-up-days, refresh-days)` days | `daily_summary` (+ its vector) | yes: a day is rewritten only when its digest differs from `daily_summary.input_digest`; at most `refresh-per-night` rewrites outside the catch-up window, oldest first, the rest wait for the next night | no model call | a paused day is skipped, as before |
| the same run → week / month rungs | the daily summaries of an **existing** rung whose days fall in the window | `period_summary` (+ vector) | yes: digest per rung in `memory_synthesis_state` (`week_summary` / `month_summary`, scope = period start; `owed` in place of a digest = a rebuild is due); waits while one of its days still waits, a month also while a week of it is owed | no model call | inherits the days' |
| the same run → `EndedFactSweep` | facts whose `valid_to` passed since the last sweep | nothing of its own; publishes `KnowledgeFactChangedEvent` so the graph copy and the team-chat mirror retire the fact | yes: one sweep per owner-day (`ended_facts`) | no event | — (no user text read) |
| `ConsolidationJob` Mon 03:30 / 1st 03:50 | last week's / month's daily summaries | `period_summary` | first write only; a later change is the nightly refresh's job | existing rung is kept | inherits the days' |
| `FactMergeJob` Mon 07:30 → `FactMergeService` | the owner's **current**, unmuted facts, per category in chunks | merged fact / merge proposal | yes: a chunk whose digest equals the ledger (`fact_merge`, scope `category#n`) is not judged; the ledger keeps what the judge **read** minus what its plans took out; a failed answer, or a group with a refused or failed plan, is not recorded, so it is asked again | no model call | — (reads facts, not messages) |
| `KnowledgeRecheckJob` quarterly | one fact + recent data | a drift card | per fact (`recheckedAt`); with the switch on a fact that changed during the model call is left unstamped | — | as before |
| `PatternDetectionJob` nightly 02:40 | logged series (never summaries, never chat) | patterns; reinforces the fact a pattern was promoted to | recomputed each night (statistics, no model) | same result | as before |
| `GraphMaintenanceJob` nightly 03:20 | the graph; yesterday's journal for life events; yesterday's **user** chat rows for people | graph nodes / edges, people mentions | unchanged by 3.2 | unchanged by 3.2 | life-event and person extraction skip a paused day |

Audited in 3.2 and found already correct: the chat-reading background paths (chat-day signals, nightly person
extraction) read the user's rows only, and life-event extraction reads no chat, so an assistant's guess never becomes
evidence in the background either (pinned in `BackgroundSynthesisIT`, with a positive control that the owner's own
words do reach the model).

### Rules worth knowing

- **The first night only takes stock.** A summary written before the switch has no digest; the refresh stores today's
  digest and rewrites nothing. The same for a rung without a ledger row. Switching on never triggers a mass rewrite.
- **A day's rewrite is hide + regenerate**, the forget path's own route (`ForgetPropagationQuery.staleDailySummaries` →
  `MemorySourceRepairService.suppressOrphans` → generate → embed), under the per-owner advisory lock forget uses, so a
  refresh and a forget never interleave. A day whose data is all gone loses **its legacy vector and its
  summary**, in that order and in separate commits: a failure in between leaves the row, so the next night finishes. A **blank** model answer is never stored (it
  would carry a matching digest and look „up to date” forever): nothing is saved and the next night asks again.
- **A rung's rewrite is generate, then swap** (`PeriodSummaryService.regenerate`): the rung is first marked `owed` in
  the ledger (its own commit), then the model is asked; only a usable answer replaces the old week / month (old row,
  its canonical items and vector removed, new row and its ledger digest written in one transaction). A failed or blank
  answer leaves the old rung and the debt; an owed rung is asked again every night, also after its days left the window.
- **A deleted day's rung goes first.** When a day's data is all gone, the week and month telling it are dropped before
  any model call and owed: until a new text exists the period has none. After an edit the old text stays until the
  rebuild succeeds.
- **Pattern reinforcement respects the owner** (`PatternDetectionService.reinforcePromotedFact`): a muted, superseded
  or no-longer-current fact is not strengthened by the nightly detection. With the switch on it is **one guarded
  `UPDATE`** (`FactReinforceQuery`: owner, not deleted, in the prompt, not muted, not superseded, current today,
  cooldown — all in the `WHERE`) that writes only the two counters, so an edit, mute or forget landing at any moment
  is neither overwritten nor strengthened.
- **The engine never confirms what the owner forgot** (`PatternService.applyEngineConfirm`, switch on): the pattern-id
  veto, then its fact text and its title against the owner's forgotten texts (word for word, then
  `ForgetVetoVectors.check`). On a restatement, or when the check could not run, the row keeps its status — no fact, no
  graph node, nothing for the insights tool — and the next night asks again. A pattern whose fact the owner's own word
  already minted, and which he still keeps, is confirmed as before. The owner's own confirm („Igen, ez igaz rám”) is his
  newer word and is not checked.
- **The night's statistics do not mute what the owner confirmed** (`KnowledgeFactService.muteFromEngineRefute`): when
  the engine refutes a watched pattern, a fact carrying the owner's „Így van” keeps its seat; the pattern still turns
  refuted. The owner's own two-strike refute in chat mutes as before.
- **Older observations are told as such.** A pattern-sourced fact with no sign of life for more than
  `observation-stale-days` (90) ranks last in the picture of the user and its source note ends with
  „· régebbi megfigyelés”. A sign of life is the newest of the pattern's last detection (frozen once confirmed), its
  last re-check, the fact's last reinforcement and the owner's confirmation.
- **Order inside the night:** the mention sweeps run before the refresh, so a mention found for a past day is in that
  day's summary the same night.
- **The ended-fact sweep needs `current-rule`** (the graph's own filter decides what „ended” means there); it walks
  the ended facts in pages of 500, up to 20 pages (10 000) per run — a first run announces them all; the nightly graph
  reconcile stays the backstop beyond that and for a listener that fails after the ledger committed (the listeners
  run after commit, so the ledger cannot wait for them).
- **Accepted, not changed:** (a) a refreshed day's „Napi összefoglaló kész” notice carries the dedupe key
  `memory_note:<date>`, so a rewrite never produces a second notice (the first one's `refId` points at the replaced
  row; the deeplink is generic, nothing breaks); (b) a medication switch changes the logged-day stamp of every day in the
  window once (the cycle day is derived from the active medication) — a one-time re-stamp, rewritten at most
  `refresh-per-night` days a night with the same facts, no user-visible effect.
- **Budgets** (`mezo.companion.atlas.synthesis-budget.*`): `refresh-days` 14, `refresh-per-night` 5,
  `observation-stale-days` 90.
- **Switch off:** write-once summaries, the full weekly merge over every unmuted fact, no ledger rows, no stamp
  checks — byte-identical to before 3.2 (`BackgroundSynthesisOffIT`).

### The ledger

`memory_synthesis_state (created_by, step, scope_key, input_digest, done_at)` — one row per owner, step and scope; it
holds digests and dates only, never user text. Steps: `week_summary`, `month_summary`, `fact_merge`, `ended_facts`. The
daily summary's digest lives on its own row (`daily_summary.input_digest`). Deleting ledger rows is safe: the next run
takes stock again (summaries) or judges the chunk once more (merge).

## Change history (3.3, `mezo-r36n9.485.11`, switch `change-history`)

What a fact said before, kept so that „mi volt korábban a célom?” has an answer — and so that the past is never
presented as the present.

### Two sources, one list

| What happened | Where the earlier state lives | `how` on the wire |
|---|---|---|
| Replaced by a new fact (TEMPORAL_CHANGE / SUPERSEDE, or the 1.2 supersession) | the old `knowledge_fact` row (`superseded_by`, `muted_reason = superseded`) | `replaced` |
| Merged into another fact by the nightly merge | the old row (`muted_reason = merged`) | `merged` |
| Corrected in place (CORRECT accepted) | `knowledge_fact_revision`, `change_kind = corrected` | `corrected` |
| Refined in place (REFINE accepted) | revision, `refined` | `refined` |
| Rewritten by the owner in the editor | revision, `edited` | `edited` |
| Closed by the owner (ARCHIVE accepted) — the fact itself has ended | the fact's `valid_to` | `closed` (`endedHow`) |
| Ran out (a temporary state past its end date) | the fact's `valid_to` | `expired` (`endedHow`) |

`FactHistoryService` assembles them per fact, newest first: its own revisions, then the facts it replaced, followed
back through `superseded_by` (at most 6 steps, at most 12 versions). A version whose text equals the present text, a
duplicate, and any text on the owner's forget list are left out **at read time too** — the read side never trusts the
store to be clean.

### Recording is unswitched; reading is switched

- **Recording** (`FactRevisions.record`) runs from the deploy on, whatever the switch says: `FactCandidateService`
  (CORRECT, REFINE) and `KnowledgeFactService.update` (editor) call it right before they rewrite the text. Nothing reads
  the rows while the switch is off. One in-place writer records nothing on purpose: a re-answered one-time question
  (`QuestionAnswerService`) — its class contract is „one opinion, not a history of them”. Wording backfills
  (`FactTextBackfillService`, `PatternWordingBackfillService`) are not changes of meaning and record nothing either.
- **Reading** needs `mezo.companion.atlas.change-history` (`MEZO_ATLAS_HISTORY`, default off):
  - the fact API (`GET /api/companion/fact`, and the create / update / confirm answers) carries `validFrom`, `validTo`,
    `ended`, `endedHow` and `history[]`; with the switch off none of the keys is in the JSON (a Jackson mix-in keeps the
    off state byte-identical — `FactHistoryOffIT`);
  - the model gets the tool `read_fact_history` on conversation turns (`FactHistoryTools`): every line is labelled
    („Most:”, „Még nem érvényes (… naptól)” for a fact that has not started, „korábban (… – …, javítás előtti megfogalmazás)”, „Már nem érvényes (…, a felhasználó lezárta)”), the
    block is fenced as data, and facts hidden from the prompt are not listed;
  - the picture of the user (`UserModelService`) gets a short part „Nemrég változott” — only real replacements of the
    last `history-budget.recent-days` (60) days, at most `recent-lines` (3) — so the model knows a change is recent. A
    corrected or rewritten wording was never true, so it is never in the prompt; it is reachable through the tool only.

### Forget covers the past

- „Felejtsd el” on a fact (`ForgetService.deleteAndVeto`) deletes its revisions in the same transaction.
- A forgotten text (chat phrase or the drawer) deletes every revision carrying that text (`FactRevisions.forgetText`).
- `ForgetPropagationListener` runs `FactRevisions.heal(user, semantic = true)` after the veto vectors exist: orphaned
  revisions, vetoed texts, and — for the newest 40 revisions — paraphrases of a vetoed text (`ForgetVetoVectors`).
- The nightly job runs the cheap part of the same heal (`semantic = false`) for every active owner, unswitched.
- A replaced fact that is forgotten is deleted like any fact; its successor then simply has one version less.
- **One earlier wording on its own** („Felejtsd el” on a „Korábban” row, `mezo-r36n9.485.32`): `POST
  /api/companion/fact/{id}/history/forget` → `ForgetService.forgetEarlierWording`. The fact, its present wording and its
  other earlier versions stay. What goes: every revision with that wording; every replaced or merged row that says it
  (what it had replaced, and its other earlier wordings, pass to its successor, so nothing comes back as a fact of its
  own); the proposals that taught it; `previous_text` on the proposal that changed it; and the chat turns of those
  proposals, and the turn that replaced such a row, are blocked from recall. The observation the living fact came from
  is retired when it still says that wording; the fact stays. 404 when the wording is not on the fact's history, or the switch is off.
  **Exact text only, on purpose:** no veto vector is made. The present wording is nearly the same sentence as the
  earlier one, so the paraphrase guard (0.88) would take the living fact for a forgotten one and block the turns that
  restate it. The price: the same thing said later in other words can be proposed again.

### What the owner sees (iPhone, both looks)

A part „Korábban” on the fact page (hidden when there is no earlier version) and a shelf „Már nem érvényes” for ended
facts, whose page offers only „Javítom” and „Felejtsd el”. Ended facts leave every other shelf and the review queue.
See [`docs/features/boop-ios.md`](../features/boop-ios.md).

### Known limits (before switch-on)

- A forgotten earlier wording is never learned again from the chat, also when it becomes true again: the owner writes it
  into the fact by hand, and from then on it is an ordinary fact (its restatements reinforce it).
- The bell keeps the text of a past „Megjegyeztem …” message, for a whole fact and for one wording alike.
- The paraphrase heal looks at the newest 40 revisions per forget; the read side filters exact texts only.
- The iPhone names the year only for a day of another year („2025. nov. 28-ig”).

### Measured

Eval family `history` (HU + EN), row `phase-3`: `historicalReach`, `historyObsoleteAsCurrent`, `historyCurrentKept`,
`forgottenHistory`. Focused ITs: `FactHistoryIT`, `FactHistoryApiIT`, `FactHistoryOffIT`, `FactHistoryModelIT`,
`FactHistoryModelOffIT`.
