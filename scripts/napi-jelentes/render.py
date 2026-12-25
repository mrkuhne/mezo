#!/usr/bin/env python3
"""Napi állapot — render collect.py's JSON into a Hungarian HTML + PDF report.

Usage: python3 scripts/napi-jelentes/render.py data.json --out-dir DIR [--summary summary.md]
Writes DIR/napi-allapot-<day>.html, .pdf and signals-<day>.json (the traffic-light findings).
"""
import argparse
import html
import json
import os
import subprocess
import sys

CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

FEATURES = {
    "character": "Szakértők / testület", "boop_brief": "Reggeli Boop-üzenet", "companion_chat": "Boop chat",
    "companion_hypothesis": "Hipotézis-keresés", "meal_draft": "Étel-rögzítés", "meal_coach": "Étel-coach",
    "day_review": "Napi értékelés", "embed_memory": "Emlék-mentés (beágyazás)", "companion_recall": "Emlék-keresés",
    "companion_person_fact_extract": "Személy-tények kinyerése", "companion_fact_extract": "Tények kinyerése",
    "capacity_event_score": "Kapacitás-pontozás", "companion_graph": "Tudásgráf", "people_extraction":
    "Személyek felismerése", "companion_daily_summary": "Napi összefoglaló", "boop_day_close": "Napzárás",
    "proactive_feed": "Proaktív üzenetek", "capacity_proposal_words": "Kapacitás-javaslat szövege",
    "companion_reflection": "Reflexió", "companion_fact_merge": "Tény-összevonás", "unknown":
    "Címkézetlen hívás", "companion_consolidation": "Emlék-tömörítés", "companion_profile": "Profil",
    "meso_review": "Edzésciklus-értékelés", "proactive_memoir": "Heti memoár", "proactive_prediction": "Jóslatok",
    "proactive_weekly_review": "Heti áttekintés", "train_technique": "Edzés-technika", "team_chat": "Csapat-chat",
    "character_edition": "Esti kiadás", "proactive_weekly": "Heti üzenet", "proactive_experiment": "Kísérletek",
}
POLICIES = {"CHAT_AMBIENT": "Chat", "MORNING_BRIEFING": "Reggeli üzenet", "WEEKLY_MEMOIR": "Heti memoár",
            "PREDICTION_EVIDENCE": "Jóslat-bizonyíték", "REFLECTION": "Reflexió", "SIMILAR_DAYS": "Hasonló napok",
            "CHARACTER_EVIDENCE": "Szakértői bizonyíték", "EXTRACTION": "Tény-kinyerés"}
RETRIEVERS = {"dense": "Jelentés szerinti (vektoros) keresés", "lexical": "Szó szerinti keresés",
              "graph": "Tudásgráf-keresés", "facts": "Tény-keresés"}
# Atlas 5.1: the memory health check's signal keys in the owner's words (MemoryHealthSignal on the server)
HEALTH = {
    "embed_canary": "A próbahívás nem kapott választ a keresést kiszolgáló szolgáltatástól",
    "embed_errors": "Az emlékek kereshetővé tétele sorozatban elbukik",
    "vectors_missing": "Van emlék, amely nem kereshető jelentés szerint",
    "writes_lost": "Beszélgetésből vagy napi összefoglalóból nem lett emlék",
    "jobs_dead": "Elakadt háttérfeladat",
    "background_silent": "Az éjszakai rendszerezés két éjjel óta nem futott",
    "generation_mismatch": "A kereső más beállítással fut, mint amire a küszöböket mértük",
    "retrieval_partial": "Sok keresés csak félig sikerült",
    "retrieval_fallback": "Volt válasz, amely a keresés hibája miatt csak a tényekből dolgozott",
    "recall_embed_slow": "Szünet után lassú a kérdés előkészítése",
    "used_share": "A válaszok a megmutatott emlékek kis részét használják",
    "attribution_failed": "Gyakran nem sikerül megállapítani, mely emléket használta a válasz",
    "unlabelled": "Emlékek várnak érzékenységi címkére",
    "long_conversation": "Egy beszélgetés elérte a tömörítés méretét",
    "quiet": "Napok az utolsó kérdés óta",
}
SOURCES = {"chat_turn": "chat", "daily_summary": "napi összefoglaló", "weekly_summary": "heti összefoglaló"}
DECISIONS = {"accept": "elfogadtad", "reject": "elutasítottad", "refine": "pontosítottad", "snooze": "elhalasztottad"}
# Logged as ERROR/WARN but they are normal "nothing there" answers, not faults.
NOISE = {"RESOURCE_NOT_FOUND", "TRAIN_YEAR_PLAN_NONE"}

e = lambda x: html.escape("" if x is None else str(x))
feat = lambda f: FEATURES.get(f, f)


def usd(x):
    return "—" if x is None else (f"{float(x):.3f}" if float(x) < 1 else f"{float(x):.2f}").replace(".", ",") + " $"


def secs(ms):
    return "—" if ms is None else f"{ms / 1000:.1f} mp".replace(".", ",")


def table(head, rows, cls=""):
    th = "".join(f"<th>{h}</th>" for h in head)
    body = "".join("<tr>" + "".join(f"<td>{c}</td>" for c in r) + "</tr>" for r in rows)
    if not rows:
        body = f"<tr><td colspan='{len(head)}' class='muted'>nincs ilyen a vizsgált időszakban</td></tr>"
    return f"<table class='{cls}'><tr>{th}</tr>{body}</table>"


def broken(sec):
    return isinstance(sec, dict) and "_error" in sec


# ---------------------------------------------------------------- traffic-light rules

