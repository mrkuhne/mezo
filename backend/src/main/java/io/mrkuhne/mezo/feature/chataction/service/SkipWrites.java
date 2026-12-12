package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.PlannedSkipReason;
import io.mrkuhne.mezo.api.dto.PlannedSkipRequest;
import io.mrkuhne.mezo.api.dto.PlannedSkipResponse;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.train.service.PlannedSkipService;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** The two skip cards' shared reason, write and undo. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class SkipWrites {

    private final PlannedSkipService skips;

    /** The reason's wire name; NONE when he gave none. */
    static PlannedSkipReason reason(ActionPayload in) {
        if (!in.has("reason")) {
            return PlannedSkipReason.NONE;
        }
        try {
            return PlannedSkipReason.valueOf(in.text("reason"));
        } catch (IllegalArgumentException e) {
            throw ChatActionErrors.field("reason");
        }
    }

    Map<String, Object> write(UUID owner, PlannedSkipRequest request) {
        PlannedSkipResponse saved = skips.upsert(owner, request);
        return ActionPayload.of("id", saved.getId().toString());
    }

    /** A skip taken back elsewhere already is nothing left to do. */
    void undo(UUID owner, LocalDate date, Map<String, Object> undo) {
        UUID id = new ActionPayload(undo).requireUuid("id");
        boolean there = skips.verdictsBetween(owner, date, date).stream().anyMatch(v -> id.equals(v.row().id()));
        if (there) {
            skips.undo(owner, id);
        }
    }
}
