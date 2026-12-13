package io.mrkuhne.mezo.feature.atlas.living.service;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.stats.AtlasStats;
import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.atlas.living.config.LivingProperties;
import io.mrkuhne.mezo.feature.boop.service.BoopRegeneracio;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService.Window;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.OptionalDouble;

/**
 * The deterministic derivation of the living state — pure: the same {@link LivingInputs} and properties always give
 * the same {@link LivingState}. No colours, no animation parameters, no copy for the screen.
 *
 * <p>{@code visualMood}, first match: recovery_mode → {@code restorative}; attention high → {@code alert}; in_workout or
 * pre_workout → {@code focused}; post_workout → {@code calm}; night, late_evening or wind_down → {@code restorative};
 * recovered and high energy → {@code energised}; strained recovery or overreaching load → {@code restorative}; else
 * {@code calm}. {@code motionIntensity}: {@code still} in recovery mode and at night; {@code lively} while in_workout or
 * when the mood is energised; else {@code gentle}.
 */
public final class LivingRules {

    static final int SCHEMA_VERSION = 1;
    private static final int SIGNAL_UNITS = 3; // alvas, pulzus, terheles of the recovery score

    private LivingRules() {
    }

    /** A workout window placed on the day's clock; {@code start} is null for a window without a time. */
    record Placed(Instant start, Instant end, boolean done, String kind, String label) {
    }

    public static LivingState derive(LivingInputs in, LivingProperties props, UncertaintyRules uncertaintyRules) {
        LivingProperties.Boundaries b = props.boundaries();
        LocalTime t = in.localNow();
        String timeOfDay = timeOfDay(t, b);
        String dayPhase = dayPhase(t, b);

        boolean recoveryWithheld = in.withheld().contains("recovery");
        boolean recoveryMode = !recoveryWithheld && in.day() != null && in.day().recovery() != null;
        boolean problem = !recoveryWithheld && in.scores() != null && in.scores().regeneracio() != null
            && in.scores().regeneracio().warning() != null;
        String recoveryState = recoveryState(in);
        String loadState = loadState(in.loadVerdict());

        List<Placed> placed = place(in, props);
        boolean windowsKnown = in.windows() != null;
        String dayType = recoveryMode ? "recovery" : windowsKnown && in.windows().isEmpty() ? "rest" : "training";

        // ---- workout timing (today only)
        Instant now = in.now();
        Instant lead = now.plus(Duration.ofMinutes(props.workout().leadMinutes()));
        Placed upcoming = null;
        boolean recentlyDone = false;
        if (in.today()) {
            upcoming = placed.stream().filter(p -> p.start() != null && !p.done() && p.end().isAfter(now))
                .min(Comparator.comparing(Placed::start)).orElse(null);
            recentlyDone = placed.stream().anyMatch(p -> p.start() != null && p.done()
                && p.end().plus(Duration.ofMinutes(props.workout().postMinutes())).isAfter(now));
        }
        boolean workoutRunning = in.today() && in.liveWorkout();
        boolean workoutSoon = upcoming != null && !upcoming.start().isAfter(lead);
        Integer minutesUntilWorkout = workoutSoon ? minutesUntil(now, upcoming.start()) : null;

        String activityPhase;
        if (!in.today()) {
            activityPhase = "idle";
        } else if (recoveryMode) {
            activityPhase = "recovery_mode";
        } else if (workoutRunning) {
            activityPhase = "in_workout";
        } else if (workoutSoon) {
            activityPhase = "pre_workout";
        } else if (recentlyDone) {
            activityPhase = "post_workout";
        } else if (windowsKnown && in.windows().isEmpty()) {
            activityPhase = "rest_day";
        } else {
            activityPhase = "idle";
        }

        // ---- check-in due, missing signals (today only)
        LocalTime dueSlot = in.today() ? dueSlot(in, props) : null;
        List<String> missing = in.today() ? missingSignals(in, props) : List.of();

        String attention = recoveryMode || problem ? "high"
            : dueSlot != null || workoutSoon ? "medium"
            : !missing.isEmpty() ? "low" : "none";

        String primary = primaryContext(in, recoveryMode, activityPhase, dueSlot != null, !missing.isEmpty(), dayPhase,
            windowsKnown && in.windows().isEmpty());

        // ---- energy, confidence
        EnergyRead energy = energy(in, props, recoveryState);
        double confidence = confidence(in);

        String mood = visualMood(recoveryMode, attention, activityPhase, timeOfDay, dayPhase, recoveryState, loadState,
            energy.state());
        String motion = recoveryMode || "night".equals(timeOfDay) ? "still"
            : "in_workout".equals(activityPhase) || "energised".equals(mood) ? "lively" : "gentle";

        LivingState.NextEvent next = in.today() ? nextEvent(in, props, placed) : null;
        Instant nextMidnight = ownerNextMidnight(in);
        Instant nextPhase = in.today() ? nextAfter(now, in, List.of(b.riseFrom(), b.dayFrom(), b.windDownFrom()), nextMidnight)
            : nextMidnight;
        Instant validUntil = in.today() ? validUntil(in, props, placed, nextMidnight) : nextMidnight;

        int nights = in.day() == null ? 0 : in.day().nightsKnown();
        List<AtlasEvidenceRef> evidence = evidence(in, energy);
        return new LivingState(in.date(), timeOfDay, dayPhase, recoveryState, loadState, energy.state(), activityPhase,
            attention, primary, mood, motion, progress(in, placed), next, confidence,
            uncertaintyRules.of(nights, confidence), evidence, now, validUntil,
            new LivingState.Facts(in.today(), in.lang(), dayType, recoveryMode, problem, workoutSoon, minutesUntilWorkout,
                workoutRunning, dueSlot != null, dueSlot, List.copyOf(missing), nextPhase, nextMidnight));
    }

