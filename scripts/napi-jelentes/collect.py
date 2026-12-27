#!/usr/bin/env python3
"""Napi állapot — collect the daily AI + system health data from PRODUCTION (read-only).

Reads only: SELECTs through `kubectl exec postgres-0 psql`, LogsQL through the VictoriaLogs service proxy,
and `kubectl get`. Never writes anything to production. Output: one JSON file consumed by render.py.

Usage: python3 scripts/napi-jelentes/collect.py [--day YYYY-MM-DD] --out /path/data.json
  --day defaults to yesterday in Europe/Budapest.
"""
import argparse
import datetime as dt
import json
import os
import re
import subprocess
import sys
import urllib.parse
from zoneinfo import ZoneInfo

TZ = ZoneInfo("Europe/Budapest")
OWNER = "6b3e5efd-d3d5-458a-95b7-a98b1ca16401"
ENV = dict(os.environ, KUBECONFIG=os.path.expanduser("~/.kube/mezo-k3s.yaml"))
REPO = os.environ.get("NAPI_REPO") or os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

# ---------------------------------------------------------------- helpers

def sh(args, timeout=120):
    r = subprocess.run(args, env=ENV, capture_output=True, text=True, timeout=timeout)
    if r.returncode != 0:
        raise RuntimeError(f"{args[0]} failed: {r.stderr.strip()[:300]}")
    return r.stdout


def sql(query):
    """Run a read-only SELECT and return a list of dicts."""
    if re.search(r"\b(insert|update|delete|drop|alter|truncate|create|grant)\b", query, re.I):
        raise ValueError("collect.py is read-only")
    wrapped = f"BEGIN READ ONLY; SELECT coalesce(json_agg(t), '[]') FROM ({query}) t; COMMIT;"
    out = sh(["kubectl", "exec", "-n", "mezo", "postgres-0", "--", "psql", "-U", "mezo", "-d", "mezo",
              "-At", "-v", "ON_ERROR_STOP=1", "-c", wrapped])
    lines = [l for l in out.splitlines() if l.strip() not in ("BEGIN", "COMMIT")]
    return json.loads("\n".join(lines))


def logsql(query):
    q = urllib.parse.quote(query)
    out = sh(["kubectl", "get", "--raw",
              f"/api/v1/namespaces/monitoring/services/vlsingle-vm:9428/proxy/select/logsql/query?query={q}"])
    return [json.loads(l) for l in out.splitlines() if l.strip()]


UUID = re.compile(r"\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b")
# Dates and clock times stay readable; every other number in personal text is masked, because a bare number next to
# "kcal", "súly", "alvás" or a 1-10 rating is a health value (never in the report, CLAUDE.md §Privacy).
KEEP = re.compile(r"\b\d{4}-\d{2}-\d{2}\b|\b\d{1,2}:\d{2}\b")
NUMBER = re.compile(r"\d+(?:[.,]\d+)?")


def mask(text, n=160):
    """Personal text for the report: numbers masked (dates/times kept), ids removed, shortened."""
    if not text:
        return ""
    t = UUID.sub("‹id›", " ".join(str(text).split()))
    parts, last = [], 0
    for m in KEEP.finditer(t):
        parts.append(NUMBER.sub("…", t[last:m.start()]))
        parts.append(m.group(0))
        last = m.end()
    parts.append(NUMBER.sub("…", t[last:]))
    t = "".join(parts)
    if len(t) <= n:
        return t
    # Never cut a kept date or time in half: the leftover digits would read as an unmasked number.
    cut = next((m.start() for m in KEEP.finditer(t) if m.start() < n - 1 < m.end()), n - 1)
    return t[:cut].rstrip() + "…"


def safe(name, fn):
    try:
        return fn()
    except Exception as e:  # one broken source never kills the report
        print(f"[warn] {name}: {e}", file=sys.stderr)
        return {"_error": str(e)[:300]}


# ---------------------------------------------------------------- sections

