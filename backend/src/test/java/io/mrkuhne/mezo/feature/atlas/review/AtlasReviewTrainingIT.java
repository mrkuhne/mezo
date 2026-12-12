package io.mrkuhne.mezo.feature.atlas.review;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasReviewScene;
import io.mrkuhne.mezo.api.dto.AtlasReviewStoryboard;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.TestPropertySource;

/** Logged training sessions in the week show up as a session count and follow the training data-use switch. */
@Import(AtlasReviewTrainingIT.PinnedClockConfig.class)
@TestPropertySource(properties = "mezo.feature.atlas-narration.enabled=false")
class AtlasReviewTrainingIT extends ApiIntegrationTest {

    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");
    private static final LocalDate WEEK = LocalDate.of(2026, 12, 7);
    private static final String URL = "/api/atlas/reviews/storyboard?kind=week&from=2026-12-07";

    @TestConfiguration
    static class PinnedClockConfig {
        @Bean
        Clock atlasTrainingTestClock() {
            return Clock.fixed(LocalDate.of(2026, 12, 14).atTime(7, 0).atZone(BUD).toInstant(), BUD);
        }
    }

    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private TrainPopulator train;
    @Autowired private WorkoutSessionRepository workouts;
    @Autowired private AtlasDataUseService dataUse;

    private UUID owner() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    private void seedSessions(UUID owner, LocalDate firstDay, int count) {
        UUID meso = train.createActiveMeso(owner).getId();
        for (int i = 0; i < count; i++) {
            UUID template = train.createTemplateDay(owner, meso, "Nap " + i).getId();
            WorkoutSessionEntity s = train.startInstance(owner, template);
            LocalDate day = firstDay.plusDays(i);
            s.setDate(day);
            s.setStatus("completed");
            s.setStartedAt(day.atTime(18, 0).atZone(BUD).toInstant());
            s.setFinishedAt(day.atTime(19, 0).atZone(BUD).toInstant());
            workouts.saveAndFlush(s);
        }
    }

    private static AtlasReviewScene scene(AtlasReviewStoryboard s, String kind) {
        return s.getScenes().stream().filter(x -> kind.equals(x.getKind())).findFirst().orElseThrow();
    }

    @SuppressWarnings("unchecked")
    private static Map<String, Object> sessionsMetric(AtlasReviewScene scene) {
        for (var block : scene.getBlocks()) {
            Object metrics = block.getPayload().get("metrics");
            if (metrics instanceof java.util.List<?> list) {
                for (Object o : list) {
                    if (o instanceof Map<?, ?> m && "TRAINING_SESSIONS".equals(m.get("metric"))) {
                        return (Map<String, Object>) m;
                    }
                }
            }
        }
        return null;
    }

    @Test
    void testStoryboard_shouldCountTheLoggedSessionsOfTheWeek_andDropThemWhenTrainingDataIsSwitchedOff() {
        UUID owner = owner();
        seedSessions(owner, WEEK, 4);

        AtlasReviewStoryboard on = getForBody(URL, ownerAuthHeaders(), HttpStatus.OK, AtlasReviewStoryboard.class);
        dataUse.set(owner, Map.of("training", false));
        AtlasReviewStoryboard off = postForBody("/api/atlas/reviews/storyboard/refresh?kind=week&from=2026-12-07", null,
            ownerAuthHeaders(), HttpStatus.OK, AtlasReviewStoryboard.class);

        Map<String, Object> metric = sessionsMetric(scene(on, "key_metrics"));
        assertThat(metric).isNotNull();
        @SuppressWarnings("unchecked")
        Map<String, Object> value = (Map<String, Object>) metric.get("value");
        assertThat(((Number) value.get("value")).intValue()).isEqualTo(4);
        assertThat(off.getScenes().stream().noneMatch(s -> "key_metrics".equals(s.getKind()) && sessionsMetric(s) != null)).isTrue();
    }
}
