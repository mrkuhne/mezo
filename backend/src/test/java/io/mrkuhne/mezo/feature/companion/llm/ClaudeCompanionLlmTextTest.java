package io.mrkuhne.mezo.feature.companion.llm;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;

class ClaudeCompanionLlmTextTest {

    @Test
    void testVisibleText_shouldTakeFinalAnswer_whenThinkingPrecedesIt() {
        ChatResponse response = new ChatResponse(List.of(
            new Generation(new AssistantMessage("private reasoning")),
            new Generation(new AssistantMessage("{\"summary\":\"A hét jó volt.\"}"))));

        assertThat(response.getResult().getOutput().getText()).isEqualTo("private reasoning");
        assertThat(ClaudeCompanionLlm.visibleText(response)).isEqualTo("{\"summary\":\"A hét jó volt.\"}");
    }

    @Test
    void testVisibleText_shouldSkipThinkingOnlyStreamEvent() {
        ChatResponse response = new ChatResponse(List.of(new Generation(
            AssistantMessage.builder().properties(Map.of("thinking", true)).build())));

        assertThat(ClaudeCompanionLlm.visibleText(response)).isNull();
    }
}
