package io.mrkuhne.mezo.feature.companion;

import static io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator.axisVector;
import io.mrkuhne.mezo.api.dto.ConversationRenameRequest;
import io.mrkuhne.mezo.api.dto.ConversationResponse;
import io.mrkuhne.mezo.api.dto.DayContextResponse;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.RecalledMemory;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.tuple;

/** HTTP-level companion flow against the fake LLM ("companion-fake" merges with the base's "demodata"). */
@ActiveProfiles("companion-fake")
class CompanionApiIT extends ApiIntegrationTest {

    private static final String CONVERSATION_URI = "/api/companion/conversation";

    @Autowired private MemoryItemPopulator memoryPopulator;
    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;

    private UUID ownerId() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    @Test
    void testGetDayContext_shouldReturnChipsAndReadyQuestions_whenAuthenticated() {
        // Boop B3 (mezo-r36n9.13): the "Boop látja" strip — the demodata owner has a day, so chips
        // exist; the questions are deterministic templates, at least the "otherwise" one.
        DayContextResponse context = getForBody(
                "/api/companion/day-context", ownerAuthHeaders(), HttpStatus.OK, DayContextResponse.class);

        assertThat(context.getQuestions()).isNotEmpty().hasSizeLessThanOrEqualTo(3);
        assertThat(context.getChips()).allSatisfy(chip -> {
            assertThat(chip.getKey()).isNotBlank();
            assertThat(chip.getLabel()).isNotBlank();
            assertThat(chip.getValue()).isNotBlank();
        });
        assertThat(context.getGeneratedAt()).isNotNull();
    }

    @Test
    void testGetDayContext_shouldReturn401_whenNoToken() {
        getForBody("/api/companion/day-context", null, HttpStatus.UNAUTHORIZED, Void.class);
    }

    @Test
    void testListConversations_shouldReturn401_whenNoToken() {
        getForBody(CONVERSATION_URI, null, HttpStatus.UNAUTHORIZED, Void.class);
    }

    @Test
    void testCreateConversation_shouldReturn201Empty_whenAuthenticated() {
        ConversationResponse created = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        assertThat(created.getId()).isNotNull();
        assertThat(created.getTitle()).isNull();
        assertThat(created.getStartedAt()).isNotNull();
    }

    @Test
    void testSendMessage_shouldReturnAssistantMessageAndPersistFlow_whenValid() {
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);
        SendMessageRequest request = SendMessageRequest.builder().content("mi a mai terv?").build();

        MessageResponse answer = postForBody(
                CONVERSATION_URI + "/" + conversation.getId() + "/message",
                request, ownerAuthHeaders(), HttpStatus.OK, MessageResponse.class);

        assertThat(answer.getRole()).isEqualTo("assistant");
        assertThat(answer.getContent()).startsWith(FakeCompanionLlm.PREFIX);
        assertThat(answer.getTools()).isEmpty();
        assertThat(answer.getRefs()).isEmpty();
        // W3.1b (mezo-b3pp.28): required on the wire, [] when this turn recalled nothing
        assertThat(answer.getRecalled()).isEmpty();

        List<MessageResponse> messages = getForList(
                CONVERSATION_URI + "/" + conversation.getId() + "/messages",
                ownerAuthHeaders(), HttpStatus.OK, MessageResponse.class);
        assertThat(messages).hasSize(2);
        assertThat(messages.getFirst().getRole()).isEqualTo("user");
        assertThat(messages.getFirst().getContent()).isEqualTo("mi a mai terv?");
        assertThat(messages.getLast().getRole()).isEqualTo("assistant");