def llm_section(D):
    bud = "(created_at at time zone 'Europe/Budapest')::date"
    days = sql(f"""
      SELECT {bud} AS day, count(*) AS calls, count(*) FILTER (WHERE status='ERROR') AS errors,
             round(coalesce(sum(cost_usd),0),4) AS usd,
             percentile_disc(0.5) WITHIN GROUP (ORDER BY latency_ms) AS p50,
             percentile_disc(0.95) WITHIN GROUP (ORDER BY latency_ms) AS p95
      FROM llm_log_history WHERE {bud} BETWEEN date '{D}' - 7 AND date '{D}' GROUP BY 1 ORDER BY 1""")
    by_feature = sql(f"""
      SELECT feature, coalesce(served_model, requested_model) AS model,
             count(*) FILTER (WHERE {bud} = date '{D}') AS calls_d,
             count(*) FILTER (WHERE {bud} = date '{D}' AND status='ERROR') AS errors_d,
             round(coalesce(sum(cost_usd) FILTER (WHERE {bud} = date '{D}'),0),4) AS usd_d,
             round(coalesce(sum(cost_usd) FILTER (WHERE {bud} < date '{D}'),0)/7.0,4) AS usd_avg7,
             round(count(*) FILTER (WHERE {bud} < date '{D}')/7.0,1) AS calls_avg7,
             percentile_disc(0.5) WITHIN GROUP (ORDER BY latency_ms) FILTER (WHERE {bud} = date '{D}') AS p50_d,
             percentile_disc(0.95) WITHIN GROUP (ORDER BY latency_ms) FILTER (WHERE {bud} = date '{D}') AS p95_d,
             sum(prompt_tokens) FILTER (WHERE {bud} = date '{D}') AS in_tok_d,
             sum(candidates_tokens) FILTER (WHERE {bud} = date '{D}') AS out_tok_d
      FROM llm_log_history WHERE {bud} BETWEEN date '{D}' - 7 AND date '{D}'
      GROUP BY 1,2 ORDER BY usd_d DESC NULLS LAST, calls_d DESC""")
    common = f"""to_char(created_at at time zone 'Europe/Budapest','MM-DD HH24:MI') AS at, feature, operation,
             coalesce(served_model, requested_model) AS model, status, latency_ms, prompt_tokens, candidates_tokens,
             cost_usd, error_code, finish_reason, left(user_message, 400) AS ask, left(response_text, 400) AS answer,
             payload_scrubbed_at IS NOT NULL AS scrubbed"""
    priciest = sql(f"SELECT {common} FROM llm_log_history WHERE {bud} = date '{D}' AND cost_usd IS NOT NULL "
                   "ORDER BY cost_usd DESC LIMIT 8")
    slowest = sql(f"SELECT {common} FROM llm_log_history WHERE {bud} = date '{D}' ORDER BY latency_ms DESC LIMIT 8")
    errors = sql(f"""SELECT {common}, error_class FROM llm_log_history
                     WHERE {bud} BETWEEN date '{D}' - 6 AND date '{D}' AND status <> 'SUCCESS'
                     ORDER BY created_at DESC LIMIT 40""")
    empty = sql(f"""SELECT {common} FROM llm_log_history
                    WHERE {bud} BETWEEN date '{D}' - 6 AND date '{D}' AND status='SUCCESS'
                      AND call_kind NOT LIKE 'EMBED%%' AND call_kind <> 'TRANSCRIBE'
                      AND (coalesce(candidates_tokens,0) = 0
                           OR (payload_scrubbed_at IS NULL AND coalesce(btrim(response_text),'') = '')
                           OR finish_reason IN ('LENGTH','MAX_TOKENS','length','SAFETY','CONTENT_FILTER'))
                    ORDER BY created_at DESC LIMIT 20""")
    unpriced = sql(f"""SELECT coalesce(served_model, requested_model) AS model, count(*) AS n FROM llm_log_history
                       WHERE {bud} = date '{D}' AND status='SUCCESS' AND cost_usd IS NULL GROUP BY 1""")
    for rows in (priciest, slowest, errors, empty):
        for r in rows:
            r["ask"], r["answer"] = mask(r.pop("ask"), 140), mask(r.pop("answer"), 140)
    return dict(days=days, by_feature=by_feature, priciest=priciest, slowest=slowest, errors=errors,
                empty=empty, unpriced=unpriced)


