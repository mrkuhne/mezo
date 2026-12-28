package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.boop.port.BoopCapacityPort;
import io.mrkuhne.mezo.feature.boop.service.BoopScores.Scores;
import io.mrkuhne.mezo.feature.boop.service.BoopVerdictWriter.Conflict;
import io.mrkuhne.mezo.feature.train.service.SportKindNames;
import java.time.LocalTime;
import java.util.List;
import java.util.Locale;
import java.util.stream.Collectors;

/**
 * The Boop brief prompt (Boop S3, mezo-r36n9.7). The system prompt is fixed and starts with
 * {@link #MARKER} — {@code FakeCompanionLlm} mirrors it literally (no import back into boop) to
 * answer deterministically. The user message carries the day's COMPUTED numbers; the model is told
 * not to score, only to put the scores into words. Missing data is written as "nincs adat" so the
 * model can say so instead of inventing a number.
 */
final class BoopPrompts {

    /** First token of the system prompt; FakeCompanionLlm keys its canned answer on it. */
    static final String MARKER = "BOOP_BRIEF_V1";

    private static final String NO_DATA = "nincs adat";

    static final String SYSTEM_PROMPT = MARKER + """
        : Te vagy Boop, a felhasználó reggeli társa egy egészség-alkalmazásban. A felhasználót
        tegezed, melegen és közvetlenül beszélsz, szakszavak nélkül, magyarul. A pontszámokat már
        kiszámoltuk — NE számolj és NE pontozz újra, csak mondd el szavakkal, mit jelentenek.
        Soha ne találj ki számot: ha egy adatnál "nincs adat" áll, mondd ki egyszerűen, hogy erről
        nincs adatod. Ha a [Regeneráció] sor szerint nincs elég
        adat, a forma címe pontosan "Ma még nincs elég adatom", a mondat pedig mondja ki, mi hiányzik.
        A regeneráció pontszámát és a pontokat soha ne írd le számmal, mert napközben változhatnak.
        Minden mutatónál a headline legfeljebb 5 szó, a sentence legfeljebb 2 rövid mondat.
        A brief 2–4 rövid mondat a napról; mindegyikhez link: "sleep" (alvásról szól), "heart"
        (pulzusról szól), "day" (a nap programjáról szól), vagy null.
        A tonightTip egy mondat az esti lefekvésről; a nextMealTip egy mondat a következő
        étkezésről, vagy null, ha ma már nincs mit mondani.
        Válaszolj KIZÁRÓLAG egyetlen JSON objektummal, pontosan ebben a formában:
        {"forma":{"headline":"...","sentence":"..."},"alvas":{"headline":"...","sentence":"..."},
         "mozgas":{"headline":"...","sentence":"..."},"fuel":{"headline":"...","sentence":"..."},
         "pulzus":{"headline":"...","sentence":"..."},
         "brief":[{"text":"...","link":"sleep"}],"tonightTip":"...","nextMealTip":"...",
         "capacityReason":"..."}
        A [Kapacitás] sor a nap terheléséről szól: az ítéletet (laza, rendben, szoros, túl sok) és
        a számokat már kiszámoltuk. A capacityReason egyetlen rövid mondat az okról; csak a megadott
        okot fogalmazd át, új számot vagy új okot ne tegyél hozzá. Ha nincs [Kapacitás] sor, hagyd el.""";

    private final int stepsGoal;

    BoopPrompts(int stepsGoal) {
        this.stepsGoal = stepsGoal;
    }