    // ------------------------------------------------------------------ clock

    static String timeOfDay(LocalTime t, LivingProperties.Boundaries b) {
        if (!t.isBefore(b.night()) || t.isBefore(b.earlyMorning())) {
            return "night";
        }
        if (!t.isBefore(b.lateEvening())) {
            return "late_evening";
        }
        if (!t.isBefore(b.evening())) {
            return "evening";
        }
        if (!t.isBefore(b.afternoon())) {
            return "afternoon";
        }
        if (!t.isBefore(b.midday())) {
            return "midday";
        }
        return !t.isBefore(b.morning()) ? "morning" : "early_morning";
    }

    static String dayPhase(LocalTime t, LivingProperties.Boundaries b) {
        if (!t.isBefore(b.windDownFrom()) || t.isBefore(b.riseFrom())) {
            return "wind_down";
        }
        return !t.isBefore(b.dayFrom()) ? "day" : "rise";
    }

    private static Instant ownerNextMidnight(LivingInputs in) {
        // a past day's state never changes by time alone; the next local midnight after now is the honest re-read time
        LocalDate d = java.time.LocalDate.ofInstant(in.now(), in.zone());
        return d.plusDays(1).atStartOfDay(in.zone()).toInstant();
    }

    private static Instant at(LivingInputs in, LocalTime time) {
        return in.date().atTime(time).atZone(in.zone()).toInstant();
    }

    /** The earliest of the day's clock times that is still ahead of now, else {@code cap}. */
    private static Instant nextAfter(Instant now, LivingInputs in, List<LocalTime> times, Instant cap) {
        Instant best = cap;
        for (LocalTime time : times) {
            Instant candidate = at(in, time);
            if (candidate.isAfter(now) && candidate.isBefore(best)) {
                best = candidate;
            }
        }
        return best;
    }

    // ------------------------------------------------------------------ recovery, load, energy

    static String recoveryState(LivingInputs in) {
        if (in.withheld().contains("recovery") || in.withheld().contains("sleep") || in.scores() == null) {
            return LivingState.UNKNOWN;
        }
        Integer forma = in.scores().forma();
        if (forma == null) {
            boolean learning = in.scores().regeneracio() != null && in.scores().regeneracio().contributors().stream()
                .anyMatch(c -> c.status() == BoopRegeneracio.Status.LEARNING);
            return learning ? "learning" : LivingState.UNKNOWN;
        }
        return forma >= 70 ? "recovered" : forma >= 50 ? "okay" : "strained";
    }