def memory_section(D):
    bud = "(created_at at time zone 'Europe/Budapest')::date"
    totals = sql(f"""SELECT state, count(*) AS n FROM memory_item WHERE created_by='{OWNER}' AND NOT is_deleted
                     GROUP BY 1 ORDER BY 1""")
    new = sql(f"""SELECT to_char(created_at at time zone 'Europe/Budapest','MM-DD HH24:MI') AS at, source_kind,
                         coalesce(title, '') AS title, left(content, 300) AS content, salience
                  FROM memory_item WHERE created_by='{OWNER}' AND NOT is_deleted
                    AND {bud} BETWEEN date '{D}' - 6 AND date '{D}' ORDER BY created_at DESC LIMIT 30""")
    retired = sql(f"""SELECT to_char(m.updated_at at time zone 'Europe/Budapest','MM-DD HH24:MI') AS at, m.state,
                             m.source_kind, left(m.content, 200) AS content, left(s.content, 200) AS replaced_by
                      FROM memory_item m LEFT JOIN memory_item s ON s.id = m.superseded_by
                      WHERE m.created_by='{OWNER}' AND m.state <> 'active'
                        AND (m.updated_at at time zone 'Europe/Budapest')::date BETWEEN date '{D}' - 30 AND date '{D}'
                      ORDER BY m.updated_at DESC LIMIT 10""")
    facts = sql(f"""SELECT to_char(created_at at time zone 'Europe/Budapest','MM-DD HH24:MI') AS at, source, category,
                           coalesce(user_decision, 'függőben') AS decision, left(candidate_text, 300) AS text
                    FROM learned_fact WHERE created_by='{OWNER}' AND NOT is_deleted
                      AND {bud} BETWEEN date '{D}' - 6 AND date '{D}' ORDER BY created_at DESC LIMIT 20""")
    merges = sql(f"""SELECT to_char(created_at at time zone 'Europe/Budapest','MM-DD HH24:MI') AS at, kind,
                            left(member_key, 200) AS member_key
                     FROM fact_merge_ledger WHERE created_by='{OWNER}' AND NOT is_deleted
                       AND {bud} BETWEEN date '{D}' - 6 AND date '{D}' ORDER BY created_at DESC LIMIT 10""")
    vectors = sql(f"""SELECT status, coalesce(failure_code,'') AS failure_code, count(*) AS n FROM memory_vector
                      WHERE created_by='{OWNER}' AND NOT is_deleted GROUP BY 1,2 ORDER BY 3 DESC""")
    dupes = sql(f"""SELECT left(a.content, 160) AS a, left(b.content, 160) AS b,
                           round(similarity(a.search_text, b.search_text)::numeric, 2) AS sim,
                           a.occurred_on AS a_day, b.occurred_on AS b_day
                    FROM memory_item a JOIN memory_item b
                      ON a.created_by = b.created_by AND a.id < b.id AND a.source_kind = b.source_kind
                     AND a.search_text % b.search_text
                    WHERE a.created_by='{OWNER}' AND a.state='active' AND b.state='active'
                      AND NOT a.is_deleted AND NOT b.is_deleted
                      AND similarity(a.search_text, b.search_text) >= 0.75
                    ORDER BY sim DESC LIMIT 8""")
    stale = sql(f"""SELECT count(*) AS n FROM memory_item m WHERE m.created_by='{OWNER}' AND m.state='active'
                      AND NOT m.is_deleted AND m.created_at < now() - interval '60 days'
                      AND NOT EXISTS (SELECT 1 FROM memory_retrieval_result r
                                      WHERE r.memory_item_id = m.id AND r.selected)""")
    for rows, keys in ((new, ("title", "content")), (retired, ("content", "replaced_by")), (facts, ("text",)),
                       (dupes, ("a", "b")), (merges, ("member_key",))):
        for r in rows:
            for k in keys:
                r[k] = mask(r[k], 160)
    return dict(totals=totals, new=new, retired=retired, facts=facts, merges=merges, vectors=vectors,
                dupes=dupes, stale_unused=stale[0]["n"] if stale else None)


