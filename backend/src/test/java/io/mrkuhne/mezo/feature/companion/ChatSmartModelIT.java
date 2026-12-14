package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.mapper.CompanionMapper;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.llmlog.entity.CallKind;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.LlmLogPopulator;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.math.BigDecimal;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.458 slice 0 (D7): every answer says whether the smart model made it, so the app can show the tiny mark.
 * A fast turn, and a turn the budget degraded to the cheap model, are not smart.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
        "mezo.companion.memory-platform.serving-mode=OLD",
        "mezo.llm-log.budget.enabled=true",
        "mezo.llm-log.budget.hard-cap-usd=1.00",
        "mezo.llm-log.budget.cycle-days=30",
        "mezo.llm-log.budget.degrade-at-percent=70",
        "mezo.llm-log.budget.throttle-cron-at-percent=90",
        "mezo.llm-log.budget.stop-at-percent=100"
})
class ChatSmartModelIT extends AbstractIntegrationTest {

    @Autowired private ChatService chatService;
    @Autowired private CompanionMapper mapper;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private AiConversationPopulator conversationPopulator;
    @Autowired private AiMessagePopulator messagePopulator;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private LlmLogPopulator llmLogPopulator;

    private MessageResponse send(UUID userId, SendMessageRequest.ModeEnum mode) {
        AiConversationEntity conversation = conversationPopulator.conversation(userId);
        AtomicReference<MessageResponse> out = new AtomicReference<>();
        LlmActorContext.runAs(userId, () -> out.set(chatService.sendMessage(userId, conversation.getId(),
                SendMessageRequest.builder().content("Miért voltam fáradt az edzésen?").mode(mode).build())));
        return out.get();
    }

    @Test
    void adaptiveTurnIsSmart() {
        UUID userId = databasePopulator.populateUser("smart-adaptive@test.local");
        assertThat(send(userId, SendMessageRequest.ModeEnum.ADAPTIVE).getSmartModel()).isTrue();
    }

    @Test
    void fastTurnIsNotSmart() {
        UUID userId = databasePopulator.populateUser("smart-fast@test.local");
        assertThat(send(userId, SendMessageRequest.ModeEnum.FAST).getSmartModel()).isFalse();
    }

    @Test
    void degradedTurnIsNotSmart() {
        UUID userId = databasePopulator.populateUser("smart-degraded@test.local");
        // 0.75 of the 1.00 ceiling: past the 70 % degrade line, under the 90 % throttle line
        llmLogPopulator.log(userId, CallKind.CHAT, "companion_chat", "gpt-5.6-terra", 1000, 100,
                null, new BigDecimal("0.75"));
        assertThat(send(userId, SendMessageRequest.ModeEnum.ADAPTIVE).getSmartModel()).isFalse();
    }

    @Test
    void legacyRowFallsBackToMode() {
        UUID userId = databasePopulator.populateUser("smart-legacy@test.local");
        AiConversationEntity conversation = conversationPopulator.conversation(userId);
        AiMessageEntity thinking = messagePopulator.message(conversation, "assistant", "régi mély válasz");
        thinking.setAnswerMode("thinking");
        AiMessageEntity fast = messagePopulator.message(conversation, "assistant", "régi gyors válasz");
        fast.setAnswerMode("fast");
        AiMessageEntity none = messagePopulator.message(conversation, "user", "kérdés");
        messageRepository.saveAll(java.util.List.of(thinking, fast, none));

        assertThat(mapper.toMessageResponse(thinking).getSmartModel()).isTrue();
        assertThat(mapper.toMessageResponse(fast).getSmartModel()).isFalse();
        assertThat(mapper.toMessageResponse(none).getSmartModel()).isFalse();
    }
}