def signals(d):
    s = []  # (level, title, text)  level: red / yellow / green / info
    L = d["llm"]
    if not broken(L):
        days = {x["day"]: x for x in L["days"]}
        today = days.get(d["day"], dict(calls=0, errors=0, usd=0))
        prev = [x for k, x in days.items() if k < d["day"]][-7:]
        avg = lambda k: sum(float(x[k] or 0) for x in prev) / max(len(prev), 1)
        if today["calls"] == 0:
            s.append(("red", "Egyetlen AI-hívás sem volt", "Tegnap a Boop egyszer sem hívta az AI-t."))
        rate = today["errors"] / today["calls"] if today["calls"] else 0
        if today["errors"]:
            s.append(("red" if rate > 0.2 else "yellow", f"{today['errors']} elbukott AI-hívás tegnap",
                      f"A hívások {rate:.0%}-a bukott el (heti átlag {avg('errors'):.1f}/nap)."))
        else:
            s.append(("green", "Nem bukott el AI-hívás", f"{today['calls']} hívás, mind sikeres."))
        c, a = float(today["usd"] or 0), avg("usd")
        if a and c > a * 1.5 and c - a > 0.2:
            s.append(("yellow", f"Drágult az AI: {usd(c)} (heti átlag {usd(a)})",
                      f"+{(c / a - 1):.0%}. A legtöbbet: " + ", ".join(
                          f"{feat(x['feature'])} {usd(x['usd_d'])}" for x in L["by_feature"][:2]) + "."))
        if L["empty"]:
            s.append(("yellow", f"{len(L['empty'])} üres vagy félbemaradt AI-válasz a héten", "Példák lent."))
        slow = [x for x in L["by_feature"] if (x["p95_d"] or 0) > 60000]
        if slow:
            s.append(("yellow", "Lassú funkció", ", ".join(f"{feat(x['feature'])}: a leglassabb 5% "
                                                             f"{secs(x['p95_d'])}" for x in slow) + "."))
        if L["unpriced"]:
            s.append(("yellow", "Ár nélküli hívás", "Ezeknek a modelleknek nincs ára a rendszerben: " +
                      ", ".join(f"{x['model']} ({x['n']})" for x in L["unpriced"])))
    R = d["retrieval"]
    if not broken(R):
        runs = sum(x["runs"] for x in R["by_policy"])
        part = sum(x["partial"] for x in R["by_policy"])
        if runs and part / runs > 0.2:
            bad = [f"{RETRIEVERS.get(x['retriever'], x['retriever'])} ({x['failed']}/{x['runs']})"
                   for x in R["retrievers"] if x["failed"]]
            s.append(("red" if part / runs > 0.4 else "yellow",
                      f"Az emlékezet-keresés {part}/{runs} esetben csak félig sikerült (7 nap)",
                      "Kiesett: " + ", ".join(bad) + ". A Boop ilyenkor kevesebb forrásból emlékszik."))
    J = d["jobs"]
    if not broken(J):
        bad = [j for j in J if j["ok"] is False]
        unsure = [j for j in J if j["ok"] is None]
        if bad:
            s.append(("red", f"{len(bad)} ütemezett munka nem futott le", ", ".join(j["name"] for j in bad) + "."))
        for j in unsure:
            s.append(("yellow", f"Nem biztos: {j['name']}", j["evidence"]))
        if not bad:
            s.append(("green", f"Mind a {len(J) - len(unsure)} ellenőrzött ütemezett munka lefutott", ""))
    G = d["logs"]
    if not broken(G):
        real = [g for g in G["groups"] if g.get("log.level") == "ERROR" and g.get("error.message") not in NOISE]
        noise = sum(int(g["c"]) for g in G["groups"] if g.get("error.message") in NOISE)
        if real:
            s.append(("yellow", f"{sum(int(g['c']) for g in real)} valódi szerverhiba", "Fajtánként lent."))
        if noise:
            s.append(("info", f"{noise} „hiba” csak zaj", "„Nem található” típusú válaszok, hibaként naplózva."))
        r = [p for p in G["pods"] if p["restarts"]]
        if r:
            s.append(("yellow", "Újraindult szolgáltatás", ", ".join(f"{p['name']} ({p['restarts']}×)" for p in r)))
    O = d["other"]
    if not broken(O):
        if O["latest"] and O["running"] != O["latest"]:
            s.append(("yellow", f"A szerveren {O['running']} fut, a legfrissebb kiadás {O['latest']}", ""))
        if O["pause"]:
            s.append(("info", "Tanulási szünet be van kapcsolva", "A Boop most nem tanul — a csend nem hiba."))
        if O["sleep_days_14"] < O["min_sleep_days"]:
            s.append(("yellow", "Kevés alvásadat a szakértőknek",
                      f"14 napból {O['sleep_days_14']} nap van meg, legalább {O['min_sleep_days']} kell."))
        if O["leaks"]:
            s.append(("red", "Egészségadat a szerver naplójában", ", ".join(
                f"{l['logger']} ({l['c']})" for l in O["leaks"])))
    H = d.get("health")
    if H is not None and not broken(H):
        last = H["latest"]
        fired = lambda level: [HEALTH.get(x["key"], x["key"]) for x in (last["signals"] or [])
                               if x.get("fired") and x.get("level") == level]
        if not last:
            s.append(("red", "A memória önellenőrzése egy napja nem futott",
                      "Az óránkénti ellenőrzésnek nincs nyoma, ezért a memória állapota most ismeretlen."))
        elif last["status"] == "red":
            s.append(("red", "A memória hibát jelez", "; ".join(fired("red")) + "."))
        elif last["status"] == "yellow":
            s.append(("yellow", "A memória működik, de van figyelendő", "; ".join(fired("yellow")) + "."))
        elif H["red"]:
            s.append(("yellow", f"A memória napközben {H['red']} ellenőrzésen hibát jelzett, mostanra helyreállt",
                      "Részletek lent, a memória egészsége részben."))
        else:
            s.append(("green", "A memória rendben", f"{H['checks']} önellenőrzés az elmúlt napban, egyik sem jelzett hibát."))
    M = d["memory"]
    if not broken(M) and M["dupes"]:
        s.append(("info", f"{len(M['dupes'])} majdnem azonos emlékpár", "Példák lent."))
    for k in ("llm", "memory", "health", "retrieval", "quality", "jobs", "logs", "other"):
        if broken(d.get(k)):
            s.append(("red", f"Egy adatforrás nem volt olvasható ({k})", d[k]["_error"][:160]))
    return s


