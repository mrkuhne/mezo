package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.ConversationResponse;
import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.api.dto.CreateConversationRequestContext;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.repository.AiConversationRepository;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Anchored conversations (mezo-p2tr, Task 9): a conversation created with {@code context} carries
 * a {@code [Heti adatok]} week/day block on EVERY turn's system prompt and gets a server-generated
 * Mezo opening message. A plain (no-body / no-context) create stays exactly as before.
 */
@ActiveProfiles("companion-fake")
@Import(FactSamples.class)
class AnchoredConversationIT extends AbstractIntegrationTest {

    @Autowired private ConversationService conversationService;
    @Autowired private ChatService chatService;
    @Autowired private AiConversationRepository conversationRepository;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private CheckInPopulator checkInPopulator;
    @Autowired private FactSamples samples;

    private CreateConversationRequest dayRequest(LocalDate date) {
        return CreateConversationRequest.builder()
                .context(CreateConversationRequestContext.builder().kind("day").date(date).build())
                .build();
    }

    private CreateConversationRequest weekRequest(LocalDate date) {
        return CreateConversationRequest.builder()
                .context(CreateConversationRequestContext.builder().kind("week").date(date).build())
                .build();
    }

    private List<AiMessageEntity> messages(UUID conversationId, UUID userId) {
        return messageRepository
                .findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(conversationId, userId);
    }

    @Test
    void anchoredConversationGetsWeekBlockEveryTurn() {
        UUID userId = databasePopulator.populateUser("anchor-turn@test.local");
        LocalDate seededDay = LocalDate.now().minusDays(1);
        ConversationResponse conversation = conversationService.create(userId, dayRequest(seededDay));

        MessageResponse answer = chatService.sendMessage(userId, conversation.getId(),
                io.mrkuhne.mezo.api.dto.SendMessageRequest.builder().content("mi volt tegnap?").build());

        assertThat(answer.getContent()).contains("[Heti adatok]");
        assertThat(answer.getContent()).contains("A KIJELÖLT NAP: " + seededDay + " — erről beszélgetünk.");
    }

    @Test
    void weekAnchoredConversationNormalizesNonMondayDateToItsMonday() {
        UUID userId = databasePopulator.populateUser("anchor-week@test.local");
        LocalDate monday = LocalDate.now()
                .with(java.time.temporal.TemporalAdjusters.previousOrSame(java.time.DayOfWeek.MONDAY));
        LocalDate wednesday = monday.plusDays(2);
        ConversationResponse conversation = conversationService.create(userId, weekRequest(wednesday));

        MessageResponse answer = chatService.sendMessage(userId, conversation.getId(),
                io.mrkuhne.mezo.api.dto.SendMessageRequest.builder().content("milyen volt a héten?").build());

        assertThat(answer.getContent()).contains("[Heti adatok]");
        assertThat(answer.getContent()).contains("- " + monday);
        assertThat(answer.getContent()).contains("- " + monday.plusDays(6));
        assertThat(answer.getContent()).doesNotContain("A KIJELÖLT NAP");
    }

    @Test
    void openingTurnPersistsAssistantOnlyMessage() {
        UUID userId = databasePopulator.populateUser("anchor-opening@test.local");
        LocalDate seededDay = LocalDate.now();

        ConversationResponse conversation = conversationService.create(userId, dayRequest(seededDay));

        List<AiMessageEntity> rows = messages(conversation.getId(), userId);
        assertThat(rows).hasSize(1);
        assertThat(rows.getFirst().getRole()).isEqualTo(AiMessageEntity.ROLE_ASSISTANT);
        assertThat(rows.getFirst().getContent()).isNotBlank();
        assertThat(conversation.getTitle()).isNull();
        AiConversationEntity persisted = conversationRepository.findById(conversation.getId()).orElseThrow();
        assertThat(persisted.getTitle()).isNull();
    }

    /** The opening words are Atlas's own, so they are never about a person; the owner's first question may be. */
    @Test
    void openingTurnNeverBringsUpAPersonFirst() {
        UUID userId = samples.owner();
        LocalDate today = LocalDate.now(FactSamples.ZONE);
        LocalDate old = today.minusWeeks(3);
        samples.facts(today).get(FactType.MENTION).accept(userId);
        samples.facts(old).get(FactType.MENTION).accept(userId);
        samples.facts(old).get(FactType.SPORT).accept(userId);

        ConversationResponse conversation = conversationService.create(userId, weekRequest(old));

        assertThat(messages(conversation.getId(), userId).getFirst().getContent()).contains("Mozgás: síelés")
                .doesNotContain("Anna").doesNotContain("Teszt említés");
        assertThat(chatService.sendMessage(userId, conversation.getId(),
                io.mrkuhne.mezo.api.dto.SendMessageRequest.builder().content("Mi volt azon a héten?").build()).getContent())
                .contains("Anna");
    }

    @Test
    void openingTurnFailureLeavesEmptyConversation() {
        UUID userId = databasePopulator.populateUser("anchor-fail@test.local");
        LocalDate seededDay = LocalDate.now();
        // FAIL_COMPLETE reaches the fake through today's check-in note — the opening turn's userMessage is the fixed
        // KICKOFF_PROMPT, so the failure has to ride the shared day (see FakeCompanionLlm.complete's systemPrompt check).
        checkInPopulator.createCheckIn(userId, seededDay, "06:30", 5, 5, FakeCompanionLlm.FAIL_COMPLETE);

        ConversationResponse conversation = conversationService.create(userId, dayRequest(seededDay));

        assertThat(conversation.getId()).isNotNull();
        assertThat(messages(conversation.getId(), userId)).isEmpty();
    }

    @Test
    void plainConversationUnchanged() {
        UUID userId = databasePopulator.populateUser("anchor-plain@test.local");

        ConversationResponse conversation = conversationService.create(userId, null);

        AiConversationEntity persisted = conversationRepository.findById(conversation.getId()).orElseThrow();
        assertThat(persisted.getContextKind()).isNull();
        assertThat(persisted.getContextDate()).isNull();
        assertThat(messages(conversation.getId(), userId)).isEmpty();

        MessageResponse answer = chatService.sendMessage(userId, conversation.getId(),
                io.mrkuhne.mezo.api.dto.SendMessageRequest.builder().content("szia, mi volt ma?").build());

        assertThat(answer.getContent()).doesNotContain("[Heti adatok]");
    }
}
