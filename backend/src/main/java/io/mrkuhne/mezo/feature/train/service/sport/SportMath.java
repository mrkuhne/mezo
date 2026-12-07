package io.mrkuhne.mezo.feature.train.service.sport;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

/**
 * The numbers of the Sport area's load, body and shoulder views from plain facts (Boop Sport S2, mezo-r36n9.202).
 * Pure and deterministic — the golden test pins a fixture week. Rules: {@link SportLoadRule} (load),
 * {@link SportMuscleTable} (sport heat); gym heat = the session's load split over its muscles by share of done
 * working sets. Each layer's level is its value ÷ the layer's top muscle; {@code together} = (gym + sport) ÷ the top
 * combined muscle — one scale, so the three views of the phone's body map never disagree.
 */
public final class SportMath {

    private SportMath() {
    }

    /** One done working set: its muscle token and the RIR it counts with (logged, else the exercise's target). */
    public record GymSet(String muscle, Integer rir) {
    }

    /** One done gym session. */
    public record GymSession(LocalDate date, int minutes, List<GymSet> sets) {
    }

    /** One logged sport session. */
    public record SportSession(LocalDate date, String sport, BigDecimal rpe, Integer intensity, Integer durationMin,
                               Integer shoulderStrain) {
    }

    /** One muscle's heat. */
    public record MuscleHeat(String muscle, int gymLoad, int sportLoad, double gym, double sport, double together) {
    }

    /** One week's load. */
    public record LoadWeek(LocalDate weekStart, int sportLoad, int gymLoad, int sportSessions, int gymSessions,
                           int sportUnknown, int gymUnknown) {
    }

    public static Integer gymLoad(GymSession s) {
        return SportLoadRule.gym(SportLoadRule.gymSessionRpe(s.sets().stream().map(GymSet::rir).toList()),
            s.minutes());
    }

    public static Integer sportLoad(SportSession s) {
        return SportLoadRule.sport(s.rpe(), s.intensity(), s.durationMin());
    }

    /** The week's load from its sessions (callers pass only that week's). */
    public static LoadWeek loadWeek(LocalDate weekStart, List<GymSession> gym, List<SportSession> sport) {
        int gymLoad = 0;
        int gymUnknown = 0;
        for (GymSession g : gym) {
            Integer l = gymLoad(g);
            if (l == null) {
                gymUnknown++;
            } else {
                gymLoad += l;
            }
        }
        int sportLoad = 0;
        int sportUnknown = 0;
        for (SportSession s : sport) {
            Integer l = sportLoad(s);
            if (l == null) {
                sportUnknown++;
            } else {
                sportLoad += l;
            }
        }
        return new LoadWeek(weekStart, sportLoad, gymLoad, sport.size(), gym.size(), sportUnknown, gymUnknown);
    }

    /** Per-muscle heat, hottest together first (ties: muscle name). */
    public static List<MuscleHeat> body(List<GymSession> gym, List<SportSession> sport) {
        Map<String, double[]> acc = new TreeMap<>(); // muscle → [gym, sport]
        for (GymSession g : gym) {
            Integer load = gymLoad(g);
            List<GymSet> placed = g.sets().stream().filter(s -> s.muscle() != null && !s.muscle().isBlank()).toList();
            if (load == null || placed.isEmpty()) {
                continue;
            }
            // Split over ALL done working sets; a set with no known muscle takes its share with it (never moved).
            double perSet = (double) load / g.sets().size();
            placed.forEach(s -> acc.computeIfAbsent(s.muscle(), k -> new double[2])[0] += perSet);
        }
        for (SportSession s : sport) {
            Integer load = sportLoad(s);
            if (load == null) {
                continue;
            }
            SportMuscleTable.weights(s.sport())
                .forEach((muscle, w) -> acc.computeIfAbsent(muscle, k -> new double[2])[1] += w * load);
        }
        double topGym = acc.values().stream().mapToDouble(v -> v[0]).max().orElse(0);
        double topSport = acc.values().stream().mapToDouble(v -> v[1]).max().orElse(0);
        double topBoth = acc.values().stream().mapToDouble(v -> v[0] + v[1]).max().orElse(0);
        List<MuscleHeat> out = new ArrayList<>();
        acc.forEach((muscle, v) -> out.add(new MuscleHeat(muscle, (int) Math.round(v[0]), (int) Math.round(v[1]),
            level(v[0], topGym), level(v[1], topSport), level(v[0] + v[1], topBoth))));
        out.sort(Comparator.comparingDouble(MuscleHeat::together).reversed().thenComparing(MuscleHeat::muscle));
        return out;
    }

    /** One muscle's fatigue right now (0..1) and its gym and sport shares (they add up to {@code fatigue}). */
    public record Recovery(String muscle, double fatigue, double gymPart, double sportPart) {
    }