    /**
     * The Regeneráció line (mezo-r36n9.288.21): the word of the score and which way each signal pulled — never the
     * number, which can move at any open while these words stay cached.
     */
    static String regeneracio(Scores s) {
        StringBuilder b = new StringBuilder("[Regeneráció] ").append(switch (s.state()) {
            case "good" -> "jó";
            case "okay" -> "átlagos";
            case "tired" -> "fáradt";
            default -> "nincs elég adat";
        });
        BoopRegeneracio.Result r = s.regeneracio();
        if (r != null) {
            if (r.state() == BoopRegeneracio.State.ESTIMATE) {
                b.append(" (becslés, a tegnapi éjszaka és a mai pulzus hiányzik)");
            }
            for (BoopRegeneracio.Contributor c : r.contributors()) {
                b.append("; ").append(c.label()).append(": ").append(c.detail());
                if (c.points() != null && c.points() != 0) {
                    b.append(c.points() > 0 ? " (felfelé húzza)" : " (lefelé húzza)");
                }
            }
            if (r.warning() != null) {
                b.append("; több jel egyszerre tér el a szokásostól, visszavenni érdemes (nem diagnózis)");
            }
        }
        return b.append('\n').toString();
    }

    /**
     * The Terhelés line (mezo-r36n9.288.2): the band from Regeneráció and where the day stands against it — never
     * the exact %, which grows during the day while these words stay cached (the ring shows the live number).
     */
    static String terheles(BoopTerheles.Terheles t) {
        StringBuilder b = new StringBuilder("[Terhelés] ");
        if (t == null || t.score() == null) {
            b.append(NO_DATA);
        } else {
            b.append(t.score() > 100 ? "kemény napnál is több" : t.score() >= 70 ? "erős nap" : t.score() >= 35
                ? "közepes nap" : "könnyű nap").append(" (a pontos százalékot ne írd, napközben nő)");
        }
        if (t != null && t.targetMin() != null) {
            b.append(", mai cél ").append(t.targetMin()).append('–').append(t.targetMax()).append(" %");
            if (t.score() != null) {
                b.append(switch (t.state()) {
                    case "under" -> ", eddig a cél alatt";
                    case "over" -> ", a cél fölött";
                    default -> ", a célsávban";
                });
            }
        } else {
            b.append(", mai cél: még nincs (ma nincs elég adat a regenerációhoz)");
        }
        if (t != null && t.week() != null) {
            b.append(", az elmúlt 7 nap terhelése ").append(switch (t.week().state()) {
                case "less" -> "a szokásosnál kevesebb";
                case "more" -> "a szokásosnál több";
                default -> "a szokásos";
            }).append(" (tájékoztatás, nem sérülésveszély)");
        }
        return b.append('\n').toString();
    }

    /** The measurements' verdict in words (mezo-r36n9.573): the model kept calling average days tired ones. */
    private static String osszkep(String state) {
        String word = switch (state) {
            case "good" -> "jó: nem fáradt";
            case "okay" -> "átlagos: se nem fáradt, se nem kiemelkedő";
            case "tired" -> "fáradt";
            default -> null;
        };
        return word == null ? "" : "[Összkép a mérésekből] " + word + '\n';
    }

    /** Last night with both comparisons already made (mezo-r36n9.573); the usual is the Regeneráció line's. */
    private static String sleepLength(BoopDay d) {
        int night = d.sleep().totalMin();
        StringBuilder b = new StringBuilder(RuleVerdicts.duration(night));
        if (night <= 0) {
            return b.toString();
        }
        if (d.sleepTargetMin() > 0) {
            b.append(": a célnál (").append(RuleVerdicts.duration(d.sleepTargetMin())).append(") ")
                .append(versus(night - d.sleepTargetMin()));
        }
        d.regen().previousNights().stream().filter(m -> m > 0).mapToInt(Integer::intValue).average()
            .ifPresent(avg -> {
                int usual = (int) Math.round(avg);
                b.append(d.sleepTargetMin() > 0 ? ", " : ": ").append("az előző napok átlagánál (")
                    .append(RuleVerdicts.duration(usual)).append(") ").append(versus(night - usual));
            });
        return b.toString();
    }

    private static String versus(int diffMin) {
        return diffMin == 0 ? "se több, se kevesebb"
            : RuleVerdicts.duration(Math.abs(diffMin)) + (diffMin > 0 ? " több" : " kevesebb");
    }

