package io.mrkuhne.mezo.feature.companion.config;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.boot.context.properties.source.MapConfigurationPropertySource;

/** The chat style rules belong to ONE provider: switching the provider must not carry them over (mezo-r36n9.503). */
class CompanionPropertiesChatStyleTest {

    private static final CompanionProperties.Llm.Tier PLAIN =
        new CompanionProperties.Llm.Tier("cheap", "smart", null, null, null, null, null);
    private static final CompanionProperties.Llm.Tier STYLED =
        new CompanionProperties.Llm.Tier("cheap", "smart", null, null, null, null, null, "  [Válaszforma]\nRövid.\n\n",
            "[Időablak]\nTöbb napot.", null);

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
        var blank = new CompanionProperties.Llm.Tier("cheap", "smart", null, null, null, null, null, "  \n", null, null);
        assertThat(new CompanionProperties.Llm(LlmProvider.CLAUDE, PLAIN, PLAIN, blank, Map.of()).chatStyle()).isEmpty();
    }

    // mezo-r36n9.534: the per-function instruction map
    @Test
    void testFeatureStyles_shouldBeEmpty_whenNoneAreConfigured() {
        assertThat(PLAIN.featureStyles()).isEmpty();
    }

    @Test
    void testFeatureStyles_shouldKeepTheSlashInTheKey_whenBoundFromSettings() {
        var source = new MapConfigurationPropertySource(Map.of(
            "claude.chat-model", "cheap",
            "claude.smart-model", "smart",
            "claude.feature-styles.[day_review/narrate]", "Rövid."));

        var tier = new Binder(source).bind("claude", CompanionProperties.Llm.Tier.class).get();

        assertThat(tier.featureStyles()).containsOnly(Map.entry("day_review/narrate", "Rövid."));
    }
}
