package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.time.Duration;
import java.util.UUID;
import org.awaitility.Awaitility;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.318: the suggested next questions are written AFTER the answer commits, in the background — the answer
 * itself comes back without them, and they land on the stored row a moment later. Not @Transactional on purpose:
 * a rolled-back test transaction never commits, so the after-commit step would never run.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.conversation.enabled=true")
class BoopFollowUpsAfterCommitIT extends AbstractIntegrationTest {

    @Autowired private ChatService chatService;
    @Autowired private ConversationService conversationService;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private DatabasePopulator databasePopulator;

    @Test
    void testSendMessage_shouldStoreFollowUpsAfterCommit_andSkipThemInFastMode() {
        UUID user = databasePopulator.populateUser("followups-after-commit-" + UUID.randomUUID() + "@test.local");
        UUID conversation = conversationService.create(user, CreateConversationRequest.builder()
                .channel(CreateConversationRequest.ChannelEnum.BOOP).build()).getId();

        MessageResponse answer = chatService.sendMessage(user, conversation, SendMessageRequest.builder()
                .content("Hogy aludtam?").mode(SendMessageRequest.ModeEnum.THINKING).build());
        assertThat(answer.getFollowUps()).isEmpty();
        Awaitility.await().atMost(Duration.ofSeconds(10)).untilAsserted(() ->
                assertThat(messageRepository.findById(answer.getId()).orElseThrow().getFollowUps()).containsExactly(
                        "Mit egyek ma edzés előtt?", "Hogyan néz ki a holnapi napom?", "Mutasd a múlt keddet"));

        MessageResponse fast = chatService.sendMessage(user, conversation, SendMessageRequest.builder()
                .content("Gyorsan: mennyit aludtam?").mode(SendMessageRequest.ModeEnum.FAST).build());
        Awaitility.await().during(Duration.ofMillis(800)).atMost(Duration.ofSeconds(2)).untilAsserted(() ->
                assertThat(messageRepository.findById(fast.getId()).orElseThrow().getFollowUps()).isNull());
    }
}
