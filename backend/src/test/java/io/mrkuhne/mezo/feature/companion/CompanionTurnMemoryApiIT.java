package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.ForgetLearnedResponse;
import io.mrkuhne.mezo.api.dto.MemoryItemResponse;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.LearnedFactPopulator;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;

class CompanionTurnMemoryApiIT extends ApiIntegrationTest {

    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private LearnedFactPopulator candidates;
    @Autowired private LearnedFactRepository learnedFacts;
    @Autowired private AiMessageRepository messageRepository;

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

    /** Atlas 1.3 (F04): the iPhone drawer's "elfelejt + töröl" posts no body — it must forget, not fail. */
    @Test
    void forgetLearned_shouldForgetEverything_withoutBody() {
        RegisteredUser user = registerUser("atlas-f04");
        AiConversationEntity conversation = conversations.conversation(user.id());
        AiMessageEntity said = messages.message(conversation, "user", "A párom például Bence, szakács.");
        LearnedFactEntity candidate = candidates.candidate(user.id(), "A párod Bence, szakács", said.getId());

        ForgetLearnedResponse response = postForBody("/api/companion/conversation/" + conversation.getId()
                + "/forget-learned", null, user.headers(), HttpStatus.OK, ForgetLearnedResponse.class);

        assertThat(response.getForgotten()).extracting(MemoryItemResponse::getText)
                .containsExactly("A párod Bence, szakács");
        assertThat(learnedFacts.findById(candidate.getId()).orElseThrow().getUserDecision())
                .isEqualTo(LearnedFactEntity.DECISION_REJECT);
        AiMessageEntity after = messageRepository.findById(said.getId()).orElseThrow();
        assertThat(after.isExtractionBlocked()).isTrue();
        assertThat(after.getForgottenMemories()).as("no message receives a copy of the forgotten text").isNull();
    }

    @Test
    void forgetLearned_shouldReturn404_forUnknownConversation_withoutBody() {
        postForBody("/api/companion/conversation/" + UUID.randomUUID() + "/forget-learned", null,
                ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);
    }
}
