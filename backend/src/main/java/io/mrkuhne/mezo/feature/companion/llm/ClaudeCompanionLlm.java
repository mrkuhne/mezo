package io.mrkuhne.mezo.feature.companion.llm;

import com.anthropic.models.messages.Model;
import com.anthropic.models.messages.OutputConfig;
import io.mrkuhne.mezo.feature.auth.service.UserLanguage;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.config.ClaudeProperties;
import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.config.LlmProvider;
import io.mrkuhne.mezo.feature.companion.config.ModelTier;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.llmlog.entity.CallKind;
import io.mrkuhne.mezo.feature.llmlog.service.LlmCallRecorder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import org.springframework.ai.anthropic.AnthropicCacheOptions;
import org.springframework.ai.anthropic.AnthropicCacheStrategy;
import org.springframework.ai.anthropic.AnthropicChatOptions;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.model.ChatResponse;
import org.springframework.ai.chat.model.Generation;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Primary;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import java.time.Duration;
import java.util.List;
import java.util.Map;

/** Claude implementation of the shared chat, tool, stream and vision port. */
@Component
@Primary
@Profile("!companion-fake")
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
@ConditionalOnProperty(name = "mezo.companion.llm.provider", havingValue = "claude")
public class ClaudeCompanionLlm extends SpringAiCompanionLlm {

    private final ClaudeProperties claudeProperties;
    private final GeminiCompanionLlm geminiCompanionLlm;
    private final Map<CallKind, LlmProvider> perCallKind;

    public ClaudeCompanionLlm(@Qualifier("anthropicChatModel") ChatModel chatModel,
                              @Qualifier("claudeUsageExtractor") LlmUsageExtractor usageExtractor,
                              LlmModelRouter router, LlmCallRecorder recorder,
                              LlmCallContextHolder contextHolder, UserLanguage userLanguage,
                              CompanionProperties companionProperties,
                              ClaudeProperties claudeProperties,
                              GeminiCompanionLlm geminiCompanionLlm) {
        super(chatModel, usageExtractor, router, LlmProvider.CLAUDE,
            recorder, contextHolder, userLanguage);
        this.claudeProperties = claudeProperties;
        this.geminiCompanionLlm = geminiCompanionLlm;
        this.perCallKind = companionProperties.llm().perCallKind();
    }

    @Override
    protected AnthropicChatOptions.Builder optionsFor(String model, ModelTier tier, boolean carriesTools) {
        AnthropicChatOptions.Builder options = AnthropicChatOptions.builder()
            .model(Model.of(model))
            .maxTokens(claudeProperties.maxOutputTokens());
        if (claudeProperties.promptCacheEnabled()) {
            options.cacheOptions(AnthropicCacheOptions.builder()
                .strategy(AnthropicCacheStrategy.SYSTEM_AND_TOOLS)
                .multiBlockSystemCaching(true)
                .build());
        }
        Duration timeout = llmModelRouter.requestTimeoutFor(LlmProvider.CLAUDE);
        options.timeout(timeout == null ? claudeProperties.requestTimeout() : timeout);
        String effort = llmModelRouter.reasoningEffortFor(LlmProvider.CLAUDE, tier);
        if ("none".equalsIgnoreCase(effort)) {
            options.thinkingDisabled();
        } else if (effort != null) {
            options.thinkingAdaptive().effort(OutputConfig.Effort.of(effort));
        }
        return options;
    }

    @Override
    protected String textOf(ChatResponse response) {
        return visibleText(response);
    }

    static String visibleText(ChatResponse response) {
        // Spring AI 2.0.1 emits each Claude thinking block as a separate Generation
        // before the final visible answer. ChatResponse#getResult() returns the first
        // (thinking) generation, which breaks JSON parsers and leaks reasoning into chat.
        if (response == null || response.getResults().isEmpty()) {
            return null;
        }
        Generation answer = response.getResults().getLast();
        return answer.getOutput() == null ? null : answer.getOutput().getText();
    }

    @Override
    public String complete(String systemPrompt, String userMessage, List<CompanionLlm.InlineImage> images) {
        return perCallKind.get(CallKind.VISION) == LlmProvider.GEMINI
            ? geminiCompanionLlm.complete(systemPrompt, userMessage, images)
            : super.complete(systemPrompt, userMessage, images);
    }

    @Override
    public String complete(String systemPrompt, String userMessage, CompanionLlm.InlineAudio audio) {
        // Claude's chat model does not transcribe audio. This remains an explicit Gemini route.
        return geminiCompanionLlm.complete(systemPrompt, userMessage, audio);
    }
}
