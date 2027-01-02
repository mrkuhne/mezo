package io.mrkuhne.mezo.feature.biometrics.sleep.service;

import io.mrkuhne.mezo.feature.biometrics.sleep.entity.DaytimeSleepEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.DaytimeSleepRepository;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Sleeps that are not a night (owner, 2027-01-02, mezo-r36n9.618): shown and told apart, and in no average, score or
 * chart of the nights. An afternoon sleep told as the night made his usual length shorter and his evaluation wrong.
 */
@Service
@RequiredArgsConstructor
public class DaytimeSleepService {

    /** A sleep begun before this hour is the end of a night: after a late party he may lie down at nine. */
    static final LocalTime DAY_BEGINS = LocalTime.of(10, 0);
    private static final LocalTime EVENING_BEGINS = LocalTime.of(18, 0);

    private final DaytimeSleepRepository repository;

    /** {@code start} and {@code end} are both on {@code date}; {@code typed} is the one he wrote in himself. */
    public record DaytimeSleep(LocalDate date, LocalTime start, LocalTime end, int asleepMin, String sourceApp, boolean typed) {

        /** What it is called wherever he reads it. */
        public String title() {
            return start.isBefore(EVENING_BEGINS) ? "Nappali alvás" : "Esti alvás";
        }

        private boolean overlaps(DaytimeSleep other) {
            return date.equals(other.date) && start.isBefore(other.end) && other.start.isBefore(end);
        }
    }

    /** The two clock times of a daytime sleep. */
    public record Hours(LocalTime start, LocalTime end) {}

    /** It begins at 10:00 or later and ends on the same day; the phone's {@code SleepNightBuilder} has the same rule. */
    public static boolean isDaytime(LocalTime start, LocalTime end) {
        return !start.isBefore(DAY_BEGINS) && start.isBefore(end);
    }

    /** The times as the phone and the sheet send them, when they are those of a daytime sleep. */
    public static Optional<Hours> hoursOf(String bedtime, String wakeup) {
        try {
            Hours hours = new Hours(LocalTime.parse(bedtime), LocalTime.parse(wakeup));
            return isDaytime(hours.start(), hours.end()) ? Optional.of(hours) : Optional.empty();
        } catch (DateTimeParseException | NullPointerException e) {
            return Optional.empty(); // without two clock times there is nothing to tell it by: a night as before
        }
    }

    /** Oldest first; both ends count. */
    @Transactional(readOnly = true)
    public List<DaytimeSleep> between(UUID owner, LocalDate from, LocalDate to) {
        return rows(owner, from, to).stream().map(DaytimeSleepService::of).toList();
    }

    /**
     * {@code sleeps} become all there is between the two days, beside what he wrote in himself and none of them saw.
     * What has not changed is not written again.
     */
    @Transactional
    public void replace(UUID owner, LocalDate from, LocalDate to, List<DaytimeSleep> sleeps) {
        List<DaytimeSleepEntity> gone = new ArrayList<>(rows(owner, from, to));
        gone.removeIf(r -> r.isTyped() && sleeps.stream().noneMatch(of(r)::overlaps));
        sleeps.forEach(s -> save(owner, s, gone));
        repository.deleteAll(gone);
        repository.flush();
    }

    /**
     * One more, or a newer version of the ones it overlaps; what he writes in himself does not replace what was measured.
     * Gives the id of the row that holds it.
     */
    @Transactional
    public UUID add(UUID owner, DaytimeSleep sleep) {
        List<DaytimeSleepEntity> older = new ArrayList<>(rows(owner, sleep.date(), sleep.date()).stream()
            .filter(r -> of(r).overlaps(sleep)).toList());
        Optional<DaytimeSleepEntity> measured = older.stream().filter(r -> !r.isTyped()).findFirst();
        if (sleep.typed() && measured.isPresent()) {
            return measured.get().getId();
        }
        UUID id = save(owner, sleep, older);
        repository.deleteAll(older);
        repository.flush();
        return id;
    }

    /** Takes the row it was written to out of {@code stored}. */
    private UUID save(UUID owner, DaytimeSleep s, List<DaytimeSleepEntity> stored) {
        DaytimeSleepEntity row = stored.stream()
            .filter(r -> r.getDate().equals(s.date()) && r.getStartTime().equals(s.start())).findFirst().orElse(null);
        if (row != null) {
            stored.remove(row);
            if (of(row).equals(s)) {
                return row.getId();
            }
        } else {
            row = new DaytimeSleepEntity();
            row.setCreatedBy(owner);
            row.setDate(s.date());
            row.setStartTime(s.start());
        }
        row.setEndTime(s.end());
        row.setAsleepMin(s.asleepMin());
        row.setSourceApp(s.sourceApp());
        row.setTyped(s.typed());
        return repository.save(row).getId();
    }

    private List<DaytimeSleepEntity> rows(UUID owner, LocalDate from, LocalDate to) {
        return repository.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscStartTimeAsc(owner, from, to);
    }

    static DaytimeSleep of(DaytimeSleepEntity e) {
        return new DaytimeSleep(e.getDate(), e.getStartTime(), e.getEndTime(), e.getAsleepMin(), e.getSourceApp(),
            e.isTyped());
    }
}
