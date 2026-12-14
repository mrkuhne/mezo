# Atlas memória — implementation progress (live log)

> Read first in every `/atlas-memoria` session; append at the end of every session (skill §5).
> Format per entry: date · slice · merge sha · what changed · **Eltérések a tervtől** · numbers vs baseline ·
> switches (prod state) · follow-ups (bd ids).

## Now

| | |
|---|---|
| Current phase | **1 — Megbízható alap** (no plan yet) |
| Next slice | **1.1 Mérési alap** (`mezo-r36n9.485.1`) — first slice of phase 1 → the session writes the phase-1 plan first |
| Phase plan | — (to be written: `docs/superpowers/plans/YYYY-MM-DD-atlas-phase-1.md`) |
| Waits on the owner | nothing yet; the phase-1 plan will ask for one OK |
| Switches in production | none added yet |

## Baseline (2026-12-14, before any change — counts from prod, read-only)

3 users · 45 conversations · 222 messages · 92 knowledge_fact (0 with valid_from/valid_to) · 58 learned_fact
(21 undecided) · 312 memory_item (0 superseded) · 514 memory_vector (203 gemini, 311 openai) · 277 retrieval runs
(all NEW) · 0 memory_forget_veto. Capability average 2.83 / 5 (audit C01–C23). Known live defects: lexical retriever
200 ms timeouts (mezo-r36n9.393), summaries not regenerated after forget (mezo-tdabt).
The measured eval baseline comes from slice 1.1.

## Log

### 2026-12-14 · programme set-up · (mezo-dy4ip)
- Audit (docs/memory-audit), code verification notes and the owner report done; owner decisions recorded
  (built here; auto-learning if visible + revocable; no project memory, sensitivity gate + topic tags instead;
  one fresh session per slice; one plan OK per phase).
- Created programme `mezo-r36n9.485` + 17 chained slice issues, the `atlas-memoria` skill, this log and the inputs.
- **Eltérések a ChatGPT-tervtől:** project memory dropped (0→4 target removed); targets capped at ≈3.9 average;
  phase 5 trimmed to observability + legacy retirement; quick wins (iOS deletion, quoted/English forget, lexical
  timeout) placed inside phases 1 and 4; baseline first.
- `mezo-zj22n` / `feat/atlas-memory` (another tool's, 0 commits) left untouched; superseded note added.
