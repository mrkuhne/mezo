package io.mrkuhne.mezo.feature.boop.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent;
import io.mrkuhne.mezo.feature.wearable.config.WearableProperties;
import io.mrkuhne.mezo.techcore.credit.AiCreditGate;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.LocalDate;
import java.util.Set;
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
        new NightReviewListener(nights, users, gate, new TaskExecutorAdapter(new SyncTaskExecutor()),
            new WearableProperties(1, 1, 1, 1, 1, 1, "Europe/Budapest", 0.5, 30));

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

    /** mezo-r36n9.634: what belongs to the evening can arrive hours after the night; the words follow it unasked. */
    @Test
    void testConcerns_shouldHearWhatTheEveningIsToldFrom_onTheNightsTwoDays() {
        assertThat(NightReviewListener.concerns(changed(FactType.DAYTIME_SLEEP, DAY.minusDays(1)), DAY)).isTrue();
        assertThat(NightReviewListener.concerns(changed(FactType.MEAL, DAY.minusDays(1)), DAY)).isTrue();
        assertThat(NightReviewListener.concerns(changed(FactType.WATCH_WORKOUT, DAY), DAY)).isTrue();
        assertThat(NightReviewListener.concerns(changed(FactType.DAY_ADJUSTMENT, DAY), DAY)).isTrue();
    }

    @Test
    void testConcerns_shouldLeaveOutOlderDaysTheNightItselfAndWhatTheEveningNeverReads() {
        assertThat(NightReviewListener.concerns(changed(FactType.MEAL, DAY.minusDays(2)), DAY)).isFalse();
        assertThat(NightReviewListener.concerns(changed(FactType.SLEEP, DAY), DAY)).isFalse(); // its own events start it
        assertThat(NightReviewListener.concerns(changed(FactType.JOURNAL, DAY), DAY)).isFalse();
    }

    private FactsChangedEvent changed(FactType type, LocalDate day) {
        return new FactsChangedEvent(user, Set.of(FactsChangedEvent.Change.of(type, day, day)));
    }

    @Test
    void testWrite_shouldKeepAFailureToItself() {
        when(nights.prepare(any(), any(), any())).thenThrow(new IllegalStateException("db"));
        assertThatCode(() -> listener.write(user, DAY)).doesNotThrowAnyException();
    }
}
