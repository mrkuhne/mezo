package io.mrkuhne.mezo.feature.chataction.mapper;

import io.mrkuhne.mezo.api.dto.ChatAction;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionProperties;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionEntity;
import io.mrkuhne.mezo.feature.chataction.entity.ChatActionStatus;
import io.mrkuhne.mezo.techcore.message.UserMessages;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** A card row as the phone sees it: an untapped one past its time reads expired without a write. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class ChatActionMapper {

    private final ChatActionProperties properties;
    private final UserMessages messages;

    public ChatAction toDto(ChatActionEntity e, Instant now) {
        ChatActionStatus status = statusAt(e, now);
        Instant undoUntil = status == ChatActionStatus.DONE && e.getUndo() != null && e.getExecutedAt() != null
            ? e.getExecutedAt().plus(properties.undoWindow()) : null;
        return ChatAction.builder()
            .id(e.getId())
            .type(e.getType())
            .status(status.wire())
            .payload(e.getPayload())
            .reason(status == ChatActionStatus.EXPIRED && e.getReason() != null ? messages.text(e.getReason()) : null)
            .expiresAt(offset(e.getExpiresAt()))
            .executedAt(offset(e.getExecutedAt()))
            .undoUntil(undoUntil != null && undoUntil.isAfter(now) ? offset(undoUntil) : null)
            .build();
    }

    public static ChatActionStatus statusAt(ChatActionEntity e, Instant now) {
        ChatActionStatus s = ChatActionStatus.of(e.getStatus());
        boolean open = s == ChatActionStatus.PENDING || s == ChatActionStatus.DISMISSED;
        return open && !e.getExpiresAt().isAfter(now) ? ChatActionStatus.EXPIRED : s;
    }

    private static OffsetDateTime offset(Instant i) {
        return i == null ? null : i.atOffset(ZoneOffset.UTC);
    }
}
