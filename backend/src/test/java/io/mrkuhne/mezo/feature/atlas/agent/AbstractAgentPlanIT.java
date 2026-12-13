package io.mrkuhne.mezo.feature.atlas.agent;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionAdapter;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandlers;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionService;
import io.mrkuhne.mezo.feature.companion.port.ChatActionDraft;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.beans.factory.annotation.Autowired;

/** Plan cards are stored through the real adapter and tapped through the real service; only the model is absent. */
@AtlasAgentTest
abstract class AbstractAgentPlanIT extends AbstractIntegrationTest {

    @Autowired protected ChatService chat;
    @Autowired protected ChatActionService actions;
    @Autowired protected ChatActionAdapter adapter;
    @Autowired protected ChatActionHandlers handlers;
    @Autowired protected AiConversationPopulator conversations;
    @Autowired protected DatabasePopulator users;
    @Autowired protected OwnerToday today;

    @BeforeEach
    void resetProbes() {
        AgentProbeHandler.reset();
    }

    protected UUID user() {
        return users.populateUser("plan-" + UUID.randomUUID() + "@test.local");
    }

    protected static Map<String, Object> step(String type, Map<String, Object> args, Integer... dependsOn) {
        Map<String, Object> s = new LinkedHashMap<>();
        s.put("type", type);
        s.put("args", new LinkedHashMap<>(args));
        if (dependsOn.length > 0) {
            s.put("dependsOn", List.of(dependsOn));
        }
        return s;
    }

    protected static Map<String, Object> probe(String name, boolean fails, Integer... dependsOn) {
        return step("test_probe", fails ? Map.of("name", name, "fails", "yes") : Map.of("name", name), dependsOn);
    }

    @SafeVarargs
    protected static Map<String, Object> planInput(String title, Map<String, Object>... steps) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("title", title);
        m.put("steps", new ArrayList<>(List.of(steps)));
        return m;
    }

    /** Prepares the plan through the registered handler and stores it as the card of a fresh answer. */
    protected ChatAction storePlan(UUID user, Map<String, Object> input) {
        Map<String, Object> payload = handlers.require("agent_plan").prepare(user, input);
        var conversation = conversations.conversation(user);
        MessageResponse answer = chat.sendMessage(user, conversation.getId(), SendMessageRequest.builder()
            .content("Kérlek. [fake-plan:{\"needsData\":false,\"steps\":[]}]").build());
        return adapter.store(user, conversation.getId(), answer.getId(),
            List.of(new ChatActionDraft("agent_plan", payload, false))).getFirst();
    }
}