def health_section(D):
    """Atlas 5.1 (mezo-r36n9.485.16): the server's own hourly memory health checks. Keys and numbers only: the
    table holds no text. An empty day is itself a finding (the check did not run)."""
    rows = sql("""SELECT to_char(checked_at at time zone 'Europe/Budapest','MM-DD HH24:MI') AS at, status,
                         canary_ok, canary_ms, fallbacks, signals,
                         round((extract(epoch from now() - checked_at) / 3600.0)::numeric, 1) AS age_h
                  FROM memory_health_check WHERE checked_at > now() - interval '26 hours'
                  ORDER BY checked_at DESC""")
    return dict(checks=len(rows), latest=rows[0] if rows else None,
                red=sum(1 for r in rows if r["status"] == "red"),
                yellow=sum(1 for r in rows if r["status"] == "yellow"),
                canary_failed=sum(1 for r in rows if not r["canary_ok"]),
                fallbacks=sum(int(r["fallbacks"] or 0) for r in rows))


def retrieval_section(D):
    bud = "(r.created_at at time zone 'Europe/Budapest')::date"
    by_policy = sql(f"""
      SELECT r.consumer_policy AS policy, count(*) AS runs,
             count(*) FILTER (WHERE r.error_code IS NOT NULL) AS partial,
             round(avg(r.duration_ms)) AS avg_ms,
             round(avg((SELECT count(*) FROM memory_retrieval_result x WHERE x.run_id=r.id AND x.selected)),1) AS avg_selected,
             count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM memory_retrieval_result x
                                                WHERE x.run_id=r.id AND x.selected)) AS no_hit
      FROM memory_retrieval_run r WHERE r.created_by='{OWNER}' AND {bud} BETWEEN date '{D}' - 6 AND date '{D}'
      GROUP BY 1 ORDER BY 2 DESC""")
    retrievers = sql(f"""
      SELECT k AS retriever, count(*) AS runs,
             count(*) FILTER (WHERE v ? 'error') AS failed,
             count(*) FILTER (WHERE (v->>'skipped')::boolean) AS skipped,
             max(v->>'error') AS example_error,
             round(avg((v->>'candidateCount')::int) FILTER (WHERE NOT v ? 'error'),1) AS avg_candidates
      FROM memory_retrieval_run r, jsonb_each(r.retriever_trace) AS e(k, v)
      WHERE r.created_by='{OWNER}' AND {bud} BETWEEN date '{D}' - 6 AND date '{D}' AND jsonb_typeof(v)='object'
      GROUP BY 1 ORDER BY 1""".replace("v ? 'error'", "jsonb_exists(v,'error')"))
    chats = sql(f"""
      SELECT r.id, to_char(r.created_at at time zone 'Europe/Budapest','MM-DD HH24:MI') AS at,
             left(r.raw_query, 300) AS query, left(r.rewritten_query, 300) AS rewritten, r.error_code,
             r.duration_ms, r.retriever_trace AS trace
      FROM memory_retrieval_run r WHERE r.created_by='{OWNER}' AND r.consumer_policy='CHAT_AMBIENT'
        AND {bud} BETWEEN date '{D}' - 6 AND date '{D}' ORDER BY r.created_at DESC LIMIT 8""")
    for c in chats:
        top = sql(f"""SELECT rank, candidate_kind, left(content_snapshot, 300) AS snippet,
                             round((score_breakdown->>'finalScore')::numeric, 3) AS score,
                             score_breakdown->'retrieverRanks' AS via
                      FROM memory_retrieval_result WHERE run_id='{c.pop('id')}' AND selected
                      ORDER BY rank LIMIT 3""")
        for t in top:
            t["snippet"] = mask(t["snippet"], 150)
        c["top"] = top
        c["query"], c["rewritten"] = mask(c["query"], 150), mask(c["rewritten"], 150)
        c["failed_retrievers"] = [k for k, v in (c.pop("trace") or {}).items()
                                  if isinstance(v, dict) and "error" in v]
    return dict(by_policy=by_policy, retrievers=retrievers, chats=chats)


