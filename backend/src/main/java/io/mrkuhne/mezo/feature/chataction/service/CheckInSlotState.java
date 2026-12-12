package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.CheckInResponse;
import io.mrkuhne.mezo.api.dto.SaveCheckInRequest;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInService;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/** A check-in slot as it was before a card wrote it, and the way back. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class CheckInSlotState {

    private static final TypeReference<LinkedHashMap<String, Object>> MAP = new TypeReference<>() {
    };

    private final CheckInService checkIns;
    private final ObjectMapper objectMapper;

    public Optional<CheckInResponse> find(UUID owner, LocalDate date, String slot) {
        return checkIns.listForDay(owner, date).stream().filter(c -> slot.equals(c.getSlotTime())).findFirst();
    }

    /** The slot's full content as a save of it would look; null when the slot is empty. */
    public Map<String, Object> capture(UUID owner, LocalDate date, String slot) {
        return find(owner, date, slot).map(c -> {
            Map<String, Object> m = objectMapper.convertValue(c, MAP);
            m.keySet().removeAll(java.util.Set.of("id", "snapshot"));
            m.put("capturedAt", m.remove("savedAt"));
            m.values().removeIf(java.util.Objects::isNull);
            return m;
        }).orElse(null);
    }

    public SaveCheckInRequest toRequest(Map<String, Object> captured) {
        return objectMapper.convertValue(captured, SaveCheckInRequest.class);
    }

    /** {@code previous} back into the slot, or the slot emptied when there was nothing in it. */
    public void restore(UUID owner, LocalDate date, String slot, Map<String, Object> previous) {
        if (previous == null) {
            checkIns.removeSlot(owner, date, slot);
        } else {
            checkIns.saveJoining(owner, toRequest(previous));
        }
    }

    /** The slot still holds what was saved at {@code savedAt}; an emptied slot counts as untouched. */
    public boolean unchangedSince(UUID owner, LocalDate date, String slot, String savedAt) {
        return find(owner, date, slot).map(c -> c.getSavedAt().toInstant().equals(
            java.time.OffsetDateTime.parse(savedAt).toInstant())).orElse(true);
    }
}
