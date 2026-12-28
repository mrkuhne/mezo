package io.mrkuhne.mezo.feature.companion.reflection;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doReturn;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import io.mrkuhne.mezo.feature.companion.reflection.service.HypothesisEvaluationService;
import io.mrkuhne.mezo.feature.companion.reflection.service.ReflectionJob;
import io.mrkuhne.mezo.feature.companion.reflection.service.TextSignalCatchUpService;
import io.mrkuhne.mezo.feature.companion.service.HypothesisPipelineService;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/**
 * mezo-r36n9.576: on PRO the costly step (propose + critique) follows the tier's search nights, while the upkeep
 * (signals, evaluation) runs every night. PLUS keeps its whole pass on Sunday only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.techcore.cron.reflection-job.enabled=true",
    "mezo.credit.gating-enabled=true"
})
class ReflectionJobTierIT extends AbstractIntegrationTest {

    private static final LocalDate WED = LocalDate.of(2026, 12, 16);
    private static final LocalDate THU = LocalDate.of(2026, 12, 17);

    @Autowired private ReflectionJob reflectionJob;
    @Autowired private CreditLedgerService ledger;
    @Autowired private CreditAccountRepository accounts;
    @Autowired private UserPopulator userPopulator;
    @MockitoSpyBean private TextSignalCatchUpService catchUpService;
    @MockitoSpyBean private HypothesisEvaluationService evaluationService;
    @MockitoSpyBean private HypothesisPipelineService pipelineService;

    private UUID user(Tier tier) {
        UUID id = userPopulator.createUser().getId();
        var account = ledger.account(id);
        account.setTier(tier);
        account.setTierComped(tier != Tier.FREE);
        accounts.save(account);
        return id;
    }

    @Test
    void testRunFor_shouldKeepTheUpkeepButNotPropose_whenItIsNotASearchNight() {
        UUID pro = user(Tier.PRO);
        UUID plus = user(Tier.PLUS);
        doReturn(0).when(pipelineService).run(any(UUID.class), any());

        reflectionJob.runFor(WED);

        verify(catchUpService).catchUp(pro, WED);
        verify(evaluationService).evaluate(pro, WED);
        verify(pipelineService, never()).run(eq(pro), any());
        verify(catchUpService, never()).catchUp(plus, WED);
    }

    @Test
    void testRunFor_shouldPropose_whenItIsASearchNight() {
        UUID pro = user(Tier.PRO);
        doReturn(0).when(pipelineService).run(any(UUID.class), any());

        reflectionJob.runFor(THU);

        verify(catchUpService).catchUp(pro, THU);
        verify(pipelineService).run(pro, null);
    }
}
