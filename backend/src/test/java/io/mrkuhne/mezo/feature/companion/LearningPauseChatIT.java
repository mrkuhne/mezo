package io.mrkuhne.mezo.feature.companion;

import static java.util.concurrent.TimeUnit.SECONDS;
import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.api.dto.ConversationResponse;
import io.mrkuhne.mezo.api.dto.CreatePersonRequest;
import io.mrkuhne.mezo.api.dto.LearningPauseResponse;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.PersonResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.api.dto.TurnMemoryResponse;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.service.ChatMemoryBlocks;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryEmbeddingEntity;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryEmbeddingRepository;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;

/**
 * "Most ne tanulj" (mezo-rrjxe), the chat-turn half of the online gate: a turn made while learning is
 * paused feeds none of the four post-turn learners (fact candidates, person facts, mentions, the memory
 * embedding - the TurnEmbeddingListener, asserted on the chat-turn vectors), while the very same turn after resume does. The negative side is proven with a control
 * turn: once the control's rows exist, the paused turn's listeners have long finished.
 * Gated classes covered here: ChatMentionListener, FactExtractionListener, PersonFactExtractionListener.
 */
@ActiveProfiles("companion-fake")
class LearningPauseChatIT extends ApiIntegrationTest {

    private static final String PAUSE = "/api/auth/learning-pause";

    @Autowired private OwnerProperties ownerProperties;
    @Autowired private LearnedFactRepository learnedFacts;
    @Autowired private PersonFactRepository personFacts;
    @Autowired private MentionRepository mentions;
    @Autowired private MemoryEmbeddingRepository embeddings;
    @Autowired private AiMessageRepository aiMessages;

    private static String turn(String tag) {
        return "Annával " + tag + " [fake-facts:[{\"fact\":\"Laktózérzékeny " + tag + "\",\"category\":\"health\"}]]"
                + "[fake-person-facts:[{\"name\":\"Anna\",\"kind\":\"preference\",\"fact\":\"Szereti a teát "
                + tag + "\",\"confidence\":\"high\"}]]";
    }

    private MessageResponse send(ConversationResponse c, String content) {
        // gear-audited: the learning gates and the pause block live in every gear; the fixtures carry scripts
        return postForBody("/api/companion/conversation/" + c.getId() + "/message",
                SendMessageRequest.builder().content(content).build(),
                ownerAuthHeaders(), HttpStatus.OK, MessageResponse.class);
    }

    @Test
    void aTurnDuringAPause_learnsNothing_andTheSameTurnAfterResumeDoes() {
        UUID owner = databasePopulator.populateUser(ownerProperties.ownerEmail());
        CreatePersonRequest anna = new CreatePersonRequest();
        anna.setName("Anna");
        anna.setRelationship(CreatePersonRequest.RelationshipEnum.FRIEND);
        anna.setRelationshipHu("Barát");
        postForBody("/api/people", anna, ownerAuthHeaders(), HttpStatus.CREATED, PersonResponse.class);
        ConversationResponse conversation = postForBody("/api/companion/conversation", null,
                ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        assertThat(putForBody(PAUSE, Map.of("duration", "UNTIL_RESUMED"), ownerAuthHeaders(),
                HttpStatus.OK, LearningPauseResponse.class).getPaused()).isTrue();
        MessageResponse paused = send(conversation, turn("szunetben"));

        deleteAndExpect(PAUSE, ownerAuthHeaders(), HttpStatus.OK);
        send(conversation, turn("resume utan"));

        // the control turn's rows prove the listeners ran; the paused turn left none behind
        await().atMost(10, SECONDS).untilAsserted(() -> {
            assertThat(learnedFacts.findAll()).extracting(LearnedFactEntity::getCandidateText)
                    .contains("Laktózérzékeny resume utan");
            assertThat(personFacts.findAll()).extracting(f -> f.getFactText())
                    .contains("Szereti a teát resume utan");
            assertThat(embeddings.findAll()).extracting(MemoryEmbeddingEntity::getRefId)
                    .doesNotContain(paused.getId());
        });
        assertThat(learnedFacts.findAll()).extracting(LearnedFactEntity::getCandidateText)
                .doesNotContain("Laktózérzékeny szunetben");
        assertThat(personFacts.findAll()).extracting(f -> f.getFactText())
                .doesNotContain("Szereti a teát szunetben");
        assertThat(mentions.findAll()).hasSize(1);   // only the control turn's mention of Anna
        assertThat(embeddings.findAll().stream()
                .filter(e -> MemoryEmbeddingEntity.KIND_CHAT_TURN.equals(e.getKind())
                        && e.getCreatedBy().equals(owner))).hasSize(1);
    }

    /** Honesty: while paused the prompt carries the marker and the turn-memory read says so, with no chips. */
    @Test
    void aPausedTurn_isToldToTheModel_andHasNoMemoryChips() {
        databasePopulator.populateUser(ownerProperties.ownerEmail());
        ConversationResponse conversation = postForBody("/api/companion/conversation", null,
                ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        MessageResponse normal = send(conversation, "Mesélek egy kicsit magamról.");
        assertThat(normal.getContent()).doesNotContain(ChatMemoryBlocks.LEARNING_PAUSED);

        putForBody(PAUSE, Map.of("duration", "TODAY"), ownerAuthHeaders(), HttpStatus.OK, LearningPauseResponse.class);
        MessageResponse paused = send(conversation, "Jegyezd meg, hogy szeretem a teát. " + turn("x"));
        assertThat(paused.getContent()).contains(ChatMemoryBlocks.LEARNING_PAUSED)
                .contains("SEMMIT nem jegyzel meg");

        AiMessageEntity userRow = aiMessages
                .findFirstByConversationIdAndRoleAndDeletedFalseAndCreatedAtLessThanEqualOrderByCreatedAtDesc(
                        conversation.getId(), AiMessageEntity.ROLE_USER, paused.getCreatedAt().toInstant())
                .orElseThrow();
        TurnMemoryResponse memory = getForBody("/api/companion/conversation/" + conversation.getId()
                + "/turn-memory?messageId=" + userRow.getId(), ownerAuthHeaders(), HttpStatus.OK,
                TurnMemoryResponse.class);
        assertThat(memory.getLearningPaused()).isTrue();
        assertThat(memory.getLearned()).isEmpty();
        assertThat(memory.getProposed()).isEmpty();

        deleteAndExpect(PAUSE, ownerAuthHeaders(), HttpStatus.OK);
        // a fresh conversation: the fake echoes the history, which still holds the paused answer
        ConversationResponse fresh = postForBody("/api/companion/conversation", null,
                ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);
        assertThat(send(fresh, "Már újra tanulhatsz.").getContent()).doesNotContain(ChatMemoryBlocks.LEARNING_PAUSED);
    }
}
