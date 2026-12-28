package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.train.entity.json.MesoContextJson;
import io.mrkuhne.mezo.feature.train.entity.json.MesoReportJson;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * The closed run's frozen report and context as labelled Hungarian lines for the end-of-run review
 * (mezo-r36n9.573). Each line says what it really measures, differences are computed here, a missing value is left
 * out (never a zero), and no field name ever reaches the model.
 */
final class MesoReviewFacts {

    private MesoReviewFacts() {
    }

    static String of(MesoReportJson report, MesoContextJson context) {
        StringBuilder sb = new StringBuilder();
        MesoContextJson.Totals totals = context == null ? null : context.totals();
        if (totals != null && totals.daysTotal() != null) {
            sb.append("A futam ").append(totals.daysTotal()).append(" napig tartott.\n");
        }
        sb.append("\nEDZÉSEREDMÉNYEK\n");
        if (report == null) {
            sb.append("nincs adat\n");
        } else {
            adherence(sb, report.adherence());
            volume(sb, report.volume());
            strength(sb, report.strength());
            records(sb, report.records());
        }
        sb.append("\nÉLETMÓD (amit egy sor nem tartalmaz, arról nincs adat; az átlag csak a mért napoké, "
            + "a teljes futam átlaga minden mért nap átlaga, nem a heti átlagoké; a sport és a futás külön napló, a "
            + "konditermi edzések nincsenek bennük; hangulatról nincs adat)\n");
        if (context == null) {
            sb.append("nincs adat\n");
            return sb.toString();
        }
        if (totals != null) {
            line(sb, "A teljes futam", lifestyle(totals.sleepAvgH(), null, totals.kcalAvg(), null,
                totals.mealCoverageDays(), null, totals.energyAvg(), totals.stressAvg(), totals.weightChangeKg(),
                totals.sportMinutes(), totals.sportSessions(), totals.runSessions(), null));
        }
        if (context.weeks() != null) {
            for (MesoContextJson.Week w : context.weeks()) {
                line(sb, w.week() + ". hét", lifestyle(w.sleepAvgH(), w.sleepQualityAvg(), w.kcalAvg(),
                    w.kcalTargetAvg(), w.mealCoverageDays(), w.waterAvgMl(), w.energyAvg(), w.stressAvg(),
                    w.weightDeltaKg(), w.sportMinutes(), w.sportSessions(), w.runSessions(), w.gymRpeAvg()));
            }
            sb.append("Késői zárásnál az utolsó hét 7 napnál hosszabb időszakot is fedhet.\n");
        }
        return sb.toString();
    }

    private static void line(StringBuilder sb, String head, List<String> parts) {
        sb.append(head).append(": ").append(parts.isEmpty() ? "nincs adat" : String.join("; ", parts)).append('\n');
    }

    private static List<String> lifestyle(Double sleepH, Double sleepQuality, Double kcal, Double kcalTarget,
                                          Double mealDays, Double waterMl, Double energy, Double stress,
                                          Double weightKg, Double sportMin, Double sport, Double runs, Double rpe) {
        List<String> parts = new ArrayList<>();
        add(parts, "alvás átlaga ", sleepH, " óra");
        add(parts, "alvásminőség átlaga ", sleepQuality, "/10");
        if (mealDays != null) {
            parts.add("étkezés " + num(mealDays) + " napon volt naplózva");
        }
        if (kcal != null) {
            parts.add("napi kalória átlaga " + num(kcal) + " kcal"
                + (kcalTarget == null ? "" : " (cél " + num(kcalTarget) + " kcal)"));
        }
        add(parts, "napi víz átlaga ", waterMl, " ml");
        add(parts, "energiaszint átlaga ", energy, "/10");
        add(parts, "stressz átlaga ", stress, "/10");
        if (weightKg != null) {
            parts.add("mért súlyváltozás " + signed(weightKg) + " kg (csak az egymást követő mért napok "
                + "különbségeinek összege, nem a teljes súlyváltozás)");
        }
        if (sport != null) {
            parts.add("konditermen kívüli sport " + num(sport) + " alkalom"
                + (sportMin == null ? "" : ", összesen " + num(sportMin) + " perc"));
        }
        if (runs != null) {
            parts.add("futás " + num(runs) + " alkalom");
        }
        if (rpe != null) {
            parts.add("sport- és futásedzések átlagos nehézsége (RPE) " + num(rpe)
                + " (a konditermi edzés nincs benne)");
        }
        return parts;
    }

    private static void add(List<String> parts, String label, Double value, String unit) {
        if (value != null) {
            parts.add(label + num(value) + unit);
        }
    }

