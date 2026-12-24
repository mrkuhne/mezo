package io.mrkuhne.mezo.feature.wearable.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.wearable.entity.WearableWorkoutEntity;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/**
 * The watch's figure for one logged session (mezo-r36n9.526): only the rows that are this session are compared, so
 * another activity recorded over the same window can never take its place. Invented figures.
 */
class WatchWorkoutEnergyAdapterTest {

    private static final Instant T0 = Instant.parse("2026-03-02T17:00:00Z");

    private static WearableWorkoutEntity row(int n, String type, int kcal) {
        WearableWorkoutEntity w = new WearableWorkoutEntity();
        w.setId(new UUID(0, n));
        w.setActivityType(type);
        w.setStartAt(T0);
        w.setEndAt(T0.plusSeconds(3600));
        w.setKcal(kcal);
        return w;
    }

    @Test
    void aRunOverTheSameWindowNeverHidesTheStrengthRow() {
        WearableWorkoutEntity run = row(1, "running", 900);         // the lower id: it would win a plain tie
        WearableWorkoutEntity strength = row(2, "strength", 412);

        assertThat(WatchWorkoutEnergyAdapter.best(List.of(run, strength), w -> "strength".equals(w.getActivityType())))
            .contains(412);
        assertThat(WatchWorkoutEnergyAdapter.best(List.of(strength, run), w -> "strength".equals(w.getActivityType())))
            .contains(412);
    }

    @Test
    void twoCopiesOfTheSessionGiveOneFigure_neverTheirSum() {
        List<WearableWorkoutEntity> rows = List.of(row(1, "strength", 398), row(2, "strength", 412));

        assertThat(WatchWorkoutEnergyAdapter.best(rows, w -> true)).contains(412);
    }

    @Test
    void noMatchingRowGivesNothing() {
        assertThat(WatchWorkoutEnergyAdapter.best(List.of(row(1, "running", 900)), w -> false)).isEmpty();
        assertThat(WatchWorkoutEnergyAdapter.best(List.of(row(2, "strength", 0)), w -> true)).isEmpty();
    }
}
