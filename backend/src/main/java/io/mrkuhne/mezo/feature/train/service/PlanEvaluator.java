package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.config.VolumeProperties;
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
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;

/**
 * Measures a mesocycle plan against its muscle-group bands (volume engine v2 S2, spec §6.2/§6.3). Pure, no
 * Spring/DB, never writes. Exercise key everywhere = {@code dayIndex:exerciseIndex} (index in the day's full list).
 */
public final class PlanEvaluator {
    private PlanEvaluator() {}

    public enum Fit { BELOW, INSIDE, ABOVE }

    /** Why a muscle's band is what it is: the sport lowered it, the Tartás third, or the tier's RP landmarks. */
    public enum BasisSource { LANDMARKS_RP, MAINTAIN_THIRD, SPORT_ADJUSTED }

    /** Groups never flagged for heavy back-to-back days (they recover fast). */
    static final Set<String> CONSECUTIVE_EXEMPT = Set.of("core", "mobility");

    /**
     * {@code group} is the coarse muscle group (may be null); {@code counts} false = exempt from volume;
     * {@code capExtra} = the extra set-equivalents its technique set weighs against the caps
     * ({@link TechniqueRules#capExtra}; 0 for a plain row or a block with techniques off);
     * {@code restSeconds} = the prescribed rest between its sets (null = unknown; only read for styled plans).
     */
    public record PlanExercise(String group, int workingSets, int warmupSets, boolean counts, int capExtra,
                               Integer restSeconds) {
        public PlanExercise(String group, int workingSets, int warmupSets, boolean counts) {
            this(group, workingSets, warmupSets, counts, 0, null);
        }

        public PlanExercise(String group, int workingSets, int warmupSets, boolean counts, int capExtra) {
            this(group, workingSets, warmupSets, counts, capExtra, null);
        }

        /** What the row weighs against the exercise / session caps. */
        int capWeight() {
            return workingSets > 0 ? workingSets + capExtra : 0;
        }
    }

    /**
     * {@code index}: the day's reported index; null = its position in the list (a run reports its orderIndex).
     * {@code week} and {@code workout} only in a plan of two alternating weeks (mezo-r36n9.593): the day's letter, and
     * the workout it holds; days of the same workout list the same exercises in the same order.
     */
    public record PlanDay(String day, List<PlanExercise> exercises, Integer index, String week, String workout) {
        public PlanDay(String day, List<PlanExercise> exercises, Integer index) {
            this(day, exercises, index, null, null);
        }

        public PlanDay(String day, List<PlanExercise> exercises) {
            this(day, exercises, null);
        }
    }

    /**
     * {@code sportWeekdays}: 0=Hét..6=Vas. {@code week}: which of two alternating weeks the muscles, the days and the
     * budget are of (the path is always the whole block's); null = a one-week plan.
     */
    public record Input(int weeks, List<String> phaseCurve, List<PlanDay> days, Map<String, String> priorities,
                        Set<String> sportGroups, boolean deficit, Integer sessionMinutesTarget,
                        Set<Integer> sportWeekdays, VolumeProperties props, boolean styled, String week) {
        public Input(int weeks, List<String> phaseCurve, List<PlanDay> days, Map<String, String> priorities,
                     Set<String> sportGroups, boolean deficit, Integer sessionMinutesTarget,
                     Set<Integer> sportWeekdays, VolumeProperties props, boolean styled) {
            this(weeks, phaseCurve, days, priorities, sportGroups, deficit, sessionMinutesTarget, sportWeekdays, props,
                styled, null);
        }

        boolean alternates() {
            return week != null;
        }

        /** True for the days the asked week trains: all of them in a one-week plan. */
        boolean asked(PlanDay day) {
            return week == null || day.week() == null || week.equals(day.week());
        }
    }

    public record DaySets(int dayIndex, int sets) {}

    public record ProposalEdit(int dayIndex, int exerciseIndex, int delta) {}

    public record CapWarning(String muscle, int sets, int cap) {}

