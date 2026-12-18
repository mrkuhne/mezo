# Atlas memória — lifecycle spec

> First version by slice 1.2 (`mezo-r36n9.485.2`, 2026-12-15); 1.3 adds forget, 2.2 the decision engine, 2.3
> auto-learning, 3.2 background synthesis. States and transitions of a personal fact; code decides every transition,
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
- **Correction** of a wrong fact („nem kettő, három gyerekem van”) via the Tudás edit rewrites the text in place; the
  old wording survives only in raw past conversation turns, which retrieval may still recall (4.2 handles
  current-versus-historical intent there).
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
| Tudás „Elfelejtem” (fact / observation) | the fact (and its source pattern) | soft delete + text veto + supersession release | — |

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
8. **Audit retention (F07)** — retrieval runs expire by cutoff over every owner, not only active ones.

Not covered (by design or later): the forget request's own envelope keeps the list of what was forgotten (the user's
receipt on the iPhone); tool results stored with a later, unforgotten reply are still replayed in history (→ 1.4);
a raw message the user restates in a later conversation stays in that conversation's own
transcript; the threshold is tuned on paid eval run 2 (end of phase 2) — the deterministic suite simulates paraphrase.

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
| CREATE / REQUEST_CONFIRMATION | a new knowledge fact | none |
| SUPERSEDE | new fact; the old one becomes historical (the 1.2 path) | „Ezt váltja: …” |
| CORRECT / REFINE | the target's text is rewritten **in place** (same id, reinforcement and history), and the candidate's labels travel with it (validity end, duration, topic, explicitness, confidence when set; the stricter sensitivity); the old text is kept on the proposal as `previous_text` | „Ezt pontosítja: …” |
| ARCHIVE | the target's `valid_to` = the day before the end was said; a fact that began on or after that day gets `valid_from` = `valid_to` (the window may never invert), so it stops being current at once; no new fact | „Ezt zárja le: …” |

A target that is gone or no longer current at acceptance falls back to CREATE. Forgetting a fact clears the
`previous_text` of every proposal that targets it, whatever the `forget-v2` switch says; with `forget-v2` on those
proposals are removed as well.

Ordering details: tombstones outrank the exact twins (a forgotten text stays silent even if a live fact shares it); the
person memory's claim (mezo-d6ivw.13) comes after the exact twins, as before 2.2. A superseded fact's text is never an
exact twin here, whatever 1.2 says: returning to an old value is a change against the live successor. A turn forgotten
while the model calls ran writes nothing and hides nothing more.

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
forgotten fact's vector (`VETO_NEAR_SIMILARITY` — real paraphrases measure 0.65–0.90, mostly under the 0.88 drop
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