    static String loadState(String verdict) {
        if (verdict == null) {
            return LivingState.UNKNOWN;
        }
        return switch (verdict) {
            case "laza" -> "light";
            case "rendben" -> "balanced";
            case "szoros" -> "heavy";
            case "túl sok" -> "overreaching";
            default -> LivingState.UNKNOWN;
        };
    }

    /** {@code fromRecovery} true when the state is derived from recovery instead of the owner's own answer. */
    record EnergyRead(String state, boolean fromRecovery) {
    }

    static EnergyRead energy(LivingInputs in, LivingProperties props, String recoveryState) {
        LivingInputs.Energy e = in.energy();
        if (e.latest() != null && e.mean() != null && e.baselineDays() >= props.energy().minBaselineDays()) {
            double sd = e.sd() == null ? 0 : e.sd();
            // a flat baseline (sd 0) has no z: any difference from it counts as a full step either way
            OptionalDouble zScore = sd > 0 ? AtlasStats.zScore(e.latest(), e.mean(), sd) : OptionalDouble.empty();
            double z = zScore.isPresent() ? zScore.getAsDouble() : Math.signum(e.latest() - e.mean()) * 10;
            String state = z >= props.energy().highZ() ? "high" : z <= -props.energy().lowZ() ? "low" : "steady";
            return new EnergyRead(state, false);
        }
        return switch (recoveryState) {
            case "recovered" -> new EnergyRead("high", true);
            case "okay" -> new EnergyRead("steady", true);
            case "strained" -> new EnergyRead("low", true);
            default -> new EnergyRead(LivingState.UNKNOWN, true);
        };
    }

    /** Share of the inputs present: the recovery signals used, the calendar known and a check-in present. */
    static double confidence(LivingInputs in) {
        double have = 0;
        double total = 0;
        if (!in.withheld().contains("recovery")) {
            total += SIGNAL_UNITS;
            if (in.scores() != null && in.scores().regeneracio() != null) {
                have += in.scores().regeneracio().contributors().stream()
                    .filter(c -> c.status() == BoopRegeneracio.Status.USED)
                    .filter(c -> !"kimelo".equals(c.key()) && !"checkin".equals(c.key())).count();
            }
        }
        if (!in.withheld().contains("training")) {
            total += 1;
            have += in.calendarKnown() ? 1 : 0;
        }
        if (!in.withheld().contains("mood")) {
            total += 1;
            have += in.checkins().anyDone() ? 1 : 0;
        }
        return total == 0 ? 0.0 : Math.round(have / total * 100.0) / 100.0;
    }

    // ------------------------------------------------------------------ windows, check-ins, missing

    static List<Placed> place(LivingInputs in, LivingProperties props) {
        List<Placed> out = new ArrayList<>();
        if (in.windows() == null) {
            return out;
        }
        for (Window w : in.windows()) {
            if (w.start() == null) {
                out.add(new Placed(null, null, w.done(), w.kind(), w.label()));
                continue;
            }
            Instant start = at(in, w.start());
            long minutes = w.end() == null ? 0 : Math.floorMod(Duration.between(w.start(), w.end()).toMinutes(), 24 * 60L);
            if (minutes == 0) {
                minutes = props.workout().defaultMinutes();
            }
            out.add(new Placed(start, start.plus(Duration.ofMinutes(minutes)), w.done(), w.kind(), w.label()));
        }
        return out;
    }

    static LocalTime dueSlot(LivingInputs in, LivingProperties props) {
        if (!in.checkins().readable()) {
            return null;
        }
        LocalTime t = in.localNow();
        LocalTime due = null;
        for (LocalTime slot : in.checkins().slots()) {
            LocalTime end = slot.plusMinutes(props.checkin().dueWindowMinutes());
            boolean wraps = end.isBefore(slot);
            boolean inside = wraps ? !t.isBefore(slot) : !t.isBefore(slot) && t.isBefore(end);
            if (inside && !in.checkins().done().contains(slot)) {
                due = slot;
            }
        }
        return due;
    }