    public record ExerciseCapWarning(int exerciseIndex, int sets, int cap) {}

    /** A muscle with at least the heavy-set threshold on two consecutive calendar days (Vas wraps to Hét). */
    public record ConsecutiveHeavy(int dayIndex, int nextDayIndex, int sets, int nextSets) {}

    public record MuscleResult(String muscle, PriorityTier tier, Band band, int weeklySets, Fit fit, int diff,
                               List<DaySets> spread, List<ProposalEdit> proposal, boolean proposalBlocked,
                               BasisSource basis, List<ConsecutiveHeavy> consecutiveHeavy) {}

    public record DayResult(int dayIndex, String day, int minutesEstimate, Boolean overTarget,
                            List<CapWarning> sessionCapWarnings, List<ExerciseCapWarning> exerciseCapWarnings,
                            boolean sportSameDay) {}

    public record Result(List<MuscleResult> muscles, List<DayResult> days, List<VolumePath.Week> path) {}

    /** One counting exercise of a landmark group; {@code position} = the day's place in the input list. */
    private record Row(String key, String group, int dayIndex, int exerciseIndex, int sets, int capExtra,
                       int position) {
        /** The same exercise on every day of its workout; without a workout the row itself. */
        String exercise(Input in) {
            String workout = in.days().get(position).workout();
            return workout == null ? key : workout + ":" + exerciseIndex;
        }
    }

    /**
     * One exercise as the block sees it: standing on its workout's first day of the asked week (else on its first day),
     * coming {@code times} there and {@code otherTimes} in the other week. A one-week plan: every row, once.
     */
    private record Unit(String key, Row row, int times, int otherTimes) {}

    private static List<Unit> units(Input in, List<Row> rows) {
        Map<String, List<Row>> byExercise = new LinkedHashMap<>();
        rows.forEach(r -> byExercise.computeIfAbsent(r.exercise(in), k -> new ArrayList<>()).add(r));
        return byExercise.entrySet().stream().map(e -> {
            List<Row> here = e.getValue().stream().filter(r -> in.asked(in.days().get(r.position()))).toList();
            return new Unit(e.getKey(), here.isEmpty() ? e.getValue().get(0) : here.get(0), here.size(),
                in.alternates() ? e.getValue().size() - here.size() : 1);
        }).toList();
    }

    private static List<Row> rows(Input in) {
        VolumeProperties p = in.props();
        List<Row> rows = new ArrayList<>();
        for (int d = 0; d < in.days().size(); d++) {
            List<PlanExercise> list = in.days().get(d).exercises();
            for (int e = 0; e < list.size(); e++) {
                PlanExercise x = list.get(e);
                if (x.counts() && x.group() != null && p.baselines().containsKey(x.group())) {
                    rows.add(new Row(d + ":" + e, x.group(), reportedIndex(in, d), e, x.workingSets(), x.capExtra(),
                        d));
                }
            }
        }
        return rows;
    }

    /** True when the plan has at least one counting exercise of a landmark group. */
    static boolean hasCountingExercises(Input in) {
        return !rows(in).isEmpty();
    }

    /** The block's week-by-week path for the plan's counting exercises under the given judged groups. */
    static List<VolumePath.Week> project(Input in, Map<String, VolumePath.Group> judged) {
        VolumeProperties p = in.props();
        boolean fromB = WeekVariant.B.equals(in.week());
        List<VolumePath.Exercise> amounts = units(in, rows(in)).stream()
            .map(u -> new VolumePath.Exercise(u.key(), u.row().group(), slotDay(in, u), u.row().sets(), u.row().capExtra(),
                fromB ? u.otherTimes() : u.times(), fromB ? u.times() : u.otherTimes())).toList();
        return VolumePath.project(new VolumePath.Input(in.weeks(), in.phaseCurve(), 1,
            amounts, Map.of(), judged, in.deficit(), p.stepEmphasize(), p.stepGrow(), p.stepDeficit(),
            p.deloadFraction(), p.bands().exerciseCap(), p.bands().sessionCap(), in.alternates()));
    }

