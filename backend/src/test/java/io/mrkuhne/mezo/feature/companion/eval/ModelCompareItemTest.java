package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ToolCallsEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.ToolOutcomesEnvelope;
import io.mrkuhne.mezo.feature.companion.tools.RecordingToolCallback;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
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

    @Test
    void testLookupsOf_shouldMarkARefusedAndAnUnfinishedReadAsFailed() {
        ToolCallAudit council = new ToolCallAudit(5, 5);
        council.recordResult(council.recordCall("read_records", "domain=water"), "2026-12-01: 1600 ml");
        council.recordResult(council.recordCall("read_records", "domain=sleep"), RecordingToolCallback.BUDGET_EXHAUSTED);
        council.recordCall("read_records", "domain=meals");

        assertThat(ModelCompareItem.lookupsOf(List.of(council))).containsExactly(
            new ModelCompareItem.Lookup("read_records", "domain=water", "2026-12-01: 1600 ml", false),
            new ModelCompareItem.Lookup("read_records", "domain=sleep", RecordingToolCallback.BUDGET_EXHAUSTED, true),
            new ModelCompareItem.Lookup("read_records", "domain=meals", null, true));
    }

    private static final EvalCase CASE = new EvalCase("feed-anna-1", "proactive_feed/morning", "anna",
        java.time.LocalDate.of(2026, 12, 2), EvalCase.HELD, java.util.Map.of(), null);

    private static ModelCompareItem measured(String output, String error) {
        return ModelCompareItem.measured("PC", "claude-sonnet-5-5", CASE, "{}", output, error, 40,
            new java.math.BigDecimal("0.01"), 1, null, java.util.Map.of(), null, null, List.of());
    }

    @Test
    void item_shouldMarkEmpty_whenTheGeneratorReturnsNothingWithoutError() {
        assertThat(measured(null, null).empty()).isTrue();
        assertThat(measured("  \n", null).empty()).isTrue();
        assertThat(measured("  \n", null).output()).isNull();
        assertThat(measured("Jó reggelt, Anna.", null).empty()).isFalse();
        assertThat(measured(null, "IllegalStateException: boom").empty()).as("a failure is an error, not a decision")
            .isFalse();
        assertThat(measured(null, null).half()).isEqualTo(EvalCase.HELD);
        assertThat(measured(null, null).feature()).isEqualTo("proactive_feed/morning");
    }

    @Test
    void stagesOf_shouldTurnEveryCapturedStepIntoItsOwnItem() {
        ModelCall answer = new ModelCall("proactive_feed", "morning", "claude-sonnet-5-5", "s", "", "u", "Jó reggelt.",
            "SUCCESS", "CHAT", 900);
        ModelCall first = new ModelCall("companion_hypothesis", "critique", "claude-sonnet-5-5", "s", "", "első",
            "gyenge", "SUCCESS", "SMART", 700);
        ModelCall second = new ModelCall("companion_hypothesis", "critique", "claude-sonnet-5-5", "s", "", "második",
            null, "ERROR", "SMART", 30);
        ModelCall other = new ModelCall("companion_chat", "title", "claude-haiku-5-5", "s", "", "u", "Cím", "SUCCESS",
            "CHAT", 100);
        ModelCompareItem item = ModelCompareItem.measured("PC", "claude-sonnet-5-5", CASE, "{}", "Jó reggelt.", null,
            40, new java.math.BigDecimal("0.20"), 4, null, java.util.Map.of("config", "8962158a04b2"), null, null,
            List.of(answer, first, second, other));

        List<ModelCompareItem> stages = ModelCompareItem.stagesOf(
            java.util.Set.of("companion_hypothesis/critique", "proactive_feed/morning"), CASE, item);

        assertThat(stages).extracting(ModelCompareItem::itemId).containsExactly("feed-anna-1", "feed-anna-1#2");
        assertThat(stages).extracting(ModelCompareItem::feature).containsOnly("companion_hypothesis/critique");
        assertThat(stages.get(0).output()).isEqualTo("gyenge");
        assertThat(stages.get(0).modelCalls()).containsExactly(first);
        assertThat(stages.get(0).half()).isEqualTo(EvalCase.HELD);
        assertThat(stages.get(0).costUsd()).as("the money stays on the case's own item").isNull();
        assertThat(stages.get(0).check()).as("a step was measured with its case's settings")
            .containsEntry("config", "8962158a04b2").containsEntry("stageOf", CASE.feature());
        assertThat(stages.get(1).error()).isEqualTo("call ERROR");
        assertThat(stages.get(1).empty()).isFalse();
        assertThat(ModelCompareItem.stagesOf(java.util.Set.of(), CASE, item)).isEmpty();
    }

    @Test
    void finishedIds_shouldSkipWhatSucceeded_andRunAFailedCaseAgain(@org.junit.jupiter.api.io.TempDir
                                                                   java.nio.file.Path dir) {
        String file = ModelCompareItem.fileOf("proactive_feed/morning");
        assertThat(file).isEqualTo("proactive_feed__morning");
        assertThat(ModelCompareItem.finishedIds(dir, file)).isEmpty();

        measured("Jó reggelt, Anna.", null).appendTo(dir, file);
        ModelCompareItem failed = ModelCompareItem.measured("PC", "claude-sonnet-5-5",
            new EvalCase("feed-bence-1", "proactive_feed/morning", "bence", java.time.LocalDate.of(2026, 12, 2),
                EvalCase.TUNING, java.util.Map.of(), null),
            "{}", null, "TimeoutException: late", 40, null, 0, null, java.util.Map.of(), null, null, List.of());
        failed.appendTo(dir, file);

        assertThat(ModelCompareItem.finishedIds(dir, file)).containsExactly("feed-anna-1");
    }
}