def quality_section(D):
    bud = "(created_at at time zone 'Europe/Budapest')::date"
    drafts = sql(f"""SELECT feature, outcome, count(*) AS n FROM ai_draft_outcome WHERE created_by='{OWNER}'
                     AND NOT is_deleted AND {bud} BETWEEN date '{D}' - 6 AND date '{D}' GROUP BY 1,2 ORDER BY 1,2""")
    feedback = sql(f"""SELECT to_char(created_at at time zone 'Europe/Budapest','MM-DD HH24:MI') AS at,
                              artifact_kind, verdict, left(coalesce(reason,''), 200) AS reason
                       FROM message_feedback WHERE created_by='{OWNER}' AND NOT is_deleted
                         AND {bud} BETWEEN date '{D}' - 29 AND date '{D}' ORDER BY created_at DESC LIMIT 10""")
    predictions = sql(f"""SELECT coalesce(expert_key,'Boop') AS who, status, left(title, 200) AS title, confidence,
                                 valid_from, valid_to
                          FROM prediction WHERE created_by='{OWNER}' AND NOT is_deleted
                            AND (valid_to >= date '{D}' - 14 OR status='pending') ORDER BY valid_to DESC LIMIT 12""")
    hit = sql(f"""SELECT coalesce(expert_key,'Boop') AS who, count(*) FILTER (WHERE status='validated') AS hit,
                         count(*) FILTER (WHERE status='missed') AS miss, count(*) FILTER (WHERE status='expired') AS expired
                  FROM prediction WHERE created_by='{OWNER}' AND NOT is_deleted GROUP BY 1 ORDER BY 1""")
    experiments = sql(f"""SELECT source, coalesce(expert_key,'') AS expert, status, coalesce(verdict,'') AS verdict,
                                 left(title, 200) AS title, start_date, total_days
                          FROM experiment WHERE created_by='{OWNER}' AND NOT is_deleted
                          ORDER BY created_at DESC LIMIT 10""")
    for r in feedback:
        r["reason"] = mask(r["reason"], 140)
    for rows in (predictions, experiments):
        for r in rows:
            r["title"] = mask(r["title"], 140)
    return dict(drafts=drafts, feedback=feedback, predictions=predictions, hit=hit, experiments=experiments)


# Scheduled jobs: (name in Hungarian, time, evidence). Evidence = a log line from the job class in the window, or
# an output row. "daily" jobs must show evidence for the report day / this morning.
JOBS = [
    ("Napi összefoglaló", "02:20", "log", "DailySummaryJob"),
    ("Napi értékelés előkészítése", "02:40", "log", "DayReviewWarmupJob"),
    ("Szakértők megfigyelése (éjjeli)", "02:50", "log", "CharacterObservationJob"),
    ("Mintakeresés", "02:40", "log", "PatternDetectionJob"),
    ("Visszajelzésből tanulás", "03:10", "log", "FeedbackLearningJob"),
    ("Tudásgráf-karbantartás", "03:20", "log", "GraphMaintenanceJob"),
    ("Kapacitás-eredmények", "03:30", "log", "OutcomeJob"),
    ("Reflexió", "03:40", "log", "ReflectionJob"),
    ("AI-napló takarítás", "03:40", "log", "LlmLogRetentionJob"),
    ("Emlékezet-napló takarítás", "03:50", "log", "MemoryRetrievalRetentionJob"),
    ("Emlékek újra-beágyazása", "04:10", "log", "MemoryReembeddingJob"),
    ("Szakértők reggeli köre", "05:40", "sql", "szakertok"),
    ("Reggeli Boop-üzenet", "05:45", "sql", "proactive_morning"),
    ("Jóslatok ellenőrzése", "06:15", "log", "PredictionJob"),
    ("Szakértői testület (esti kiadás)", "21:00", "sql", "council"),
    ("Adatbázis-mentés", "éjjel", "k8s", "postgres-backup"),
]


