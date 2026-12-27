package io.mrkuhne.mezo.feature.companion;

import static io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator.axisVector;
import io.mrkuhne.mezo.api.dto.ConversationResponse;
import io.mrkuhne.mezo.api.dto.MessageResponse;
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
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * HTTP-level SSE flow — the hand-written stream endpoint beside the generated surface
 * (the V0.4 CompanionStream contract precedent). TestRestTemplate buffers the finite
 * fake stream, so the raw SSE body is assertable as a plain String.
 */
@ActiveProfiles("companion-fake")
class CompanionStreamApiIT extends ApiIntegrationTest {

    private static final String CONVERSATION_URI = "/api/companion/conversation";

    @Autowired private MemoryItemPopulator memoryPopulator;
    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;

    private UUID ownerId() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    private HttpHeaders sseHeaders() {
        HttpHeaders headers = ownerAuthHeaders();
        headers.set(HttpHeaders.ACCEPT,
                MediaType.TEXT_EVENT_STREAM_VALUE + ", " + MediaType.APPLICATION_JSON_VALUE);
        return headers;
    }

    private String streamUri(Object conversationId) {
        return CONVERSATION_URI + "/" + conversationId + "/message/stream";
    }

    @Test
    void testStreamMessage_shouldReturn401_whenNoToken() {
        postForBody(streamUri(UUID.randomUUID()),
                // gear-audited: an auth/routing rejection — the request never reaches a gear.
                SendMessageRequest.builder().content("x").build(),
                null, HttpStatus.UNAUTHORIZED, Void.class);
    }

    @Test
    void testStreamMessage_shouldReturn404Json_whenUnknownConversation() {
        String body = postForBody(streamUri(UUID.randomUUID()),
                // gear-audited: an auth/routing rejection — the request never reaches a gear.
                SendMessageRequest.builder().content("x").build(),
                sseHeaders(), HttpStatus.NOT_FOUND, String.class);

        assertHasRequestError(body, "RESOURCE_NOT_FOUND");
    }

    @Test
    void testStreamMessage_shouldReturn400FieldError_whenContentEmpty() {
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        String body = postForBody(streamUri(conversation.getId()),
                // gear-audited: rejected by bean validation — no gear, no model, no prompt.
                SendMessageRequest.builder().content("").build(),
                sseHeaders(), HttpStatus.BAD_REQUEST, String.class);

        assertHasFieldError(body, "content", "VALIDATION_INVALID_VALUE");
    }

    @Test
    void testStreamMessage_shouldRenderToolChipsInDoneEvent_whenScriptedToolRuns() {
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        String sse = postForBody(streamUri(conversation.getId()),
                SendMessageRequest.builder()
                        .content("aludtam eleget? [fake-tool:get_recovery {\"scope\":\"sleep\",\"days\":3}]").build(),
                sseHeaders(), HttpStatus.OK, String.class);

        // the done event's persisted MessageResponse carries the real chip (name = args baked in)
        assertThat(sse).contains("event:done")
                .contains("\"name\":\"get_recovery(scope=sleep, days=3)\"")
                .contains("\"type\":\"read\"");
    }

    @Test
    void testStreamMessage_shouldEmitLiveToolEvent_whenScriptedToolRuns() {
        // Finding 6 (mezo-280 review): ChatStreamServiceIT already proves the Flux carries a live
        // ServerSentEvent<StreamToolCall> object, and the FE's MSW tests prove it parses
        // 'event:tool' — but nothing had exercised Spring's ServerSentEvent WRITER for this exact
        // DTO over a real HTTP response. A codec failure here would break every live chat turn.
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        String sse = postForBody(streamUri(conversation.getId()),
                SendMessageRequest.builder()
                        .content("aludtam eleget? [fake-tool:get_recovery {\"scope\":\"sleep\",\"days\":3}]").build(),
                sseHeaders(), HttpStatus.OK, String.class);

        // the LIVE frame emitted the moment the tool actually runs (ChatStreamService#toolEvent),
        // not just the same chip echoed back in the terminal 'done' row.
        assertThat(sse).contains("event:tool")
                .contains("\"name\":\"get_recovery(scope=sleep, days=3)\"")
                .contains("\"type\":\"read\"");
    }