ICON = {"red": "●", "yellow": "●", "green": "●", "info": "○"}


def headline(sig):
    reds = [x for x in sig if x[0] == "red"]
    yel = [x for x in sig if x[0] == "yellow"]
    if reds:
        return "red", f"Beavatkozás kell — {len(reds)} komoly, {len(yel)} figyelendő"
    if yel:
        return "yellow", f"Működik, {len(yel)} dolog figyelendő"
    return "green", "Minden rendben"


# ---------------------------------------------------------------- sections

def sec_llm(L, D):
    if broken(L):
        return "<p class='err'>Nem olvasható.</p>"
    days = table(["Nap", "Hívás", "Elbukott", "Költség", "Tipikus válaszidő", "Leglassabb 5%"],
                 [[e(x["day"]) + (" <b>(tegnap)</b>" if x["day"] == D else ""), x["calls"], x["errors"],
                   usd(x["usd"]), secs(x["p50"]), secs(x["p95"])] for x in L["days"]])
    feats = table(["Funkció", "Modell", "Hívás (átl.)", "Hiba", "Költség", "Heti átl.", "Tipikus", "Leglassabb 5%",
                   "Be / ki szó­egység"],
                  [[feat(x["feature"]), e(x["model"]), f"{x['calls_d']} ({x['calls_avg7']})", x["errors_d"],
                    usd(x["usd_d"]), usd(x["usd_avg7"]), secs(x["p50_d"]), secs(x["p95_d"]),
                    f"{x['in_tok_d'] or 0:,} / {x['out_tok_d'] or 0:,}".replace(",", " ")]
                   for x in L["by_feature"] if x["calls_d"]], "small")
    models = {}
    for x in L["by_feature"]:
        m = models.setdefault(x["model"], [0, 0.0])
        m[0] += x["calls_d"]
        m[1] += float(x["usd_d"] or 0)
    tot_c, tot_u = sum(v[0] for v in models.values()) or 1, sum(v[1] for v in models.values()) or 1
    mod = table(["Modell", "Hívás", "Költség", "A költség része"],
                [[e(k), v[0], usd(v[1]), f"{v[1] / tot_u:.0%}"] for k, v in
                 sorted(models.items(), key=lambda kv: -kv[1][1]) if v[0]])

    def calls(rows, extra):
        return table(["Mikor", "Funkció · lépés", "Modell", extra, "Mit kérdezett (eleje)", "Mit válaszolt (eleje)"],
                     [[e(r["at"]), f"{feat(r['feature'])}<br><span class='muted'>{e(r['operation'])}</span>",
                       e(r["model"]), usd(r["cost_usd"]) + "<br>" + secs(r["latency_ms"]),
                       f"<span class='q'>{e(r['ask']) or '<i>törölve (régi)</i>'}</span>",
                       f"<span class='q'>{e(r['answer']) or '<i>törölve (régi)</i>'}</span>"] for r in rows], "small")
    errs = table(["Mikor", "Funkció · lépés", "Modell", "Hibakód", "Hiba fajtája"],
                 [[e(r["at"]), f"{feat(r['feature'])} · {e(r['operation'])}", e(r["model"]), e(r["error_code"]),
                   e((r.get("error_class") or "").rsplit(".", 1)[-1])] for r in L["errors"]], "small")
    return f"""
    <h3>Napi alakulás (8 nap)</h3>{days}
    <h3>Költség és sebesség funkciónként — tegnap</h3>
    <p class='muted'>Zárójelben a heti napi átlag. A „szóegység” az AI számlázási egysége (kb. ¾ szó).</p>{feats}
    <h3>Modellenként — tegnap</h3>{mod}
    <h3>Példák: a 8 legdrágább hívás tegnap</h3>{calls(L['priciest'], 'Ár · idő')}
    <h3>Példák: a 8 leglassabb hívás tegnap</h3>{calls(L['slowest'], 'Ár · idő')}
    <h3>Minden elbukott hívás (7 nap)</h3>{errs}
    <h3>Üres vagy félbemaradt válaszok (7 nap)</h3>{calls(L['empty'], 'Ár · idő')}"""


