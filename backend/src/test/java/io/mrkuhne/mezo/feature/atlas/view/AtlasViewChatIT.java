package io.mrkuhne.mezo.feature.atlas.view;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.port.AtlasTurnPort;
import io.mrkuhne.mezo.feature.companion.service.ConversationService;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

/** The typed answer rides on the chat answer, is stored, and comes back with the message list. */
@TestPropertySource(properties = "mezo.feature.atlas-view.enabled=true")
class AtlasViewChatIT extends AbstractAtlasViewChatIT {

    @Autowired private ConversationService conversationService;
    @Autowired private ObjectProvider<AtlasTurnPort> port;

    @Test
    void testSendMessage_shouldAttachTheBlocks_whenTheTurnCallsShowView() {
        UUID user = owner();
        AiConversationEntity conversation = conversations.conversation(user);

        MessageResponse answer = turn(user, conversation, "Hogy aludtam?", SHOW_SLEEP);

        assertThat(answer.getAtlas()).isNotNull();
        assertThat(answer.getAtlas().getBlocks()).extracting(AtlasBlock::getType).containsExactly("metric", "time_series");
        assertThat(answer.getAtlas().getSchemaVersion()).isEqualTo(1);
        assertThat(answer.getContent()).doesNotContain("NÉZET");
    }

    @Test
    void testListMessages_shouldReturnTheSameView_asTheTurnDid() {
        UUID user = owner();
        AiConversationEntity conversation = conversations.conversation(user);
        MessageResponse answer = turn(user, conversation, "Hogy aludtam?", SHOW_SLEEP);

        List<MessageResponse> listed = conversationService.listMessages(user, conversation.getId());

        MessageResponse stored = listed.stream().filter(m -> answer.getId().equals(m.getId())).findFirst().orElseThrow();
        assertThat(stored.getAtlas()).isNotNull();
        assertThat(stored.getAtlas().getBlocks()).extracting(AtlasBlock::getType).containsExactly("metric", "time_series");
        assertThat(stored.getContent()).doesNotContain("NÉZET");
        assertThat(listed.stream().filter(m -> "user".equals(m.getRole())).map(MessageResponse::getAtlas)).allMatch(a -> a == null);
    }

    @Test
    void testSendMessage_shouldHaveNoAtlas_whenTheTurnDoesNotCallShowView() {
        UUID user = owner();

        MessageResponse answer = turn(user, conversations.conversation(user), "Szia!");

        assertThat(answer.getAtlas()).isNull();
    }

    @Test
    void testSendMessage_shouldMergeTwoShowViewCalls_withUniqueIds() {
        UUID user = owner();

        MessageResponse answer = turn(user, conversations.conversation(user), "Mutasd.", SHOW_SLEEP,
            "show_view {\"blocks\":[{\"kind\":\"metric\",\"params\":{\"metric\":\"STEPS\"}}]}");

        assertThat(answer.getAtlas().getBlocks()).extracting(AtlasBlock::getType).containsExactlyInAnyOrder("metric", "time_series", "metric");
        assertThat(answer.getAtlas().getBlocks()).extracting(AtlasBlock::getId).doesNotHaveDuplicates();
    }

    @Test
    void testSendMessage_shouldHaveNoAtlas_whenEveryRequestIsRefused() {
        UUID user = owner();

        MessageResponse answer = turn(user, conversations.conversation(user), "Mutasd.",
            "show_view {\"blocks\":[{\"kind\":\"metric\",\"params\":{\"metric\":\"NOPE\"}}]}");

        assertThat(answer.getAtlas()).isNull();
    }

    @Test
    void testTurnGuidance_shouldBeOffered_whenTheViewIsOn() {
        assertThat(port.getIfAvailable()).isNotNull();
        assertThat(port.getObject().tools()).isNotEmpty();
    }
}
