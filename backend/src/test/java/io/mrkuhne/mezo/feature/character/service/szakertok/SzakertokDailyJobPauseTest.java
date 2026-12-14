package io.mrkuhne.mezo.feature.character.service.szakertok;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.feature.auth.entity.AppUserEntity;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.feature.character.config.SzakertokProperties;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.UUID;
import java.util.function.Consumer;
import org.junit.jupiter.api.Test;

/**
 * „Most ne tanulj” gate of the Szakértők daily step (mezo-rrjxe × mezo-r36n9.362): while learning is paused,
 * SzakertokDailyJob neither closes (judges) an experiment, nor judges a prediction, nor lets an expert propose an
 * experiment or a prediction; stale offers still expire. Judging resumes on the first unpaused run.
 */
class SzakertokDailyJobPauseTest {

    private final UserFanOut users = mock(UserFanOut.class);
    private final ExpertPredictionJudge judge = mock(ExpertPredictionJudge.class);
    private final CouncilExperimentService experiments = mock(CouncilExperimentService.class);
    private final SzakertokProposer proposer = mock(SzakertokProposer.class);
    private final LearningPauseService pause = mock(LearningPauseService.class);
    private final SzakertokProperties props = new SzakertokProperties("0 40 5 * * *", "Europe/Budapest", 10,
            new SzakertokProperties.Epsilon(new BigDecimal("0.25"), new BigDecimal("0.5"), new BigDecimal("0.5")));
    private final SzakertokDailyJob job = new SzakertokDailyJob(users, judge, experiments, proposer, props, pause);

    private final UUID owner = UUID.randomUUID();
    private final ZonedDateTime now = ZonedDateTime.of(2026, 12, 11, 5, 40, 0, 0, ZoneId.of("Europe/Budapest"));
    private final LocalDate today = now.toLocalDate();

    private void fanOutTo(UUID id) {
        AppUserEntity u = new AppUserEntity();
        u.setId(id);
        doAnswer(inv -> {
            Consumer<AppUserEntity> body = inv.getArgument(3);
            body.accept(u);
            return null;
        }).when(users).forEachUserAllowed(anyString(), any(), any(), any());
    }

    @Test
    void testRun_shouldOnlyExpireOffers_whenLearningIsPaused() {
        fanOutTo(owner);
        when(pause.current(owner)).thenReturn(new LearningPauseService.Status(true, Instant.now(), null, "3d"));

        job.run(now);

        verify(experiments, never()).close(any(), any());
        verify(proposer, never()).proposeExperiment(any(), any());
        verify(judge, never()).judge(any(), any());
        verify(proposer, never()).proposePrediction(any(), any());
        verify(experiments).expireOffers(owner, today);
    }

    @Test
    void testRun_shouldCloseExpireAndPropose_whenNotPaused() {
        fanOutTo(owner);
        when(pause.current(owner)).thenReturn(LearningPauseService.Status.off());

        job.run(now);

        verify(experiments).close(owner, today);
        verify(experiments).expireOffers(owner, today);
        verify(proposer).proposeExperiment(owner, today);
        verify(judge).judge(owner, today);
        verify(proposer).proposePrediction(owner, today);
    }
}