        List<ConversationResponse> conversations = getForList(
                CONVERSATION_URI, ownerAuthHeaders(), HttpStatus.OK, ConversationResponse.class);
        assertThat(conversations)
                .filteredOn(c -> c.getId().equals(conversation.getId()))
                .singleElement()
                .satisfies(c -> {
                    assertThat(c.getTitle()).isEqualTo("mi a mai terv?");
                    assertThat(c.getLastMessageAt()).isNotNull();
                });
    }

    /**
     * W3.1b (mezo-b3pp.28): the disclosure survives a reload — GET /messages re-renders the
     * assistant row's persisted {@code recalled_memories}, not just the live send response.
     * (This class is NOT {@code @Transactional} — ApiIntegrationTest runs the server's own
     * transactions — so the seeded vector and the committed turn are visible to the HTTP calls.)
     */
    @Test
    void testListMessages_shouldReturnPersistedRecalledMemories_whenTurnRecalledMemories() {
        LocalDate memoryDay = LocalDate.now().minusDays(3);
        memory(ownerId(), "futás után jobban aludtam", memoryDay);
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        MessageResponse answer = postForBody(
                CONVERSATION_URI + "/" + conversation.getId() + "/message",
                SendMessageRequest.builder().content("[fake-embed:1] hogy aludtam futás után?").build(),
                ownerAuthHeaders(), HttpStatus.OK, MessageResponse.class);

        assertThat(answer.getRecalled()).extracting(RecalledMemory::getOccurredOn, RecalledMemory::getKind,
                        RecalledMemory::getLabel, RecalledMemory::getGist)
                .containsExactly(tuple(memoryDay, "journal_entry",
                        "napló", "futás után jobban aludtam"));

        List<MessageResponse> messages = getForList(
                CONVERSATION_URI + "/" + conversation.getId() + "/messages",
                ownerAuthHeaders(), HttpStatus.OK, MessageResponse.class);
        assertThat(messages.getFirst().getRecalled()).isEmpty();   // the user row discloses nothing
        assertThat(messages.getLast().getRecalled()).extracting(RecalledMemory::getOccurredOn,
                        RecalledMemory::getLabel, RecalledMemory::getGist)
                .containsExactly(tuple(memoryDay, "napló", "futás után jobban aludtam"));
    }

    @Test
    void testSendMessage_shouldReturn400FieldError_whenContentEmpty() {
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        String body = postForBody(
                CONVERSATION_URI + "/" + conversation.getId() + "/message",
                // gear-audited: rejected by bean validation — no gear, no model, no prompt.
                SendMessageRequest.builder().content("").build(),
                ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);

        // empty string fails minLength (Size) → VALIDATION_INVALID_VALUE (not REQUIRED_FIELD)
        assertHasFieldError(body, "content", "VALIDATION_INVALID_VALUE");
    }

    @Test
    void testListMessages_shouldReturn404_whenUnknownConversation() {
        String body = getForBody(
                CONVERSATION_URI + "/" + UUID.randomUUID() + "/messages",
                ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);

        assertHasRequestError(body, "RESOURCE_NOT_FOUND");
    }

    // ==== F7.5 (mezo-d20.8.5): rename + delete ====

    @Test
    void testRenameConversation_shouldUpdateListLabel_whenValid() {
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        ConversationResponse renamed = patchForBody(
                CONVERSATION_URI + "/" + conversation.getId(),
                ConversationRenameRequest.builder().title("Súly-plató nyomozás").build(),
                ownerAuthHeaders(), HttpStatus.OK, ConversationResponse.class);

        assertThat(renamed.getTitle()).isEqualTo("Súly-plató nyomozás");
        List<ConversationResponse> conversations = getForList(
                CONVERSATION_URI, ownerAuthHeaders(), HttpStatus.OK, ConversationResponse.class);
        assertThat(conversations)
                .filteredOn(c -> c.getId().equals(conversation.getId()))
                .singleElement()
                .satisfies(c -> assertThat(c.getTitle()).isEqualTo("Súly-plató nyomozás"));
    }

    @Test
    void testRenameConversation_shouldReturn400FieldError_whenTitleBlank() {
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        String body = patchForBody(
                CONVERSATION_URI + "/" + conversation.getId(),
                ConversationRenameRequest.builder().title("").build(),
                ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);

        assertHasFieldError(body, "title", "VALIDATION_INVALID_VALUE");
    }

    @Test
    void testRenameConversation_shouldReturn404_whenUnknownConversation() {
        // The unknown-id and the not-owned case share getOwned's createdBy-filtered lookup.
        String body = patchForBody(
                CONVERSATION_URI + "/" + UUID.randomUUID(),
                ConversationRenameRequest.builder().title("x").build(),
                ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);

        assertHasRequestError(body, "RESOURCE_NOT_FOUND");
    }

    @Test
    void testDeleteConversation_shouldSoftDeleteWithMessages_whenOwned() {
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);
        postForBody(CONVERSATION_URI + "/" + conversation.getId() + "/message",
                // gear-audited: CHAT is fine — this asserts the soft delete, never the prompt.
                SendMessageRequest.builder().content("törlés előtt").build(),
                ownerAuthHeaders(), HttpStatus.OK, MessageResponse.class);

        deleteAndExpect(CONVERSATION_URI + "/" + conversation.getId(), ownerAuthHeaders(), HttpStatus.NO_CONTENT);

        List<ConversationResponse> conversations = getForList(
                CONVERSATION_URI, ownerAuthHeaders(), HttpStatus.OK, ConversationResponse.class);
        assertThat(conversations).noneMatch(c -> c.getId().equals(conversation.getId()));
        // the thread is unreachable through the soft-delete-filtered finders
        getForBody(CONVERSATION_URI + "/" + conversation.getId() + "/messages",
                ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testDeleteConversation_shouldReturn404_whenUnknownConversation() {
        String body = exchangeForBody(org.springframework.http.HttpMethod.DELETE,
                CONVERSATION_URI + "/" + UUID.randomUUID(), null,
                ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);

        assertHasRequestError(body, "RESOURCE_NOT_FOUND");
    }

    private void memory(UUID owner, String content, LocalDate day) {
        MemoryItemEntity item = memoryPopulator.item(owner, "journal_entry", UUID.randomUUID(), "napló", content,
                day, new String[0], new String[0], MemoryProvenanceEnvelope.empty());
        memoryPopulator.vector(item, "gemini-embedding-001-768-v1", axisVector(0));
    }
}
