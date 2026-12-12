package io.mrkuhne.mezo.feature.atlas.chain;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasActionPlan;
import io.mrkuhne.mezo.api.dto.AtlasActionPlanStep;
import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Brief §20 "Agent → approval → execution → undo", end to end: the planner of a REAL chat turn calls
 * {@code propose_agent_plan} (it reaches the turn through the typed-answer port), the answer carries one card, and the
 * card lives its whole life over HTTP with the shipped type list (no test-only type, no paid call: the fake model).
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.conversation.enabled=true", "mezo.companion.actions.enabled=true"})
class AtlasChainAgentThroughChatIT extends ApiIntegrationTest {

    private static final String PLAN_TURN = "Ittam kétszer, írd be. [fake-plan:{\"needsData\":true,\"steps\":[{\"tool\":"
        + "\"propose_agent_plan\",\"args\":{\"title\":\"Két pohár víz\",\"steps\":["
        + "{\"type\":\"water\",\"args\":{\"amountMl\":300}},"
        + "{\"type\":\"water\",\"args\":{\"amountMl\":200},\"dependsOn\":[1]}]},\"why\":\"x\"}]}]";

    @Autowired private AiConversationPopulator conversations;
    @Autowired private WaterLogService water;
    @Autowired private AtlasEventService events;
    @Autowired private OwnerToday today;

    @Test
    void testPlan_shouldBeProposedApprovedExecutedAndUndone_whenThePlannerCallsThePlanTool() {
        RegisteredUser owner = registerUser("chain-plan");
        String messages = "/api/companion/conversation/" + conversations.conversation(owner.id()).getId() + "/message";

        // proposal: ONE card with the answer, nothing written
        MessageResponse answer = postForBody(messages, SendMessageRequest.builder().content(PLAN_TURN).build(),
            owner.headers(), HttpStatus.OK, MessageResponse.class);
        assertThat(answer.getActions()).hasSize(1);
        ChatAction card = answer.getActions().getFirst();
        assertThat(card.getType()).isEqualTo("agent_plan");
        assertThat(card.getStatus()).isEqualTo("pending");
        assertThat(water.sumForDay(owner.id(), today.today())).isZero();

        String view = "/api/atlas/action-plans/" + card.getId();
        AtlasActionPlan before = getForBody(view, owner.headers(), HttpStatus.OK, AtlasActionPlan.class);
        assertThat(before.getExecutionState()).isEqualTo("not_started");
        assertThat(before.getConfirmationRequired()).isTrue();
        assertThat(before.getFallbackText()).isNotBlank();
        assertThat(before.getSteps()).extracting(AtlasActionPlanStep::getActionType).containsExactly("water", "water");
        assertThat(before.getSteps()).extracting(AtlasActionPlanStep::getExecutionState).containsOnly("not_started");

        // the card is the owner's alone
        RegisteredUser other = registerUser("chain-plan-other");
        getForBody(view, other.headers(), HttpStatus.NOT_FOUND, String.class);
        postForBody("/api/companion/actions/" + card.getId() + "/confirm", null, other.headers(), HttpStatus.NOT_FOUND,
            String.class);
        assertThat(water.sumForDay(owner.id(), today.today())).isZero();

        // approval -> execution, in order
        ChatAction done = postForBody("/api/companion/actions/" + card.getId() + "/confirm", null, owner.headers(),
            HttpStatus.OK, ChatAction.class);
        assertThat(done.getStatus()).isEqualTo("done");
        assertThat(water.sumForDay(owner.id(), today.today())).isEqualTo(500);
        AtlasActionPlan after = getForBody(view, owner.headers(), HttpStatus.OK, AtlasActionPlan.class);
        assertThat(after.getExecutionState()).isEqualTo("done");
        assertThat(after.getSteps()).extracting(AtlasActionPlanStep::getExecutionState).containsOnly("done");
        assertThat(events.recent(owner.id(), Set.of(AtlasEventService.PLAN_EXECUTED), Instant.EPOCH,
            Instant.now().plusSeconds(60))).hasSize(1);

        // the stored answer still carries the card
        List<MessageResponse> history = getForList(messages + "s", owner.headers(), HttpStatus.OK, MessageResponse.class);
        assertThat(history.getLast().getActions()).singleElement()
            .satisfies(a -> assertThat(a.getStatus()).isEqualTo("done"));

        // undo takes every step back
        assertThat(done.getUndoUntil()).isNotNull();
        ChatAction undone = postForBody("/api/companion/actions/" + card.getId() + "/undo", null, owner.headers(),
            HttpStatus.OK, ChatAction.class);
        assertThat(undone.getStatus()).isEqualTo("undone");
        assertThat(water.sumForDay(owner.id(), today.today())).isZero();
        assertThat(getForBody(view, owner.headers(), HttpStatus.OK, AtlasActionPlan.class).getExecutionState())
            .isEqualTo("undone");
    }
}