    /** One number per workout: the days that hold it share their slots, in whichever week they stand. */
    private static int slotDay(Input in, Unit unit) {
        String workout = in.days().get(unit.row().position()).workout();
        if (workout == null) {
            return unit.row().dayIndex();
        }
        for (int d = 0; d < in.days().size(); d++) {
            if (workout.equals(in.days().get(d).workout())) {
                return reportedIndex(in, d);
            }
        }
        return unit.row().dayIndex();
    }

    /** The landmark groups the block trains in any of its weeks, or the owner named, with their tier and band. */
    static Map<String, VolumePath.Group> judged(Input in) {
        Map<String, VolumePath.Group> judged = new LinkedHashMap<>();
        List<Row> rows = rows(in);
        in.props().baselines().forEach((name, landmark) -> {
            boolean named = in.priorities() != null && in.priorities().containsKey(name);
            if (named || rows.stream().anyMatch(r -> r.group().equals(name) && r.sets() > 0)) {
                PriorityTier tier = PriorityTier.of(in.priorities(), name);
                judged.put(name, new VolumePath.Group(tier, VolumeBands.band(landmark, tier,
                    in.sportGroups() != null && in.sportGroups().contains(name), in.props().bands())));
            }
        });
        return judged;
    }

    public static Result evaluate(Input in) {
        List<Row> rows = rows(in);
        Map<String, VolumePath.Group> judged = judged(in);

        List<MuscleResult> muscles = new ArrayList<>();
        judged.forEach((name, group) -> {
            List<Row> inBlock = rows.stream().filter(r -> r.group().equals(name)).toList();
            List<Row> mine = inBlock.stream().filter(r -> in.asked(in.days().get(r.position()))).toList();
            int weekly = mine.stream().mapToInt(Row::sets).sum();
            boolean named = in.priorities() != null && in.priorities().containsKey(name);
            if (weekly > 0 || named) {
                muscles.add(muscle(in, name, group.tier(), group.band(), inBlock, mine, weekly));
            }
        });

        List<DayResult> days = new ArrayList<>();
        for (int d = 0; d < in.days().size(); d++) {
            if (in.asked(in.days().get(d))) {
                days.add(day(in, d));
            }
        }

        return new Result(muscles, days, project(in, judged));
    }

    private static MuscleResult muscle(Input in, String name, PriorityTier tier, Band band, List<Row> inBlock,
                                       List<Row> mine, int weekly) {
        Fit fit = weekly < band.low() ? Fit.BELOW : weekly > band.high() ? Fit.ABOVE : Fit.INSIDE;
        int diff = switch (fit) {
            case BELOW -> band.low() - weekly;
            case ABOVE -> band.high() - weekly;
            case INSIDE -> 0;
        };
        Map<Integer, Integer> perDay = new TreeMap<>();
        mine.forEach(r -> perDay.merge(r.dayIndex(), r.sets(), Integer::sum));
        List<DaySets> spread = perDay.entrySet().stream().filter(e -> e.getValue() > 0)
            .map(e -> new DaySets(e.getKey(), e.getValue())).toList();

        // one working copy per group; moves are single sets, merged into one net edit per exercise
        Map<UUID, Unit> byId = new HashMap<>();
        Map<UUID, Integer> current = new LinkedHashMap<>();
        units(in, in.alternates() ? inBlock : mine).forEach(u -> {
            UUID id = UUID.nameUUIDFromBytes(u.key().getBytes(StandardCharsets.UTF_8));
            byId.put(id, u);
            current.put(id, u.row().sets());
        });
        int total = weekly;
        boolean blocked = false;
        int exCap = in.props().bands().exerciseCap();
        int sessCap = in.props().bands().sessionCap();
        if (fit == Fit.BELOW) {
            while (total < band.low()) {
                Optional<UUID> pick = in.alternates()
                    ? AlternatingRaises.pick(raises(in, byId, current), 1, band.high(), exCap, sessCap).ids().stream().findFirst()
                    : SetSlots.pickUp(slots(in, byId, current), exCap, sessCap);
                if (pick.isEmpty()) {
                    blocked = true;
                    break;
                }
                current.merge(pick.get(), 1, Integer::sum);
                total += byId.get(pick.get()).times();
            }
        } else if (fit == Fit.ABOVE) {
            while (total > band.high()) {
                Optional<UUID> pick = SetSlots.pickDown(slots(in, byId, current));
                if (pick.isEmpty()) {
                    break;
                }
                current.merge(pick.get(), -1, Integer::sum);
                total -= byId.get(pick.get()).times();
            }
        }
        List<ProposalEdit> proposal = new ArrayList<>();
        current.forEach((id, sets) -> {
            Row r = byId.get(id).row();
            if (sets != r.sets()) {
                proposal.add(new ProposalEdit(r.dayIndex(), r.exerciseIndex(), sets - r.sets()));
            }
        });
        return new MuscleResult(name, tier, band, weekly, fit, diff, spread, proposal, blocked, basis(tier, band),
            consecutiveHeavy(in, name, inBlock));
    }

