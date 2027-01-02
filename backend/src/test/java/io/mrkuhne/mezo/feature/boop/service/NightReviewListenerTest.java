package io.mrkuhne.mezo.feature.boop.service;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.techcore.credit.AiCreditGate;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.core.task.SyncTaskExecutor;
import org.springframework.core.task.support.TaskExecutorAdapter;

/** mezo-r36n9.595: whom the night's evaluation is written for without being asked. */
class NightReviewListenerTest {

    private static final LocalDate DAY = LocalDate.of(2026, 11, 10);

    private final UUID user = UUID.randomUUID();
    private final BoopNightService nights = mock(BoopNightService.class);
    private final UserFanOut users = mock(UserFanOut.class);
    private final AiCreditGate gate = mock(AiCreditGate.class);
    private final NightReviewListener listener =
        new NightReviewListener(nights, users, gate, new TaskExecutorAdapter(new SyncTaskExecutor()));

    @BeforeEach
    void allowed() {
        when(users.isActive(user)).thenReturn(true);
        when(gate.allowsBackground(user, CreditFeature.BASE_AI, DAY)).thenReturn(true);
    }

    @Test
    void testWrite_shouldPrepareTheNight_forAnAccountTheBackgroundAiRunsFor() {
        listener.write(user, DAY);
        verify(nights).prepare(eq(user), eq(DAY), any());
    }

    @Test
    void testWrite_shouldStayQuiet_whenTheAccountIsNotActiveOrHasNoBackgroundAi() {
        when(users.isActive(user)).thenReturn(false);
        listener.write(user, DAY);
        when(users.isActive(user)).thenReturn(true);
        when(gate.allowsBackground(user, CreditFeature.BASE_AI, DAY)).thenReturn(false);
        listener.write(user, DAY);
        verify(nights, never()).prepare(any(), any(), any());
    }

    @Test
    void testWrite_shouldKeepAFailureToItself() {
        when(nights.prepare(any(), any(), any())).thenThrow(new IllegalStateException("db"));
        assertThatCode(() -> listener.write(user, DAY)).doesNotThrowAnyException();
    }
}
