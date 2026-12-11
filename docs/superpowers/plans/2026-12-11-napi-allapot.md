# Napi állapot — plan

Spec: `docs/superpowers/specs/2026-12-11-napi-allapot-design.md` · bd `mezo-r36n9.385` · branch `feat/napi-jelentes`
(spike commits 533389518, 10de80252 become the base).

## Steps

1. **Harden the scripts.** `collect.py`: keep the read-only guard, add a unit test file
   `scripts/napi-jelentes/test_report.py` (stdlib `unittest`: `mask()` keeps dates/times and masks every other number;
   the SQL guard refuses write keywords; `signals()` on a fixture gives red when a source is broken, red when a job
   did not run, yellow on a cost jump). `render.py`: `--summary` block styled. `run.sh`: collect → render → copy to
   `~/Documents/Boop napi állapot/`, non-zero exit on failure.
2. **Notion database.** Create „Napi állapot” under the Boop home page (properties as in the spec) through a
   sonnet subagent; record its ids in `docs/boop-handbook/_notion-state.json` under `notion.databases.napi_allapot`.
3. **Scheduled task.** `boop-napi-allapot`, cron `0 9 * * *` (local = Budapest), self-contained prompt: run `run.sh`,
   silent-stop check, summary (+ Sunday chat judgement), re-render, PDF upload + Notion row, notification; read-only
   on production; never quote personal text or health values in Notion.
4. **Real run.** Trigger the task once now ("Run now"); check the Notion row, the PDF and the local copy; check that
   production got no writes (only SELECTs were run — by construction, plus the guard).
5. **Findings → bd issues** under `mezo-r36n9` (the four in the spec), each with the evidence from the report.
6. **Docs + tracker + Notion.** README in `scripts/napi-jelentes/`; runbook §Observability pointer; `_jegyek.json`
   row; `_dontesek.json` row (Mac + Notion, PDF with examples); `node scripts/lint-docs.mjs`; merge `--no-ff` to main,
   push; `boop-notion-sync` once; beads backup; close the issue.

## Kész, ha…

- [ ] `python3 -m unittest scripts/napi-jelentes/test_report.py` green.
- [ ] `run.sh` produces the PDF for yesterday with the coloured summary + 7 sections, no digits in any example text
      except dates/times (checked by script).
- [ ] The Notion database exists under the Boop home page; the real run created today's row with the PDF attached.
- [ ] The scheduled task is listed, enabled, next run tomorrow 09:00.
- [ ] Production: no write happened (only `BEGIN READ ONLY` SELECTs, LogsQL reads, `kubectl get`).
- [ ] Four finding issues filed; Notion synced (`check` exits 0); merged and pushed; `lint-docs` 0 errors.

## Amire most adsz engedélyt

- Új Notion-adatbázis („Napi állapot”) a Boop főoldal alatt, és hogy minden reggel egy új sort írjon bele.
- Ütemezett feladat ezen a Macen, minden nap 9:00-kor (a Claude-előfizetésből, új költség nincs).
- Egy próbafutás most, éles adatbázis-olvasással (írás nincs).
- Négy új hibajegy a talált gondokra (javítás nélkül).
- Összefésülés a fő ágba és a Notion-szinkron.
- A te teendőd: semmi. Annyi, hogy a Mac reggel legyen ébren és a Claude app nyitva — ha nem, a jelentés a következő
  indításkor készül el.