def jobs_section(D):
    today = (dt.date.fromisoformat(D) + dt.timedelta(days=1)).isoformat()
    logs = {r["log.logger"].rsplit(".", 1)[-1]: r for r in logsql(
        f'{win(D, today, "09:00:00")} kubernetes.container_name:backend | unpack_json '
        '| filter log.logger:~"Job$" | stats by (log.logger) count() c, max(_time) last')}
    out = []
    for name, when, kind, key in JOBS:
        row = dict(name=name, when=when, ok=False, evidence="nincs nyoma")
        if kind == "log" and key in logs:
            row.update(ok=True, evidence=f"naplóbejegyzés {to_local(logs[key]['last'])} ({logs[key]['c']} sor)")
        elif kind == "sql" and key == "szakertok":
            r = sql(f"""SELECT to_char(max(created_at) at time zone 'Europe/Budapest','MM-DD HH24:MI') AS last,
                               count(*) AS n FROM llm_log_history
                        WHERE feature='character' AND operation LIKE 'szakertok%%'
                          AND created_at >= (date '{today}')::timestamp at time zone 'Europe/Budapest'""")[0]
            d = sql(f"SELECT max(day) AS day FROM character_szakertok_day WHERE created_by='{OWNER}'")[0]
            exp = sql(f"""SELECT count(*) AS n FROM experiment WHERE source='council'
                          AND created_at >= (date '{today}')::timestamp at time zone 'Europe/Budapest'""")[0]
            if r["n"] or (d["day"] and d["day"] >= today):
                row.update(ok=True, evidence=f"ma {r['n']} AI-hívás (utolsó {r['last']}), új ajánlat: {exp['n']}")
            else:
                row.update(ok=None, evidence="ma nem hívott AI-t és nem írt sort — lehet, hogy nem volt teendője "
                                             "(a futásnak nincs saját naplója)")
        elif kind == "sql" and key == "proactive_morning":
            r = sql(f"""SELECT to_char(max(created_at) at time zone 'Europe/Budapest','MM-DD HH24:MI') AS last,
                               count(*) AS n FROM llm_log_history WHERE feature IN ('proactive_feed','boop_brief')
                        AND created_at >= (date '{today}')::timestamp at time zone 'Europe/Budapest'""")[0]
            if r["n"]:
                row.update(ok=True, evidence=f"ma reggel {r['n']} AI-hívás, utolsó {r['last']}")
        elif kind == "sql" and key == "council":
            r = sql(f"""SELECT status, to_char(completed_at at time zone 'Europe/Budapest','MM-DD HH24:MI') AS done,
                               attempts FROM character_council_edition WHERE created_by='{OWNER}' AND day = date '{D}'
                        ORDER BY completed_at DESC NULLS LAST LIMIT 1""")
            if r:
                row.update(ok=r[0]["status"] == "COMPLETED",
                           evidence=f"{r[0]['status']} {r[0]['done'] or ''} ({r[0]['attempts']}. próbálkozás)")
        elif kind == "k8s":
            j = json.loads(sh(["kubectl", "get", "jobs", "-n", "mezo", "-o", "json"]))
            done = sorted([x["status"].get("completionTime", "") for x in j["items"]
                           if x["metadata"]["name"].startswith(key) and x["status"].get("succeeded")])
            if done:
                last = dt.datetime.fromisoformat(done[-1].replace("Z", "+00:00"))
                age = (dt.datetime.now(dt.timezone.utc) - last).total_seconds() / 3600
                row.update(ok=age < 30, evidence=f"utolsó sikeres mentés {to_local(done[-1])} ({age:.0f} órája)")
        out.append(row)
    return out


def win(D, end_day=None, end_time="00:00:00"):
    """LogsQL time window from D 00:00 local to end_day end_time local (offsets follow summer time)."""
    start = dt.datetime.fromisoformat(D).replace(tzinfo=TZ)
    end_d = end_day or (dt.date.fromisoformat(D) + dt.timedelta(days=1)).isoformat()
    end = dt.datetime.fromisoformat(f"{end_d}T{end_time}").replace(tzinfo=TZ)
    return f"_time:[{start.isoformat()}, {end.isoformat()}]"


def to_local(iso):
    t = dt.datetime.fromisoformat(re.sub(r"(\.\d{6})\d*", r"\1", iso).replace("Z", "+00:00"))
    return t.astimezone(TZ).strftime("%m-%d %H:%M")


