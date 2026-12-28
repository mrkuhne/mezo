package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.character.service.ClaimProposal;
import io.mrkuhne.mezo.feature.character.service.KonziliumVerdictRound;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.service.DayReviewLlm;
import io.mrkuhne.mezo.feature.companion.service.PeriodSummaryService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.PeriodSummaryPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** The instructions tuned on Claude go out only when Claude is the configured provider (mezo-r36n9.573). */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.llm.provider=claude")
class ClaudeWordingIT extends AbstractIntegrationTest {

    @Autowired private PeriodSummaryService periodSummaryService;
    @Autowired private DayReviewLlm dayReviewLlm;
    @Autowired private KonziliumVerdictRound verdictRound;
    @Autowired private FakeCompanionLlm fakeCompanionLlm;
    @Autowired private UserPopulator userPopulator;
    @Autowired private PeriodSummaryPopulator periodSummaryPopulator;

    @Test
    void testGenerateMonth_shouldDropTheAddedClosingSentence_whenClaudeAnswers() {
        UUID owner = userPopulator.createUser().getId();
        LocalDate month = LocalDate.of(2026, 8, 1);
        periodSummaryPopulator.periodSummary(owner, PeriodSummaryEntity.GRANULARITY_WEEK, LocalDate.of(2026, 8, 3),
            "Úsztál. [fake-period:Az augusztus 3-i héten úsztál. Mindkét héten figyeltél magadra.]");

        assertThat(periodSummaryService.generateMonth(owner, month).getSummaryText())
            .isEqualTo("Az augusztus 3-i héten úsztál.");
        assertThat(dayReviewLlm.claudeAnswers()).isTrue();
    }

    @Test
    void testCouncilRun_shouldNameTheSourcesAndLeaveOutTheSelfAuditText_whenClaudeAnswers() {
        UUID owner = userPopulator.createUser().getId();
        int before = fakeCompanionLlm.systemPrompts().size();

        verdictRound.run(owner, LocalDate.of(2026, 8, 24), List.of(new ClaimProposal("edzo", "NEW", "athletic",
            null, "Hetente úszik.", new BigDecimal("0.50"), false, "Egy megfigyelés.")), List.of());

        assertThat(fakeCompanionLlm.systemPrompts().stream().skip(before)).hasSize(2)
            .allSatisfy(prompt -> assertThat(prompt).contains("témájához tartozó források")
                .doesNotContain("self-audit", "önvizsgálati"));
    }
}
