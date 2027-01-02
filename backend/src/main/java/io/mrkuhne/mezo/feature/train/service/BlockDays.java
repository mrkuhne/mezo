package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

/**
 * One block's day rows with its calendar: which of them stands on a date (mezo-r36n9.593). In a block that alternates an
 * A and a B week only the date's own week counts ({@link WeekVariant}); in a one-week block every row does, on any date.
 * Built by {@link BlockDaysReader}. Pure.
 *
 * @param rows     every row of the block, instances included, in order
 * @param training the template days with exercises; read only for an alternating block, else empty
 */
public record BlockDays(LocalDate start, int weeks, List<WorkoutSessionEntity> rows, Set<UUID> training) {

    /** No running block. */
    public static final BlockDays NONE = new BlockDays(null, 1, List.of(), Set.of());

    public boolean alternates() {
        return WeekVariant.alternates(rows);
    }

    /** The template day of {@code date}'s weekday in its own week; a rest day of the plan too. */
    public Optional<WorkoutSessionEntity> at(LocalDate date) {
        return on(date, alternates() ? WeekVariant.of(start, date, weeks) : null);
    }

    /** The date is a gym day by the plan: a day stands on it, and in an alternating block it trains as well. */
    boolean holds(LocalDate date) {
        return at(date).filter(d -> !alternates() || training.contains(d.getId())).isPresent();
    }

    /** The gym days of {@code date}'s own week, Monday to Sunday; in an alternating block its own ones (mezo-r36n9.623). */
    public int trainingDaysOfWeek(LocalDate date) {
        LocalDate monday = date.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        return (int) monday.datesUntil(monday.plusWeeks(1)).filter(this::holds).count();
    }

    /**
     * A weekday the block trains on in its other week only. The weekly gym times know the weekday, not the week, so
     * their readers leave such a date out. Never true outside the block's own weeks.
     */
    public boolean restsHere(LocalDate date) {
        if (!alternates() || date.isBefore(start) || ChronoUnit.WEEKS.between(start, date) >= weeks) {
            return false;
        }
        String other = WeekVariant.A.equals(WeekVariant.of(start, date, weeks)) ? WeekVariant.B : WeekVariant.A;
        return !holds(date) && on(date, other).filter(d -> training.contains(d.getId())).isPresent();
    }

    private Optional<WorkoutSessionEntity> on(LocalDate date, String variant) {
        String label = WorkoutService.HU_DAY_LABELS.get(date.getDayOfWeek().getValue() - 1);
        return (variant == null ? rows : WeekVariant.rowsFor(rows, variant)).stream()
            .filter(s -> s.getTemplateSessionId() == null && label.equals(s.getDayLabel())).findFirst();
    }
}