    static BasisSource basis(PriorityTier tier, Band band) {
        if (band.sportAdjusted()) return BasisSource.SPORT_ADJUSTED;
        return tier == PriorityTier.MAINTAIN ? BasisSource.MAINTAIN_THIRD : BasisSource.LANDMARKS_RP;
    }

    /**
     * Pairs of plan days on consecutive calendar weekdays (from the day label, Hét..Vas; Vas wraps to Hét) where
     * this group's counting working sets reach the threshold on both. A day whose label is not a weekday is skipped.
     * With two alternating weeks the first day is of the asked one, and its Vas touches the other week's Hét.
     */
    private static List<ConsecutiveHeavy> consecutiveHeavy(Input in, String name, List<Row> mine) {
        if (CONSECUTIVE_EXEMPT.contains(name)) return List.of();
        int threshold = in.props().bands().consecutiveHeavySets();
        Map<Integer, Integer> byPosition = new TreeMap<>();
        mine.forEach(r -> byPosition.merge(r.position(), r.sets(), Integer::sum));
        List<int[]> heavy = new ArrayList<>();   // {weekday, position, sets}
        byPosition.forEach((pos, sets) -> {
            int weekday = MesoPlanSkeleton.DAY_ORDER.indexOf(in.days().get(pos).day());
            if (weekday >= 0 && sets >= threshold) heavy.add(new int[] {weekday, pos, sets});
        });
        heavy.sort((a, b) -> a[0] != b[0] ? Integer.compare(a[0], b[0]) : Integer.compare(a[1], b[1]));
        List<ConsecutiveHeavy> out = new ArrayList<>();
        for (int[] a : heavy) {
            for (int[] b : heavy) {
                if (b[0] == (a[0] + 1) % 7 && touch(in, in.days().get(a[1]), in.days().get(b[1]), b[0] == 0)) {
                    out.add(new ConsecutiveHeavy(reportedIndex(in, a[1]), reportedIndex(in, b[1]), a[2], b[2]));
                }
            }
        }
        return out;
    }

    private static boolean touch(Input in, PlanDay a, PlanDay b, boolean overTheWeekend) {
        if (!in.alternates() || a.week() == null || b.week() == null) {
            return true;
        }
        return in.asked(a) && a.week().equals(b.week()) != overTheWeekend;
    }

    /** What the asked week trains, one slot per exercise. */
    private static List<SetSlots.Slot> slots(Input in, Map<UUID, Unit> byId, Map<UUID, Integer> current) {
        return current.entrySet().stream().filter(e -> byId.get(e.getKey()).times() > 0)
            .map(e -> SetSlots.Slot.of(e.getKey(), slotDay(in, byId.get(e.getKey())), e.getValue(),
                byId.get(e.getKey()).row().capExtra())).toList();
    }

