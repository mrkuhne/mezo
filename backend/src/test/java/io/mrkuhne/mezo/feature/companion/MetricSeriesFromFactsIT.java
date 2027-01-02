package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.DayCloseRequest;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.MetricSeriesService;
import io.mrkuhne.mezo.feature.dayclose.service.DayCloseService;
import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.transaction.annotation.Transactional;

/** What he logged as a number but no pattern seeker could see (mezo-r36n9.585, spec §6 G4). */
@Transactional
@Import(FactSamples.class)
class MetricSeriesFromFactsIT extends AbstractIntegrationTest {

    @Autowired private MetricSeriesService series;
    @Autowired private FactSamples samples;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private DayCloseService dayClose;

    private final LocalDate today = LocalDate.now(FactSamples.ZONE);

    @Test
    void alcoholCoffeeSupplementsAndTheNumberOfMealsAreSeries() {
        UUID owner = owner(FactType.DAY_MARKER, FactType.SUPPLEMENT, FactType.MEAL);

        assertThat(of(owner, MetricKey.ALCOHOL_DRINKS)).isEqualTo(Map.of(today, 2.0));
        assertThat(of(owner, MetricKey.CAFFEINE_CUPS)).isEmpty();
        assertThat(of(owner, MetricKey.SUPPLEMENTS_TAKEN)).isEqualTo(Map.of(today, 1.0));
        assertThat(of(owner, MetricKey.MEALS_LOGGED)).isEqualTo(Map.of(today, 1.0));
    }

    @Test
    void whatTheSkiingAndTheGymCarryBesidesTheMinutesIsThereToo() {
        UUID owner = owner(FactType.GYM, FactType.NEEDS, FactType.RUN, FactType.DECISION);

        assertThat(of(owner, MetricKey.GYM_SETS)).hasEntrySatisfying(today, sets -> assertThat(sets).isPositive());
        assertThat(of(owner, MetricKey.NEEDS_LEVEL)).isEqualTo(Map.of(today, 65.0));
        assertThat(of(owner, MetricKey.TRAINING_ROUNDS)).isEqualTo(Map.of(today, 6.0));
        assertThat(of(owner, MetricKey.DECISION_OUTCOME)).isEqualTo(Map.of(today, 4.0));
    }

    /** The close writes its two numbers into the evening check-in, the day's on ten steps: that one row is counted. */
    @Test
    void theEveningCloseIsCountedOnceAndOnTheScaleOfTheCheckIn() {
        UUID owner = samples.owner();
        checkIns.createCheckIn(owner, today, "08:00", 4, null, null);

        dayClose.put(owner, today, new DayCloseRequest().dayBalance(8).eveningEnergy(8));

        assertThat(of(owner, MetricKey.CHECKIN_DAY)).isEqualTo(Map.of(today, 8.0));
        assertThat(of(owner, MetricKey.CHECKIN_ENERGY)).isEqualTo(Map.of(today, 6.0));
    }

    private UUID owner(FactType... logged) {
        UUID owner = samples.owner();
        for (FactType type : logged) {
            samples.facts(today).get(type).accept(owner);
        }
        return owner;
    }

    private Map<LocalDate, Double> of(UUID owner, MetricKey key) {
        return series.series(owner, key, today, today);
    }
}
