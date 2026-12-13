package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import org.junit.jupiter.api.Test;

/**
 * mezo-r36n9.453: a fast turn may look things up twice — "move today's workout to 6 pm" has to read the plan
 * before it can propose the change (measured: with one round the card never came, ChatActionEvalIT time/skip).
 */
class ConversationTurnReadRoundsTest {

    @Test
    void testReadRounds_shouldAllowAFastTurnTwoLookUps_soAReadThenProposeRequestStillGetsItsCard() {
        assertThat(ConversationTurnService.readRoundsFor(AnswerMode.FAST, 5)).isEqualTo(2);
    }

    @Test
    void testReadRounds_shouldNeverGiveAFastTurnMoreThanTheConfiguredLimit() {
        assertThat(ConversationTurnService.readRoundsFor(AnswerMode.FAST, 1)).isEqualTo(1);
    }

    @Test
    void testReadRounds_shouldKeepTheConfiguredLimit_forAdaptiveAndThinkingTurns() {
        assertThat(ConversationTurnService.readRoundsFor(AnswerMode.ADAPTIVE, 5)).isEqualTo(5);
        assertThat(ConversationTurnService.readRoundsFor(AnswerMode.THINKING, 5)).isEqualTo(5);
    }
}
