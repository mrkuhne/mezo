package io.mrkuhne.mezo.feature.companion.quarterly;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;

import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.graph.repository.GraphNodeRepository;
import io.mrkuhne.mezo.feature.companion.profile.service.ProfileAssembler;
import io.mrkuhne.mezo.feature.companion.quarterly.service.QuarterlyReviewJob;
import io.mrkuhne.mezo.feature.companion.quarterly.service.Quarters;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.PeriodSummaryPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * W5.3 (mezo-b3pp.20): the cron reviews the JUST-FINISHED quarter for every user, then re-runs
 * the profile — per-user AND per-phase isolated (the GraphMaintenanceJob idiom).
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    // mezo-c9k4: the shared test profile now disables this cron by default (kill-switch
    // completeness) — this IT drives the job directly, so it re-enables it on its own context.
    "mezo.techcore.cron.quarterly-review-job.enabled=true",
    "mezo.techcore.cron.profile-assembler-job.enabled=true"
})
class QuarterlyReviewJobIT extends AbstractIntegrationTest {

    @Autowired private QuarterlyReviewJob quarterlyReviewJob;
    @Autowired private GraphNodeRepository nodeRepository;
    @Autowired private PeriodSummaryPopulator periodSummaryPopulator;
    @Autowired private io.mrkuhne.mezo.support.populator.GraphPopulator graphPopulator;
    @Autowired private UserPopulator userPopulator;

    /** The quarter the job will pick up: the one before the quarter we are standing in. */
    private static LocalDate lastFinishedQuarter() {
        return Quarters.previous(Quarters.startOf(LocalDate.now()));
    }

    @Test
    void testRun_shouldProposeSeasonsAndRebuildProfile_whenTheFinishedQuarterHasRungs() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate quarter = lastFinishedQuarter();
        periodSummaryPopulator.periodSummary(owner, PeriodSummaryEntity.GRANULARITY_MONTH, quarter,
                "A negyedév első hónapja. [fake-season:[{\"title\":\"Nyugodt szezon\",\"summary\":\"Kiegyensúlyozott negyedév volt.\"}]]");
        // ProfileAssembler.rebuild's own "honest absence" gate needs SOME signal of its own (feedback or an
        // ACTIVE PREFERENCE node) — a freshly proposed SEASON *candidate* does not count.
        graphPopulator.createNode(owner, GraphNodeEntity.KIND_PREFERENCE, "Rövid üzeneteket kér");

        quarterlyReviewJob.run();

        assertThat(nodeRepository.findByCreatedByAndStatusAndDeletedFalseOrderByCreatedAtDesc(
                owner, GraphNodeEntity.STATUS_CANDIDATE))
                .anySatisfy(n -> assertThat(n.getKind()).isEqualTo(GraphNodeEntity.KIND_SEASON));
        // Phase 2: the profile singleton exists because the pass re-ran the assembler on the
        // preference signal seeded above.
        assertThat(nodeRepository.findByCreatedByAndSourceKindAndSourceIdAndDeletedFalse(
                owner, ProfileAssembler.SOURCE_PROFILE, owner)).isPresent();
    }

    @Test
    void testRun_shouldNotThrow_whenAUserHasNothingToReview() {
        userPopulator.createUser();

        assertThatCode(() -> quarterlyReviewJob.run()).doesNotThrowAnyException();
    }
}