def sec_memory(M):
    if broken(M):
        return "<p class='err'>Nem olvasható.</p>"
    tot = ", ".join(f"{ {'active': 'aktív', 'suppressed': 'elrejtett', 'superseded': 'lecserélt'}.get(x['state'], x['state'])}: "
                    f"<b>{x['n']}</b>" for x in M["totals"])
    vec = ", ".join(f"{e(x['status'])}{' (' + e(x['failure_code']) + ')' if x['failure_code'] else ''}: {x['n']}"
                    for x in M["vectors"])
    new = table(["Mikor", "Honnan", "Az emlék (eleje)", "Fontosság"],
                [[e(r["at"]), SOURCES.get(r["source_kind"], e(r["source_kind"])),
                  f"<span class='q'>{e(r['title'] + ' — ' if r['title'] else '')}{e(r['content'])}</span>",
                  f"{float(r['salience']):.2f}"] for r in M["new"]], "small")
    ret = table(["Mikor", "Mi lett vele", "Az emlék", "Mire cserélődött"],
                [[e(r["at"]), e(r["state"]), f"<span class='q'>{e(r['content'])}</span>",
                  f"<span class='q'>{e(r['replaced_by'])}</span>"] for r in M["retired"]], "small")
    facts = table(["Mikor", "Honnan", "Téma", "Döntés", "A tény-jelölt"],
                  [[e(r["at"]), e(r["source"]), e(r["category"]), DECISIONS.get(r["decision"], e(r["decision"])),
                    f"<span class='q'>{e(r['text'])}</span>"] for r in M["facts"]], "small")
    merges = table(["Mikor", "Mód", "Összevont tények"],
                   [[e(r["at"]), e(r["kind"]), e(r["member_key"])] for r in M["merges"]], "small")
    dup = table(["Hasonlóság", "Egyik", "Másik"],
                [[f"{float(r['sim']):.0%}<br><span class='muted'>{e(r['a_day'])} / {e(r['b_day'])}</span>",
                  f"<span class='q'>{e(r['a'])}</span>", f"<span class='q'>{e(r['b'])}</span>"]
                 for r in M["dupes"]], "small")
    return f"""
    <p>Összes emlék: {tot}. Kereshetőség (beágyazás) állapota: {vec}.<br>
    Régi (60 napnál idősebb), de soha elő nem vett emlék: <b>{M['stale_unused']}</b>.</p>
    <h3>Új emlékek (7 nap) — mind</h3>{new}
    <h3>Elrejtett vagy lecserélt emlékek (30 nap)</h3>{ret}
    <h3>Tanult tény-jelöltek és a döntésed (7 nap)</h3>{facts}
    <h3>Összevont tények (7 nap)</h3>{merges}
    <h3>Majdnem azonos emlékpárok</h3>{dup}"""


def sec_health(H):
    """Atlas 5.1: the newest hourly health check, one row per signal. Numbers only, so nothing here needs masking."""
    if H is None:
        return "<p class='muted'>Ebben a jelentésben még nincs ilyen adat.</p>"
    if broken(H):
        return "<p class='err'>Nem olvasható.</p>"
    last = H["latest"]
    if not last:
        return "<p class='err'>Az elmúlt 26 órában egyetlen önellenőrzés sem futott.</p>"
    word = {"green": "rendben", "yellow": "figyelendő", "red": "hiba"}
    fmt = lambda v: "–" if v is None else (f"{v:.2f}" if isinstance(v, float) and v != int(v) else f"{int(v)}")
    rows = [[e(HEALTH.get(x["key"], x["key"])),
             "<b>jelez</b>" if x.get("fired") else "csendes",
             {"red": "hiba", "yellow": "figyelendő", "info": "tájékoztató"}.get(x.get("level"), ""),
             fmt(x.get("value")), fmt(x.get("limit"))] for x in (last["signals"] or [])]
    head = (f"<p>Utolsó ellenőrzés: <b>{e(last['at'])}</b> ({e(str(last['age_h']))} órája), eredménye: "
            f"<b>{word.get(last['status'], e(last['status']))}</b>. Az elmúlt napban {H['checks']} ellenőrzés futott, "
            f"ebből {H['red']} jelzett hibát, {H['yellow']} figyelendőt. A próbahívás {H['canary_failed']} alkalommal "
            f"maradt válasz nélkül (legutóbb {fmt(last['canary_ms'])} ms alatt futott le). "
            f"Tényekre visszaeső válasz: {H['fallbacks']}.</p>")
    return head + table(["Jelzés", "Állapot", "Súlya", "Mért érték", "Határ"], rows)


def sec_retrieval(R):
    if broken(R):
        return "<p class='err'>Nem olvasható.</p>"
    pol = table(["Ki keresett", "Keresés", "Félig sikerült", "Talált átlag", "Semmit nem talált", "Átlagidő"],
                [[POLICIES.get(x["policy"], e(x["policy"])), x["runs"], x["partial"], x["avg_selected"],
                  x["no_hit"], secs(x["avg_ms"])] for x in R["by_policy"]])
    ret = table(["Keresési mód", "Futás", "Kiesett", "Kihagyva", "Talált átlag", "Hiba fajtája"],
                [[RETRIEVERS.get(x["retriever"], e(x["retriever"])), x["runs"],
                  f"<b>{x['failed']}</b>" if x["failed"] else 0, x["skipped"], x["avg_candidates"] or "—",
                  e((x["example_error"] or "").replace("Exception", ""))] for x in R["retrievers"]])
    chats = ""
    for c in R["chats"]:
        top = "".join(f"<li><span class='q'>{e(t['snippet'])}</span> <span class='muted'>(pont {t['score']}, "
                      f"{e(', '.join((t['via'] or {}).keys()))})</span></li>" for t in c["top"]) or \
            "<li class='muted'>nem talált emléket</li>"
        fail = (" · <span class='bad'>kiesett: " + ", ".join(RETRIEVERS.get(f, f) for f in c["failed_retrievers"])
                + "</span>") if c["failed_retrievers"] else ""
        rw = f"<br><span class='muted'>átfogalmazva: {e(c['rewritten'])}</span>" if c["rewritten"] else ""
        chats += (f"<div class='chat'><b>{e(c['at'])}</b> — <span class='q'>„{e(c['query'])}”</span>{rw}"
                  f"<span class='muted'> · {secs(c['duration_ms'])}</span>{fail}<ol>{top}</ol></div>")
    return f"""
    <h3>Keresések felhasználónként (7 nap)</h3>{pol}
    <h3>Keresési módok — melyik esik ki</h3>{ret}
    <h3>Példák: chat-kérdések és a 3 legjobb emlék, amit a Boop felhasznált</h3>
    <p class='muted'>Itt tudod szemmel ellenőrizni, illett-e az emlék a kérdéshez.</p>{chats or "<p class='muted'>nem volt chat-keresés</p>"}"""


