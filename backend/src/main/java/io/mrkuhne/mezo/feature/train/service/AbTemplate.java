package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.entity.json.GymExerciseJson;
import io.mrkuhne.mezo.feature.train.entity.json.MesoDayJson;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.springframework.http.HttpStatus;

/**
 * The plan document of a block that alternates an A and a B week (mezo-r36n9.593): what makes one valid, and keeping the
 * days of one workout ({@code workoutKey}) the same. A one-week document passes through, without letters or keys. Pure.
 */
final class AbTemplate {

    static final String INVALID = "TRAIN_WEEK_VARIANT_INVALID";
    static final String ROUNDS_INVALID = "TRAIN_MESO_ROUNDS_INVALID";

    /** How a split label says the workouts a week; „3-4×/hét” is a range, not a count. */
    private static final Pattern PER_WEEK = Pattern.compile("(?<![\\d–-])\\d+×/hét|A héten \\d+×, B héten \\d+×");

    private AbTemplate() {}

    static boolean alternates(List<MesoDayJson> days) {
        return days.stream().anyMatch(d -> d.weekVariant() != null);
    }

    /**
     * The document as it may be stored: both weeks present, every day in one of them, a weekday once a week, days of one
     * key with the same exercises in the same order, and a length of full rounds. A workout without a key gets one.
     */
    static List<MesoDayJson> checked(List<MesoDayJson> days, int weeks) {
        if (!alternates(days)) {
            return days.stream().map(d -> d.workoutKey() == null ? d : d.withWorkoutKey(null)).toList();
        }
        Set<String> seen = new HashSet<>();
        Set<String> letters = new HashSet<>();
        Map<UUID, List<Object>> workouts = new HashMap<>();
        for (MesoDayJson d : days) {
            if (d.weekVariant() == null || !seen.add(d.weekVariant() + d.day())) {
                throw refused(INVALID);
            }
            letters.add(d.weekVariant());
            List<Object> exercises = d.exercises().stream().map(AbTemplate::identity).toList();
            if (d.workoutKey() != null && !workouts.computeIfAbsent(d.workoutKey(), k -> exercises).equals(exercises)) {
                throw refused(INVALID);
            }
        }
        if (letters.size() != 2) {
            throw refused(INVALID);
        }
        if (!Rounds.allowed(weeks)) {
            throw refused(ROUNDS_INVALID);
        }
        return days.stream()
            .map(d -> d.workoutKey() == null && !d.exercises().isEmpty() ? d.withWorkoutKey(UUID.randomUUID()) : d).toList();
    }

    /**
     * A stored plan of two weeks never loses them by accident: an app that does not know the weeks sends its fourteen
     * days back without them, a weekday twice. Switching the weeks off sends one week's days, and that is fine.
     */
    static void keepsItsWeeks(List<MesoDayJson> stored, List<MesoDayJson> incoming) {
        if (alternates(stored) && !alternates(incoming)
            && incoming.stream().map(MesoDayJson::day).distinct().count() < incoming.size()) {
            throw refused(INVALID);
        }
    }

    /**
     * The split label with the plan's own count of workouts a week (mezo-r36n9.623): one number while the two weeks are as
     * long as each other, both when they differ. Any other label stays as it is, a one-week plan's own count too.
     */
    static String split(String label, List<MesoDayJson> days) {
        return split(label, alternates(days),
            days.stream().filter(d -> !d.exercises().isEmpty()).map(MesoDayJson::weekVariant).toList());
    }

    /** {@code training}: the week of every day with exercises, null in a one-week plan. */
    static String split(String label, boolean alternates, List<String> training) {
        if (label == null) {
            return null;
        }
        Matcher count = PER_WEEK.matcher(label);
        if (!count.find() || !alternates && !count.group().startsWith("A ")) {
            return label;
        }
        int a = Collections.frequency(training, alternates ? WeekVariant.A : null);
        int b = alternates ? Collections.frequency(training, WeekVariant.B) : a;
        return label.substring(0, count.start()) + (a == b ? a + "×/hét" : "A héten " + a + "×, B héten " + b + "×")
            + label.substring(count.end());
    }

    /** Days of one key hold exactly the first one's exercises, each row under its own id. */
    static List<MesoDayJson> linked(List<MesoDayJson> days) {
        Map<UUID, List<GymExerciseJson>> first = new HashMap<>();
        List<MesoDayJson> out = new ArrayList<>(days.size());
        for (MesoDayJson d : days) {
            List<GymExerciseJson> lead = d.workoutKey() == null ? null : first.putIfAbsent(d.workoutKey(), d.exercises());
            if (lead == null) {
                out.add(d);
                continue;
            }
            List<GymExerciseJson> own = new ArrayList<>(lead.size());
            for (int e = 0; e < lead.size(); e++) {
                own.add(lead.get(e).withId(d.exercises().get(e).id()));
            }
            out.add(d.withExercises(own));
        }
        return out;
    }

    /**
     * The first day of a planned block that is started today: before its own Monday it can only begin on another Monday,
     * which is then its first day; on or after it the block goes on from its own.
     */
    static LocalDate startedOn(LocalDate start, LocalDate today) {
        if (!start.isAfter(today)) {
            return start;
        }
        if (today.getDayOfWeek() != DayOfWeek.MONDAY) {
            throw refused(TrainService.WEEK_VARIANT_MONDAY);
        }
        return today;
    }

    static SystemRuntimeErrorException refused(String code) {
        return new SystemRuntimeErrorException(SystemMessage.error(code).build(), HttpStatus.BAD_REQUEST);
    }

    private static Object identity(GymExerciseJson e) {
        return e.catalogId() != null ? e.catalogId() : e.name();
    }
}
