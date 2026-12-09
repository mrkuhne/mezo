package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.train.entity.MesocycleEntity;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;

/** The finish stores the phone's stars + verdict, fill-if-empty like the note (mezo-r36n9.326). */
class WorkoutFinishStarsApiIT extends ApiIntegrationTest {

    @Autowired private TrainPopulator trainPopulator;
    @Autowired private WorkoutSessionRepository sessions;
    @Autowired private OwnerProperties ownerProperties;

    private WorkoutSessionEntity activeInstance() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        MesocycleEntity meso = trainPopulator.createMesocycle(owner, "Hyp 05", "active");
        WorkoutSessionEntity template =
            trainPopulator.createWorkoutSession(owner, meso.getId(), "Kedd", "pull", 0, "planned");
        return trainPopulator.createWorkoutInstance(owner, template, LocalDate.now(), "active");
    }

    private void finish(UUID id, Object body, HttpStatus expected) {
        postForBody("/api/train/workouts/" + id + "/finish", body, ownerAuthHeaders(), expected, String.class);
    }

    @Test
    void testFinishWorkout_shouldStoreStarsAndVerdict_whenBodyCarriesThem() {
        WorkoutSessionEntity instance = activeInstance();
        finish(instance.getId(), Map.of("stars", 4.0, "verdict", "Erős nap."), HttpStatus.OK);
        WorkoutSessionEntity saved = sessions.findById(instance.getId()).orElseThrow();
        assertThat(saved.getStars()).isEqualByComparingTo(new BigDecimal("4.0"));
        assertThat(saved.getVerdict()).isEqualTo("Erős nap.");
    }

    @Test
    void testFinishWorkout_shouldKeepFirstStars_whenRefinishedWithOther() {
        WorkoutSessionEntity instance = activeInstance();
        finish(instance.getId(), Map.of("stars", 4.0), HttpStatus.OK);
        finish(instance.getId(), Map.of("stars", 2.5), HttpStatus.OK);
        assertThat(sessions.findById(instance.getId()).orElseThrow().getStars())
            .isEqualByComparingTo(new BigDecimal("4.0"));
    }

    @Test
    void testFinishWorkout_shouldStoreNothing_whenOldAppSendsNoteOnly() {
        WorkoutSessionEntity instance = activeInstance();
        finish(instance.getId(), Map.of("note", "x"), HttpStatus.OK);
        WorkoutSessionEntity saved = sessions.findById(instance.getId()).orElseThrow();
        assertThat(saved.getStars()).isNull();
        assertThat(saved.getClosingNote()).isEqualTo("x");
    }

    @Test
    void testFinishWorkout_shouldReturn400_whenStarsOutOfRange() {
        WorkoutSessionEntity instance = activeInstance();
        finish(instance.getId(), Map.of("stars", 6), HttpStatus.BAD_REQUEST);
    }
}
