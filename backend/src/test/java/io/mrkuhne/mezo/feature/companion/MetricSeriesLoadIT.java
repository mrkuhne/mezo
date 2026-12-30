package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.MetricSeriesService;
import io.mrkuhne.mezo.feature.train.entity.ExerciseEntity;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.RunningBlockEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.RunningPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/**
 * What counts as training load (mezo-r36n9.585): every training, once, and no walk. A run and a
 * bodyweight workout used to add nothing, and a walk used to count like a match.
 */
@Transactional
@ActiveProfiles("companion-fake")
class MetricSeriesLoadIT extends AbstractIntegrationTest {

    private static final LocalDate MONDAY = LocalDate.of(2026, 6, 15);

    @Autowired private MetricSeriesService metricSeriesService;
    @Autowired private SportSessionRepository sportSessionRepository;
    @Autowired private UserPopulator userPopulator;
    @Autowired private TrainPopulator trainPopulator;
    @Autowired private RunningPopulator runningPopulator;

    private UUID owner() {
        return userPopulator.createUser().getId();
    }

    private void sport(UUID owner, String kind, int minutes) {
        SportSessionEntity s = trainPopulator.createSportSession(owner, MONDAY, minutes);
        s.setSport(kind);
        sportSessionRepository.saveAndFlush(s);
    }

    private void run(UUID owner, int minutes) {
        RunningBlockEntity block = runningPopulator.createBlock(owner, "Alap", "active");
        runningPopulator.createRunLog(owner, block.getId(), 1, "tue", MONDAY, null, 6, null, null, minutes);
    }

    private WorkoutSessionEntity gym(UUID owner, Integer activeSeconds) {
        MesocycleEntity meso = trainPopulator.createActiveMeso(owner);
        WorkoutSessionEntity template = trainPopulator.createTemplateDay(owner, meso.getId(), "Push");
        return trainPopulator.createWorkoutInstance(owner, template, MONDAY, "completed", activeSeconds);
    }

    private double load(UUID owner) {
        Map<LocalDate, Double> series = metricSeriesService.series(owner, MetricKey.COMBINED_LOAD_MIN, MONDAY, MONDAY);
        return series.getOrDefault(MONDAY, 0.0);
    }

    @Test
    void walkAddsNoLoad() {
        UUID owner = owner();
        sport(owner, "walking", 40);

        assertThat(load(owner)).isEqualTo(0.0);
        assertThat(metricSeriesService.series(owner, MetricKey.SPORT_LOAD_MIN, MONDAY, MONDAY)).isEmpty();
    }

    @Test
    void skiingAddsItsMinutes() {
        UUID owner = owner();
        sport(owner, "skiing", 90);
        sport(owner, "walking", 40);

        assertThat(load(owner)).isEqualTo(90.0);
    }

    @Test
    void runAddsItsMinutes() {
        UUID owner = owner();
        run(owner, 30);

        assertThat(load(owner)).isEqualTo(30.0);
    }

    @Test
    void sameRunTwiceCountsOnce() {
        UUID owner = owner();
        run(owner, 30);
        sport(owner, "running", 35);

        assertThat(load(owner)).isEqualTo(35.0);
    }

    @Test
    void bodyweightSessionCountsItsMinutes() {
        UUID owner = owner();
        gym(owner, 2400);

        assertThat(load(owner)).isEqualTo(40.0);
        assertThat(metricSeriesService.series(owner, MetricKey.GYM_VOLUME_KG, MONDAY, MONDAY)).isEmpty();
    }

    @Test
    void gymWithWeightsCountsItsVolumeAndNotItsMinutes() {
        UUID owner = owner();
        WorkoutSessionEntity session = gym(owner, 2400);
        ExerciseEntity bench = trainPopulator.createExercise(owner, session.getId(), "Fekvenyomás", "chest", "compound");
        trainPopulator.createLoggedSet(owner, bench.getId(), session.getId(), 0, "100", 10, 1);
        double volume = metricSeriesService.series(owner, MetricKey.GYM_VOLUME_KG, MONDAY, MONDAY).get(MONDAY);

        assertThat(volume).isEqualTo(1000.0);
        assertThat(load(owner)).isGreaterThan(0.0).isLessThan(40.0);
    }
}
