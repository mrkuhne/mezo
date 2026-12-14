package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** A scripted planner proposes the card through a real turn; the tap goes through the real service. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.actions.enabled=true",
    "mezo.companion.actions.types=water,weight,journal,checkin,day_close,meal,move_workout,workout_time,"
        + "skip_workout,skip_meal,recovery,open_screen,habit,experiment,recipe,menu,rutin,"
        + "tick,sport,sport_event,pantry,supplement,food_settings,fix,remove,questions,custom_workout"})
abstract class AbstractChatActionIT extends AbstractIntegrationTest {

    @Autowired protected ChatService chat;
    @Autowired protected ChatActionService actions;
    @Autowired protected AiConversationPopulator conversations;
    @Autowired protected DatabasePopulator users;
    @Autowired protected OwnerToday today;

    /** One turn whose planner runs these steps ({@code "tool {json args}"}). */
    protected MessageResponse turn(UUID user, AiConversationEntity conversation, String text, String... steps) {
        StringBuilder plan = new StringBuilder();
        for (String s : steps) {
            int i = s.indexOf(' ');
            plan.append(plan.isEmpty() ? "" : ",").append("{\"tool\":\"").append(s, 0, i).append("\",\"args\":")
                .append(s.substring(i + 1)).append(",\"why\":\"teszt\"}");
        }
        return chat.sendMessage(user, conversation.getId(), SendMessageRequest.builder()
            .content(text + " [fake-plan:{\"needsData\":" + (steps.length > 0) + ",\"steps\":[" + plan + "]}]").build());
    }

    protected ChatAction propose(UUID user, String tool, String args) {
        return turn(user, conversations.conversation(user), "Kérlek.", tool + " " + args).getActions().getFirst();
    }
}
