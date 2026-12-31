package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.service.VolumeBands.Band;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.TreeMap;
import java.util.UUID;

/**
 * The block, week by week: what the weekly engine would do to a plan if every signal stayed green
 * (volume engine v2 S2, spec §6.3). Pure, no Spring/DB. Mirrors {@code WeekProposalService.build}: a deload
 * week halves every exercise, the week after restores them first and then takes the normal step. In a block that
 * alternates two weeks (mezo-r36n9.593) every week counts and halves its own exercises only, nothing grows before the
 * second round, and {@link AlternatingRaises} picks who grows.
 */
public final class VolumePath {
    private VolumePath() {}

    private static final String DELOAD = "Deload";

    /**
     * One counting exercise; {@code key} is a row id's string or {@code dayIndex:exerciseIndex}; {@code capExtra}
     * = the extra set-equivalents its technique set weighs against the caps ({@link TechniqueRules#capExtra});
     * {@code timesA} / {@code timesB} = how often its workout comes in an A and in a B week (one-week block: once).
     */
    public record Exercise(String key, String group, int dayIndex, int sets, int capExtra, int timesA, int timesB) {
        public Exercise(String key, String group, int dayIndex, int sets, int capExtra) {
            this(key, group, dayIndex, sets, capExtra, 1, 1);
        }

        public Exercise(String key, String group, int dayIndex, int sets) {
            this(key, group, dayIndex, sets, 0);
        }

        int times(String variant) {
            return WeekVariant.A.equals(variant) ? timesA : timesB;
        }
    }

    public record Group(PriorityTier tier, Band band) {}

    /**
     * {@code amounts} are the exercises as they stand in week {@code fromWeek}; {@code restoreTo} holds the
     * pre-deload amounts when {@code fromWeek} itself is a deload (else empty).
     */
    public record Input(int weeks, List<String> phaseCurve, int fromWeek, List<Exercise> amounts,
                        Map<String, Integer> restoreTo, Map<String, Group> groups, boolean deficit,
                        int stepEmphasize, int stepGrow, int stepDeficit, BigDecimal deloadFraction,
                        int exerciseCap, int sessionCap, boolean alternates) {
        /** A one-week block. */
        public Input(int weeks, List<String> phaseCurve, int fromWeek, List<Exercise> amounts,
                     Map<String, Integer> restoreTo, Map<String, Group> groups, boolean deficit,
                     int stepEmphasize, int stepGrow, int stepDeficit, BigDecimal deloadFraction,
                     int exerciseCap, int sessionCap) {
            this(weeks, phaseCurve, fromWeek, amounts, restoreTo, groups, deficit, stepEmphasize, stepGrow, stepDeficit,
                deloadFraction, exerciseCap, sessionCap, false);
        }
    }

    public record Week(int week, String phase, int total, Map<String, Integer> sets) {}

    public static List<Week> project(Input in) {
        List<Exercise> pathed = in.amounts().stream().filter(e -> in.groups().containsKey(e.group())).toList();
        Map<String, Integer> current = new LinkedHashMap<>();
        pathed.forEach(e -> current.put(e.key(), e.sets()));
        Map<String, Integer> preDeload = new HashMap<>(in.restoreTo());

        List<Week> out = new ArrayList<>();
        out.add(week(in, in.fromWeek(), pathed, current));
        for (int w = in.fromWeek() + 1; w <= in.weeks(); w++) {
            if (isDeload(in, w)) {
                preDeload = new HashMap<>(current);
                for (Exercise e : pathed) {
                    if (times(in, e, w) > 0) {
                        current.computeIfPresent(e.key(), (k, sets) -> Math.max(1, BigDecimal.valueOf(sets)
                            .multiply(in.deloadFraction()).setScale(0, RoundingMode.CEILING).intValue()));
                    }
                }
            } else {
                if (isDeload(in, w - 1)) {
                    preDeload.forEach((k, v) -> current.computeIfPresent(k, (kk, sets) -> Math.max(sets, v)));
                    preDeload = new HashMap<>();
                }
                if (!in.alternates()) {
                    step(in, pathed, current);
                } else if (Rounds.of(w) > 1) {
                    alternatingStep(in, w, pathed, current);
                }
            }
            out.add(week(in, w, pathed, current));
        }
        return out;
    }

