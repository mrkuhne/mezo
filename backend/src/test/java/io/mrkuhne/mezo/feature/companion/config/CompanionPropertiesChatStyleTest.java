package io.mrkuhne.mezo.feature.companion.config;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.Map;
import org.junit.jupiter.api.Test;

/** The chat style rules belong to ONE provider: switching the provider must not carry them over (mezo-r36n9.503). */
class CompanionPropertiesChatStyleTest {

    private static final CompanionProperties.Llm.Tier PLAIN =
        new CompanionProperties.Llm.Tier("cheap", "smart", null, null, null, null, null);
    private static final CompanionProperties.Llm.Tier STYLED =
        new CompanionProperties.Llm.Tier("cheap", "smart", null, null, null, null, null, "  [Válaszforma]\nRövid.\n\n",
            "[Időablak]\nTöbb napot.");

    private static CompanionProperties.Llm llm(LlmProvider provider) {
        return new CompanionProperties.Llm(provider, PLAIN, PLAIN, STYLED, Map.of());
    }

    @Test
    void testChatStyle_shouldBeEmpty_whenTheAnsweringProviderHasNone() {
        assertThat(llm(LlmProvider.OPENAI).chatStyle()).isEmpty();
        assertThat(llm(LlmProvider.GEMINI).chatStyle()).isEmpty();
        assertThat(llm(LlmProvider.OPENAI).plannerStyle()).isEmpty();
    }

    @Test
    void testChatStyle_shouldBeTheProvidersOwnRules_whenThatProviderAnswers() {
        assertThat(llm(LlmProvider.CLAUDE).chatStyle()).isEqualTo("\n[Válaszforma]\nRövid.\n");
        assertThat(llm(LlmProvider.CLAUDE).plannerStyle()).isEqualTo("\n[Időablak]\nTöbb napot.\n");
    }

    @Test
    void testChatStyle_shouldBeEmpty_whenTheRulesAreBlank() {
        var blank = new CompanionProperties.Llm.Tier("cheap", "smart", null, null, null, null, null, "  \n", null);
        assertThat(new CompanionProperties.Llm(LlmProvider.CLAUDE, PLAIN, PLAIN, blank, Map.of()).chatStyle()).isEmpty();
    }
}