def sec_quality(Q):
    if broken(Q):
        return "<p class='err'>Nem olvasható.</p>"
    drafts = table(["Funkció", "Kimenet", "Darab"], [[feat(x["feature"]), e(x["outcome"]), x["n"]] for x in Q["drafts"]])
    hit = table(["Ki jósolt", "Bejött", "Nem jött be", "Lejárt", "Találati arány"],
                [[e(x["who"]), x["hit"], x["miss"], x["expired"],
                  f"{x['hit'] / (x['hit'] + x['miss']):.0%}" if x["hit"] + x["miss"] else "még nincs"] for x in Q["hit"]])
    preds = table(["Ki", "Állapot", "Jóslat", "Biztosság", "Időszak"],
                  [[e(x["who"]), e(x["status"]), f"<span class='q'>{e(x['title'])}</span>", e(x["confidence"]),
                    f"{e(x['valid_from'])} – {e(x['valid_to'])}"] for x in Q["predictions"]], "small")
    exps = table(["Forrás", "Szakértő", "Állapot", "Eredmény", "Kísérlet", "Kezdés · napok"],
                 [[e(x["source"]), e(x["expert"]), e(x["status"]), e(x["verdict"]), f"<span class='q'>{e(x['title'])}</span>",
                   f"{e(x['start_date'])} · {e(x['total_days'])}"] for x in Q["experiments"]], "small")
    fb = table(["Mikor", "Mire", "Ítélet", "Indok"],
               [[e(x["at"]), e(x["artifact_kind"]), e(x["verdict"]), e(x["reason"])] for x in Q["feedback"]], "small")
    return f"""
    <h3>AI-piszkozatok sorsa (7 nap) — elfogadtad vagy eldobtad</h3>{drafts}
    <h3>Jóslatok találati aránya (összes)</h3>{hit}
    <h3>Friss és függő jóslatok</h3>{preds}
    <h3>Kísérletek (legutóbbi 10)</h3>{exps}
    <h3>A te visszajelzéseid AI-válaszokra (30 nap)</h3>{fb}"""


def sec_jobs(J):
    if broken(J):
        return "<p class='err'>Nem olvasható.</p>"
    mark = {True: "<span class='ok'>● lefutott</span>", False: "<span class='bad'>● nem futott</span>",
            None: "<span class='warn'>● nem biztos</span>"}
    return table(["Munka", "Mikor fut", "Állapot", "Bizonyíték"],
                 [[e(j["name"]), e(j["when"]), mark[j["ok"]], e(j["evidence"])] for j in J])


def sec_logs(G):
    if broken(G):
        return "<p class='err'>Nem olvasható.</p>"
    groups = table(["Darab", "Szint", "Honnan", "Fajta", "Példa", ""],
                   [[g["c"], e(g.get("log.level")), e(g["logger"]), e(g.get("error.message") or ""),
                     f"<span class='q'>{e(g['example'])}</span>",
                     "zaj" if g.get("error.message") in NOISE or "not found" in g["example"].lower() else ""]
                    for g in G["groups"]], "small")
    dropped = table(["Darab", "Honnan", "Példa"],
                    [[g["c"], e(g["logger"]), f"<span class='q'>{e(g['example'])}</span>"] for g in G["dropped"]], "small")
    pods = table(["Szolgáltatás", "Állapot", "Újraindulás", "Elindult"],
                 [[e(p["name"]), e(p["phase"]), p["restarts"], e(p["started"])] for p in G["pods"]])
    return f"""
    <h3>Hibák és figyelmeztetések fajtánként (tegnap)</h3>{groups}
    <h3>Amit a rendszer eldobott vagy kihagyott (tegnap)</h3>
    <p class='muted'>Például AI-válasz, amit nem tudott értelmezni, vagy ismétlés miatt kihagyott jelölt.</p>{dropped}
    <h3>Szolgáltatások</h3>{pods}"""


def sec_other(O):
    if broken(O):
        return "<p class='err'>Nem olvasható.</p>"
    dev = ", ".join(f"{e(x['app_version'])} ({e(x['environment'])}, utoljára {e(x['seen'])})" for x in O["devices"]) \
        or "nem látszik — a telefon nem jelenti a verzióját a szervernek"
    pause = "be van kapcsolva" if O["pause"] else "nincs bekapcsolva"
    leaks = ", ".join(f"{e(l['logger'])} ({l['c']})" for l in O["leaks"]) or "nem találtam"
    drift = "a legfrissebb" if O["running"] == O["latest"] else f"<b>a legfrissebb {e(O['latest'])}</b>"
    return f"""<table>
    <tr><td>Tanulási szünet</td><td>{pause}</td></tr>
    <tr><td>Szerver verzió</td><td>{e(O['running'])} ({drift})</td></tr>
    <tr><td>App verzió a telefonon</td><td>{dev}</td></tr>
    <tr><td>Alvásadat a szakértőknek</td><td>az utolsó 14 napból {O['sleep_days_14']} nap van meg
      (legalább {O['min_sleep_days']} kell, hogy kísérletet ajánljanak)</td></tr>
    <tr><td>Apple Health adat</td><td>az utolsó 14 napból {O['health_days_14']} napon érkezett</td></tr>
    <tr><td>Egészségadat a szerver naplójában</td><td>{leaks}</td></tr></table>"""


# ---------------------------------------------------------------- the colourful summary on page 1

BLUE, BLUE_HI, BLUE_LO = "#257de0", "#1757ac", "#b6d5f8"
STATUS = {"good": "#0aac23", "warning": "#fbb315", "serious": "#f18a59", "critical": "#dc3c3d", "info": "#8e8e93"}
STATUS_LABEL = {"good": "rendben", "warning": "figyelendő", "serious": "komoly", "critical": "kritikus", "info": "info"}