    private static List<AlternatingRaises.Row> raises(Input in, Map<UUID, Unit> byId, Map<UUID, Integer> current) {
        return current.entrySet().stream().map(e -> {
            Unit u = byId.get(e.getKey());
            return new AlternatingRaises.Row(e.getKey(), slotDay(in, u), e.getValue(), u.row().capExtra(), u.times(),
                u.otherTimes());
        }).toList();
    }

    private static int reportedIndex(Input in, int d) {
        Integer index = in.days().get(d).index();
        return index == null ? d : index;
    }

    private static DayResult day(Input in, int d) {
        VolumeProperties p = in.props();
        PlanDay day = in.days().get(d);
        int minutes = 0;
        if (!day.exercises().isEmpty()) {
            int working = day.exercises().stream().mapToInt(PlanExercise::workingSets).sum();
            int warmups = day.exercises().stream().mapToInt(PlanExercise::warmupSets).sum();
            BigDecimal workingMinutes;
            BigDecimal transitions = BigDecimal.ZERO;
            if (in.styled()) {
                // v2: each set costs its work time + the prescribed rest; a row without one falls back to the
                // flat per-set figure; each exercise adds a transition.
                BigDecimal flatRest = p.evaluator().minutesPerWorkingSet().multiply(BigDecimal.valueOf(60))
                    .subtract(BigDecimal.valueOf(p.evaluator().setSeconds()));
                BigDecimal seconds = BigDecimal.ZERO;
                for (PlanExercise x : day.exercises()) {
                    BigDecimal rest = x.restSeconds() == null ? flatRest : BigDecimal.valueOf(x.restSeconds());
                    seconds = seconds.add(BigDecimal.valueOf(x.workingSets())
                        .multiply(BigDecimal.valueOf(p.evaluator().setSeconds()).add(rest)));
                }
                workingMinutes = seconds.divide(BigDecimal.valueOf(60), 10, RoundingMode.HALF_UP);
                transitions = p.evaluator().transitionMinutes().multiply(BigDecimal.valueOf(day.exercises().size()));
            } else {
                workingMinutes = p.evaluator().minutesPerWorkingSet().multiply(BigDecimal.valueOf(working));
            }
            minutes = workingMinutes
                .add(p.evaluator().minutesPerWarmupSet().multiply(BigDecimal.valueOf(warmups)))
                .add(transitions)
                .add(BigDecimal.valueOf(p.evaluator().sessionOverheadMinutes()))
                .setScale(0, RoundingMode.HALF_UP).intValue();
        }
        Boolean over = in.sessionMinutesTarget() == null ? null : minutes > in.sessionMinutesTarget();

        int cap = p.bands().sessionCap();
        List<CapWarning> warnings = new ArrayList<>();
        for (String group : p.baselines().keySet()) {
            // by cap weight: a technique set weighs 2 (mezo-r36n9.80, spec §6.4)
            int sets = day.exercises().stream()
                .filter(x -> x.counts() && group.equals(x.group())).mapToInt(PlanExercise::capWeight).sum();
            if (sets > cap) {
                warnings.add(new CapWarning(group, sets, cap));
            }
        }
        int exCap = p.bands().exerciseCap();
        List<ExerciseCapWarning> exerciseWarnings = new ArrayList<>();
        for (int e = 0; e < day.exercises().size(); e++) {
            PlanExercise x = day.exercises().get(e);
            if (x.counts() && x.capWeight() > exCap) {
                exerciseWarnings.add(new ExerciseCapWarning(e, x.capWeight(), exCap));
            }
        }
        int weekday = MesoPlanSkeleton.DAY_ORDER.indexOf(day.day());
        boolean sportSameDay = weekday >= 0 && in.sportWeekdays() != null && in.sportWeekdays().contains(weekday);
        return new DayResult(reportedIndex(in, d), day.day(), minutes, over, warnings, exerciseWarnings, sportSameDay);
    }
}
