package io.mrkuhne.mezo.feature.companion.context.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.memory.service.ChatMemoryContextAdapter;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** Atlas 4.1: with {@code context-budget} off (the default) every recalled memory is whole and no manifest is written. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.memory-platform.serving-mode=NEW",
    "mezo.companion.memory-platform.execution.retriever-timeout-ms=5000",
    "mezo.companion.atlas.user-model=true"
})
class ContextBudgetOffIT extends AbstractIntegrationTest {

    @Autowired private ChatService chat;
    @Autowired private ChatMemoryContextAdapter recall;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private MemoryItemPopulator memories;
    @Autowired private DatabasePopulator users;

    /** The unplanned recall, as every other caller gets it, is in the prompt word for word. */
    @Test
    void testTurn_shouldBeAsBefore_whenSwitchOff() {
        UUID user = users.populateUser("ctx-off@example.com");
        for (int i = 0; i < 25; i++) {
            StringBuilder text = new StringBuilder("Kajaktúrára készülés:");
            for (int w = 0; w < 30; w++) {
                text.append(" holmi").append(i).append('x').append(w);
            }
            memories.item(user, "journal_entry", UUID.randomUUID(), text.append(" vége.").toString(),
                    LocalDate.now().minusDays(20));
        }
        UUID conversation = conversations.conversation(user).getId();
        SendMessageRequest request = SendMessageRequest.builder().content("Mit vigyek a kajaktúrára?"
                + " [fake-plan:{\"needsData\":false,\"steps\":[]}]").build();

        ChatService.PreparedTurn turn = chat.prepareTurn(user, conversation, request);
        UUID answer = chat.sendMessage(user, conversation, request).getId();

        assertThat(turn.manifest()).isNull();
        assertThat(turn.recalled().items()).hasSizeGreaterThan(20);
        assertThat(turn.turnContext()).doesNotContain("Válogatás", "…");
        assertThat(turn.turnContext()).contains(recall.resolve(user, conversation, request.getContent(), List.of(),
                LocalDate.now(), null).memoriesBlock());
        assertThat(messageRepository.findById(answer).orElseThrow().getContextManifest()).isNull();
    }
}
