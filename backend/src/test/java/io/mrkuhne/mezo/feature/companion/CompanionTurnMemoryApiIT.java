package io.mrkuhne.mezo.feature.companion;

import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import org.springframework.beans.factory.annotation.Autowired;
import static org.assertj.core.api.Assertions.assertThat;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;

class CompanionTurnMemoryApiIT extends ApiIntegrationTest {

    private static String url(UUID conversationId, UUID messageId) {
        return "/api/companion/conversation/" + conversationId + "/turn-memory?messageId=" + messageId;
    }

    @Test
    void getTurnMemory_shouldReturn401_withoutToken() {
        getForBody(url(UUID.randomUUID(), UUID.randomUUID()), null, HttpStatus.UNAUTHORIZED, String.class);
    }

    @Test
    void getTurnMemory_shouldReturn404_forUnknownConversation() {
        getForBody(url(UUID.randomUUID(), UUID.randomUUID()), ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void forgetLearned_shouldReturn404_forUnknownConversation() {
        postForBody("/api/companion/conversation/" + UUID.randomUUID() + "/forget-learned",
                java.util.Map.of("triggerMessageId", UUID.randomUUID().toString()),
                ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void previewForgetLearned_shouldReturn401_withoutToken() {
        getForBody("/api/companion/conversation/" + UUID.randomUUID() + "/forget-learned", null,
                HttpStatus.UNAUTHORIZED, String.class);
    }

    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private AppUserRepository users;
    @Autowired private OwnerProperties owner;

    @Test
    void testForgetLearned_shouldAcceptBodylessPost_whenDeletingFromDrawer() {
        var user = users.findByEmail(owner.ownerEmail()).orElseThrow();
        var conversation = conversations.conversation(user.getId());
        var message = messages.message(conversation, "user", "Egy régi terv");
        String url = "/api/companion/conversation/" + conversation.getId() + "/forget-learned";
        postForBody(url, null, ownerAuthHeaders(), HttpStatus.OK, String.class);
        assertThat(messageRepository.findById(message.getId()).orElseThrow().isExtractionBlocked()).isTrue();
        postForBody(url, null, ownerAuthHeaders(), HttpStatus.OK, String.class);
        postForBody("/api/companion/conversation/" + UUID.randomUUID() + "/forget-learned",
                null, ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);
    }
}
