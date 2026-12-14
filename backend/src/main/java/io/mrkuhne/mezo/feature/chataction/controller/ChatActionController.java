package io.mrkuhne.mezo.feature.chataction.controller;

import io.mrkuhne.mezo.api.controller.ChatActionApi;
import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.api.dto.ChatActionConfirmRequest;
import io.mrkuhne.mezo.api.dto.ChatTodayWorkout;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionService;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.RestController;

/** The owner's taps on Boop's action cards (mezo-r36n9.407); ownership from the principal. */
@RestController
@RequiredArgsConstructor
@ChatActionsEnabled
public class ChatActionController implements ChatActionApi {

    private final ChatActionService service;
    private final CurrentUserId currentUserId;

    @Override
    public ChatAction confirmChatAction(UUID actionId, ChatActionConfirmRequest request) {
        return service.confirm(currentUserId.get(), actionId, request == null ? null : request.getPayload());
    }

    @Override
    public ChatAction undoChatAction(UUID actionId) {
        return service.undo(currentUserId.get(), actionId);
    }

    @Override
    public ChatTodayWorkout getTodayChatWorkout() {
        return new ChatTodayWorkout().action(service.todayWorkout(currentUserId.get()));
    }

    @Override
    public ChatAction dismissChatAction(UUID actionId) {
        return service.dismiss(currentUserId.get(), actionId);
    }
}
