package io.mrkuhne.mezo.feature.atlas.view;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** A scripted planner calls {@code show_view} through a real turn (fake model, no paid call). */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.conversation.enabled=true")
abstract class AbstractAtlasViewChatIT extends AbstractIntegrationTest {

    @Autowired protected ChatService chat;
    @Autowired protected AiConversationPopulator conversations;
    @Autowired protected DatabasePopulator users;
    @Autowired protected SleepLogPopulator sleep;
    @Autowired protected OwnerToday today;

    protected UUID owner() {
        UUID user = users.populateUser("chat-" + UUID.randomUUID().toString().substring(0, 8) + "@test.local");
        for (int ago = 0; ago < 7; ago++) {
            sleep.createSleepLog(user, today.today().minusDays(ago), BigDecimal.valueOf(7.5), 8);
        }
        return user;
    }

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

    protected static final String SHOW_SLEEP = "show_view {\"blocks\":[{\"kind\":\"metric\",\"params\":{\"metric\":\"SLEEP_DURATION_H\",\"days\":7}},"
        + "{\"kind\":\"time_series\",\"params\":{\"metric\":\"SLEEP_DURATION_H\",\"days\":7}}]}";
}
