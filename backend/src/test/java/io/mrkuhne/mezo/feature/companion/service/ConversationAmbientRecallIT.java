package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.MemoryEmbeddingEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeEmbeddingAdapter;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.18 (Boop "Az egy AI" slice 1): the shipped conversation-first path searches memory before every
 * question again — the {@code [Emlékek]} block reaches the model and the answer discloses what it was given.
 * Not {@code @Transactional}: the turn must really commit (pattern of {@code ChatServiceAmbientRecallIT}).
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
        "mezo.companion.conversation.enabled=true",
        "mezo.companion.memory-platform.serving-mode=OLD"})
class ConversationAmbientRecallIT extends AbstractIntegrationTest {

    @Autowired private ChatService chatService;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private AiConversationPopulator conversationPopulator;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private MemoryEmbeddingPopulator memoryEmbeddingPopulator;
    @Autowired private io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator factPopulator;

    // gear-audited: conversation-first does not classify messages; the call sites carry the audited strings.
    private static SendMessageRequest request(String content) {
        return SendMessageRequest.builder().content(content).build();
    }

    private AiMessageEntity lastAssistantRow(UUID conversationId, UUID userId) {
        return messageRepository
                .findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(conversationId, userId)
                .getLast();
    }

    @Test
    void testSendMessage_shouldRecallAndReportMemories_whenConversationFirst() {
        UUID userId = databasePopulator.populateUser("conv-recall@test.local");
        AiConversationEntity conversation = conversationPopulator.conversation(userId);
        LocalDate day = LocalDate.now().minusDays(3);
        memoryEmbeddingPopulator.embedding(userId, MemoryEmbeddingEntity.KIND_JOURNAL_ENTRY, UUID.randomUUID(),
                "futás után jobban aludtam", day, MemoryEmbeddingPopulator.axisVector(0));

        MessageResponse answer = chatService.sendMessage(userId, conversation.getId(),
                request("[fake-embed:1] hogy aludtam futás után?"));

        assertThat(answer.getContent())
                .contains("[Emlékek]")
                .contains("futás után jobban aludtam");
        assertThat(answer.getRecalled()).singleElement().satisfies(item -> {
            assertThat(item.getOccurredOn()).isEqualTo(day);
            assertThat(item.getGist()).isEqualTo("futás után jobban aludtam");
        });
        assertThat(lastAssistantRow(conversation.getId(), userId).getRecalledMemories().items()).hasSize(1);
        // a confirmed fact that bears on the question joins the disclosure as kind=knowledge_fact
        factPopulator.fact(userId, "Este fut, utána nehezen alszik el", "health", 1);
        MessageResponse withFact = chatService.sendMessage(userId, conversation.getId(),
                request("[fake-embed:1] miért alszom rosszul futás után?"));
        assertThat(withFact.getRecalled()).anySatisfy(item -> {
            assertThat(item.getKind()).isEqualTo("knowledge_fact");
            assertThat(item.getGist()).isEqualTo("Este fut, utána nehezen alszik el");
        });
        // the streamed path's prepare step carries the same recall
        var turn = chatService.prepareTurn(userId, conversation.getId(), request("[fake-embed:1] és tegnap?"));
        assertThat(turn.turnContext()).contains("futás után jobban aludtam");
    }

    @Test
    void testSendMessage_shouldAnswerWithoutMemories_whenRecallFails() {
        UUID userId = databasePopulator.populateUser("conv-recall-fail@test.local");
        AiConversationEntity conversation = conversationPopulator.conversation(userId);
        memoryEmbeddingPopulator.embedding(userId, MemoryEmbeddingEntity.KIND_JOURNAL_ENTRY, UUID.randomUUID(),
                "lenne mit felidézni", LocalDate.now().minusDays(1), MemoryEmbeddingPopulator.axisVector(0));

        MessageResponse answer = chatService.sendMessage(userId, conversation.getId(),
                request(FakeEmbeddingAdapter.FAIL_EMBED + " hogy aludtam?"));

        assertThat(answer.getContent()).isNotBlank().doesNotContain("[Emlékek]");
        assertThat(answer.getRecalled()).isEmpty();
        assertThat(answer.getDegraded()).isFalse();
        assertThat(messageRepository
                .findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(conversation.getId(), userId))
                .hasSize(2);
    }
}