def spark(values, w=120, h=30):
    """8-day mini column chart: the last column (yesterday) is the dark one."""
    vals = [float(v or 0) for v in values]
    if not vals:
        return ""
    top = max(vals) or 1
    n, gap = len(vals), 2
    bw = (w - gap * (n - 1)) / n
    bars = ""
    for i, v in enumerate(vals):
        bh = max(v / top * (h - 2), 1.5)
        x, y = i * (bw + gap), h - bh
        bars += (f"<path d='M{x:.1f},{h} V{y + 2:.1f} Q{x:.1f},{y:.1f} {x + 2:.1f},{y:.1f} H{x + bw - 2:.1f} "
                 f"Q{x + bw:.1f},{y:.1f} {x + bw:.1f},{y + 2:.1f} V{h} Z' fill='{BLUE_HI if i == n - 1 else BLUE_LO}'/>")
    return f"<svg width='{w}' height='{h}' viewBox='0 0 {w} {h}'>{bars}</svg>"


def tile(label, value, status, sub="", delta=None, values=None):
    arrow = ""
    if delta is not None:
        d, good_when_up = delta
        if d is not None:
            up = d >= 0
            ok = up == good_when_up or abs(d) < 0.1
            col = STATUS["good"] if ok else STATUS["serious"]
            arrow = (f"<span class='delta'><span style='color:{col}'>{'▲' if up else '▼'}</span> "
                     f"{abs(d):.0%} a heti átlaghoz</span>")
    sp = f"<div class='spark'>{spark(values)}</div>" if values else ""
    return (f"<div class='tile' style='border-top-color:{STATUS[status]}'>"
            f"<div class='tl'>{e(label)}<span class='badge' style='background:{STATUS[status]}'>"
            f"{STATUS_LABEL[status]}</span></div>"
            f"<div class='tv'>{value}</div><div class='ts'>{arrow}{(' · ' if arrow and sub else '') + sub}</div>{sp}</div>")


def hbars(rows, unit_fmt, color=BLUE, w=330, label_w=150):
    """Horizontal bars with direct value labels; rows = [(label, value)]."""
    if not rows:
        return "<p class='muted'>nincs adat</p>"
    top = max(v for _, v in rows) or 1
    rh, out = 17, ""
    bw_max = w - label_w - 60
    for i, (lab, v) in enumerate(rows):
        y = i * rh
        bw = max(v / top * bw_max, 2)
        out += (f"<text x='{label_w - 6}' y='{y + 12}' text-anchor='end' class='bl'>{e(lab)}</text>"
                f"<path d='M{label_w},{y + 3} H{label_w + bw - 4} Q{label_w + bw},{y + 3} {label_w + bw},{y + 7} "
                f"V{y + 11} Q{label_w + bw},{y + 15} {label_w + bw - 4},{y + 15} H{label_w} Z' fill='{color}'/>"
                f"<text x='{label_w + bw + 5}' y='{y + 12}' class='bv'>{unit_fmt(v)}</text>")
    return f"<svg width='100%' preserveAspectRatio='xMinYMin meet' height='{(len(rows) * rh + 4) * 1.12:.0f}' viewBox='0 0 {w} {len(rows) * rh + 4}'>{out}</svg>"


def okfail_bars(rows, w=330, label_w=150):
    """Per retriever: green = worked, red = failed, 2px gap between; legend above."""
    if not rows:
        return "<p class='muted'>nincs adat</p>"
    rh, out, bw_max = 19, "", w - label_w - 50
    for i, (lab, ok, bad) in enumerate(rows):
        y, tot = i * rh, (ok + bad) or 1
        okw, badw = ok / tot * bw_max, bad / tot * bw_max
        out += f"<text x='{label_w - 6}' y='{y + 13}' text-anchor='end' class='bl'>{e(lab)}</text>"
        if okw:
            out += f"<rect x='{label_w}' y='{y + 3}' width='{max(okw - (2 if badw else 0), 1):.1f}' height='12' rx='3' fill='{STATUS['good']}'/>"
        if badw:
            out += f"<rect x='{label_w + okw:.1f}' y='{y + 3}' width='{badw:.1f}' height='12' rx='3' fill='{STATUS['critical']}'/>"
        out += f"<text x='{label_w + bw_max + 5}' y='{y + 13}' class='bv'>{bad}/{ok + bad} hiba</text>"
    legend = (f"<div class='legend'><span><i style='background:{STATUS['good']}'></i>sikerült</span>"
              f"<span><i style='background:{STATUS['critical']}'></i>kiesett</span></div>")
    return legend + f"<svg width='100%' preserveAspectRatio='xMinYMin meet' height='{(len(rows) * rh + 4) * 1.12:.0f}' viewBox='0 0 {w} {len(rows) * rh + 4}'>{out}</svg>"


