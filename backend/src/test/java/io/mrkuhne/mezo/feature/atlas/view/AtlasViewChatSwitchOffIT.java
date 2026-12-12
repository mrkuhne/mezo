package io.mrkuhne.mezo.feature.atlas.view;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.feature.companion.port.AtlasTurnPort;
import io.mrkuhne.mezo.feature.companion.service.ConversationService;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

/** With the view switched off the chat is exactly as it was: no port, no tool, no atlas field. */
@TestPropertySource(properties = "mezo.feature.atlas-view.enabled=false")
class AtlasViewChatSwitchOffIT extends AbstractAtlasViewChatIT {

    @Autowired private ObjectProvider<AtlasTurnPort> port;
    @Autowired private ConversationService conversationService;

    @Test
    void testSendMessage_shouldAnswerAsBefore_whenTheViewIsSwitchedOff() {
        UUID user = owner();
        var conversation = conversations.conversation(user);

        MessageResponse answer = turn(user, conversation, "Hogy aludtam?", SHOW_SLEEP);

        assertThat(port.getIfAvailable()).isNull();
        assertThat(answer.getAtlas()).isNull();
        assertThat(answer.getContent()).isNotBlank();
        assertThat(conversationService.listMessages(user, conversation.getId())).allMatch(m -> m.getAtlas() == null);
    }
}
