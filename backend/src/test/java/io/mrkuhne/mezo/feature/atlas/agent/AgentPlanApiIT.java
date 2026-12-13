package io.mrkuhne.mezo.feature.atlas.agent;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasActionPlan;
import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionAdapter;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandlers;
import io.mrkuhne.mezo.feature.companion.port.ChatActionDraft;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

/** The typed plan view and retry over HTTP: the owner's alone, and the card's own endpoints drive the rest. */
@AtlasAgentTest
class AgentPlanApiIT extends ApiIntegrationTest {

    @Autowired private ChatService chat;
    @Autowired private ChatActionAdapter adapter;
    @Autowired private ChatActionHandlers handlers;
    @Autowired private AiConversationPopulator conversations;

    @BeforeEach
    void resetProbes() {
        AgentProbeHandler.reset();
    }

    private ChatAction card(UUID user, String type, Map<String, Object> input) {
        Map<String, Object> payload = handlers.require(type).prepare(user, input);
        var conversation = conversations.conversation(user);
        MessageResponse answer = chat.sendMessage(user, conversation.getId(), SendMessageRequest.builder()
            .content("Kérlek. [fake-plan:{\"needsData\":false,\"steps\":[]}]").build());
        return adapter.store(user, conversation.getId(), answer.getId(), List.of(new ChatActionDraft(type, payload, false))).getFirst();
    }

    private ChatAction plan(UUID user) {
        return card(user, "agent_plan", Map.of("title", "Két pohár", "steps", List.of(
            Map.of("type", "water", "args", Map.of("amountMl", 250)),
            Map.of("type", "test_probe", "args", Map.of("name", "B", "fails", "yes"), "dependsOn", List.of(1)))));
    }

    @Test
    void testPlan_shouldFollowTheCardThroughConfirmFailureAndRetry() {
        RegisteredUser owner = registerUser("Plan A");
        ChatAction card = plan(owner.id());
        String view = "/api/atlas/action-plans/" + card.getId();

        AtlasActionPlan before = getForBody(view, owner.headers(), HttpStatus.OK, AtlasActionPlan.class);
        assertThat(before.getExecutionState()).isEqualTo("not_started");
        assertThat(before.getConfirmationRequired()).isTrue();
        assertThat(before.getSchemaVersion()).isEqualTo(1);
        assertThat(before.getSteps()).hasSize(2);
        postForBody(view + "/retry", null, owner.headers(), HttpStatus.CONFLICT, String.class);

        AgentProbeHandler.FAIL_EXECUTE.set(true);
        postForBody("/api/companion/actions/" + card.getId() + "/confirm", null, owner.headers(), HttpStatus.OK, ChatAction.class);
        AtlasActionPlan partial = getForBody(view, owner.headers(), HttpStatus.OK, AtlasActionPlan.class);
        assertThat(partial.getExecutionState()).isEqualTo("partial");
        assertThat(partial.getSteps().get(1).getExecutionState()).isEqualTo("failed");

        AgentProbeHandler.FAIL_EXECUTE.set(false);
        AtlasActionPlan done = postForBody(view + "/retry", null, owner.headers(), HttpStatus.OK, AtlasActionPlan.class);
        assertThat(done.getExecutionState()).isEqualTo("done");
    }

    @Test
    void testPlan_shouldBeNotFound_whenTheCardIsAnotherOwnersOrNotAPlan() {
        RegisteredUser owner = registerUser("Plan B");
        RegisteredUser other = registerUser("Plan C");
        ChatAction mine = plan(owner.id());
        ChatAction water = card(owner.id(), "water", Map.of("amountMl", 250));

        for (String path : List.of("/api/atlas/action-plans/" + mine.getId(), "/api/atlas/action-plans/" + water.getId(),
            "/api/atlas/action-plans/" + UUID.randomUUID())) {
            assertHasRequestError(getForBody(path, other.headers(), HttpStatus.NOT_FOUND, String.class), "RESOURCE_NOT_FOUND");
            postForBody(path + "/retry", null, other.headers(), HttpStatus.NOT_FOUND, String.class);
        }
        getForBody("/api/atlas/action-plans/" + water.getId(), owner.headers(), HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testPlan_shouldReturn401_withoutAToken() {
        for (ResponseEntity<String> r : new ResponseEntity[] {
            exchangeForResponse(HttpMethod.GET, "/api/atlas/action-plans/" + UUID.randomUUID(), null, null),
            exchangeForResponse(HttpMethod.POST, "/api/atlas/action-plans/" + UUID.randomUUID() + "/retry", null, null)}) {
            assertThat(r.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
        }
    }

    @Test
    void testPlan_shouldBeBadRequest_whenTheIdIsNotAUuid() {
        RegisteredUser owner = registerUser("Plan D");
        getForBody("/api/atlas/action-plans/nem-uuid", owner.headers(), HttpStatus.BAD_REQUEST, String.class);
    }
}
