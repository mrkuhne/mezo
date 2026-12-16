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
