package io.mrkuhne.mezo.feature.boop.service;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

/**
 * Everything Boop knows about one local day (Boop S3, mezo-r36n9.7) — the raw, unscored input of
 * the morning brief, assembled read-only by {@link BoopDayAssembler}. Nullable fields mean "no
 * data", never a fake zero: no night → {@code sleep} null, no wearable day → {@code steps} null.
 *
 * <p>Series are oldest-first and end on {@link #date}; baselines average the 14 days BEFORE it
 * (today is compared against them, not part of them).
 */
public record BoopDay(
        LocalDate date,
        /** The night that ended on {@code date} (its wake day), or null. */
        Sleep sleep,
        /** Nightly sleep target in minutes (goal row or config ghost). */
        int sleepTargetMin,
        /** Target bedtime from the sleep goal (config ghost when unset) — never null. */
        LocalTime bedtimeTarget,
        /** Nights logged in the 60 days ending on {@code date}. */
        int nightsKnown,
        /** Deep-sleep minutes per wake day, {@code date-6 … date}; null where missing. Size 7. */
        List<Integer> deepSleepWeek,
        /** Resting HR per day, {@code date-6 … date}; null where missing. Size 7. */
        List<Integer> restingHrWeek,
        /** Mean resting HR over {@code date-14 … date-1}; null without data. */
        Double baselineRestingHr,
        /** Mean deep-sleep minutes over the nights {@code date-14 … date-1}; null without data. */
        Double baselineDeepMin,
        /** Today's resting HR, or null. */
        Integer restingHr,
        /** Today's min/avg/max HR, or null without a wearable day. */
        HrToday hrToday,
        Integer steps,
        Integer activeKcal,
        /** Today's planned gym session (not skipped, not a rest day), or null. Gym only — sport is {@link #sport}. */
        Session session,
        /** Yesterday's load, each session once: logged gym/sport sessions plus unmatched live Health workouts (zeros when none). */
        WorkoutLoad yesterdayLoad,
        List<Meal> meals,
        int kcalSoFar,
        int kcalTarget,
        int proteinG,
        int proteinTarget,
        int carbsG,
        int fatG,
        List<Checkin> checkins,
        Intention intention,
        /** Companion patterns awaiting the owner's decision, newest first, at most 3. */
        List<Observation> observations,
        Calendar calendar,
        Weight weight,
        Recovery recovery,
        /** Boop B6 Évad: the active season's rules as {@code "[Évad] "} lines; "" without a season. */
        String seasonRules,
        /** Boop Sport S1 (mezo-r36n9.201): today's sport, the second layer next to {@link #session}; clock order,
         *  empty without sport. A sport log or the sport's own Health workout ticks these, never the gym. */
        List<Sport> sport,
        /** Boop Terhelés (mezo-r36n9.288.2): today's training sessions, each once (logs are the truth, a matched
         *  Health workout only lends minutes; unmatched Health workouts count as their own item); empty when none. */
        List<LoadItem> todayLoad,
        /** Boop Terhelés (mezo-r36n9.288.20): the {@link #LOAD_HISTORY_DAYS} days before {@link #date}, oldest first,
         *  every day present (a day nothing is known about carries no items and null movement); empty when unread. */
        List<DayLoad> loadHistory,
        /** Boop Regeneráció v2 (mezo-r36n9.288.21): what the recovery score reads beyond the day itself; never null. */
        RegenInputs regen,
        /** What he logged as sport or movement, written out (mezo-r36n9.581); never null. */
        Movements movements) {

    /** The logged sport and movement of today and yesterday, one line each, walks and unplanned ones too. */
    public record Movements(List<String> today, List<String> yesterday) {
        public static final Movements NONE = new Movements(List.of(), List.of());

        public Movements {
            today = List.copyOf(today);
            yesterday = List.copyOf(yesterday);
        }
    }

    /** 28 days of personal basis before the last 7 (which include today). */
    public static final int LOAD_HISTORY_DAYS = 34;

    public BoopDay {
        sport = sport == null ? List.of() : List.copyOf(sport);
        todayLoad = todayLoad == null ? List.of() : List.copyOf(todayLoad);
        loadHistory = loadHistory == null ? List.of() : List.copyOf(loadHistory);
        regen = regen == null ? RegenInputs.EMPTY : regen;
        movements = movements == null ? Movements.NONE : movements;
    }

    /** Without the logged movements. */
    public BoopDay(LocalDate date, Sleep sleep, int sleepTargetMin, LocalTime bedtimeTarget, int nightsKnown,
                   List<Integer> deepSleepWeek, List<Integer> restingHrWeek, Double baselineRestingHr,
                   Double baselineDeepMin, Integer restingHr, HrToday hrToday, Integer steps, Integer activeKcal,
                   Session session, WorkoutLoad yesterdayLoad, List<Meal> meals, int kcalSoFar, int kcalTarget,
                   int proteinG, int proteinTarget, int carbsG, int fatG, List<Checkin> checkins, Intention intention,
                   List<Observation> observations, Calendar calendar, Weight weight, Recovery recovery,
                   String seasonRules, List<Sport> sport, List<LoadItem> todayLoad, List<DayLoad> loadHistory,
                   RegenInputs regen) {
        this(date, sleep, sleepTargetMin, bedtimeTarget, nightsKnown, deepSleepWeek, restingHrWeek, baselineRestingHr,
            baselineDeepMin, restingHr, hrToday, steps, activeKcal, session, yesterdayLoad, meals, kcalSoFar,
            kcalTarget, proteinG, proteinTarget, carbsG, fatG, checkins, intention, observations, calendar, weight,
            recovery, seasonRules, sport, todayLoad, loadHistory, regen, Movements.NONE);
    }

    /** Without the recovery inputs — no earlier nights, no pulse history, no morning answers. */
    public BoopDay(LocalDate date, Sleep sleep, int sleepTargetMin, LocalTime bedtimeTarget, int nightsKnown,
                   List<Integer> deepSleepWeek, List<Integer> restingHrWeek, Double baselineRestingHr,
                   Double baselineDeepMin, Integer restingHr, HrToday hrToday, Integer steps, Integer activeKcal,
                   Session session, WorkoutLoad yesterdayLoad, List<Meal> meals, int kcalSoFar, int kcalTarget,
                   int proteinG, int proteinTarget, int carbsG, int fatG, List<Checkin> checkins, Intention intention,
                   List<Observation> observations, Calendar calendar, Weight weight, Recovery recovery,
                   String seasonRules, List<Sport> sport, List<LoadItem> todayLoad, List<DayLoad> loadHistory) {
        this(date, sleep, sleepTargetMin, bedtimeTarget, nightsKnown, deepSleepWeek, restingHrWeek, baselineRestingHr,
            baselineDeepMin, restingHr, hrToday, steps, activeKcal, session, yesterdayLoad, meals, kcalSoFar,
            kcalTarget, proteinG, proteinTarget, carbsG, fatG, checkins, intention, observations, calendar, weight,
            recovery, seasonRules, sport, todayLoad, loadHistory, RegenInputs.EMPTY);
    }

    /** Without the load history — the common scale, no weekly label. */
    public BoopDay(LocalDate date, Sleep sleep, int sleepTargetMin, LocalTime bedtimeTarget, int nightsKnown,
                   List<Integer> deepSleepWeek, List<Integer> restingHrWeek, Double baselineRestingHr,
                   Double baselineDeepMin, Integer restingHr, HrToday hrToday, Integer steps, Integer activeKcal,
                   Session session, WorkoutLoad yesterdayLoad, List<Meal> meals, int kcalSoFar, int kcalTarget,
                   int proteinG, int proteinTarget, int carbsG, int fatG, List<Checkin> checkins, Intention intention,
                   List<Observation> observations, Calendar calendar, Weight weight, Recovery recovery,
                   String seasonRules, List<Sport> sport, List<LoadItem> todayLoad) {
        this(date, sleep, sleepTargetMin, bedtimeTarget, nightsKnown, deepSleepWeek, restingHrWeek, baselineRestingHr,
            baselineDeepMin, restingHr, hrToday, steps, activeKcal, session, yesterdayLoad, meals, kcalSoFar,
            kcalTarget, proteinG, proteinTarget, carbsG, fatG, checkins, intention, observations, calendar, weight,
            recovery, seasonRules, sport, todayLoad, List.of());
    }

    /** The pre-Terhelés shape — no today's load list. */
    public BoopDay(LocalDate date, Sleep sleep, int sleepTargetMin, LocalTime bedtimeTarget, int nightsKnown,
                   List<Integer> deepSleepWeek, List<Integer> restingHrWeek, Double baselineRestingHr,
                   Double baselineDeepMin, Integer restingHr, HrToday hrToday, Integer steps, Integer activeKcal,
                   Session session, WorkoutLoad yesterdayLoad, List<Meal> meals, int kcalSoFar, int kcalTarget,
                   int proteinG, int proteinTarget, int carbsG, int fatG, List<Checkin> checkins, Intention intention,
                   List<Observation> observations, Calendar calendar, Weight weight, Recovery recovery,
                   String seasonRules, List<Sport> sport) {
        this(date, sleep, sleepTargetMin, bedtimeTarget, nightsKnown, deepSleepWeek, restingHrWeek, baselineRestingHr,
            baselineDeepMin, restingHr, hrToday, steps, activeKcal, session, yesterdayLoad, meals, kcalSoFar,
            kcalTarget, proteinG, proteinTarget, carbsG, fatG, checkins, intention, observations, calendar, weight,
            recovery, seasonRules, sport, List.of());
    }

    /** The pre-sport shape — season rules, no sport layer. */
    public BoopDay(LocalDate date, Sleep sleep, int sleepTargetMin, LocalTime bedtimeTarget, int nightsKnown,
                   List<Integer> deepSleepWeek, List<Integer> restingHrWeek, Double baselineRestingHr,
                   Double baselineDeepMin, Integer restingHr, HrToday hrToday, Integer steps, Integer activeKcal,
                   Session session, WorkoutLoad yesterdayLoad, List<Meal> meals, int kcalSoFar, int kcalTarget,
                   int proteinG, int proteinTarget, int carbsG, int fatG, List<Checkin> checkins, Intention intention,
                   List<Observation> observations, Calendar calendar, Weight weight, Recovery recovery,
                   String seasonRules) {
        this(date, sleep, sleepTargetMin, bedtimeTarget, nightsKnown, deepSleepWeek, restingHrWeek, baselineRestingHr,
            baselineDeepMin, restingHr, hrToday, steps, activeKcal, session, yesterdayLoad, meals, kcalSoFar,
            kcalTarget, proteinG, proteinTarget, carbsG, fatG, checkins, intention, observations, calendar, weight,
            recovery, seasonRules, List.of(), List.of());
    }

    /** The pre-season shape — no season rules. */
    public BoopDay(LocalDate date, Sleep sleep, int sleepTargetMin, LocalTime bedtimeTarget, int nightsKnown,
                   List<Integer> deepSleepWeek, List<Integer> restingHrWeek, Double baselineRestingHr,
                   Double baselineDeepMin, Integer restingHr, HrToday hrToday, Integer steps, Integer activeKcal,
                   Session session, WorkoutLoad yesterdayLoad, List<Meal> meals, int kcalSoFar, int kcalTarget,
                   int proteinG, int proteinTarget, int carbsG, int fatG, List<Checkin> checkins, Intention intention,
                   List<Observation> observations, Calendar calendar, Weight weight, Recovery recovery) {
        this(date, sleep, sleepTargetMin, bedtimeTarget, nightsKnown, deepSleepWeek, restingHrWeek, baselineRestingHr,
            baselineDeepMin, restingHr, hrToday, steps, activeKcal, session, yesterdayLoad, meals, kcalSoFar,
            kcalTarget, proteinG, proteinTarget, carbsG, fatG, checkins, intention, observations, calendar, weight,
            recovery, "");
    }

    /** The same day carrying the season's rules. */
    public BoopDay withSeasonRules(String rules) {
        return new BoopDay(date, sleep, sleepTargetMin, bedtimeTarget, nightsKnown, deepSleepWeek, restingHrWeek,
            baselineRestingHr, baselineDeepMin, restingHr, hrToday, steps, activeKcal, session, yesterdayLoad, meals,
            kcalSoFar, kcalTarget, proteinG, proteinTarget, carbsG, fatG, checkins, intention, observations, calendar,
            weight, recovery, rules == null ? "" : rules, sport, todayLoad, loadHistory, regen, movements);
    }

    /** The same day with the recovery inputs. */
    public BoopDay withRegen(RegenInputs inputs) {
        return new BoopDay(date, sleep, sleepTargetMin, bedtimeTarget, nightsKnown, deepSleepWeek, restingHrWeek,
            baselineRestingHr, baselineDeepMin, restingHr, hrToday, steps, activeKcal, session, yesterdayLoad, meals,
            kcalSoFar, kcalTarget, proteinG, proteinTarget, carbsG, fatG, checkins, intention, observations, calendar,
            weight, recovery, seasonRules, sport, todayLoad, loadHistory, inputs, movements);
    }

    /** The same day with what he logged as sport and movement. */
    public BoopDay withMovements(Movements logged) {
        return new BoopDay(date, sleep, sleepTargetMin, bedtimeTarget, nightsKnown, deepSleepWeek, restingHrWeek,
            baselineRestingHr, baselineDeepMin, restingHr, hrToday, steps, activeKcal, session, yesterdayLoad, meals,
            kcalSoFar, kcalTarget, proteinG, proteinTarget, carbsG, fatG, checkins, intention, observations, calendar,
            weight, recovery, seasonRules, sport, todayLoad, loadHistory, regen, logged);
    }

    /** Number of quarter-hour busy slots covering 06:00–24:00. */
    public static final int BUSY_SLOTS = 72;
    /** First busy slot starts here; slot {@code i} covers {@code 06:00 + 15·i} for 15 minutes. */
    public static final LocalTime BUSY_FROM = LocalTime.of(6, 0);
    public static final int SLOT_MINUTES = 15;

    /** {@code totalMin} = logged duration; stage minutes are null on sparse (manual) rows. */
    public record Sleep(UUID id, String bedtime, String wakeup, int totalMin, Integer deepMin, Integer remMin,
                        Integer lightMin, Integer awakeMin, Integer quality, List<Segment> hypnogram,
                        Integer sleepingHr) {

        /** A night without its own pulse ({@code sleepingHr}: the night's average, mezo-r36n9.526). */
        public Sleep(UUID id, String bedtime, String wakeup, int totalMin, Integer deepMin, Integer remMin,
                     Integer lightMin, Integer awakeMin, Integer quality, List<Segment> hypnogram) {
            this(id, bedtime, wakeup, totalMin, deepMin, remMin, lightMin, awakeMin, quality, hypnogram, null);
        }
    }

    /** One run of equal stages: 0 awake, 1 REM, 2 light, 3 deep. */
    public record Segment(int stage, int minutes) {}

    public record HrToday(Integer min, Integer avg, Integer max) {}

    /** {@code time} = moved time if overridden, else {@code plannedTime} (the weekday's gym slot);
     *  both null without a slot. {@code minutes} = the template's estimate, null when unset.
     *  {@code done}: finished today (train / sport log, else a wearable workout in the planned window);
     *  {@code doneMinutes} / {@code avgHr} come from the matched wearable workout when there is one
     *  (Huawei rows carry no HR → null). */
    public record Session(String title, LocalTime time, LocalTime plannedTime, Integer minutes,
                          List<Exercise> exercises, boolean done, Integer doneMinutes, Integer avgHr) {

        /** A planned session not (yet) known to be done. */
        public Session(String title, LocalTime time, LocalTime plannedTime, Integer minutes,
                       List<Exercise> exercises) {
            this(title, time, plannedTime, minutes, exercises, false, null, null);
        }

        /** The same session, marked done with the minutes / average HR of what was actually done. */
        Session withDone(Integer doneMinutes, Integer avgHr) {
            return new Session(title, time, plannedTime, minutes, exercises, true, doneMinutes, avgHr);
        }
    }

    public record Exercise(String name, int sets) {}

    /**
     * One planned or logged sport occurrence of the day (Boop Sport S1). {@code sport} is one of the twelve kinds;
     * {@code time} its clock start (the log's when logged, else the slot / event's), {@code minutes} its length.
     * {@code done}: logged that day, or the sport's own Health workout overlapped it; {@code doneMinutes} /
     * {@code avgHr} from that workout when there is one, else the log's minutes.
     */
    public record Sport(String sport, LocalTime time, Integer minutes, boolean done, Integer doneMinutes,
                        Integer avgHr) {

        /** A planned sport not (yet) known to be done. */
        public Sport(String sport, LocalTime time, Integer minutes) {
            this(sport, time, minutes, false, null, null);
        }

        Sport withDone(Integer doneMinutes, Integer avgHr) {
            return new Sport(sport, time, minutes, true, doneMinutes, avgHr);
        }
    }

    public record WorkoutLoad(int minutes, int kcal) {}

    /** One training session of the day for the Terhelés score: {@code kind} gym / sport (a log), strength / walk / health (a
     *  Health workout nobody logged). {@code rpe} is the log's effort, {@code sets} a gym log's working sets,
     *  {@code kcal} the session's active energy; each null when unknown. */
    public record LoadItem(String kind, int minutes, Double rpe, Integer sets, Integer kcal) {
        public LoadItem(String kind, int minutes, Double rpe) {
            this(kind, minutes, rpe, null, null);
        }
    }

    /** What loaded one past day (mezo-r36n9.288.20). */
    public record DayLoad(LocalDate date, List<LoadItem> items, Integer steps, Integer activeKcal) {}

    public record Meal(LocalTime time, String title, String slot, int kcal, int proteinG, boolean logged) {}

    /** {@code slot} ∈ morning|midday|afternoon|evening (configured slot times in order). */
    public record Checkin(String slot, LocalTime time, boolean done, String summary) {}

    public record Intention(String creed, List<String> foci) {}

    /** {@code id} is a pattern id {@code decidePattern} accepts; {@code strength} 0..5. */
    public record Observation(String id, String lead, String bold, String tail, int strength) {}

    /** Events of the day in local time; {@code busySlots} has {@link #BUSY_SLOTS} flags. */
    public record Calendar(int count, List<Boolean> busySlots, List<CalendarItem> events) {}

    /** A timed calendar event in local clock time (all-day events: both times null). */
    public record CalendarItem(String title, LocalTime start, LocalTime end, boolean allDay) {}

    /** Latest weigh-in on/before the day and the EWMA trend at that point. */
    public record Weight(double kg, double trendKg) {}

    /** Kímélő mód covering the day: Hungarian reason label and 1-based day index. */
    public record Recovery(String reason, int day) {}

    /** {@code previousNights}: minutes of the known nights among the 6 days before {@link #date}; {@code
     *  restingHistory}: the pulses of the 60 days before it, of the one kind in use ({@code nightPulse}: the night's
     *  pulse, when the day has no resting pulse, mezo-r36n9.526); {@code morning} null = the morning check-in is not
     *  done; {@code kimelo} null = none, and a day released for training still counts (the body is recovering). */
    public record RegenInputs(List<Integer> previousNights, List<Integer> restingHistory, Morning morning,
                              Kimelo kimelo, boolean nightPulse) {
        public static final RegenInputs EMPTY = new RegenInputs(List.of(), List.of(), null, null);

        /** The resting pulse is in use (a watch); {@code nightPulse} marks a day judged by the night's pulse. */
        public RegenInputs(List<Integer> previousNights, List<Integer> restingHistory, Morning morning, Kimelo kimelo) {
            this(previousNights, restingHistory, morning, kimelo, false);
        }

        public RegenInputs {
            previousNights = List.copyOf(previousNights);
            restingHistory = List.copyOf(restingHistory);
        }
    }

    /** The morning check-in's answers, 1..10; null = skipped. Soreness and stress: higher is worse. */
    public record Morning(Integer rested, Integer energy, Integer soreness, Integer stress, Boolean pain,
                          Integer painIntensity) {}

    /** Kímélő mód for Regeneráció: {@code BETEG} illness and stomach bug, {@code EGYEB} every other reason. */
    public enum Kimelo { BETEG, EGYEB }
}
