"""Unit tests for the Napi állapot scripts: python3 -m unittest scripts/napi-jelentes/test_report.py"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import check_privacy  # noqa: E402
import collect  # noqa: E402
import render  # noqa: E402


def base_data():
    day = "2026-12-10"
    days = [dict(day=f"2026-12-0{i}", calls=80, errors=1, usd=0.30, p50=3000, p95=20000) for i in range(3, 10)]
    days.append(dict(day=day, calls=100, errors=0, usd=0.32, p50=3000, p95=20000))
    return dict(
        day=day, generated_at="x",
        llm=dict(days=days, by_feature=[dict(feature="companion_chat", model="m", calls_d=10, errors_d=0, usd_d=0.2,
                                             usd_avg7=0.2, calls_avg7=10, p50_d=1000, p95_d=2000, in_tok_d=1,
                                             out_tok_d=1)],
                 priciest=[], slowest=[], errors=[], empty=[], unpriced=[]),
        memory=dict(totals=[dict(state="active", n=10)], new=[], retired=[], facts=[], merges=[], vectors=[],
                    dupes=[], stale_unused=0),
        health=dict(checks=24, red=0, yellow=0, canary_failed=0, fallbacks=0,
                    latest=dict(at="12-10 08:07", status="green", canary_ok=True, canary_ms=212, fallbacks=0, age_h=0.9,
                                signals=[dict(key="embed_canary", level="red", fired=False, value=0, limit=0),
                                         dict(key="used_share", level="yellow", fired=False, value=0.103, limit=0.05),
                                         dict(key="quiet", level="info", fired=False, value=6, limit=None)])),
        retrieval=dict(by_policy=[dict(policy="CHAT_AMBIENT", runs=10, partial=0, avg_ms=1, avg_selected=3,
                                       no_hit=0)], retrievers=[], chats=[]),
        quality=dict(drafts=[], feedback=[], predictions=[], hit=[], experiments=[]),
        jobs=[dict(name="Napi összefoglaló", when="02:20", ok=True, evidence="x")],
        logs=dict(groups=[], dropped=[], pods=[]),
        other=dict(pause=[], running="1.0.0", latest="1.0.0", devices=[], sleep_days_14=10, min_sleep_days=4,
                   health_days_14=10, leaks=[]))


class MaskTest(unittest.TestCase):
    def test_masks_numbers_keeps_dates_and_times(self):
        out = collect.mask("2026-12-09 21:02 súly 82,5 kg, kcal: 1843, 8/10, 34 éves")
        self.assertIn("2026-12-09", out)
        self.assertIn("21:02", out)
        for n in ("82", "1843", "8/10", "34"):
            self.assertNotIn(n, out)

    def test_removes_ids_and_shortens(self):
        out = collect.mask("id 6b3e5efd-d3d5-458a-95b7-a98b1ca16401 " + "a" * 300, 50)
        self.assertNotIn("6b3e5efd", out)
        self.assertLessEqual(len(out), 50)

    def test_shortening_never_cuts_a_date_or_time_in_half(self):
        text = "aaaa 2026-12-09 bbbb 21:02 cccc 9:15 " + "d" * 20
        for n in range(2, len(text) + 1):
            out = collect.mask(text, n)
            self.assertLessEqual(len(out), n)
            self.assertNotRegex(collect.KEEP.sub("", out), r"\d", f"n={n}: {out}")


class PrivacyCheckTest(unittest.TestCase):
    def bad(self, text):
        return check_privacy.check(f"<span class='q'>{render.e(text)}</span>")[1]

    def test_escaped_punctuation_is_not_a_number(self):
        self.assertEqual(self.bad("it's \"ok\" & 2026-12-09 21:02"), [])

    def test_real_numbers_still_fail(self):
        for text in ("súly 82", "it's 82", "2026-…", "&#x27;"):
            self.assertEqual(self.bad(text), [text])


class GuardTest(unittest.TestCase):
    def test_sql_refuses_writes(self):
        for q in ("DELETE FROM x", "update x set a=1", "INSERT INTO x VALUES (1)", "drop table x"):
            with self.assertRaises(ValueError):
                collect.sql(q)


class SignalTest(unittest.TestCase):
    def test_all_good_is_green(self):
        self.assertEqual(render.headline(render.signals(base_data()))[0], "green")

    def test_broken_source_is_red(self):
        d = base_data()
        d["memory"] = {"_error": "boom"}
        self.assertEqual(render.headline(render.signals(d))[0], "red")

    def test_missed_job_is_red(self):
        d = base_data()
        d["jobs"][0]["ok"] = False
        self.assertEqual(render.headline(render.signals(d))[0], "red")

    def test_cost_jump_is_yellow(self):
        d = base_data()
        d["llm"]["days"][-1]["usd"] = 1.5
        self.assertEqual(render.headline(render.signals(d))[0], "yellow")

    def test_memory_health_red_is_red_and_says_what_in_plain_words(self):
        d = base_data()
        d["health"]["latest"]["status"] = "red"
        d["health"]["latest"]["signals"][0]["fired"] = True
        sig = render.signals(d)
        self.assertEqual(render.headline(sig)[0], "red")
        self.assertTrue(any("próbahívás" in text for _, _, text in sig))

    def test_memory_health_yellow_is_yellow(self):
        d = base_data()
        d["health"]["latest"]["status"] = "yellow"
        d["health"]["latest"]["signals"][1]["fired"] = True
        self.assertEqual(render.headline(render.signals(d))[0], "yellow")

    def test_no_memory_health_check_in_a_day_is_red(self):
        d = base_data()
        d["health"] = dict(checks=0, red=0, yellow=0, canary_failed=0, fallbacks=0, latest=None)
        self.assertEqual(render.headline(render.signals(d))[0], "red")
        self.assertIn("egyetlen önellenőrzés sem futott", render.render(d)[3])

    def test_memory_health_recovered_during_the_day_is_yellow(self):
        d = base_data()
        d["health"]["red"] = 2
        self.assertEqual(render.headline(render.signals(d))[0], "yellow")

    def test_report_without_the_health_source_still_renders(self):
        d = base_data()
        del d["health"]
        self.assertEqual(render.headline(render.signals(d))[0], "green")
        self.assertIn("még nincs ilyen adat", render.render(d)[3])

    def test_memory_health_section_lists_every_signal_and_passes_the_privacy_check(self):
        page = render.render(base_data())[3]
        self.assertIn("A memória egészsége", page)
        self.assertIn("A válaszok a megmutatott emlékek kis részét használják", page)
        self.assertIn("0.10", page)
        self.assertEqual(check_privacy.check(page)[1], [])

    def test_renders_html_with_summary(self):
        page = render.render(base_data(), "Első bekezdés.\n\nMásodik.")[3]
        self.assertIn("Első bekezdés.", page)
        self.assertIn("class='tiles'", page)


if __name__ == "__main__":
    unittest.main()
