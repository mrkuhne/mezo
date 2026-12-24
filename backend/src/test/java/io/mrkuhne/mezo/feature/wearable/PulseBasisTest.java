package io.mrkuhne.mezo.feature.wearable;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.wearable.service.PulseBasis;
import io.mrkuhne.mezo.feature.wearable.service.PulseBasis.Kind;
import java.time.LocalDate;
import java.util.HashMap;
import java.util.Map;
import org.junit.jupiter.api.Test;

/** One kind of pulse per day, and a history of that kind only (mezo-r36n9.526). Invented figures. */
class PulseBasisTest {

    private static final LocalDate DAY = LocalDate.of(2026, 3, 20);

    @Test
    void restingWinsWhenTheDayHasBoth() {
        var r = PulseBasis.pick(DAY, Map.of(DAY, 60, DAY.minusDays(1), 61), Map.of(DAY, 52, DAY.minusDays(1), 53));

        assertThat(r.kind()).isEqualTo(Kind.RESTING);
        assertThat(r.today()).isEqualTo(60);
        assertThat(r.history()).containsExactly(61);
    }

    @Test
    void nightWhenTheDayHasNoResting() {
        var r = PulseBasis.pick(DAY, Map.of(DAY.minusDays(1), 61), Map.of(DAY, 52, DAY.minusDays(1), 53));

        assertThat(r.kind()).isEqualTo(Kind.NIGHT);
        assertThat(r.night()).isTrue();
        assertThat(r.today()).isEqualTo(52);
        assertThat(r.history()).containsExactly(53);
    }

    @Test
    void historyHoldsOnlyTheSameKind() {
        // Twenty watch days, then the ring: three nights with a night pulse and no resting pulse.
        Map<LocalDate, Integer> resting = new HashMap<>();
        for (int back = 23; back > 3; back--) {
            resting.put(DAY.minusDays(back), 60);
        }
        Map<LocalDate, Integer> night = Map.of(DAY.minusDays(2), 51, DAY.minusDays(1), 52, DAY, 50);

        var r = PulseBasis.pick(DAY, resting, night);

        assertThat(r.kind()).isEqualTo(Kind.NIGHT);
        assertThat(r.history()).containsExactly(51, 52);
    }

    @Test
    void historyExcludesTheDayAndLaterDays() {
        var r = PulseBasis.pick(DAY, Map.of(DAY.minusDays(2), 58, DAY, 60, DAY.plusDays(1), 70), Map.of());

        assertThat(r.history()).containsExactly(58);
    }

    @Test
    void historyIsOldestFirst() {
        var r = PulseBasis.pick(DAY, Map.of(), Map.of(DAY.minusDays(1), 53, DAY.minusDays(3), 51, DAY.minusDays(2), 52, DAY, 50));

        assertThat(r.history()).containsExactly(51, 52, 53);
    }

    @Test
    void aDayWithoutAPulseKeepsTheKindOfTheLatestEarlierDay() {
        var ring = PulseBasis.pick(DAY, Map.of(DAY.minusDays(9), 60), Map.of(DAY.minusDays(1), 52));
        var watch = PulseBasis.pick(DAY, Map.of(DAY.minusDays(1), 60), Map.of(DAY.minusDays(9), 52));

        assertThat(ring.kind()).isEqualTo(Kind.NIGHT);
        assertThat(ring.today()).isNull();
        assertThat(ring.history()).containsExactly(52);
        assertThat(watch.kind()).isEqualTo(Kind.RESTING);
        assertThat(watch.today()).isNull();
    }

    @Test
    void nothingKnownIsAnEmptyRestingReading() {
        var r = PulseBasis.pick(DAY, Map.of(), Map.of());

        assertThat(r.kind()).isEqualTo(Kind.RESTING);
        assertThat(r.today()).isNull();
        assertThat(r.history()).isEmpty();
    }

    @Test
    void zeroIsNotAPulse() {
        var r = PulseBasis.pick(DAY, Map.of(DAY, 0), Map.of(DAY, 52, DAY.minusDays(1), 0));

        assertThat(r.kind()).isEqualTo(Kind.NIGHT);
        assertThat(r.today()).isEqualTo(52);
        assertThat(r.history()).isEmpty();
    }
}
