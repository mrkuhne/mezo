# Atlas memória — programme docs

Programme bd **mezo-r36n9.485** (17 child slices `.485.1`–`.485.17`), driver skill
[`.claude/skills/atlas-memoria`](../../.claude/skills/atlas-memoria/SKILL.md). Started 2026-12-14.
Goal: Boop's memory becomes a trustworthy, time-aware, continuously evolving model of the user, measured against a
reproducible baseline. Owner-facing report:
[`fejlesztesi-jelentes.html`](../superpowers/research/atlas-memoria/fejlesztesi-jelentes.html).

**Start every session with [`MEMORY_IMPLEMENTATION_PROGRESS.md`](MEMORY_IMPLEMENTATION_PROGRESS.md).**

## Owner decisions (2026-12-14) — `docs/boop-handbook/_dontesek.json`

- `d-2026-12-14-memoria-itt-epul` — built here by Claude sessions, one builder.
- `d-2026-12-14-automatikus-tanulas` — explicit, non-sensitive, confident facts may auto-save if visible and revocable.
- `d-2026-12-14-nincs-projekt-memoria` — no separate project spaces; sensitivity gate (4.2) + topic tags (2.1) instead.
- Flow: one fresh session per slice via the skill; one owner plan-OK per phase; dark launch, switch-on with OK.

## Inputs (frozen, 2026-12-14)

| File | What |
|---|---|
| [`inputs/atlas-feladat.md`](inputs/atlas-feladat.md) | The owner's master brief (ATLAS prompt), verbatim |
| [`inputs/deep-research-report.md`](inputs/deep-research-report.md) | Deep Research report — guidance, not a spec |
| [`inputs/ellenorzes-2026-12-14/`](inputs/ellenorzes-2026-12-14/) | Code verification notes A–F (chat/prompts, write, retrieval, data model, lifecycle/privacy, user model/UX/tests) |
| [`../memory-audit/`](../memory-audit/) | The 2026-12-14 audit: C01–C23, F01–F19, S01–S12 |

## Doc map — the 10 ATLAS deliverables and who writes them

| Doc | First written by | Then kept current by |
|---|---|---|
| `MEMORY_IMPLEMENTATION_PROGRESS.md` | programme set-up (exists) | **every session** |
| `MEMORY_RESEARCH_SYNTHESIS.md` | phase-1 plan session | phase plans |
| `MEMORY_TARGET_ARCHITECTURE.md` | phase-1 plan session | phase plans |
| `MEMORY_IMPLEMENTATION_ROADMAP.md` | phase-1 plan session | every phase plan |
| `MEMORY_EVALUATION_BASELINE.md` | 1.1 | every slice (numbers) |
| `MEMORY_DATA_MODEL.md` | 1.2 | 2.1, 2.2, 2.4, 3.1, 3.2, 5.2 |
| `MEMORY_LIFECYCLE_SPEC.md` | 1.2 / 1.3 | 2.2, 2.3, 3.2 |
| `MEMORY_SECURITY_AND_PRIVACY.md` | 1.3 / 1.4 | 2.3, 4.2 |
| `MEMORY_CONTEXT_ENGINEERING.md` | 4.1 (1.4 adds the fence) | 4.2–4.4 |
| `MEMORY_MIGRATION_AND_ROLLOUT.md` | 1.2 (first migration + switch) | every slice adding a switch or migration |

Code-facing truth still lives in `docs/features/*.md` (companion, admin-memory-explorer, boop-ios); these docs
describe the programme's architecture and decisions, and link there rather than repeat.
