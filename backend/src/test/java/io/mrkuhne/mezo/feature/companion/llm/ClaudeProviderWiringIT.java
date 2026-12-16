package io.mrkuhne.mezo.feature.companion.llm;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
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

    @Autowired private CompanionLlm companionLlm;
    @Autowired private GeminiCompanionLlm geminiCompanionLlm;

    @Test
    void testWiring_shouldPickClaudeAndKeepGemini_whenClaudeIsSelected() {
        assertThat(companionLlm).isInstanceOf(ClaudeCompanionLlm.class);
        assertThat(geminiCompanionLlm).isNotNull();
    }
}
