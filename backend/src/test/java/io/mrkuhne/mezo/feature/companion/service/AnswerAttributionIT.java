package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.mapper.CompanionMapper;
import io.mrkuhne.mezo.feature.companion.repository.AiConversationRepository;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.time.Duration;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.awaitility.Awaitility;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.371 („Erre építettem”): after the answer commits, the post-hoc check stores which facts and memories the
 * answer built on. Not @Transactional: the after-commit step only runs on a real commit.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
        "mezo.companion.conversation.enabled=true",
        "mezo.companion.memory-platform.serving-mode=OLD"})
class AnswerAttributionIT extends AbstractIntegrationTest {

    @Autowired private ChatService chatService;
    @Autowired private ConversationService conversationService;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private AiConversationRepository conversationRepository;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private KnowledgeFactPopulator factPopulator;
    @Autowired private FollowUpStore followUpStore;
    @Autowired private FactUsageService factUsageService;
    @Autowired private CompanionMapper mapper;

    private UUID conversation(UUID user) {
        return conversationService.create(user, CreateConversationRequest.builder()
                .channel(CreateConversationRequest.ChannelEnum.BOOP).build()).getId();
    }

    private MessageResponse send(UUID user, String text, SendMessageRequest.ModeEnum mode) {
        return chatService.sendMessage(user, conversation(user),
                SendMessageRequest.builder().content(text).mode(mode).build());
    }

    private RecalledMemoriesEnvelope envelope(UUID messageId) {
        return messageRepository.findById(messageId).orElseThrow().getRecalledMemories();
    }

    @Test
    void usedFactIsStoredAndStatusDone() {
        UUID user = databasePopulator.populateUser("attr-done-" + UUID.randomUUID() + "@test.local");
        KnowledgeFactEntity fact = factPopulator.fact(user, "Hetente háromszor röplabdázom.", "train", 5);
        factPopulator.fact(user, "Laktózérzékeny vagyok.", "fuel", 1);

        MessageResponse answer = send(user, "Mit egyek edzés előtt?", SendMessageRequest.ModeEnum.THINKING);

        assertThat(answer.getAttribution()).isEqualTo(MessageResponse.AttributionEnum.PENDING);
        Awaitility.await().atMost(Duration.ofSeconds(10)).untilAsserted(() -> {
            RecalledMemoriesEnvelope env = envelope(answer.getId());
            assertThat(env.attribution()).isEqualTo(RecalledMemoriesEnvelope.ATTRIBUTION_DONE);
            assertThat(env.items()).filteredOn(i -> "knowledge_fact".equals(i.kind()))
                    .singleElement().satisfies(i -> {
                        assertThat(i.refId()).isEqualTo(fact.getId());
                        assertThat(i.gist()).isEqualTo("Hetente háromszor röplabdázom.");
                    });
        });
        // the chat place of „Legutóbb ehhez kellett” counts the attributed fact
        assertThat(factUsageService.usage(user, 30)).singleElement().satisfies(u -> {
            assertThat(u.getFactId()).isEqualTo(fact.getId());
            assertThat(u.getPlaces().getChat()).isEqualTo(1);
            assertThat(u.getRecent()).singleElement().satisfies(p ->
                    assertThat(p.getQuestion()).isEqualTo("Mit egyek edzés előtt?"));
        });
    }

    @Test
    void noneUsedIsDoneWithoutFacts() {
        UUID user = databasePopulator.populateUser("attr-none-" + UUID.randomUUID() + "@test.local");
        factPopulator.fact(user, "Hetente háromszor röplabdázom.", "train", 5);

        MessageResponse answer = send(user, "Szia! [fake-attr-none]", SendMessageRequest.ModeEnum.THINKING);

        Awaitility.await().atMost(Duration.ofSeconds(10)).untilAsserted(() -> {
            RecalledMemoriesEnvelope env = envelope(answer.getId());
            assertThat(env.attribution()).isEqualTo(RecalledMemoriesEnvelope.ATTRIBUTION_DONE);
            assertThat(env.items()).noneMatch(i -> "knowledge_fact".equals(i.kind()));
        });
    }

    @Test
    void modelFailureLeavesFailed() {
        UUID user = databasePopulator.populateUser("attr-fail-" + UUID.randomUUID() + "@test.local");
        factPopulator.fact(user, "Hetente háromszor röplabdázom.", "train", 5);

        MessageResponse answer = send(user, "Mi újság? [fake-attr-fail]", SendMessageRequest.ModeEnum.THINKING);

        Awaitility.await().atMost(Duration.ofSeconds(10)).untilAsserted(() ->
                assertThat(envelope(answer.getId()).attribution()).isEqualTo(RecalledMemoriesEnvelope.ATTRIBUTION_FAILED));
    }

    @Test
    void fastModeIsSkipped() {
        UUID user = databasePopulator.populateUser("attr-fast-" + UUID.randomUUID() + "@test.local");
        factPopulator.fact(user, "Hetente háromszor röplabdázom.", "train", 5);

        MessageResponse answer = send(user, "Gyorsan: mennyit aludtam?", SendMessageRequest.ModeEnum.FAST);

        assertThat(answer.getAttribution()).isEqualTo(MessageResponse.AttributionEnum.SKIPPED);
        Awaitility.await().during(Duration.ofMillis(600)).atMost(Duration.ofSeconds(3)).untilAsserted(() ->
                assertThat(envelope(answer.getId()).attribution()).isEqualTo(RecalledMemoriesEnvelope.ATTRIBUTION_SKIPPED));
    }

