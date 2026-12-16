package io.mrkuhne.mezo.feature.companion.llm;

import static org.assertj.core.api.Assertions.assertThat;

import com.anthropic.models.messages.Usage;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.metadata.ChatResponseMetadata;
import org.springframework.ai.chat.metadata.DefaultUsage;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;

class ClaudeUsageExtractorTest {

    @Test
    void testExtract_shouldIncludeNativeCacheReadAndWriteInFullPrompt() {
        Usage nativeUsage = Usage.builder().inputTokens(100).cacheReadInputTokens(200)
            .cacheCreationInputTokens(300).cacheCreation(Optional.empty()).inferenceGeo(Optional.empty())
            .outputTokens(50).outputTokensDetails(Optional.empty()).serverToolUse(Optional.empty())
            .serviceTier(Optional.empty()).build();
        var metadata = ChatResponseMetadata.builder().model("claude-sonnet-5-5")
            .usage(new DefaultUsage(100, 50, 150, nativeUsage, 200L, 300L)).build();
        ChatResponse response = new ChatResponse(List.of(new Generation(new AssistantMessage("answer"))), metadata);

        var extracted = new ClaudeUsageExtractor().extract(response);

        assertThat(extracted.servedModel()).isEqualTo("claude-sonnet-5-5");
        assertThat(extracted.tokens().prompt()).isEqualTo(600);
        assertThat(extracted.tokens().cached()).isEqualTo(200);
        assertThat(extracted.tokens().cacheWrites()).isEqualTo(300);
        assertThat(extracted.tokens().candidates()).isEqualTo(50);
        assertThat(extracted.tokens().total()).isEqualTo(650);
    }
}
