package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;

/** Atlas memória review A3b ({@code forget-v2}): a forget-sounding message that forgot nothing says so in the prompt. */
@Transactional
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {"mezo.companion.conversation.enabled=true", "mezo.companion.atlas.forget-v2=true"})
class ChatNotForgottenIT extends AbstractIntegrationTest {

    @Autowired private ChatService chatService;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private DatabasePopulator databasePopulator;

    private MessageResponse send(String email, String text) {
        UUID userId = databasePopulator.populateUser(email);
        AiConversationEntity conversation = conversations.conversation(userId);
        return chatService.sendMessage(userId, conversation.getId(), SendMessageRequest.builder().content(text).build());
    }

    @Test
    void testSendMessage_shouldTellTheModelNothingWasForgotten_whenForgetSoundingButUnrecognised() {
        MessageResponse answer = send("a3b-unrecognised@test.local", "Felejtsd el a tervet, csináljunk újat.");

        assertThat(answer.getContent()).contains("\n\n[Elfelejtve]").contains("SEMMIT nem felejtettél el");
        assertThat(messageRepository.findById(answer.getTurnUserMessageId()).orElseThrow().isExtractionBlocked()).isFalse();
    }

    @Test
    void testSendMessage_shouldAddNoLine_forAnOrdinaryMessage() {
        MessageResponse answer = send("a3b-ordinary@test.local", "Mit egyek vacsorára?");

        assertThat(answer.getContent()).doesNotContain("\n\n[Elfelejtve]");
    }

    @Test
    void testSendMessage_shouldAddNoLine_whenTheMessageAsksToRemember() {
        // final review: a remember request must not get the opposite order beside its own block
        MessageResponse answer = send("a3b-remember@test.local",
                "Jegyezd meg, hogy kedden edzek, és felejtsd el a régi tervet.");

        assertThat(answer.getContent()).doesNotContain("SEMMIT nem felejtettél el");
    }

    @Test
    void testSendMessage_shouldForgetNormally_whenRecognised() {
        MessageResponse answer = send("a3b-recognised@test.local", "Ezt ne jegyezd meg.");

        assertThat(answer.getContent()).contains("\n\n[Elfelejtve]").doesNotContain("SEMMIT nem felejtettél el");
    }
}