    @Test
    void storeMarksOfferedMemoriesAndKeepsTheRest() {
        UUID user = databasePopulator.populateUser("attr-store-" + UUID.randomUUID() + "@test.local");
        AiMessageEntity row = assistantRow(user, List.of(
                new RecalledMemoriesEnvelope.Item("journal_entry", UUID.randomUUID(), LocalDate.of(2026, 11, 2),
                        "napló", "Hosszú futás után jól aludtam.", 0.8, UUID.randomUUID(), UUID.randomUUID(),
                        UUID.randomUUID(), null),
                new RecalledMemoriesEnvelope.Item("chat_turn", UUID.randomUUID(), LocalDate.of(2026, 11, 5),
                        "beszélgetés", "Felhasználó: fáradt vagyok.", 0.7, UUID.randomUUID(), UUID.randomUUID(),
                        UUID.randomUUID(), null),
                new RecalledMemoriesEnvelope.Item(CouncilAttribution.KIND, UUID.randomUUID(), null, "Szomnológus",
                        "Rövid éjszaka után rövidebb az edzés.", 0),
                new RecalledMemoriesEnvelope.Item("knowledge_fact", UUID.randomUUID(), null, "régi", "Régi tény.", 0.4)));
        RecalledMemoriesEnvelope.Item first = row.getRecalledMemories().items().get(0);
        RecalledMemoriesEnvelope.Item usedFact = new RecalledMemoriesEnvelope.Item("knowledge_fact",
                UUID.randomUUID(), null, "sport", "Hetente háromszor röplabdázom.", 1.0);

        followUpStore.storeAttribution(row.getId(), RecalledMemoriesEnvelope.ATTRIBUTION_DONE,
                Set.of(first.usageKey()), List.of(usedFact));

        RecalledMemoriesEnvelope env = envelope(row.getId());
        assertThat(env.attribution()).isEqualTo("done");
        assertThat(env.items()).extracting(RecalledMemoriesEnvelope.Item::kind)
                .containsExactly("journal_entry", "chat_turn", CouncilAttribution.KIND, "knowledge_fact");
        assertThat(env.items().get(0).used()).isTrue();
        assertThat(env.items().get(1).used()).isFalse();
        assertThat(env.items().get(2).used()).isNull();
        assertThat(env.items().get(3).gist()).isEqualTo("Hetente háromszor röplabdázom.");

        // the experts' view store keeps the attribution status
        followUpStore.storeCouncil(row.getId(), List.of());
        assertThat(envelope(row.getId()).attribution()).isEqualTo("done");
    }

    @Test
    void failedStoreKeepsOfferedMemoriesUnmarked() {
        UUID user = databasePopulator.populateUser("attr-store-fail-" + UUID.randomUUID() + "@test.local");
        AiMessageEntity row = assistantRow(user, List.of(new RecalledMemoriesEnvelope.Item("journal_entry",
                UUID.randomUUID(), LocalDate.of(2026, 11, 2), "napló", "Hosszú futás.", 0.8)));

        followUpStore.storeAttribution(row.getId(), RecalledMemoriesEnvelope.ATTRIBUTION_FAILED, Set.of(), List.of());

        RecalledMemoriesEnvelope env = envelope(row.getId());
        assertThat(env.attribution()).isEqualTo("failed");
        assertThat(env.items()).singleElement().satisfies(i -> assertThat(i.used()).isNull());
    }

    @Test
    void stalePendingReadsAsFailed() {
        UUID user = databasePopulator.populateUser("attr-stale-" + UUID.randomUUID() + "@test.local");
        AiMessageEntity row = assistantRow(user, List.of());
        row.setRecalledMemories(RecalledMemoriesEnvelope.withAttribution(null, "pending"));

        assertThat(mapper.toAttribution(row, row.getCreatedAt().plusSeconds(60)))
                .isEqualTo(MessageResponse.AttributionEnum.PENDING);
        assertThat(mapper.toAttribution(row, row.getCreatedAt().plusSeconds(180)))
                .isEqualTo(MessageResponse.AttributionEnum.FAILED);
        row.setRecalledMemories(null);
        assertThat(mapper.toAttribution(row, row.getCreatedAt())).isNull();
    }

    private AiMessageEntity assistantRow(UUID user, List<RecalledMemoriesEnvelope.Item> items) {
        AiConversationEntity conversation = conversationRepository.findById(conversation(user)).orElseThrow();
        AiMessageEntity message = new AiMessageEntity();
        message.setConversation(conversation);
        message.setCreatedBy(user);
        message.setRole(AiMessageEntity.ROLE_ASSISTANT);
        message.setContent("Válasz.");
        message.setRecalledMemories(RecalledMemoriesEnvelope.ofOrNull(items));
        return messageRepository.saveAndFlush(message);
    }
}