    @Test
    void testStreamMessage_shouldStreamDeltasThenDoneAndPersist_whenValid() {
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        String sse = postForBody(streamUri(conversation.getId()),
                SendMessageRequest.builder().content("mi a mai terv?").build(),
                sseHeaders(), HttpStatus.OK, String.class);

        assertThat(sse).contains("event:delta").contains("event:done");
        assertThat(sse).contains(FakeCompanionLlm.PREFIX);
        assertThat(sse).contains("\"role\":\"assistant\"");

        List<MessageResponse> messages = getForList(
                CONVERSATION_URI + "/" + conversation.getId() + "/messages",
                ownerAuthHeaders(), HttpStatus.OK, MessageResponse.class);
        assertThat(messages).hasSize(2);
        assertThat(messages.getFirst().getRole()).isEqualTo("user");
        assertThat(messages.getLast().getRole()).isEqualTo("assistant");
        assertThat(messages.getLast().getContent()).startsWith(FakeCompanionLlm.PREFIX);

        List<ConversationResponse> conversations = getForList(
                CONVERSATION_URI, ownerAuthHeaders(), HttpStatus.OK, ConversationResponse.class);
        assertThat(conversations)
                .filteredOn(c -> c.getId().equals(conversation.getId()))
                .singleElement()
                .satisfies(c -> assertThat(c.getTitle()).isEqualTo("mi a mai terv?"));
    }

    /**
     * W3.1b (mezo-b3pp.28): the 'done' frame's JSON really carries the {@code recalled} array over
     * the SSE writer — ChatStreamServiceIT proves the object, this proves the serialized wire.
     */
    @Test
    void testStreamMessage_shouldCarryRecalledMemoriesInDoneEvent_whenSimilarMemoriesExist() {
        memory(ownerId(), "futás után jobban aludtam", LocalDate.now().minusDays(3));
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        String sse = postForBody(streamUri(conversation.getId()),
                SendMessageRequest.builder().content("[fake-embed:1] hogy aludtam futás után?").build(),
                sseHeaders(), HttpStatus.OK, String.class);

        assertThat(sse).contains("event:done")
                .contains("\"recalled\":[{")
                .contains("\"label\":\"napló\"")
                .contains("\"gist\":\"futás után jobban aludtam\"");
    }

    /**
     * mezo-rj214.7 S9.6 Task 3: the SSE writer really puts the 'phase' event name on the wire for
     * a pipeline-attempted turn — {@code ChatStreamPipelineIT} proves the frame order/payload
     * over the Flux, this proves it survives the actual HTTP response encoding (the same gap
     * {@code testStreamMessage_shouldEmitLiveToolEvent_whenScriptedToolRuns} closed for 'tool').
     */
    @Test
    void testStreamMessage_shouldCarryPhaseEventInRawBody_whenScriptedPipelineRuns() {
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        String sse = postForBody(streamUri(conversation.getId()),
                SendMessageRequest.builder()
                        .content("Mennyit aludtam mostanában? [fake-plan:{\"needsData\":true,\"steps\":"
                                + "[{\"tool\":\"get_recovery\",\"args\":{\"scope\":\"sleep\",\"days\":3},"
                                + "\"why\":\"alvás\"}]}]")
                        .build(),
                sseHeaders(), HttpStatus.OK, String.class);

        assertThat(sse).contains("event:phase");
    }

    @Test
    void testStreamMessage_shouldEmitErrorEventWithoutAssistantRow_whenLlmStreamFails() {
        ConversationResponse conversation = postForBody(
                CONVERSATION_URI, null, ownerAuthHeaders(), HttpStatus.CREATED, ConversationResponse.class);

        String sse = postForBody(streamUri(conversation.getId()),
                SendMessageRequest.builder().content("aludtam jól, szállj el " + FakeCompanionLlm.FAIL_STREAM).build(),
                sseHeaders(), HttpStatus.OK, String.class);

        assertThat(sse).contains("event:error").contains("COMPANION_STREAM_FAILED");

        List<MessageResponse> messages = getForList(
                CONVERSATION_URI + "/" + conversation.getId() + "/messages",
                ownerAuthHeaders(), HttpStatus.OK, MessageResponse.class);
        assertThat(messages).hasSize(1);
        assertThat(messages.getFirst().getRole()).isEqualTo("user");
    }

    private void memory(UUID owner, String content, LocalDate day) {
        MemoryItemEntity item = memoryPopulator.item(owner, "journal_entry", UUID.randomUUID(), "napló", content,
                day, new String[0], new String[0], MemoryProvenanceEnvelope.empty());
        memoryPopulator.vector(item, "gemini-embedding-001-768-v1", axisVector(0));
    }
}