    /** Half-life of a gym session's load on its muscles, hours. */
    public static final double GYM_HALF_LIFE_H = 48;
    /** Half-life of a sport session's load on its muscles, hours. */
    public static final double SPORT_HALF_LIFE_H = 36;
    /**
     * One hard sport session's load on a muscle at full weight (RPE × minutes: ~7 × 100). Tuned read-only on the
     * owner's last month (2026-12-07: volleyball sessions ~720).
     */
    public static final double SPORT_REFERENCE = 700;

    /**
     * One hard gym session's load on a muscle (its share of RPE × minutes). Tuned read-only on the owner's last month
     * (2026-12-07: large groups p75 ~250–390 per session, small groups ~110–190).
     */
    public static double gymReference(String muscle) {
        String m = muscle == null ? "" : muscle;
        boolean large = m.startsWith("back") || m.startsWith("quad") || m.startsWith("ham") || m.startsWith("glute")
            || m.startsWith("chest");
        return large ? 250 : 150;
    }

    /**
     * How tired each muscle is at {@code now}: every done gym session and logged sport session adds its per-muscle load
     * (the same split as {@link #body}), decaying by its half-life from noon of its day; ÷ the muscle's one-hard-session
     * reference per layer; summed and capped at 1 (the two parts shrink in proportion when capped). Sessions after
     * {@code now}'s day are ignored. Muscles that round to 0.00 are left out; most tired first (ties: muscle name).
     */
    public static List<Recovery> recovery(List<GymSession> gym, List<SportSession> sport, LocalDateTime now) {
        Map<String, double[]> acc = new TreeMap<>(); // muscle → [gym part, sport part]
        for (GymSession g : gym) {
            Integer load = gymLoad(g);
            double decay = decay(g.date(), now, GYM_HALF_LIFE_H);
            if (load == null || decay <= 0 || g.sets().isEmpty()) {
                continue;
            }
            double perSet = (double) load / g.sets().size();
            g.sets().stream().filter(st -> st.muscle() != null && !st.muscle().isBlank())
                .forEach(st -> acc.computeIfAbsent(st.muscle(), k -> new double[2])[0]
                    += perSet * decay / gymReference(st.muscle()));
        }
        for (SportSession s : sport) {
            Integer load = sportLoad(s);
            double decay = decay(s.date(), now, SPORT_HALF_LIFE_H);
            if (load == null || decay <= 0) {
                continue;
            }
            SportMuscleTable.weights(s.sport()).forEach((muscle, w) ->
                acc.computeIfAbsent(muscle, k -> new double[2])[1] += w * load * decay / SPORT_REFERENCE);
        }
        List<Recovery> out = new ArrayList<>();
        acc.forEach((muscle, v) -> {
            double total = v[0] + v[1];
            if (total < 0.005) {
                return;
            }
            double scale = total > 1 ? 1 / total : 1;
            double gymPart = round2(v[0] * scale);
            double fatigue = round2(Math.min(1, total));
            // The sport part is the rest, so the two parts always add up to the rounded fatigue.
            double sportPart = v[1] <= 0 ? 0 : round2(Math.max(0, fatigue - gymPart));
            out.add(new Recovery(muscle, fatigue, gymPart, sportPart));
        });
        out.sort(Comparator.comparingDouble(Recovery::fatigue).reversed().thenComparing(Recovery::muscle));
        return out;
    }

    /** 0.5^(hours since noon of {@code day} ÷ half-life); 1 before noon of today; 0 for a day after today. */
    static double decay(LocalDate day, LocalDateTime now, double halfLifeHours) {
        if (day == null || day.isAfter(now.toLocalDate())) {
            return 0;
        }
        double hours = Math.max(0, Duration.between(day.atTime(12, 0), now).toMinutes() / 60.0);
        return Math.pow(0.5, hours / halfLifeHours);
    }

    private static double round2(double v) {
        return BigDecimal.valueOf(v).setScale(2, RoundingMode.HALF_UP).doubleValue();
    }

    /** Sport sessions that add no heat: unknown load or a kind with no muscle row. */
    public static int sportWithoutHeat(List<SportSession> sport) {
        return (int) sport.stream()
            .filter(s -> sportLoad(s) == null || SportMuscleTable.weights(s.sport()).isEmpty())
            .count();
    }

    /** The average shoulder strain of the sessions that carry one, one decimal; {@code null} when none does. */
    public static BigDecimal shoulderAverage(List<SportSession> sport) {
        List<Integer> v = sport.stream().map(SportSession::shoulderStrain).filter(x -> x != null).toList();
        if (v.isEmpty()) {
            return null;
        }
        int sum = v.stream().mapToInt(Integer::intValue).sum();
        return BigDecimal.valueOf(sum).divide(BigDecimal.valueOf(v.size()), 1, RoundingMode.HALF_UP);
    }

    private static double level(double value, double top) {
        if (top <= 0 || value <= 0) {
            return 0;
        }
        return BigDecimal.valueOf(Math.min(1.0, value / top)).setScale(2, RoundingMode.HALF_UP).doubleValue();
    }
}
