package io.mrkuhne.mezo.feature.lifegoal.service;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent;
import java.time.LocalDate;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** One plan that fails must not silence the others of the same change: it is told only once (mezo-r36n9.585). */
class LifeGoalTriggerListenerTest {

    private final LifeGoalTriggerService service = mock(LifeGoalTriggerService.class);
    private final LifeGoalTriggerListener listener = new LifeGoalTriggerListener(service);

    @Test
    void theOtherPlansAreAskedWhenOneFails() {
        UUID user = UUID.randomUUID();
        LocalDate today = LocalDate.now();
        doThrow(new IllegalStateException("no")).when(service)
            .fireImmediate(any(), eq(LifeGoalTriggerRules.CHECKIN_ENERGY_LTE), any());

        assertThatCode(() -> listener.onFactsChanged(new FactsChangedEvent(user, Set.of(
            FactsChangedEvent.Change.of(FactType.CHECK_IN, today, today),
            FactsChangedEvent.Change.of(FactType.SPORT, today, today))))).doesNotThrowAnyException();

        verify(service).fireImmediate(user, LifeGoalTriggerRules.CHECKIN_MOOD_LTE, today);
        verify(service).fireImmediate(user, LifeGoalTriggerRules.SPORT_SESSION_LOGGED, today);
    }
}
