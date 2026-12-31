package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.entity.RunSessionLogEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.feature.train.service.sport.SportWorkoutKinds;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeParseException;
import java.time.format.TextStyle;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

/**
 * The sport and movement he logged, in one written form for every text the AI is given (mezo-r36n9.581): the chat's day
 * block, the day close and check-in line, the morning brief, the day and week reviews. Planned or not, a walk too — here
 * they are only listed; what counts as training or load is decided elsewhere.
 */
@Service
@RequiredArgsConstructor
public class LoggedMovements {

    private static final Locale HU = Locale.of("hu");

    private final SportSessionRepository sessions;

    /** The day's movements in clock order (one without a time last), one line each; empty when nothing is logged. */
    public List<String> day(UUID user, LocalDate date) {
        return sorted(sessions.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(user, date, date)).stream()
            .map(LoggedMovements::line).toList();
    }

    /** The day's movements already over at {@code hhmm}: a sentence written about noon must not know the evening. */
    public List<String> dayUntil(UUID user, LocalDate date, String hhmm) {
        LocalTime time = clock(hhmm);
        return sorted(sessions.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(user, date, date)).stream()
            .filter(s -> isOver(s, time)).map(LoggedMovements::line).toList();
    }

    /** One "- 2026-12-27 vasárnap: …" line per movement, oldest first; "" without one. */
    public String days(UUID user, LocalDate from, LocalDate to) {
        StringBuilder b = new StringBuilder();
        for (SportSessionEntity s : sorted(
                sessions.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(user, from, to))) {
            b.append("- ").append(s.getDate()).append(' ')
                .append(s.getDate().getDayOfWeek().getDisplayName(TextStyle.FULL, HU))
                .append(": ").append(line(s)).append('\n');
        }
        return b.toString();
    }

    /** "síelés 12:25, 70 perc, intenzitás 6/10, 480 kcal" — only what is known. */
    public static String line(SportSessionEntity s) {
        StringBuilder b = new StringBuilder(SportKindNames.of(s.getSport()));
        if (s.getTime() != null && !s.getTime().isBlank()) {
            b.append(' ').append(s.getTime().strip());
        }
        b.append(lengthAndEffort(s));
        if (s.getKcal() != null) {
            // an estimate is never told as a measurement
            b.append(Boolean.TRUE.equals(s.getKcalIsEstimate()) ? ", kb. " + s.getKcal() + " kcal (becslés)"
                : ", " + s.getKcal() + " kcal");
        }
        return b.toString();
    }

    /** "röplabda, 90 perc, intenzitás 6,8/10": what was done, without its clock time and energy. */
    static String summary(SportSessionEntity s) {
        return SportKindNames.of(s.getSport()) + lengthAndEffort(s);
    }

    /** "30 perc, 6 kör, intenzitás 8/10": the logged run's own figures; "naplózva" without any. */
    static String summary(RunSessionLogEntity r) {
        List<String> parts = new ArrayList<>();
        if (r.getDurationMin() != null) {
            parts.add(r.getDurationMin() + " perc");
        }
        if (r.getCompletedRounds() != null) {
            parts.add(r.getCompletedRounds() + " kör");
        }
        if (r.getRpeActual() != null) {
            parts.add("intenzitás " + r.getRpeActual() + "/10");
        }
        return parts.isEmpty() ? "naplózva" : String.join(", ", parts);
    }

    private static String lengthAndEffort(SportSessionEntity s) {
        String effort = effort(s);
        return (s.getDurationMin() == null ? "" : ", " + s.getDurationMin() + " perc")
            + (effort == null ? "" : ", " + effort);
    }

    /** "futás, 30 perc, intenzitás 8/10": a run log in the same written form (it has no clock time). */
    public static String line(RunSessionLogEntity r) {
        return SportKindNames.of(SportWorkoutKinds.RUNNING)
            + (r.getDurationMin() == null ? "" : ", " + r.getDurationMin() + " perc")
            + (r.getRpeActual() == null ? "" : ", intenzitás " + r.getRpeActual() + "/10")
            + (r.getKcal() == null ? "" : Boolean.TRUE.equals(r.getKcalIsEstimate())
                ? ", kb. " + r.getKcal() + " kcal (becslés)" : ", " + r.getKcal() + " kcal");
    }

    /** "intenzitás 6,5/10": the one effort figure of a session, its RPE before the older self-rating; null without either. */
    public static String effort(SportSessionEntity s) {
        BigDecimal effort = s.getRpe() != null ? s.getRpe()
            : s.getIntensity() == null ? null : BigDecimal.valueOf(s.getIntensity());
        return effort == null ? null
            : "intenzitás " + effort.stripTrailingZeros().toPlainString().replace('.', ',') + "/10";
    }

    static List<SportSessionEntity> sorted(List<SportSessionEntity> rows) {
        return rows.stream().sorted(Comparator.comparing(SportSessionEntity::getDate)
            .thenComparing(s -> clock(s.getTime()), Comparator.nullsLast(Comparator.naturalOrder()))
            // a tie must not flip the order: the lines are part of cache keys
            .thenComparing(SportSessionEntity::getId, Comparator.nullsLast(Comparator.naturalOrder()))).toList();
    }

    private static boolean isOver(SportSessionEntity s, LocalTime time) {
        LocalTime start = clock(s.getTime());
        if (start == null || time == null) {
            return false;
        }
        int end = start.toSecondOfDay() / 60 + (s.getDurationMin() == null ? 0 : s.getDurationMin());
        return end <= time.toSecondOfDay() / 60;
    }

    private static LocalTime clock(String hhmm) {
        if (hhmm == null || hhmm.isBlank()) {
            return null;
        }
        try {
            return LocalTime.parse(hhmm.strip());
        } catch (DateTimeParseException e) {
            return null;
        }
    }
}
