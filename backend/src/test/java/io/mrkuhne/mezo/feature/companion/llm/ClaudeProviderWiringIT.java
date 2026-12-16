package io.mrkuhne.mezo.feature.companion.llm;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.config.LlmProvider;
import io.mrkuhne.mezo.feature.companion.config.ModelTier;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.llmlog.entity.CallKind;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

/** Proves the central switch selects Claude without making a network request. */
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.llm.provider=claude"
})
class ClaudeProviderWiringIT extends AbstractIntegrationTest {

    @Autowired private LlmModelRouter router;
    @Autowired private LlmCallContextHolder context;

    @Test
    void testModelFor_shouldReserveOpusForSynthesis_whenClaudeIsSelected() {
        assertThat(model("character", "integrate", ModelTier.CHEAP)).isEqualTo("claude-opus-5-5");
        assertThat(model("character", "integrate-complex", ModelTier.SMART)).isEqualTo("claude-opus-5-5");
        assertThat(model("character", "skeptic", ModelTier.CHEAP)).isEqualTo("claude-haiku-5-5");
        assertThat(model("character", "propose", ModelTier.CHEAP)).isEqualTo("claude-haiku-5-5");
        assertThat(model("proactive_weekly", "generate", ModelTier.SMART)).isEqualTo("claude-haiku-5-5");
        assertThat(model("proactive_weekly_review", "generate", ModelTier.SMART)).isEqualTo("claude-opus-5-5");
        assertThat(model("proactive_memoir", "generate", ModelTier.SMART)).isEqualTo("claude-opus-5-5");
        assertThat(model("companion_profile", "assemble", ModelTier.SMART)).isEqualTo("claude-opus-5-5");
        assertThat(model("companion_chat", "stream", ModelTier.SMART)).isEqualTo("claude-sonnet-5-5");
        assertThat(model("companion_hypothesis", "propose", ModelTier.SMART)).isEqualTo("claude-sonnet-5-5");
    }

    private String model(String feature, String operation, ModelTier tier) {
        return context.runWith(new LlmCallContext(feature, operation, null, null),
            () -> router.modelFor(LlmProvider.CLAUDE, tier, tier == ModelTier.SMART ? CallKind.SMART : CallKind.CHAT));
    }

    @Autowired private CompanionLlm companionLlm;
    @Autowired private GeminiCompanionLlm geminiCompanionLlm;

    @Test
    void testWiring_shouldPickClaudeAndKeepGemini_whenClaudeIsSelected() {
        assertThat(companionLlm).isInstanceOf(ClaudeCompanionLlm.class);
        assertThat(geminiCompanionLlm).isNotNull();
    }
}