    private static void adherence(StringBuilder sb, MesoReportJson.Adherence a) {
        if (a == null) {
            return;
        }
        sb.append("Konditermi edzések: ").append(a.plannedSessions()).append(" tervezettből ")
          .append(a.completedSessions()).append(" elvégezve");
        if (a.completionPct() != null) {
            sb.append(" (").append(a.completionPct()).append("%)");
        }
        sb.append("; ").append(a.plannedWeeks()).append(" tervezett hétből ").append(a.completedWeeks())
          .append(" hét teljesült.\n");
    }

    private static void volume(StringBuilder sb, MesoReportJson.VolumeArcJson v) {
        if (v == null || v.muscles() == null || v.muscles().isEmpty()) {
            return;
        }
        sb.append("Heti sorozatszám izomcsoportonként (elvégzett / tervezett):\n");
        for (var m : v.muscles()) {
            List<String> weeks = new ArrayList<>();
            for (var w : m.weeks()) {
                weeks.add(w.week() + ". hét " + (w.actual() == null ? "nincs adat" : w.actual())
                    + " / " + (w.planned() == null ? "nincs terv" : w.planned()));
            }
            sb.append("  ").append(m.muscle()).append(": ").append(String.join(", ", weeks)).append('\n');
        }
    }

    private static void strength(StringBuilder sb, List<MesoReportJson.StrengthDelta> strength) {
        if (strength == null || strength.isEmpty()) {
            sb.append("Erőváltozás: nincs két összehasonlítható hét.\n");
            return;
        }
        sb.append("Erőváltozás gyakorlatonként (az első és az utolsó edzett hét legjobb szettje):\n");
        for (var s : strength) {
            List<String> parts = new ArrayList<>();
            parts.add(s.firstWeek() + ". hét " + set(s.firstTopKg(), s.firstTopReps()) + ", " + s.lastWeek()
                + ". hét " + set(s.lastTopKg(), s.lastTopReps()));
            if (s.deltaKg() != null) {
                parts.add("a legjobb szett súlyának változása " + signed(s.deltaKg()) + " kg");
            }
            if (s.firstE1rm() != null && s.lastE1rm() != null) {
                parts.add("becsült egyismétléses maximum " + num(s.firstE1rm()) + " kg-ról " + num(s.lastE1rm())
                    + " kg-ra: " + signed(s.lastE1rm() - s.firstE1rm()) + " kg"
                    + (s.deltaPct() == null ? "" : " (" + signed(s.deltaPct()) + "%)"));
            }
            sb.append("  ").append(s.exerciseName()).append(": ").append(String.join("; ", parts)).append('\n');
        }
    }

    private static String set(Double kg, Integer reps) {
        return (kg == null ? "saját testsúly" : num(kg) + " kg") + " × " + reps;
    }

    private static void records(StringBuilder sb, MesoReportJson.Records r) {
        if (r == null || r.medalCount() == null) {
            return;
        }
        sb.append("Új rekordok száma: ").append(r.medalCount());
        if (r.top() == null || r.top().isEmpty()) {
            sb.append('\n');
            return;
        }
        sb.append(" (alább csak a kiemeltek, gyakorlatonként és fajtánként a legjobb)\n");
        // one lift climbing in steps fills the whole highlight list; the review took the steps for separate records
        Map<String, MesoReportJson.RecordHighlight> best = new LinkedHashMap<>();
        for (var h : r.top()) {
            best.merge(h.exerciseName() + '|' + h.kind(), h, (a, b) ->
                b.value() != null && (a.value() == null || b.value() > a.value()) ? b : a);
        }
        for (var h : best.values()) {
            sb.append("  ").append(h.exerciseName()).append(", ").append(kind(h.kind())).append(", ")
              .append(h.date()).append(h.value() == null ? "" : ": " + num(h.value())).append('\n');
        }
    }

    private static String kind(String kind) {
        return switch (kind == null ? "" : kind.toLowerCase(java.util.Locale.ROOT).replace("_", "").replace("-", "")) {
            case "weight" -> "súlyrekord (kg)";
            case "repsatweight" -> "ismétlésrekord";
            case "e1rm" -> "becsült maximum rekordja (kg)";
            case "sessionvolume" -> "edzésvolumen-rekord (összes megmozgatott kg)";
            case "targethit" -> "kitűzött cél teljesítése";
            default -> "rekord";
        };
    }

    /** Hungarian decimal comma, no trailing zeros. */
    private static String num(double value) {
        return BigDecimal.valueOf(value).setScale(2, RoundingMode.HALF_UP).stripTrailingZeros().toPlainString()
            .replace('.', ',');
    }

    private static String signed(double value) {
        return (value > 0 ? "+" : "") + num(value);
    }
}