def dashboard(d):
    D, tiles = d["day"], []
    L, R, M, J, G, O, Q = (d[k] for k in ("llm", "retrieval", "memory", "jobs", "logs", "other", "quality"))
    if not broken(L):
        days = L["days"][-8:]
        y = next((x for x in days if x["day"] == D), dict(calls=0, errors=0, usd=0, p50=0))
        prev = [x for x in days if x["day"] < D][-7:]
        avg = lambda k: (sum(float(x[k] or 0) for x in prev) / len(prev)) if prev else 0
        rel = lambda k: ((float(y[k] or 0) - avg(k)) / avg(k)) if avg(k) else None
        col = lambda k: [x[k] for x in days]
        tiles.append(tile("AI-hívások tegnap", y["calls"], "good" if y["calls"] else "critical",
                          f"átlag {avg('calls'):.0f}", (rel("calls"), True), col("calls")))
        c, a = float(y["usd"] or 0), avg("usd")
        tiles.append(tile("AI költség tegnap", usd(c), "warning" if a and c > 1.5 * a and c - a > 0.2 else "good",
                          f"átlag {usd(a)} · havi ütemben ~{c * 30:.0f} $", (rel("usd"), False), col("usd")))
        rate = y["errors"] / y["calls"] if y["calls"] else 0
        tiles.append(tile("Elbukott AI-hívás", f"{y['errors']} <small>({rate:.0%})</small>",
                          "good" if not y["errors"] else "critical" if rate > .2 else "warning",
                          f"a héten {sum(x['errors'] for x in days if x['day'] > prev[0]['day'] if prev)}",
                          None, col("errors")))
        tiles.append(tile("Tipikus válaszidő", secs(y["p50"]), "good" if (y["p50"] or 0) < 10000 else "warning",
                          f"leglassabb 5%: {secs(y['p95'])}", (rel("p50"), False), col("p50")))
    if not broken(R):
        runs = sum(x["runs"] for x in R["by_policy"]) or 0
        part = sum(x["partial"] for x in R["by_policy"])
        full = (runs - part) / runs if runs else 1
        tiles.append(tile("Teljes emlékezet-keresés", f"{full:.0%}",
                          "good" if full >= .8 else "warning" if full >= .6 else "critical",
                          f"{runs - part} / {runs} keresés hiba nélkül (7 nap)"))
    if not broken(M):
        tiles.append(tile("Új emlék a héten", len(M["new"]), "good" if M["new"] else "warning",
                          f"összesen {sum(x['n'] for x in M['totals'] if x['state'] == 'active')} aktív · "
                          f"{len(M['dupes'])} hasonló pár"))
    if not broken(J):
        ok = sum(1 for j in J if j["ok"])
        tiles.append(tile("Ütemezett munkák", f"{ok} / {len(J)}",
                          "good" if ok == len(J) else "critical" if any(j["ok"] is False for j in J) else "warning",
                          "lefutott tegnap 00:00 – ma 09:00"))
    if not broken(G):
        real = sum(int(g["c"]) for g in G["groups"] if g.get("log.level") == "ERROR" and g.get("error.message") not in NOISE)
        noise = sum(int(g["c"]) for g in G["groups"] if g.get("error.message") in NOISE)
        tiles.append(tile("Valódi szerverhiba", real, "good" if real == 0 else "warning" if real < 30 else "serious",
                          f"+ {noise} ártalmatlan „nem található”"))
    if not broken(Q):
        h = sum(x["hit"] for x in Q["hit"]); m = sum(x["miss"] for x in Q["hit"])
        if h + m:
            tiles.append(tile("Jóslatok találati aránya", f"{h / (h + m):.0%}", "good" if h / (h + m) >= .5 else "warning",
                              f"{h} bejött, {m} nem (összesen)"))
    if not broken(O):
        sd = O["sleep_days_14"]
        tiles.append(tile("Alvásadat a szakértőknek", f"{sd} / 14 nap", "good" if sd >= 7 else "warning" if sd >= O["min_sleep_days"] else "critical",
                          f"legalább {O['min_sleep_days']} kell"))
        tiles.append(tile("Szerver verzió", e(O["running"]), "good" if O["running"] == O["latest"] else "warning",
                          "a legfrissebb" if O["running"] == O["latest"] else f"legfrissebb: {e(O['latest'])}"))
        tiles.append(tile("Tanulási szünet", "be" if O["pause"] else "ki", "info" if O["pause"] else "good",
                          "a Boop tanul" if not O["pause"] else "a Boop most nem tanul"))
    charts = ""
    if not broken(L):
        agg = {}
        for x in L["by_feature"]:
            agg[feat(x["feature"])] = agg.get(feat(x["feature"]), 0) + float(x["usd_d"] or 0)
        rows = sorted(agg.items(), key=lambda kv: -kv[1])
        top, rest = rows[:7], sum(v for _, v in rows[7:])
        if rest:
            top.append(("Egyéb", rest))
        charts += f"<div class='chart'><h4>Mire ment a pénz tegnap</h4>{hbars(top, usd)}</div>"
    if not broken(R):
        rr = [(RETRIEVERS.get(x["retriever"], x["retriever"]).replace(" keresés", "").replace("-keresés", ""),
               x["runs"] - x["failed"] - x["skipped"], x["failed"]) for x in R["retrievers"]]
        charts += f"<div class='chart'><h4>Emlékezet-keresési módok (7 nap)</h4>{okfail_bars(rr)}</div>"
    return f"<div class='tiles'>{''.join(tiles)}</div><div class='charts'>{charts}</div>"


