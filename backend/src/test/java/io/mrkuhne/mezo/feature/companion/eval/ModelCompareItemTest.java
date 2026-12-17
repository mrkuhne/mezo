package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ToolCallsEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.ToolOutcomesEnvelope;
import java.util.List;
import org.junit.jupiter.api.Test;

/** What a chat answer looked up reaches the judge paired with its own question (mezo-r36n9.493). */
class ModelCompareItemTest {

    @Test
    void testLookupsOf_shouldPairEveryResultWithItsArguments() {
        AiMessageEntity answer = new AiMessageEntity();
        answer.setToolCalls(new ToolCallsEnvelope(List.of(
            new ToolCallsEnvelope.ToolCall("read", "get_training_log", "scope=run, days=14"),
            new ToolCallsEnvelope.ToolCall("read", "get_training_log", "scope=gym, days=14"))));
        answer.setToolOutcomes(new ToolOutcomesEnvelope(List.of(
            new ToolOutcomesEnvelope.Outcome("get_training_log", "3 alkalom", false),
            new ToolOutcomesEnvelope.Outcome("get_training_log", "időtúllépés", true))));

        assertThat(ModelCompareItem.lookupsOf(answer)).containsExactly(
            new ModelCompareItem.Lookup("get_training_log", "scope=run, days=14", "3 alkalom", false),
            new ModelCompareItem.Lookup("get_training_log", "scope=gym, days=14", "időtúllépés", true));
    }

    @Test
    void testLookupsOf_shouldBeEmpty_whenTheAnswerLookedNothingUp() {
        assertThat(ModelCompareItem.lookupsOf(new AiMessageEntity())).isEmpty();
    }
}
