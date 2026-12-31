package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.graph.repository.GraphNodeRepository;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphMaintenanceService;
import io.mrkuhne.mezo.feature.companion.graph.service.LifeEventExtractionService;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.service.PersonExtractionResult;
import io.mrkuhne.mezo.feature.companion.service.PersonExtractionService;
import io.mrkuhne.mezo.feature.journal.entity.JournalEntryEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

/**
 * "Most ne tanulj" (mezo-rrjxe, T13): graph maintenance phases 3-4 (life events, people) make no call and propose
 * nothing for a paused day, while phases 1-2 (decay, reconcile) keep running during the pause.
 */
@ActiveProfiles("companion-fake")
class LearningPauseGraphIT extends AbstractIntegrationTest {

    private static final LocalDate PAUSED = LocalDate.of(2026, 8, 21);
    private static final LocalDate CONTROL = PAUSED.plusDays(1);

    @Autowired private LifeEventExtractionService lifeEvents;
    @Autowired private PersonExtractionService people;
    @Autowired private GraphMaintenanceService maintenance;
    @Autowired private GraphNodeRepository nodes;
    @Autowired private FakeCompanionLlm llm;
    @Autowired private JournalPopulator journal;
    @Autowired private PausePopulator pauses;
    @Autowired private UserPopulator users;

    private static String scripted(String title) {
        return "Ma elkezdtem az új munkahelyemen. [fake-life-events:[{\"title\":\"" + title
                + "\",\"sentence\":\"Új munkahelyen kezdtem.\",\"summary\":\"Elkezdtem az új helyen.\",\"edges\":[]}]]";
    }

    @Test
    void aPausedDayProposesNoLifeEventAndMakesNoPersonCall_whileTheControlDayDoes() {
        UUID owner = users.createUser().getId();
        pauses.closed(owner, PAUSED.atStartOfDay(LearningPauseService.ZONE).toInstant(),
                PAUSED.plusDays(1).atStartOfDay(LearningPauseService.ZONE).toInstant());
        journal.createEntry(owner, PAUSED, scripted("Titkos esemény"), JournalEntryEntity.SOURCE_QUICKINPUT);
        journal.createEntry(owner, CONTROL, scripted("Rendes esemény"), JournalEntryEntity.SOURCE_QUICKINPUT);

        int before = llm.completeCallCount();
        assertThat(lifeEvents.extractFor(owner, PAUSED)).isZero();
        assertThat(people.extractFor(owner, PAUSED)).isEqualTo(new PersonExtractionResult(0, 0, 0));
        assertThat(llm.completeCallCount()).isEqualTo(before);

        assertThat(lifeEvents.extractFor(owner, CONTROL)).isEqualTo(1);
        assertThat(nodes.findAll()).extracting(GraphNodeEntity::getTitle)
                .contains("Rendes esemény").doesNotContain("Titkos esemény");
    }

    @Test
    void graphMaintenanceStillRunsDuringAnOpenPause() {
        UUID owner = users.createUser().getId();
        pauses.open(owner, java.time.Instant.now().minusSeconds(3600));

        assertThat(maintenance.runMaintenance(owner)).isNotNull();
    }
}
