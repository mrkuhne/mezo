package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.CreateJournalEntryRequest;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.journal.service.JournalService;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/** Journal entry: {@code {text, date}}. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class JournalActionHandler implements ChatActionHandler {

    private static final int MAX_CHARS = 4000;
    private static final int LINE_CHARS = 80;

    private final JournalService journal;
    private final OwnerToday today;

    @Override
    public String type() {
        return "journal";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        String text = in.requireText("text");
        if (text.length() > MAX_CHARS) {
            throw ChatActionErrors.field("text");
        }
        LocalDate date = ActionDays.recent(in.date("date", today.today()), today.today());
        return ActionPayload.of("text", text, "date", date.toString());
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        return ActionPayload.of("id", write(owner, ref, p.date("date", null), p.requireText("text")).toString());
    }

    UUID write(UUID owner, UUID ref, LocalDate date, String text) {
        return journal.create(owner, new CreateJournalEntryRequest().text(text).occurredOn(date)
            .source("boop").clientRef(ref)).getId();
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        remove(owner, new ActionPayload(undo).requireUuid("id"), new ActionPayload(payload).text("text"));
    }

    /** Deletes the entry while it still says {@code text}; one already gone is fine. */
    void remove(UUID owner, UUID id, String text) {
        journal.findText(owner, id).ifPresent(now -> {
            if (!now.equals(text)) {
                throw ChatActionErrors.changed();
            }
            journal.delete(owner, id);
        });
    }

    @Override
    public String line(Map<String, Object> payload) {
        String text = String.valueOf(payload.get("text"));
        return "naplóbejegyzés (" + payload.get("date") + "): "
            + (text.length() > LINE_CHARS ? text.substring(0, LINE_CHARS) + "…" : text);
    }
}
