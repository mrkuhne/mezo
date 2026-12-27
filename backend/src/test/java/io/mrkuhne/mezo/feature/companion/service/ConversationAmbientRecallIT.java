package io.mrkuhne.mezo.feature.companion.service;

import static io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator.axisVector;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeEmbeddingAdapter;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.18 (Boop "Az egy AI" slice 1): the shipped conversation-first path searches memory before every
 * question again — the {@code [Hosszú távú memória]} block reaches the model and the answer discloses what it was given.
 * Not {@code @Transactional}: the turn must really commit (pattern of {@code ChatServiceAmbientRecallIT}).
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
        "mezo.companion.conversation.enabled=true"})
class ConversationAmbientRecallIT extends AbstractIntegrationTest {

    @Autowired private ChatService chatService;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private AiConversationPopulator conversationPopulator;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private MemoryItemPopulator memoryPopulator;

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
        memory(userId, "futás után jobban aludtam",
                day);

        MessageResponse answer = chatService.sendMessage(userId, conversation.getId(),
                request("[fake-embed:1] hogy aludtam futás után?"));

        assertThat(answer.getContent())
                .contains("[Hosszú távú memória]")
                .contains("futás után jobban aludtam");
        assertThat(answer.getRecalled()).singleElement().satisfies(item -> {
            assertThat(item.getOccurredOn()).isEqualTo(day);
            assertThat(item.getGist()).isEqualTo("futás után jobban aludtam");
        });
        assertThat(lastAssistantRow(conversation.getId(), userId).getRecalledMemories().items()).hasSize(1);
        // Confirmed facts no longer join the disclosure at send time (the lexical RelevantFacts guess was removed in
        // mezo-r36n9.371): the post-hoc AnswerAttribution writes the facts the answer actually used — see its IT.
        // the streamed path's prepare step carries the same recall
        var turn = chatService.prepareTurn(userId, conversation.getId(), request("[fake-embed:1] és tegnap?"));
        assertThat(turn.turnContext()).contains("futás után jobban aludtam");
    }

    /** mezo-r36n9.382: a question about earlier talks searches memory even when the planner says no data needed. */
    @Test
    void testSendMessage_shouldAlwaysSearchMemory_whenAskedAboutThePast() {
        UUID userId = databasePopulator.populateUser("conv-past@test.local");
        AiConversationEntity conversation = conversationPopulator.conversation(userId);
        memory(userId, "a röpi feltölt",
                LocalDate.now().minusDays(2));

        chatService.sendMessage(userId, conversation.getId(), request("[fake-embed:1] Mit beszéltünk a röpiről?"));

        var calls = lastAssistantRow(conversation.getId(), userId).getToolCalls();
        assertThat(calls).isNotNull();
        assertThat(calls.calls()).anySatisfy(call -> assertThat(call.name()).isEqualTo("search_personal_memory"));
    }

    @Test
    void testSendMessage_shouldAnswerWithoutMemories_whenRecallFails() {
        UUID userId = databasePopulator.populateUser("conv-recall-fail@test.local");
        AiConversationEntity conversation = conversationPopulator.conversation(userId);
        memory(userId, "lenne mit felidézni",
                LocalDate.now().minusDays(1));

        MessageResponse answer = chatService.sendMessage(userId, conversation.getId(),
                request(FakeEmbeddingAdapter.FAIL_EMBED + " hogy aludtam?"));

        assertThat(answer.getContent()).isNotBlank().doesNotContain("[Hosszú távú memória]");
        assertThat(answer.getRecalled()).isEmpty();
        assertThat(answer.getDegraded()).isFalse();
        assertThat(messageRepository
                .findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(conversation.getId(), userId))
                .hasSize(2);
    }

    private MemoryItemEntity memory(UUID owner, String content, LocalDate day) {
        MemoryItemEntity item = memoryPopulator.item(owner, "journal_entry", UUID.randomUUID(), "napló", content,
                day, new String[0], new String[0], MemoryProvenanceEnvelope.empty());
        memoryPopulator.vector(item, "gemini-embedding-001-768-v1", axisVector(0));
        return item;
    }
}