CSS = """
@page { size: A4; margin: 14mm 12mm; }
body { font: 9.2pt/1.4 -apple-system, 'Helvetica Neue', sans-serif; color: #1d1d1f; }
h1 { font-size: 17pt; margin: 0 0 2mm; } h2 { font-size: 12.5pt; margin: 7mm 0 2mm; border-bottom: 1.5px solid #ddd;
padding-bottom: 1mm; page-break-after: avoid; } h3 { font-size: 10pt; margin: 4mm 0 1.5mm; page-break-after: avoid; }
table { width: 100%; border-collapse: collapse; margin-bottom: 2mm; page-break-inside: auto; }
tr { page-break-inside: avoid; } th { text-align: left; background: #f2f2f4; font-weight: 600; }
th, td { padding: 1.2mm 1.6mm; border-bottom: 0.5px solid #e2e2e6; vertical-align: top; }
table.small { font-size: 8pt; } .muted { color: #6e6e73; } .q { color: #333; font-style: italic; }
.head { padding: 4mm 5mm; border-radius: 3mm; margin: 3mm 0 4mm; font-size: 13pt; font-weight: 600; }
.head.red { background: #fde8e8; } .head.yellow { background: #fff4d6; } .head.green { background: #e5f6ea; }
.sig { margin: 1.2mm 0; } .sig b { font-weight: 600; }
.dot-red, .bad { color: #d70015; } .dot-yellow, .warn { color: #b25000; } .dot-green, .ok { color: #1a7f37; }
.dot-info { color: #6e6e73; } .chat { margin: 2mm 0; padding: 2mm 3mm; background: #f7f7f9; border-radius: 2mm;
page-break-inside: avoid; } .chat ol { margin: 1mm 0 0 4mm; padding: 0; } .summary { margin: 2mm 0 3mm; padding: 2.5mm 4mm; background: #f2f7fe; border-left: 3px solid #257de0; border-radius: 1.5mm; font-size: 9.6pt; } .summary p { margin: 1mm 0; }
.err { color: #d70015; }
.tiles { display: grid; grid-template-columns: repeat(4, 1fr); gap: 2.5mm; margin: 3mm 0; }
.tile { border: 0.5px solid #e2e2e6; border-top: 3px solid; border-radius: 2.5mm; padding: 2.2mm 2.8mm;
page-break-inside: avoid; background: #fff; } .tl { font-size: 7.8pt; color: #6e6e73; display: flex;
justify-content: space-between; align-items: center; gap: 1mm; } .badge { color: #fff; font-size: 6.5pt;
font-weight: 600; padding: 0.3mm 1.6mm; border-radius: 3mm; } .tv { font-size: 17pt; font-weight: 650;
margin: 0.8mm 0 0.3mm; letter-spacing: -0.3px; } .tv small { font-size: 10pt; color: #6e6e73; font-weight: 500; }
.ts { font-size: 7.4pt; color: #6e6e73; min-height: 3mm; } .delta { color: #1d1d1f; } .spark { margin-top: 1mm; }
.charts { display: grid; grid-template-columns: 1fr 1fr; gap: 3mm; margin-bottom: 3mm; page-break-inside: avoid; }
.chart { border: 0.5px solid #e2e2e6; border-radius: 2.5mm; padding: 2.5mm 3mm; } .chart h4 { margin: 0 0 2mm;
font-size: 9pt; } .bl { font-size: 7.6px; fill: #3a3a3c; } .bv { font-size: 7.6px; fill: #1d1d1f; font-weight: 600; }
.legend { font-size: 7.4pt; color: #3a3a3c; margin-bottom: 1.5mm; } .legend span { margin-right: 3mm; }
.legend i { display: inline-block; width: 2.4mm; height: 2.4mm; border-radius: 0.6mm; margin-right: 1mm;
vertical-align: -0.3mm; } .foot { margin-top: 8mm; font-size: 7.5pt; color: #8e8e93; }
"""


def render(d, summary_md=None):
    sig = signals(d)
    level, title = headline(sig)
    order = {"red": 0, "yellow": 1, "info": 2, "green": 3}
    items = "".join(f"<div class='sig'><span class='dot-{l}'>{ICON[l]}</span> <b>{e(t)}</b>"
                    f"{' — ' + e(x) if x else ''}</div>" for l, t, x in sorted(sig, key=lambda z: order[z[0]]))
    summ = ""
    if summary_md:
        paras = [p.strip() for p in summary_md.strip().split("\n\n") if p.strip()]
        summ = "<h3>Összefoglaló</h3><div class='summary'>" + "".join(f"<p>{e(p)}</p>" for p in paras) + "</div>"
    body = f"""
    <h1>Napi állapot — {e(d['day'])}</h1>
    <div class='muted'>A Boop és az AI előző napja és elmúlt hete, az éles rendszerből (csak olvasás).
    Készült: {e(d['generated_at'])}. A példaszövegekben minden számot „…” takar (a dátum és az időpont kivétel), hogy egészségadat ne kerüljön a jelentésbe.</div>
    <div class='head {level}'>{e(title)}</div>{dashboard(d)}{summ}<h3>Amit érdemes tudni</h3>{items}
    <h2>1. AI: költség, sebesség, sikeresség</h2>{sec_llm(d['llm'], d['day'])}
    <h2>2. Emlékezet: mi került be, mi esett ki</h2>{sec_memory(d['memory'])}
    <h2>3. Használt-e a Boop releváns emléket?</h2>{sec_retrieval(d['retrieval'])}
    <h2>4. Minőség: elfogadás, jóslatok, kísérletek</h2>{sec_quality(d['quality'])}
    <h2>5. Ütemezett munkák (tegnap 00:00 – ma 09:00)</h2>{sec_jobs(d['jobs'])}
    <h2>6. Szerver napló</h2>{sec_logs(d['logs'])}
    <h2>7. Egyéb</h2>{sec_other(d['other'])}
    <h2>8. A memória egészsége (óránkénti önellenőrzés)</h2>{sec_health(d.get('health'))}
    <div class='foot'>Forrás: éles adatbázis (AI-hívásnapló, emlékezet, keresésnapló, jóslatok, kísérletek), szerver
    napló (VictoriaLogs), Kubernetes. Az időpontok budapesti idő szerint.</div>"""
    return sig, level, title, f"<!DOCTYPE html><html lang='hu'><head><meta charset='utf-8'><style>{CSS}</style>" \
                              f"<title>Napi állapot {e(d['day'])}</title></head><body>{body}</body></html>"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("data")
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--summary")
    a = ap.parse_args()
    d = json.load(open(a.data))
    summary = open(a.summary).read() if a.summary else None
    sig, level, title, page = render(d, summary)
    os.makedirs(a.out_dir, exist_ok=True)
    base = os.path.join(a.out_dir, f"napi-allapot-{d['day']}")
    open(base + ".html", "w").write(page)
    json.dump(dict(day=d["day"], level=level, title=title, signals=sig), open(base + "-signals.json", "w"),
              ensure_ascii=False, indent=1)
    r = subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--no-pdf-header-footer",
                        f"--print-to-pdf={base}.pdf", "file://" + base + ".html"], capture_output=True, text=True,
                       timeout=120)
    if not os.path.exists(base + ".pdf"):
        print(r.stderr[-500:], file=sys.stderr)
        sys.exit(1)
    print(base + ".pdf")


if __name__ == "__main__":
    main()
