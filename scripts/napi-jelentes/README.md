# Napi állapot — daily AI + system health report

Every morning at 09:00 (Europe/Budapest) the desktop app's scheduled task `boop-napi-allapot` builds a detailed,
colourful PDF about the previous day and the past week of Boop and its AI, and files it in the owner's Notion database
**„Napi állapot”** (id in `docs/boop-handbook/_notion-state.json` → `notion.databases.napi_allapot`).
Spec: `docs/superpowers/specs/2026-12-11-napi-allapot-design.md` · bd `mezo-r36n9.385`.

| File | What it does |
|---|---|
| `collect.py` | Reads production only: SQL in `BEGIN READ ONLY` via `kubectl exec postgres-0 psql` (a guard refuses write keywords), LogsQL via the VictoriaLogs service proxy, `kubectl get`, `git tag`. Writes one JSON. Personal text passes `mask()` (every number masked except dates and times). |
| `render.py` | JSON → HTML → PDF (headless Chrome): page 1 = headline, 12 status tiles, 2 charts, traffic-light list, optional Claude summary (`--summary`); then 7 detailed sections with examples. Also writes `…-signals.json`. |
| `check_privacy.py` | Fails if any example text still carries a number (dates/times excepted). |
| `run.sh [day] [summary.md]` | collect → render → privacy check → copy the PDF to `~/Documents/Boop napi állapot/`. |
| `test_report.py` | `python3 -m unittest scripts/napi-jelentes/test_report.py` |

Run by hand: `scripts/napi-jelentes/run.sh 2026-12-10`. Needs `~/.kube/mezo-k3s.yaml` (Tailscale) and Google Chrome.

The scheduled run takes the scripts from `origin/main` (`git archive` into a temp folder), so a merge to main is
live the next morning without touching the primary checkout. Its prompt lives in
`~/.claude/scheduled-tasks/boop-napi-allapot/SKILL.md` (outside the repo).

Data sources: `llm_log_history` (cost, latency, status, payload), `memory_item`, `learned_fact`,
`fact_merge_ledger`, `memory_vector`, `memory_retrieval_run/result` (retriever trace + the memories a chat used),
`ai_draft_outcome`, `message_feedback`, `prediction`, `experiment`, `character_council_edition`,
`character_szakertok_day`, `learning_pause`, `sleep_log`, `health_sample`, `apns_device`; job heartbeats from job
log lines (there is no job-run table). Payload text older than the retention window is scrubbed and shows as
„törölve (régi)”.
