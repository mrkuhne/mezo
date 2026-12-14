package io.mrkuhne.mezo.feature.companion.llm;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.config.LlmProvider;
import io.mrkuhne.mezo.feature.companion.config.ModelTier;
import io.mrkuhne.mezo.feature.llmlog.config.LlmLogProperties;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.llmlog.entity.CallKind;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.453 Task 1: the SHIPPED yml moves the background generators onto the cheap model and
 * keeps the hypothesis loop and the chat on the smart tier. No property overrides here on purpose —
 * this class reads the production map exactly as the binder sees it (bracketed keys or nothing).
 */
@TestPropertySource(properties = "mezo.feature.companion.enabled=true")
class LlmModelBackgroundRoutingIT extends AbstractIntegrationTest {

    @Autowired private LlmModelRouter llmModelRouter;
    @Autowired private LlmCallContextHolder llmCallContextHolder;
    @Autowired private LlmLogProperties llmLogProperties;

    @ParameterizedTest
    @ValueSource(strings = {"proactive_feed", "proactive_weekly_review", "proactive_memoir", "proactive_prediction",
        "proactive_challenge", "proactive_weekly", "character", "character_edition", "companion_fact_merge",
        "companion_profile"})
    void testRouting_shouldServeBackgroundFeaturesFromTheCheapModel(String feature) {
        assertThat(smartModelFor(feature)).isEqualTo("gpt-5.6-luna");
    }

    @ParameterizedTest
    @ValueSource(strings = {"companion_hypothesis", "companion_chat"})
    void testRouting_shouldKeepHypothesesAndChatOnTheSmartModel(String feature) {
        assertThat(smartModelFor(feature)).isEqualTo("gpt-5.6-terra");
    }

    @Test
    void testBudget_shouldDegradeAtTwentyDollars() {
        // 67 % of the 30 USD cap = 20.10 USD (owner, 2026-12-13: "20$ körül ... utána olcsó modellek")
        assertThat(llmLogProperties.budget().degradeAtPercent()).isEqualTo(67);
    }

    private String smartModelFor(String feature) {
        return llmCallContextHolder.runWith(new LlmCallContext(feature, null, null, null),
            () -> llmModelRouter.modelFor(LlmProvider.OPENAI, ModelTier.SMART, CallKind.SMART));
    }
}