    static List<String> missingSignals(LivingInputs in, LivingProperties props) {
        List<String> missing = new ArrayList<>();
        if (in.day() == null) {
            return missing;
        }
        LocalTime t = in.localNow();
        if (!in.withheld().contains("sleep") && in.day().sleep() == null && !t.isBefore(props.missing().sleepAfter())) {
            missing.add("sleep");
        }
        if (!in.withheld().contains("nutrition") && in.day().meals().stream().noneMatch(m -> m.logged())
            && !t.isBefore(props.missing().mealsAfter())) {
            missing.add("meals");
        }
        return missing;
    }

    private static String primaryContext(LivingInputs in, boolean recoveryMode, String activityPhase, boolean checkinDue,
                                         boolean dataMissing, String dayPhase, boolean restDayKnown) {
        if (recoveryMode) {
            return "recovery_mode";
        }
        if (!in.today()) {
            return restDayKnown ? "rest_day" : "wind_down";
        }
        if ("pre_workout".equals(activityPhase)) {
            return "workout_soon";
        }
        if ("in_workout".equals(activityPhase)) {
            return "workout_running";
        }
        if ("post_workout".equals(activityPhase)) {
            return "workout_done";
        }
        if (checkinDue) {
            return "checkin_due";
        }
        if (dataMissing) {
            return "data_missing";
        }
        if ("rest_day".equals(activityPhase)) {
            return "rest_day";
        }
        return "wind_down".equals(dayPhase) ? "wind_down" : "steady";
    }

    static String visualMood(boolean recoveryMode, String attention, String activityPhase, String timeOfDay,
                             String dayPhase, String recoveryState, String loadState, String energyState) {
        if (recoveryMode) {
            return "restorative";
        }
        if ("high".equals(attention)) {
            return "alert";
        }
        if ("in_workout".equals(activityPhase) || "pre_workout".equals(activityPhase)) {
            return "focused";
        }
        if ("post_workout".equals(activityPhase)) {
            return "calm";
        }
        if ("night".equals(timeOfDay) || "late_evening".equals(timeOfDay) || "wind_down".equals(dayPhase)) {
            return "restorative";
        }
        if ("recovered".equals(recoveryState) && "high".equals(energyState)) {
            return "energised";
        }
        if ("strained".equals(recoveryState) || "overreaching".equals(loadState)) {
            return "restorative";
        }
        return "calm";
    }

    // ------------------------------------------------------------------ progress, next event, validity

    static LivingState.Progress progress(LivingInputs in, List<Placed> placed) {
        int planned = 0;
        int done = 0;
        if (in.windows() != null) {
            planned += placed.size();
            done += (int) placed.stream().filter(Placed::done).count();
        }
        if (in.checkins().readable()) {
            planned += in.checkins().slots().size();
            done += in.checkins().done().size();
        }
        if (in.day() != null && !in.withheld().contains("nutrition")) {
            planned += in.day().meals().size();
            done += (int) in.day().meals().stream().filter(m -> m.logged()).count();
        }
        if (in.habits().readable()) {
            planned += in.habits().planned();
            done += in.habits().done();
        }
        double share = planned == 0 ? 0.0 : Math.round(done * 100.0 / planned) / 100.0;
        return new LivingState.Progress(done, planned, share);
    }

