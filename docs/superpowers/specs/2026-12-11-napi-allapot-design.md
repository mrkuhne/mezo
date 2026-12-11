# Napi állapot — daily AI + system health report (design)

bd: `mezo-r36n9.385` · owner decisions 2026-12-11: "Mac + Notion mehet", "pdf-et kérek… példák kellenek mindenhova…
részletes kimutatás legyen db-ből", "tegyünk az elejére egy szép színes részletes összesítőt", "Jó, jöhet a terv".

## Intent

Every morning at 09:00 Budapest the owner gets one detailed, colourful PDF about the previous day and the past week
of Boop and its AI, built only from production reads, so he can see without asking that the app and its AI work,
what they cost, and what went wrong — with concrete examples, not only counts.

## Goals / non-goals / anti-goals

- **Goals:** cost per feature and model; latency; success/failure; quality signals (draft outcomes, prediction hit
  rate, experiments, feedback); memory stored / replaced / hidden / near-duplicates / stale; dropped candidates (log);
  chat context relevance (the 3 memories used per chat question, retriever health, weekly Claude judgement);
  scheduled-job heartbeat; server errors (noise separated); learning pause; server version drift; data coverage
  (sleep days for Szakértők); privacy scan of the logs; trend vs 7-day average with traffic lights.
- **Non-goals:** fixing what the report finds (each finding becomes its own bd issue); iOS crash data (nothing
  collects it); a screen in the app; real-time alerting.
- **Anti-goals:** any production write; health values in the PDF or Notion (every number in example text is masked,
  dates and times excepted); new spending; a report that silently stops (a missing day must be visible).

## Approaches (picked: A)

| | What | Trade-off |
|---|---|---|
| **A — Mac scheduled task + Notion** (picked) | The desktop app's scheduled task starts a Claude run at 09:00; two Python scripts collect (read-only) and render the PDF; Claude writes a 3–5 sentence Hungarian summary on top and files the day in Notion | No new cost (subscription); runs only when the Mac is awake and the app open — a late run catches up at the next launch |
| B — server job + app screen | The backend builds the report, push + an app page | Always runs, but a new screen, deploy, and LLM cost for the judgement |
| C — cloud routine | Claude in the cloud | Cannot reach the production DB (Tailscale + kubectl only from this Mac) |

## Design

- **`scripts/napi-jelentes/collect.py`** (stdlib Python): read-only SQL through `kubectl exec postgres-0 psql` inside
  `BEGIN READ ONLY` with `json_agg`, plus a guard that refuses write keywords; LogsQL through the VictoriaLogs
  service proxy (`kubectl get --raw …/vlsingle-vm:9428/proxy/select/logsql/query`); `kubectl get` for pods, jobs,
  image tag; `git tag` for the latest release. One broken source never kills the report (its section says so and the
  headline turns red). Personal text goes through `mask()`.
- **`scripts/napi-jelentes/render.py`**: JSON → HTML → PDF with headless Chrome. Page 1: headline band, 12 coloured
  tiles (status colour + label, delta vs 7-day average, 8-day mini columns), two charts (cost by feature; retriever
  ok/failed), the traffic-light list, Claude's summary. Then 7 detailed sections with examples (as in the approved
  demo PDF of 2026-12-10). Also writes `…-signals.json`.
- **`scripts/napi-jelentes/run.sh`**: collect → render → copy to `~/Documents/Boop napi állapot/` → prints paths.
- **Scheduled task `boop-napi-allapot`** (desktop app, cron `0 9 * * *` local time, default model): runs `run.sh`,
  reads the signals + data, writes the summary (on Sundays also judges up to 5 chat questions: did the 3 used memories
  fit the question — result as "5-ből N illett", never the text), re-renders with `--summary`, uploads the PDF to
  Notion and creates the day's row, then a desktop notification (and phone push when Remote Control is on).
- **Notion:** a database **„Napi állapot”** under the Boop home page: Nap (title, date), Állapot (rendben /
  figyelendő / beavatkozás kell), Költség ($), AI-hívás, Elbukott, Fő tanulság (text), PDF (file). Page body: the
  summary + the traffic-light list. Created once in this work; its id goes to `_notion-state.json`. The daily rows
  are written by the scheduled run (not by `boop-notion-sync`, which keeps owning the other databases).
- **Silent-stop guard:** each run first checks whether yesterday's Notion row exists; a missing day is named in the
  summary ("tegnap nem készült jelentés").

## Left to the builder

Exact tile thresholds, colours (status palette: good `#0aac23`, warning `#fbb315`, serious `#f18a59`, critical
`#dc3c3d`), feature name translations, the noise list (`RESOURCE_NOT_FOUND`, `TRAIN_YEAR_PLAN_NONE`).

## Findings from the demo (separate bd issues, not fixed here)

1. Lexical memory retriever times out in every run (33/33, 7 days); dense failed 3/33.
2. The app polls `api/auth/learning-pause` ~90×/day and gets a 404 each time (log noise + traffic).
3. "Not found" answers are logged as ERROR (~175/day) and hide real errors.
4. The phone never reports its app version (`apns_device` empty).