    private static void step(Input in, List<Exercise> pathed, Map<String, Integer> current) {
        Map<String, List<Exercise>> byGroup = new TreeMap<>();
        pathed.forEach(e -> byGroup.computeIfAbsent(e.group(), k -> new ArrayList<>()).add(e));
        byGroup.forEach((group, rows) -> {
            Group g = in.groups().get(group);
            int sets = rows.stream().mapToInt(e -> current.get(e.key())).sum();
            if (g.tier() == PriorityTier.MAINTAIN || sets >= g.band().high()) {
                return;
            }
            int delta = Math.min(
                VolumeDecider.step(g.tier(), in.deficit(), in.stepEmphasize(), in.stepGrow(), in.stepDeficit()),
                g.band().high() - sets);
            Map<UUID, String> keyById = new HashMap<>();
            rows.forEach(e -> keyById.put(id(e.key()), e.key()));
            for (int i = 0; i < delta; i++) {
                List<SetSlots.Slot> slots = rows.stream()
                    .map(e -> SetSlots.Slot.of(id(e.key()), e.dayIndex(), current.get(e.key()), e.capExtra()))
                    .toList();
                Optional<UUID> pick = SetSlots.pickUp(slots, in.exerciseCap(), in.sessionCap());
                if (pick.isEmpty()) {
                    break;
                }
                current.merge(keyById.get(pick.get()), 1, Integer::sum);
            }
        });
    }

    private static void alternatingStep(Input in, int w, List<Exercise> pathed, Map<String, Integer> current) {
        Map<String, List<Exercise>> byGroup = new TreeMap<>();
        pathed.forEach(e -> byGroup.computeIfAbsent(e.group(), k -> new ArrayList<>()).add(e));
        byGroup.forEach((group, rows) -> {
            Group g = in.groups().get(group);
            if (g.tier() == PriorityTier.MAINTAIN) {
                return;
            }
            Map<UUID, String> keyById = new HashMap<>();
            rows.forEach(e -> keyById.put(id(e.key()), e.key()));
            AlternatingRaises.pick(rows.stream().map(e -> new AlternatingRaises.Row(id(e.key()), e.dayIndex(),
                    current.get(e.key()), e.capExtra(), times(in, e, w), times(in, e, w + 1))).toList(),
                VolumeDecider.step(g.tier(), in.deficit(), in.stepEmphasize(), in.stepGrow(), in.stepDeficit()),
                g.band().high(), in.exerciseCap(), in.sessionCap()).ids()
                .forEach(id -> current.merge(keyById.get(id), 1, Integer::sum));
        });
    }

    private static int times(Input in, Exercise e, int week) {
        return in.alternates() ? e.times(WeekVariant.ofWeek(week)) : 1;
    }

    private static Week week(Input in, int w, List<Exercise> pathed, Map<String, Integer> current) {
        Map<String, Integer> sets = new TreeMap<>();
        pathed.forEach(e -> sets.merge(e.group(), current.get(e.key()) * times(in, e, w), Integer::sum));
        return new Week(w, phase(in, w), sets.values().stream().mapToInt(Integer::intValue).sum(), sets);
    }

    /** A week the phase curve does not cover reads as the first phase everywhere (path, arc, run evaluation). */
    static final String MISSING_PHASE = "MEV";

    private static String phase(Input in, int w) {
        return w >= 1 && w <= in.phaseCurve().size() ? in.phaseCurve().get(w - 1) : MISSING_PHASE;
    }

    private static boolean isDeload(Input in, int w) {
        return DELOAD.equalsIgnoreCase(phase(in, w));
    }

    private static UUID id(String key) {
        return UUID.nameUUIDFromBytes(key.getBytes(StandardCharsets.UTF_8));
    }
}
