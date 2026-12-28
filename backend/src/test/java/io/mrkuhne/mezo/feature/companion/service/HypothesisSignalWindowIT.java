package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.entity.LearningPauseEntity;
import io.mrkuhne.mezo.feature.auth.repository.LearningPauseRepository;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.reflection.entity.TextSignalEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.TextSignalPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

/**
 * mezo-r36n9.576: the search runs twice a week, so it reads the text signals of the days since the previous run, not
 * only yesterday's; a day the user paused learning on stays out.
 */
@ActiveProfiles("companion-fake")
class HypothesisSignalWindowIT extends AbstractIntegrationTest {

    private static final LocalDate TODAY = LocalDate.now();

    @Autowired private HypothesisPipelineService pipelineService;
    @Autowired private UserPopulator userPopulator;
    @Autowired private TextSignalPopulator textSignalPopulator;
    @Autowired private LearningPauseRepository pauses;

    private void signal(UUID owner, int daysAgo, String topic) {
        textSignalPopulator.signal(owner, TextSignalEntity.SOURCE_JOURNAL, UUID.randomUUID(), TODAY.minusDays(daysAgo),
                3, 3, 3, List.of(), List.of(topic));
    }

    @Test
    void testNightlyContext_shouldCarryTheDaysSinceThePreviousSearch() {
        UUID owner = userPopulator.createUser().getId();
        signal(owner, 1, "tegnapi-tema");
        signal(owner, 4, "negynapos-tema");
        signal(owner, 5, "otnapos-tema");

        assertThat(pipelineService.nightlyContext(owner))
                .contains("AZ UTÓBBI NAPOK JELZÉSEI")
                .contains(TODAY.minusDays(1) + " ").contains("tegnapi-tema")
                .contains(TODAY.minusDays(4) + " ").contains("negynapos-tema")
                .doesNotContain("otnapos-tema");
    }

    @Test
    void testNightlyContext_shouldLeaveOutAPausedDay() {
        UUID owner = userPopulator.createUser().getId();
        signal(owner, 1, "szabad-tema");
        signal(owner, 3, "szunetelt-tema");
        Instant start = TODAY.minusDays(3).atTime(9, 0).atZone(LearningPauseService.ZONE).toInstant();
        LearningPauseEntity pause = new LearningPauseEntity();
        pause.setCreatedBy(owner);
        pause.setStartedAt(start);
        pause.setPlannedEndAt(start.plusSeconds(3600));
        pause.setEndedAt(start.plusSeconds(3600));
        pause.setDurationChoice(LearningPauseEntity.TODAY);
        pause.setEndReason(LearningPauseEntity.END_USER);
        pauses.saveAndFlush(pause);

        assertThat(pipelineService.nightlyContext(owner))
                .contains("szabad-tema").doesNotContain("szunetelt-tema");
    }
}
