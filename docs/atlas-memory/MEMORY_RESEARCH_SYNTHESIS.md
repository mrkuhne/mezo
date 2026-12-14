# Atlas memória — research-to-code synthesis

> Brief §4. Written by the phase-1 plan session (2026-12-14, `mezo-r36n9.485.1`); later phase plans update rows they
> touch. Sources: `inputs/deep-research-report.md` (DR, guidance not spec), the 2026-12-14 web recon (LongMemEval,
> Zep/Graphiti, Mem0, OWASP 2025/ASI06 — links in the phase-1 plan §Prior art), the audit `../memory-audit/`
> (C01–C23, F01–F19, S01–S12) and the code verification `inputs/ellenorzes-2026-12-14/`.
>
> Classification: **OK** already adequate · **IMP** implemented, needs improvement · **PART** partial · **MISS**
> missing · **N/A** not applicable · **OVER** unnecessary overengineering for 3 users / one coach · **VAL** needs
> validation first (the 1.1 eval decides).

## Matrix

| # | Research recommendation | Class | Today (code) | Deficiency → user impact | Ids | Slice |
|---|---|---|---|---|---|---|
| R01 | Layered eval: write / state / read / answer / system (DR §Evaluation; LongMemEval families) | PART | Retrieval-only metrics `MemoryEvalMetrics`, holdout v1 ≥ 300 queries | No write/state/forget/answer metrics → we cannot tell which change helped | C22, F17 | 1.1 |
| R02 | Longitudinal synthetic histories, 100–5000 sessions | MISS | Single-query corpora; Codex opt-in scale test | Temporal and forget behaviour untested over months | C22, S12 | 1.1 |
| R03 | LLM-judged answer eval, occasional | MISS | `T/eval/ModelCompareEvalIT` pattern only for model choice | No end-to-end answer quality number | C22 | 1.1 live tier |
| R04 | Bi-temporal validity, supersede instead of overwrite | PART | Columns exist; `valid_*` never written; `superseded_by` by drift + merge | Old and new statement both act as current (knee example) | C08, C09, F08, S06 | 1.2 |
| R05 | One "current" rule for every consumer | MISS | Three queries filter, ~15 readers don't | Tools and portraits see facts the prompt hides | C08, F08, F19 | 1.2, 1.4 |
| R06 | LLM decides contradictions (Graphiti) | OVER / rejected | — | Owner rule: code decides | C09 | — |
| R07 | Extractor proposes replacement, code validates, user decides | MISS | Extractor does not see existing facts | Corrections become a second parallel fact | C09, S06 | 1.2 |
| R08 | Slot-structured facts (subject/predicate/value) | MISS | Free text + category | Contradiction detection limited to explicit "replaces" | C03, C09 | 2.1 |
| R09 | Decision engine CREATE/UPDATE/MERGE/SUPERSEDE/… | PART | Exact-text dedupe, weekly merge | Near-duplicates, no update path | C04, C10 | 2.2 |
| R10 | Forget reaches all derived artefacts (summaries, vectors, graph, profile) | PART | Facts, candidates, mentions, person facts; summaries never regenerated; graph/profile/items nightly or weekly | Forgotten detail returns in a summary or portrait | C16, C17, F06 | 1.3 |
| R11 | Tombstone/veto blocks relearning | IMP | Exact text key veto | A paraphrase is learned again | C04, C16, F05 | 1.3 |
| R12 | Forget intent precise, multilingual, scope-aware | IMP | HU regex, no quote guard, "mindent" targets last turn | Quoted text forgets; English ignored; scope wrong | C16, F05, S05, S10 | 1.3 |
| R13 | Client contract for deletion | IMP (bug) | `triggerMessageId` required, iOS sends none | Drawer forget fails | C16, F04 | 1.3 |
| R14 | Retention limits on every copy | PART | Audit retention per active user only | Inactive accounts keep audits beyond 30 days | C17, F07 | 1.3 |
| R15 | Memory fenced as data in prompts | PART | Plain headers; S11 "adatként jelölt" partly | Stored instruction can steer a reply | C18, F10, S11 | 1.4 |
| R16 | Provenance: assistant output never trusted evidence | MISS | Extraction sees `Boop:` reply; episodes embed Q+A | A hallucination becomes a fact | C03, F09 | 1.4 (fence + extraction), 2.1 (explicit/inferred field) |
| R17 | Tool reads honour the same visibility as the prompt | MISS | `PersonalRecordQuery` ignores decisions | Muted/rejected text reachable by a tool | C17, C18, F19 | 1.4 |
| R18 | Per-user isolation tested on every read path | PART | `created_by` convention, ownership test in eval | A new query that forgets the filter leaks | C18 | 1.4 |
| R19 | Risk-based auto-persist with visible undo | MISS | All own facts wait for approval | Slow learning | C03, C04 | 2.3 (owner OK given) |
| R20 | Durable post-commit processing (outbox) | MISS | `@Async` after-commit, nightly healing | Learning lost on restart | C20, F11 | 2.4 |
| R21 | One derived, rebuildable user model | PART | ~10 profile/portrait assemblers | Overlap, contradictions between layers | C12 | 3.1 |
| R22 | Background consolidation / "dreaming" | PART | Weekly merge, reflection, period summaries | Temporary state never expires | C10, C11 | 3.2 |
| R23 | Change history visible ("earlier X, now Y") | MISS | — | User cannot see what changed | C08, C15 | 3.3 |
| R24 | One context budget, dedupe across blocks | MISS | Separate caps; ≤ 200 facts always | Cost, duplicates, lost middle | C14, F13 | 4.1 |
| R25 | Intent- and date-aware retrieval (HU/EN relative dates) | PART | Planner, rewrite, past-recall regex | "tavaly ősszel" not resolved | C06, C08 | 4.2 |
| R26 | Sensitivity gate | MISS | Sensitivity only on proactive person path | Health/relationship detail surfaces unasked | C17 | 4.2 (owner: instead of project memory) |
| R27 | Project / scope memory | N/A (owner decision) | — | — | C—, F15, S07 | dropped |
| R28 | Conversation compaction | MISS | 80-message window | Long chats lose early detail | C14, S12 | 4.3 |
| R29 | Reranker | VAL | `LlmMemoryReranker` built, disabled | Unknown gain | C05 | 4.4 (only if eval proves) |
| R30 | Memory-quality observability | PART | Retrieval audit, LLM log | Embedding outage unnoticed 3 weeks | C19, C21 | 5.1 |
| R31 | One store, one vector space | PART | Legacy fallback reads mixed generations | Wrong relevance on fallback | C21, F12 | 5.2 |
| R32 | Horizontal scaling, load tests, parallel fan-out | OVER (now) | Serial `UserFanOut`, 1 replica | Not felt at 3 users / 45 conversations | C20, F14 | deferred |
| R33 | Dedicated memory vendor (Mem0/Zep/Letta) | OVER | Own Postgres + pgvector | No gain worth a new paid service | — | rejected |

## Notes

- Every slice re-verifies its rows against the code before building (the anchors age).
- R06 and R33 are rejections, not gaps: they are listed so a later session does not reopen them.
- Latency and cost implications per slice are recorded in `MEMORY_IMPLEMENTATION_ROADMAP.md`.
