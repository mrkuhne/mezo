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
