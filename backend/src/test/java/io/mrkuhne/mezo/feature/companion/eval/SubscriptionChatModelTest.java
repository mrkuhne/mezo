package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.ai.anthropic.AnthropicChatOptions;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.SystemMessage;
import org.springframework.ai.chat.messages.UserMessage;
import org.springframework.ai.chat.prompt.Prompt;

class SubscriptionChatModelTest {

    private final AnthropicChatOptions options = AnthropicChatOptions.builder().model("claude-haiku-5-5").build();

    @Test
    void plain_shouldTakeOnlyOneUserTextWithoutHistory() {
        assertThat(SubscriptionChatModel.plain(new Prompt(List.of(new SystemMessage("s"), new UserMessage("u"))), options))
            .isTrue();
        assertThat(SubscriptionChatModel.plain(new Prompt(List.of(new SystemMessage("s"), new UserMessage("u"),
            new AssistantMessage("a"), new UserMessage("u2"))), options)).isFalse();
    }

    @Test
    void command_shouldCarryModelEffortAndNoToolsOrSettings() {
        assertThat(SubscriptionChatModel.command("claude-haiku-5-5", "high", "rules"))
            .containsSubsequence("--model", "claude-haiku-5-5", "--effort", "high", "--system-prompt", "rules")
            .containsSubsequence("--tools", "", "--setting-sources", "");
        assertThat(SubscriptionChatModel.command("claude-haiku-5-5", null, "rules")).doesNotContain("--effort");
    }
}
