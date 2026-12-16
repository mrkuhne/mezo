package io.mrkuhne.mezo.feature.companion.llm;

import com.anthropic.models.messages.Usage;
import io.mrkuhne.mezo.feature.llmlog.service.TokenUsage;
import org.springframework.ai.chat.metadata.ChatResponseMetadata;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.stereotype.Component;

/** Maps Claude's native usage to the shared audit vocabulary. */
@Component
public class ClaudeUsageExtractor implements LlmUsageExtractor {

    @Override
    public UsageInfo extract(ChatResponse response) {
        if (response == null || response.getMetadata() == null) {
            return UsageInfo.NOTHING;
        }
        ChatResponseMetadata metadata = response.getMetadata();
        org.springframework.ai.chat.metadata.Usage usage = metadata.getUsage();
        if (usage == null || empty(usage)) {
            return new UsageInfo(blankToNull(metadata.getModel()), null, null);
        }
        Integer cached = toInt(usage.getCacheReadInputTokens());
        Integer written = toInt(usage.getCacheWriteInputTokens());
        Integer prompt = usage.getPromptTokens();
        // Anthropic reports input, cache reads and cache writes in separate buckets. The
        // shared ledger expects prompt to INCLUDE cached tokens and nets reads out later.
        if (usage.getNativeUsage() instanceof Usage nativeUsage) {
            prompt = Math.toIntExact(nativeUsage.inputTokens()
                + nativeUsage.cacheReadInputTokens().orElse(0L)
                + nativeUsage.cacheCreationInputTokens().orElse(0L));
            cached = nativeUsage.cacheReadInputTokens().map(Math::toIntExact).orElse(cached);
            written = nativeUsage.cacheCreationInputTokens().map(Math::toIntExact).orElse(written);
        } else if (prompt != null && written != null) {
            // The portable prompt count already includes reads; writes are a separate charge.
            prompt = Math.addExact(prompt, written);
        }
        Integer output = usage.getCompletionTokens();
        Integer total = prompt == null || output == null ? usage.getTotalTokens() : Math.addExact(prompt, output);
        TokenUsage tokens = new TokenUsage(prompt, output, null, cached, total, written);
        return new UsageInfo(blankToNull(metadata.getModel()), null, tokens);
    }

    @Override
    public String finishReason(ChatResponse response) {
        if (response == null || response.getResult() == null || response.getResult().getMetadata() == null) {
            return null;
        }
        return blankToNull(response.getResult().getMetadata().getFinishReason());
    }

    private static boolean empty(org.springframework.ai.chat.metadata.Usage usage) {
        return zero(usage.getPromptTokens()) && zero(usage.getCompletionTokens())
            && zero(usage.getTotalTokens()) && zero(toInt(usage.getCacheReadInputTokens()))
            && zero(toInt(usage.getCacheWriteInputTokens()));
    }

    private static boolean zero(Integer value) {
        return value == null || value == 0;
    }

    private static Integer toInt(Long value) {
        return value == null ? null : Math.toIntExact(value);
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value;
    }
}
