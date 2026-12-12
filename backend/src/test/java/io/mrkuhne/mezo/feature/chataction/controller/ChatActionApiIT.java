package io.mrkuhne.mezo.feature.chataction.controller;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.ChatActionConfirmRequest;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** The card over HTTP: it arrives with the answer, stays in the history, takes the taps, and is the owner's alone. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.conversation.enabled=true", "mezo.companion.actions.enabled=true"})
class ChatActionApiIT extends ApiIntegrationTest {

    @Autowired private AiConversationPopulator conversations;

    @Test
    void testCard_shouldGoThroughItsWholeLife_whenTapped() {
        RegisteredUser owner = registerUser("card");
        String messages = "/api/companion/conversation/" + conversations.conversation(owner.id()).getId() + "/message";
        MessageResponse answer = postForBody(messages, SendMessageRequest.builder().content("Ittam. [fake-plan:"
            + "{\"needsData\":true,\"steps\":[{\"tool\":\"propose_water\",\"args\":{\"amountMl\":300},\"why\":\"x\"}]}]")
            .build(), owner.headers(), HttpStatus.OK, MessageResponse.class);
        ChatAction card = answer.getActions().getFirst();
        assertThat(card.getStatus()).isEqualTo("pending");
        String url = "/api/companion/actions/" + card.getId();

        RegisteredUser other = registerUser("card-other");
        assertNotFound(url + "/confirm", other);
        assertHasFieldError(postForBody(url + "/confirm", new ChatActionConfirmRequest().payload(Map.of("amountMl", -1)),
            owner.headers(), HttpStatus.BAD_REQUEST, String.class), "amountMl", "VALIDATION_INVALID_VALUE");

        ChatAction done = postForBody(url + "/confirm", new ChatActionConfirmRequest().payload(Map.of("amountMl", 400)),
            owner.headers(), HttpStatus.OK, ChatAction.class);
        assertThat(done.getStatus()).isEqualTo("done");
        assertThat(done.getUndoUntil()).isNotNull();
        List<MessageResponse> history = getForList(messages + "s", owner.headers(), HttpStatus.OK, MessageResponse.class);
        assertThat(history.getLast().getActions()).singleElement()
            .satisfies(a -> assertThat(a.getPayload()).containsEntry("amountMl", 400));

        assertThat(postForBody(url + "/undo", null, owner.headers(), HttpStatus.OK, ChatAction.class).getStatus())
            .isEqualTo("undone");
    }

    private void assertNotFound(String url, RegisteredUser user) {
        assertHasRequestError(postForBody(url, null, user.headers(), HttpStatus.NOT_FOUND, String.class),
            "RESOURCE_NOT_FOUND");
    }
}
