package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.DayCloseRequest;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInService;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.dayclose.service.DayCloseService;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Evening close: {@code {date, dayBalance, eveningEnergy?, journalText?}}. Only a day that is still open can be closed
 * from the chat, so taking it back always means an open day again.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class DayCloseActionHandler implements ChatActionHandler {

    static final String ALREADY_CLOSED = "CHAT_ACTION_DAY_ALREADY_CLOSED";

    private final DayCloseService dayClose;
    private final JournalActionHandler journal;
    private final CheckInSlotState slots;
    private final OwnerToday today;

    @Override
    public String type() {
        return "day_close";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        LocalDate now = today.today();
        LocalDate date = in.date("date", now);
        if (date.isAfter(now) || date.isBefore(now.minusDays(1))) {
            throw ChatActionErrors.field("date");
        }
        int balance = in.requireInteger("dayBalance", 1, 10);
        if (dayClose.get(owner, date).isPresent()) {
            throw ChatActionErrors.stale(ALREADY_CLOSED);
        }
        return ActionPayload.of("date", date.toString(), "dayBalance", balance,
            "eveningEnergy", in.integer("eveningEnergy", 1, 10), "journalText", in.text("journalText"));
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        LocalDate date = p.date("date", null);
        Map<String, Object> previous = slots.capture(owner, date, CheckInService.EVENING_SLOT);
        UUID entry = p.has("journalText") ? journal.write(owner, ref, date, p.text("journalText")) : null;
        dayClose.put(owner, date, DayCloseRequest.builder()
            .capturedAt(today.now().atZone(today.zone()).toOffsetDateTime()).clientRef(ref)
            .dayBalance(p.requireInteger("dayBalance", 1, 10)).eveningEnergy(p.integer("eveningEnergy", 1, 10))
            .planGoals(List.of()).journalClientRef(entry == null ? null : ref).build());
        String savedAt = slots.find(owner, date, CheckInService.EVENING_SLOT)
            .map(c -> c.getSavedAt().toString()).orElse(null);
        return ActionPayload.of("clientRef", ref.toString(), "entryId", entry == null ? null : entry.toString(),
            "savedAt", savedAt, "previous", previous);
    }

    @Override
    @SuppressWarnings("unchecked")
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        ActionPayload p = new ActionPayload(payload);
        ActionPayload u = new ActionPayload(undo);
        LocalDate date = p.date("date", null);
        String slot = CheckInService.EVENING_SLOT;
        if (u.has("savedAt") && !slots.unchangedSince(owner, date, slot, u.text("savedAt"))
            || !dayClose.takeBack(owner, date, u.requireUuid("clientRef"))) {
            throw ChatActionErrors.changed();
        }
        slots.restore(owner, date, slot, (Map<String, Object>) undo.get("previous"));
        if (u.has("entryId")) {
            journal.remove(owner, u.requireUuid("entryId"), p.text("journalText"));
        }
    }

    @Override
    public String line(Map<String, Object> payload) {
        return "esti zárás (" + payload.get("date") + "): a nap mérlege " + payload.get("dayBalance") + "/10"
            + (payload.get("eveningEnergy") == null ? "" : ", energia " + payload.get("eveningEnergy") + "/10");
    }

    @Override
    public String slot(Map<String, Object> payload) {
        return String.valueOf(payload.get("date"));
    }
}
