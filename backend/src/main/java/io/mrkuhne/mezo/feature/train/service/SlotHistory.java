package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.api.dto.RecordBaseline;
import io.mrkuhne.mezo.api.dto.RecordBaselineDay;
import io.mrkuhne.mezo.api.dto.RecordSetRef;
import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * The history of one exercise on one day of a block (mezo-r36n9.235, spec §5.1–§5.4), read by
 * {@link SlotHistoryResolver}.
 *
 * @param shared       every completed instance of the identity (any day, block or custom workout), newest first
 * @param day          the instances of this template day only, newest first
 * @param allTimeBest  the best set over {@code shared}; null without a weighted set
 * @param days         the block's live days to compare, in block order; empty in {@link Scope#SHARED}
 * @param rangeByRow   the rep range of every exercise row of the identity, deleted rows included
 */
public record SlotHistory(
    Scope scope,
    Source source,
    List<Instance> shared,
    List<Instance> day,
    Best allTimeBest,
    List<DayBest> days,
    Map<UUID, int[]> rangeByRow) {

    /** Whether the block trains the exercise on one day ({@code SHARED}) or on more ({@code DAY}). */
    public enum Scope { DAY, SHARED }

    /** Where last time and the recommended weight come from (spec §5.3). */
    public enum Source { SHARED, DAY, FIRST_ON_DAY, DAY_STALE }

    /** One completed instance with the identity's working sets, technique sets included; {@code date} may be null. */
    public record Instance(UUID id, LocalDate date, List<ExerciseSetEntity> sets) { }

    /** The heaviest set, then the most reps, then the earliest date. */
    public record Best(BigDecimal weightKg, int reps, LocalDate date) { }

    /**
     * One block day's record; {@code best} is null when the exercise has none there yet. {@code workout} is the workout's
     * name in a block that alternates two weeks, where the record is the workout's and not the weekday's (mezo-r36n9.593).
     */
    public record DayBest(UUID templateSessionId, String dayLabel, String workout, boolean current, Best best) { }

    /** The source's instances: the day's own only for {@link Source#DAY} (a first or stale day reads the shared ones). */
    public List<Instance> reference() {
        return source == Source.DAY ? day : shared;
    }

    /** True when the recommendation must repeat the reference without a step up. */
    public boolean noStepUp() {
        return source == Source.FIRST_ON_DAY || source == Source.DAY_STALE;
    }

    /** The wire form (spec §5.6); {@code scope} and {@code source} travel as plain strings. */
    public RecordBaseline toBaseline() {
        return RecordBaseline.builder()
            .scope(scope.name())
            .source(source.name())
            .allTimeBest(toRef(allTimeBest))
            .days(days.stream().map(d -> RecordBaselineDay.builder()
                .templateSessionId(d.templateSessionId())
                .dayLabel(d.dayLabel())
                .workout(d.workout())
                .isCurrent(d.current())
                .best(toRef(d.best()))
                .build()).toList())
            .build();
    }

    private static RecordSetRef toRef(Best best) {
        return best == null ? null
            : RecordSetRef.builder().weightKg(best.weightKg()).reps(best.reps()).date(best.date()).build();
    }
}