def logs_section(D):
    today = (dt.date.fromisoformat(D) + dt.timedelta(days=1)).isoformat()
    w = f"{win(D)} kubernetes.container_name:backend | unpack_json"
    groups = logsql(f"{w} | filter log.level:ERROR OR log.level:WARN "
                    "| stats by (log.level, log.logger, error.type, error.message) count() c, max(_msg) example "
                    "| sort by (c desc) | limit 25")
    dropped = logsql(f'{w} | filter _msg:~"(?i)(dropp|discard|reject|skipped)" '
                     "| stats by (log.logger) count() c, max(_msg) example | sort by (c desc) | limit 15")
    for g in groups + dropped:
        g["example"] = mask(g.get("example", ""), 180)
        g["logger"] = g.pop("log.logger", "").rsplit(".", 1)[-1]
    restarts = json.loads(sh(["kubectl", "get", "pods", "-n", "mezo", "-o", "json"]))
    pods = [dict(name=p["metadata"]["name"].rsplit("-", 2)[0],
                 restarts=sum(c.get("restartCount", 0) for c in p["status"].get("containerStatuses", [])),
                 phase=p["status"].get("phase"), started=to_local(p["status"].get("startTime", "")))
            for p in restarts["items"] if p["status"].get("phase") == "Running"]
    return dict(groups=groups, dropped=dropped, pods=pods)


PRIVACY = r"(?i)(\d+[.,]?\d*\s?(kg|bpm|kcal)\b|testsúly|pulzus\s*\d|vérnyomás)"


def other_section(D):
    pause = sql(f"""SELECT to_char(started_at at time zone 'Europe/Budapest','MM-DD HH24:MI') AS started,
                           to_char(planned_end_at at time zone 'Europe/Budapest','MM-DD HH24:MI') AS planned_end
                    FROM learning_pause WHERE created_by='{OWNER}' AND ended_at IS NULL
                      AND now() < coalesce(planned_end_at, 'infinity')""")
    image = sh(["kubectl", "get", "deploy", "backend", "-n", "mezo", "-o",
                "jsonpath={.spec.template.spec.containers[0].image}"]).strip()
    running = image.rsplit(":", 1)[-1]
    subprocess.run(["git", "-C", REPO, "fetch", "-q", "--tags", "origin"], capture_output=True)
    latest = subprocess.run(["git", "-C", REPO, "tag", "--list", "v*", "--sort=-v:refname"],
                            capture_output=True, text=True).stdout.split()[:1]
    devices = sql("SELECT app_version, environment, to_char(last_seen_at at time zone 'Europe/Budapest','MM-DD HH24:MI') "
                  f"AS seen FROM apns_device WHERE created_by='{OWNER}' AND invalidated_at IS NULL AND NOT is_deleted")
    sleep = sql(f"""SELECT count(DISTINCT date) AS days FROM sleep_log WHERE created_by='{OWNER}' AND NOT is_deleted
                    AND date BETWEEN date '{D}' - 13 AND date '{D}'""")[0]["days"]
    health = sql(f"""SELECT count(DISTINCT (created_at at time zone 'Europe/Budapest')::date) AS days FROM health_sample
                     WHERE created_by='{OWNER}' AND created_at >= now() - interval '14 days'""")
    today = (dt.date.fromisoformat(D) + dt.timedelta(days=1)).isoformat()
    leaks = logsql(f'{win(D)} kubernetes.container_name:backend '
                   f'| unpack_json | filter _msg:~{json.dumps(PRIVACY)} | stats by (log.logger) count() c '
                   '| sort by (c desc) | limit 10')
    for l in leaks:
        l["logger"] = l.pop("log.logger", "").rsplit(".", 1)[-1]
    return dict(pause=pause, running=running, latest=(latest[0].lstrip("v") if latest else None),
                devices=devices, sleep_days_14=sleep, min_sleep_days=4,
                health_days_14=(health[0]["days"] if isinstance(health, list) else None), leaks=leaks)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--day")
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    D = a.day or (dt.datetime.now(TZ).date() - dt.timedelta(days=1)).isoformat()
    data = dict(day=D, generated_at=dt.datetime.now(TZ).strftime("%Y-%m-%d %H:%M"))
    for name, fn in (("llm", llm_section), ("memory", memory_section), ("health", health_section),
                     ("retrieval", retrieval_section),
                     ("quality", quality_section), ("jobs", jobs_section), ("logs", logs_section),
                     ("other", other_section)):
        data[name] = safe(name, lambda fn=fn: fn(D))
    with open(a.out, "w") as f:
        json.dump(data, f, ensure_ascii=False, indent=1, default=str)
    print(a.out)


if __name__ == "__main__":
    main()