    static LivingState.NextEvent nextEvent(LivingInputs in, LivingProperties props, List<Placed> placed) {
        Instant now = in.now();
        LivingState.NextEvent best = null;
        Instant bestEffective = null;
        for (Placed p : placed) {
            if (p.start() == null || p.done() || !p.end().isAfter(now)) {
                continue;
            }
            Instant effective = p.start().isAfter(now) ? p.start() : now;
            if (bestEffective == null || effective.isBefore(bestEffective)) {
                bestEffective = effective;
                best = new LivingState.NextEvent("workout", LivingTexts.workoutTitle(in.lang(), p.kind(), p.label()),
                    p.start(), minutesUntil(now, p.start()));
            }
        }
        if (in.checkins().readable()) {
            for (LocalTime slot : in.checkins().slots()) {
                if (in.checkins().done().contains(slot)) {
                    continue;
                }
                Instant start = at(in, slot);
                Instant end = start.plus(Duration.ofMinutes(props.checkin().dueWindowMinutes()));
                if (!end.isAfter(now)) {
                    continue;
                }
                Instant effective = start.isAfter(now) ? start : now;
                if (bestEffective == null || effective.isBefore(bestEffective)) {
                    bestEffective = effective;
                    best = new LivingState.NextEvent("checkin", LivingTexts.checkinTitle(in.lang()), start,
                        minutesUntil(now, start));
                }
            }
        }
        return best;
    }

    private static int minutesUntil(Instant now, Instant start) {
        long seconds = Duration.between(now, start).getSeconds();
        return seconds <= 0 ? 0 : (int) Math.ceil(seconds / 60.0);
    }

    /** The next moment a field can change by time alone: a clock boundary, a window edge, a check-in due edge. */
    static Instant validUntil(LivingInputs in, LivingProperties props, List<Placed> placed, Instant nextMidnight) {
        Instant now = in.now();
        LivingProperties.Boundaries b = props.boundaries();
        List<Instant> candidates = new ArrayList<>();
        candidates.add(nextMidnight);
        for (LocalTime time : List.of(b.earlyMorning(), b.morning(), b.midday(), b.afternoon(), b.evening(), b.lateEvening(),
            b.night(), b.riseFrom(), b.dayFrom(), b.windDownFrom())) {
            candidates.add(at(in, time));
        }
        // a missing-signal threshold only flips something while that signal is still absent
        if (in.day() != null) {
            if (!in.withheld().contains("sleep") && in.day().sleep() == null) {
                candidates.add(at(in, props.missing().sleepAfter()));
            }
            if (!in.withheld().contains("nutrition") && in.day().meals().stream().noneMatch(m -> m.logged())) {
                candidates.add(at(in, props.missing().mealsAfter()));
            }
        }
        Duration lead = Duration.ofMinutes(props.workout().leadMinutes());
        Duration post = Duration.ofMinutes(props.workout().postMinutes());
        for (Placed p : placed) {
            if (p.start() == null) {
                continue;
            }
            if (p.done()) {
                candidates.add(p.end());
                candidates.add(p.end().plus(post));
            } else {
                candidates.add(p.start().minus(lead));
                candidates.add(p.start());
                candidates.add(p.end());
            }
        }
        if (in.checkins().readable()) {
            for (LocalTime slot : in.checkins().slots()) {
                if (in.checkins().done().contains(slot)) {
                    continue; // an answered slot is never due again
                }
                candidates.add(at(in, slot));
                candidates.add(at(in, slot).plus(Duration.ofMinutes(props.checkin().dueWindowMinutes())));
            }
        }
        return candidates.stream().filter(c -> c.isAfter(now)).min(Comparator.naturalOrder()).orElse(nextMidnight);
    }

    // ------------------------------------------------------------------ evidence

    static List<AtlasEvidenceRef> evidence(LivingInputs in, EnergyRead energy) {
        List<AtlasEvidenceRef> out = new ArrayList<>();
        LocalDate from = in.date().minusDays(6);
        if (!in.withheld().contains("recovery") && !in.withheld().contains("sleep") && in.scores() != null && in.day() != null) {
            out.add(EvidenceRefs.metric(MetricKey.SLEEP_DURATION_H, from, in.date(), LivingTexts.sleepLabel(in.lang())));
            if (in.day().restingHr() != null) {
                out.add(EvidenceRefs.metric(MetricKey.RESTING_HR, from, in.date(), LivingTexts.restingHrLabel(in.lang())));
            }
        }
        if (!energy.fromRecovery() && in.energy().latestCheckInId() != null) {
            out.add(EvidenceRefs.measurement("checkin", in.energy().latestCheckInId(),
                LivingTexts.checkinEnergyLabel(in.lang())));
        }
        return out;
    }
}