    private static String yesterdayTraining(BoopDay d) {
        if (d.yesterdayLoad() == null) {
            return NO_DATA;
        }
        int minutes = d.yesterdayLoad().minutes();
        if (minutes <= 0) {
            return d.movements().yesterday().isEmpty() ? "nincs rögzített edzés" : "nem volt edzésnek számító mozgás";
        }
        return minutes + (d.movements().yesterday().isEmpty() ? " perc edzés" : " perc edzés összesen, a sporttal együtt");
    }

    String context(BoopDay d, Scores s, LocalTime now, Conflict conflict) {
        return context(d, s, now, conflict, null);
    }

    String context(BoopDay d, Scores s, LocalTime now, Conflict conflict, BoopCapacityPort.View capacity) {
        StringBuilder b = new StringBuilder();
        b.append("[Idő] ").append(d.date()).append(' ').append(RuleVerdicts.hhmm(now)).append('\n');
        b.append(regeneracio(s));
        b.append(osszkep(s.state()));

        b.append("[Alvás] pontszám ").append(score(s.alvas()));
        if (d.sleep() == null) {
            b.append(", ma éjjel: ").append(NO_DATA);
        } else {
            BoopDay.Sleep n = d.sleep();
            if (n.bedtime() != null && n.wakeup() != null) {
                b.append(", ").append(n.bedtime()).append("–").append(n.wakeup());
            }
            b.append(", ").append(sleepLength(d))
                .append(", mélyalvás ").append(n.deepMin() == null ? NO_DATA : n.deepMin() + " perc")
                .append(", szokásos mélyalvás ").append(d.baselineDeepMin() == null ? NO_DATA
                    : Math.round(d.baselineDeepMin()) + " perc")
                .append(", minőség ").append(n.quality() == null ? NO_DATA : n.quality() + "/10");
        }
        b.append('\n');

        b.append("[Pulzus] pontszám ").append(score(s.pulzus()))
            .append(d.regen().nightPulse() ? ", éjszakai ma " : ", nyugalmi ma ").append(d.restingHr() == null ? NO_DATA : d.restingHr() + " bpm")
            .append(", szokásos ").append(d.baselineRestingHr() == null ? NO_DATA
                : Math.round(d.baselineRestingHr()) + " bpm")
            .append('\n');

        b.append(terheles(s.terheles()));

        b.append("[Mozgás] pontszám ").append(score(s.mozgas()))
            // mezo-r36n9.573: today's steps were read as yesterday's when the two shared one unlabelled line
            .append(", ma eddig ").append(d.steps() == null ? "lépés: " + NO_DATA : d.steps() + " lépés")
            .append(" (mai cél ").append(stepsGoal).append("); tegnap: ").append(yesterdayTraining(d)).append('\n');

        b.append("[Étkezés] pontszám ").append(score(s.fuel()))
            .append(", eddig ").append(d.kcalSoFar()).append(" kcal / cél ")
            .append(d.kcalTarget() <= 0 ? NO_DATA : d.kcalTarget() + " kcal")
            .append(", fehérje ").append(d.proteinG()).append(" g / cél ")
            .append(d.proteinTarget() <= 0 ? NO_DATA : d.proteinTarget() + " g")
            .append('\n');
        List<BoopDay.Meal> meals = d.meals() == null ? List.of() : d.meals();
        b.append("[Étkezések] ").append(meals.isEmpty() ? NO_DATA : meals.stream()
            .map(m -> RuleVerdicts.hhmm(m.time()) + " " + m.title() + (m.logged() ? " (megvolt)" : " (tervezett)"))
            .collect(Collectors.joining(", "))).append('\n');

        BoopDay.Session session = d.session();
        b.append("[Edzés] ").append(session == null ? "ma nincs tervezett edzés"
            : session.title() + (session.time() == null ? "" : " " + RuleVerdicts.hhmm(session.time()))
                + (session.done() ? " (megvolt" + (session.doneMinutes() == null ? "" : ", " + session.doneMinutes()
                    + " perc") + ")" : ""))
            .append('\n');
        // a sport done by a log stands below with its details; one only the watch saw is told here
        String planned = d.sport().stream()
            .filter(sp -> !sp.done() || d.movements().today().stream()
                .noneMatch(m -> m.startsWith(SportKindNames.of(sp.sport()))))
            .map(sp -> SportKindNames.of(sp.sport()) + (sp.time() == null ? "" : " " + RuleVerdicts.hhmm(sp.time()))
                + (sp.done() ? " (megvolt)" : ""))
            .collect(Collectors.joining(", "));
        if (!planned.isEmpty()) {
            b.append("[Sport] ma tervezett: ").append(planned).append('\n');
        }
        if (!d.movements().today().isEmpty()) {
            b.append("[Elvégzett mozgás ma] ").append(String.join("; ", d.movements().today())).append('\n');
        }
        if (!d.movements().yesterday().isEmpty()) {
            b.append("[Elvégzett mozgás tegnap] ").append(String.join("; ", d.movements().yesterday())).append('\n');
        }
        b.append("[Naptár] ").append(calendar(d)).append('\n');
        if (conflict != null) {
            b.append("[Ütközés] ").append(conflict.text()).append('\n');
        }
        if (capacity != null) {
            b.append("[Kapacitás] ítélet ").append(capacity.verdict().equals("tulSok") ? "túl sok" : capacity.verdict())
                .append(capacity.reasonFacts() == null || capacity.reasonFacts().isBlank() ? ""
                    : ", ok: " + capacity.reasonFacts())
                .append(capacity.calendarKnown() ? "" : " (a naptárról nincs adat)").append('\n');
        }
        b.append("[Lefekvési cél] ").append(RuleVerdicts.hhmm(d.bedtimeTarget())).append('\n');
        if (d.seasonRules() != null && !d.seasonRules().isBlank()) {
            // Boop B6 Évad S2: the season's rules (goal, days, kcal, recipe / NOVA rule, sleep need) as [Évad] lines
            b.append(d.seasonRules().strip()).append('\n');
        }
        if (d.recovery() != null) {
            b.append("[Kímélő mód] ").append(d.recovery().reason()).append(", ")
                .append(d.recovery().day()).append(". nap\n");
        }
        BoopDay.Intention intention = d.intention();
        if (intention != null && intention.creed() != null && !intention.creed().isBlank()) {
            b.append("[Szándék] ").append(intention.creed()).append('\n');
        }
        if (intention != null && intention.foci() != null && !intention.foci().isEmpty()) {
            b.append("[Mai fókusz] ").append(String.join("; ", intention.foci())).append('\n');
        }
        return b.toString();
    }

    /**
     * Count, time spans and busy density only — never an event title: the model needs when the day
     * is full, not what the meetings are about (titles are private and would also land in the LLM
     * log). The conflict itself comes from the rules.
     */
    private static String calendar(BoopDay d) {
        List<BoopDay.CalendarItem> timed = RuleVerdicts.timedEvents(d);
        if (timed.isEmpty()) {
            return "ma nincs időponthoz kötött esemény";
        }
        long busy = d.calendar().busySlots().stream().filter(Boolean::booleanValue).count();
        return timed.size() + " esemény: " + timed.stream()
            .map(e -> RuleVerdicts.hhmm(e.start()) + "–" + RuleVerdicts.hhmm(e.end()))
            .collect(Collectors.joining(", "))
            + String.format(Locale.ROOT, " (foglalt %d perc 06:00 és 24:00 között)", busy * BoopDay.SLOT_MINUTES);
    }

    private static String score(Integer v) {
        return v == null ? NO_DATA : String.format(Locale.ROOT, "%d/100", v);
    }
}
